--!strict
-- Снежки в лобби: ЛКМ по миру или кнопка на телефоне. Полёт только показываем, считает SnowballServer.
-- Попали в тебя — на экране снежное пятно.
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local L = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Locale")).t
local Ui = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Ui"))
local LobbyFolder = ReplicatedStorage:WaitForChild("Lobby")
local Snowball = require(LobbyFolder:WaitForChild("Snowball")) :: any
local Remotes = LobbyFolder:WaitForChild("Remotes")
local ThrowSnowball = Remotes:WaitForChild("ThrowSnowball") :: RemoteEvent
local SnowballFx = Remotes:WaitForChild("SnowballFx") :: RemoteEvent

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local AIM_DISTANCE = 160 -- дальше прицел считается «в небо»

local folder = Instance.new("Folder")
folder.Name = "LocalSnowballs"
folder.Parent = workspace

local burstHolder = Instance.new("Attachment")
burstHolder.Parent = workspace.Terrain
local burst = Instance.new("ParticleEmitter")
burst.Enabled = false
burst.Lifetime = NumberRange.new(0.3, 0.6)
burst.Speed = NumberRange.new(6, 14)
burst.SpreadAngle = Vector2.new(180, 180)
burst.Acceleration = Vector3.new(0, -30, 0)
burst.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 0.1) })
burst.LightEmission = 0.2
burst.Parent = burstHolder

type Flying = { part: BasePart, pos: Vector3, vel: Vector3, born: number }
local flying: { [number]: Flying } = {}

local function removeBall(id: number)
	local ball = flying[id]
	if ball then
		ball.part:Destroy()
		flying[id] = nil
	end
end

local gui = Instance.new("ScreenGui")
gui.Name = "SnowballHud"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local function splat()
	local frame = Instance.new("Frame")
	frame.BackgroundColor3 = Color3.new(1, 1, 1)
	frame.BackgroundTransparency = 0.35
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.3 + math.random() * 0.4, 0.3 + math.random() * 0.4)
	frame.Size = UDim2.fromScale(0.28, 0.4)
	frame.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = frame
	TweenService
		:Create(
			frame,
			TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ BackgroundTransparency = 1 }
		)
		:Play()
	Debris:AddItem(frame, 1.3)
end

SnowballFx.OnClientEvent:Connect(function(kind: string, id: number, pos: Vector3, arg: any)
	if kind == "throw" then
		local part = Instance.new("Part")
		part.Shape = Enum.PartType.Ball
		part.Size = Vector3.new(1.1, 1.1, 1.1)
		part.Material = Enum.Material.Snow
		part.Color = Color3.fromRGB(244, 249, 255)
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Position = pos
		part.Parent = folder
		flying[id] = { part = part, pos = pos, vel = arg, born = os.clock() }
	else
		removeBall(id)
		burstHolder.WorldPosition = pos
		burst:Emit(14)
		if arg == player.UserId then
			splat()
		end
	end
end)

RunService.RenderStepped:Connect(function(dt: number)
	local now = os.clock()
	for id, ball in flying do
		ball.pos += ball.vel * dt
		ball.vel += Snowball.Gravity * dt
		ball.part.Position = ball.pos
		if now - ball.born > Snowball.Life then
			removeBall(id)
		end
	end
end)

-- Снежок летит из головы, а прицел идёт из камеры: сначала находим точку под прицелом, потом целимся в неё
local function throwAlong(ray: Ray)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	if not character or not head or not head:IsA("BasePart") then
		return
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	-- Луч начинаем на уровне игрока: всё, что между камерой и им (стена двора за спиной, ветки), не цель
	local start = ray.Origin + ray.Direction * math.max(0, (head.Position - ray.Origin):Dot(ray.Direction))
	local hit = workspace:Raycast(start, ray.Direction * AIM_DISTANCE, params)
	local target = if hit then hit.Position else start + ray.Direction * AIM_DISTANCE
	ThrowSnowball:FireServer(Snowball.aim(head.Position, target))
end

UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if not processed and input.UserInputType == Enum.UserInputType.MouseButton1 then
		-- Position считается без верхней полосы Roblox, это учитывает ScreenPointToRay
		throwAlong(camera:ScreenPointToRay(input.Position.X, input.Position.Y))
	end
end)

-- Кнопка броска для сенсорных экранов: общий Ui, группа масштабируется по правилу масштаба (не меньше 0.75).
do
	local group: Frame = Ui.new("Frame", {
		Name = "ThrowGroup",
		AnchorPoint = Vector2.new(1, 1),
		Visible = false,
		Size = UDim2.fromOffset(104, 104),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	local function showThrow()
		local touch = UserInputService.TouchEnabled
			or (RunService:IsStudio() and workspace:GetAttribute("DebugTouchButton") == true)
		group.Visible = touch and not Ui.hasOpenWindow()
	end
	Ui.windowChanged:Connect(showThrow)
	UserInputService:GetPropertyChangedSignal("TouchEnabled"):Connect(showThrow)
	workspace:GetAttributeChangedSignal("DebugTouchButton"):Connect(showThrow)
	showThrow()
	local function placeThrow()
		-- On tall screens the ticket and the stamps occupy the bottom centre.
		if camera.ViewportSize.Y > camera.ViewportSize.X * 1.2 then
			local stampTop = 136 + 16 + (109 + 108) * Ui.screenScale(0.75, 1.04)
			local clearance = stampTop + 52 * Ui.screenScale(0.75, 1.2) + 12
			group.AnchorPoint = Vector2.new(1, 0.5)
			group.Position = UDim2.new(1, -12, 1, -math.max(gui.AbsoluteSize.Y * 0.57, clearance))
			return
		end
		group.AnchorPoint = Vector2.one
		local bottom = if gui.AbsoluteSize.Y > 480 then 182 else 126
		group.Position = UDim2.new(1, -26, 1, -bottom)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeThrow)
	placeThrow()
	Ui.autoScale(group, 0.75, 1.2)
	local button = Ui.button({
		Name = "Throw",
		Color = "night",
		Text = L("Lobby.Hud.Throw"),
		TextSize = 20,
		Radius = 52,
		Size = UDim2.fromOffset(104, 104),
		Parent = group,
	})
	Ui.new("Frame", {
		Name = "Rim",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -9, 1, -9),
		Position = UDim2.fromOffset(4, 4),
		Parent = button,
	}, { Ui.corner("full"), Ui.border(1, Ui.Color.goldLight) })
	Ui.icon("SnowArt", {
		Name = "Snow",
		Position = UDim2.fromOffset(29, 10),
		Size = UDim2.fromOffset(46, 46),
		Parent = button,
	})
	local label = button:FindFirstChild("Text") :: TextLabel
	label.Position = UDim2.fromOffset(10, 56)
	label.Size = UDim2.new(1, -20, 0, 26)
	label.TextScaled = true
	Ui.new("UITextSizeConstraint", { MaxTextSize = 20, Parent = label })
	button.Activated:Connect(function()
		local center = camera.ViewportSize / 2
		throwAlong(camera:ViewportPointToRay(center.X, center.Y))
	end)
end
