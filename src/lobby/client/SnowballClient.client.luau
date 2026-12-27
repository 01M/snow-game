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

local POWDER = "rbxasset://textures/particles/smoke_main.dds"
local burstHolder = Instance.new("Attachment")
burstHolder.Name = "SnowballImpact"
burstHolder.Parent = workspace.Terrain

-- Два общих эмиттера. Лёгкая пыль тормозит в воздухе, тяжёлая крупка сразу падает.
local function emitter(name: string, size: NumberSequence, alpha: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.Enabled = false
	e.Texture = POWDER
	e.Color = ColorSequence.new(Color3.fromRGB(209, 229, 248), Color3.fromRGB(251, 253, 255))
	e.LightInfluence = 0.7
	e.Size = size
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-95, 95)
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, alpha),
		NumberSequenceKeypoint.new(0.5, alpha + 0.12),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Parent = burstHolder
	return e
end

local powder = emitter("Powder", NumberSequence.new(0.8, 2.3), 0.42)
powder.Lifetime = NumberRange.new(0.22, 0.36)
powder.Speed = NumberRange.new(2.2, 4)
powder.SpreadAngle = Vector2.new(125, 125)
powder.Acceleration = Vector3.new(0, -9, 0)
powder.Drag = 3
local grain = emitter("Grain", NumberSequence.new(0.35, 0.12), 0.05)
grain.Lifetime = NumberRange.new(0.19, 0.35)
grain.Speed = NumberRange.new(5, 10)
grain.SpreadAngle = Vector2.new(155, 155)
grain.Acceleration = Vector3.new(0, -43, 0)

local function burstAt(pos: Vector3)
	local distance = (camera.CFrame.Position - pos).Magnitude
	if distance < 3 or distance > 100 then
		return
	end
	local light = UserInputService.TouchEnabled or distance > 45
	local reduced = Ui.Motion.reduced()
	burstHolder.WorldPosition = pos
	powder:Emit(if reduced then 1 elseif light then 2 else 4)
	if not reduced then
		grain:Emit(if light then 4 else 9)
	end
end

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

-- На стекле остаётся рыхлый отпечаток сбоку от прицела. По одному с каждой стороны,
-- на телефоне и при уменьшенном движении оставляем только последний.
local rng = Random.new()
local side = if rng:NextInteger(0, 1) == 1 then 1 else -1
local lastImpact = -math.huge
local function splat()
	local now = os.clock()
	if now - lastImpact < 0.12 or Ui.hasOpenWindow() then
		return
	end
	lastImpact = now
	local reduced = Ui.Motion.reduced()
	local viewport = gui.AbsoluteSize
	local short = math.min(viewport.X, viewport.Y)
	local light = UserInputService.TouchEnabled or short < 500 or reduced
	side = -side
	for _, s in { -1, 1 } do
		local old = gui:FindFirstChild("Frost" .. s)
		if old and (light or s == side) then
			old:Destroy()
		end
	end
	local diameter = math.min(short * (if light then 0.24 else 0.26), 240)
	local mark = Instance.new("Frame")
	mark.Name = "Frost" .. side
	mark.BackgroundTransparency = 1
	mark.AnchorPoint = Vector2.new(0.5, 0.5)
	local spread = if light and viewport.X > viewport.Y then 0.18 else 0.23
	mark.Position = UDim2.fromScale(0.5 + side * spread, rng:NextNumber(0.3, 0.43))
	mark.Size = UDim2.fromOffset(diameter, diameter)
	mark.Parent = gui

	local life = if reduced then 0.42 else 0.94
	local function dab(x: number, y: number, size: number, alpha: number, fall: number, packed: boolean?)
		local flake = Instance.new("ImageLabel")
		flake.BackgroundTransparency = 1
		flake.Image = POWDER
		flake.ImageColor3 = if y > 0 then Color3.fromRGB(208, 227, 247) else Color3.fromRGB(251, 253, 255)
		flake.ImageTransparency = alpha
		flake.AnchorPoint = Vector2.new(0.5, 0.5)
		flake.Position = UDim2.fromScale(0.5 + x * side, 0.5 + y)
		flake.Rotation = rng:NextNumber(0, 360)
		flake.Size = UDim2.fromScale(size, size * rng:NextNumber(0.76, 1.05))
		if packed then
			flake.BackgroundColor3 = flake.ImageColor3
			flake.BackgroundTransparency = alpha
			local edge = Instance.new("UICorner")
			edge.CornerRadius = UDim.new(rng:NextNumber(0.26, 0.45), 0)
			edge.Parent = flake
		end
		flake.Parent = mark
		local slip = if reduced then 0 else fall
		TweenService:Create(flake, TweenInfo.new(life, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = flake.Position + UDim2.fromScale(0, slip),
			ImageTransparency = 1,
			BackgroundTransparency = 1,
		}):Play()
	end

	dab(0, 0.04, 1, 0.28, 0.07)
	dab(-0.09, -0.07, 0.59, 0.17, 0.1)
	dab(0.13, 0.05, 0.46, 0.16, 0.17)
	dab(-0.045, 0.025, 0.165, 0.35, 0.14, true)
	dab(0.03, -0.02, 0.14, 0.24, 0.1, true)
	dab(0.055, 0.052, 0.085, 0.28, 0.22, true)
	for _ = 1, (if light then 4 else 8) do
		local angle = rng:NextNumber(0, math.pi * 2)
		local radius = rng:NextNumber(0.15, 0.42)
		dab(
			math.cos(angle) * radius,
			math.sin(angle) * radius,
			rng:NextNumber(0.024, 0.065),
			0.2,
			rng:NextNumber(0.1, 0.32),
			true
		)
	end
	Debris:AddItem(mark, life + 0.04)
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
		burstAt(pos)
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
