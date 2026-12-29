--!strict
-- Одна печка на матч. Сервер управляет зоной и коллизией, визуальные эффекты остаются у клиента.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local snowGame = ReplicatedStorage:WaitForChild("SnowGame")
local LateDrop = require(snowGame:WaitForChild("LateDrop"))
local toolUse = require(snowGame:WaitForChild("ToolUse"))
local Ui = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Ui"))
local player = Players.LocalPlayer
local yard = workspace:WaitForChild("SnowYard")
local Guidance = require(snowGame:WaitForChild("Guidance"))
local backpack: IntValue? = nil
Guidance.onStatReady(player, "Backpack", function(value)
	backpack = value
end)
local SHOW_DISTANCE = 18
-- LateDropModel is the main melter at 39% scale with its firebox facing -X.
-- The flue sits at 45 degrees on a radius of 4.75 in blender/snowmelter.py.
local SCALE = 0.39
local FLUE_AXIS = 4.75 / math.sqrt(2)

local function addEffects(zone: BasePart)
	local function attach(name: string, offset: Vector3): Attachment
		local a = Instance.new("Attachment")
		a.Name = name
		a.Position = zone.CFrame:PointToObjectSpace(LateDrop.Pivot + offset)
		a.Parent = zone
		return a
	end
	local heat = Instance.new("PointLight")
	heat.Name = "Heat"
	heat.Color = Color3.fromRGB(255, 178, 90)
	heat.Brightness = 0.45
	heat.Range = 9 * SCALE
	-- Match the main fire's spill offset, rotated with the grille.
	heat.Parent = attach("Grille", Vector3.new(-3.44 - 2.4, 1.86 + 1, -1.5) * SCALE)

	local steam = Instance.new("ParticleEmitter")
	steam.Name = "Steam"
	steam.Texture = "rbxasset://textures/particles/smoke_main.dds"
	steam.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.4),
		NumberSequenceKeypoint.new(0.38, 0.96),
		NumberSequenceKeypoint.new(1, 2.12),
	})
	steam.Color = ColorSequence.new(Color3.fromRGB(255, 252, 243), Color3.fromRGB(198, 222, 253))
	steam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.56),
		NumberSequenceKeypoint.new(0.14, 0.35),
		NumberSequenceKeypoint.new(0.55, 0.56),
		NumberSequenceKeypoint.new(1, 1),
	})
	steam.Lifetime = NumberRange.new(1.25, 1.85)
	steam.Rate = if toolUse.isLite() then 6 else 13
	steam.Speed = NumberRange.new(2.5, 3.1)
	steam.Rotation = NumberRange.new(-180, 180)
	steam.RotSpeed = NumberRange.new(-35, 35)
	steam.SpreadAngle = Vector2.new(6, 6)
	steam.Acceleration = Vector3.new(-0.24, 0.35, -1.8)
	steam.LightInfluence = 0.25
	steam.LightEmission = 0.08
	steam.Parent = attach("Flue", Vector3.new(FLUE_AXIS, 13.4, FLUE_AXIS) * SCALE)
end

-- Граница сдачи привязана к земле. Короткие углы в экранной проекции видны даже в высоком снегу.
local outline = Instance.new("ScreenGui")
outline.Name = "DropOutline"
outline.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
outline.ResetOnSpawn = false
outline.DisplayOrder = -2
outline.Enabled = false
outline.Parent = player:WaitForChild("PlayerGui")

type Edge = { start: Vector3, finish: Vector3, line: Frame }
local edges: { Edge } = {}
local function edge(origin: Vector3, direction: Vector3)
	local line = Instance.new("Frame")
	line.Name = "DropEdge"
	line.AnchorPoint = Vector2.new(0.5, 0.5)
	line.BackgroundColor3 = Ui.Color.amber
	line.BorderSizePixel = 0
	Ui.corner("full").Parent = line
	local stroke = Instance.new("UIStroke")
	stroke.Color = Ui.Color.ink
	stroke.Transparency = 0.3
	stroke.Thickness = 1.4
	stroke.Parent = line
	line.Parent = outline
	table.insert(edges, { start = origin, finish = origin + direction * 1.65, line = line })
end

local half = LateDrop.ZoneSize / 2
for _, sx in { -1, 1 } do
	for _, sz in { -1, 1 } do
		local center = LateDrop.ZoneCenter
		local origin = Vector3.new(center.X + sx * half.X, LateDrop.Pivot.Y + 0.15, center.Z + sz * half.Z)
		edge(origin, Vector3.new(-sx, 0, 0))
		edge(origin, Vector3.new(0, 0, -sz))
	end
end

local current: BasePart? = nil
local function mount(instance: Instance)
	if instance.Name ~= "LateSnowDrop" or not instance:IsA("BasePart") then
		return
	end
	current = instance
	if not instance:FindFirstChild("Grille") then
		addEffects(instance)
	end
end
yard.ChildAdded:Connect(mount)
yard.ChildRemoved:Connect(function(child)
	if child == current then
		current = nil
	end
end)
local existing = yard:FindFirstChild("LateSnowDrop")
if existing then
	mount(existing)
end

RunService:BindToRenderStep("DropOutline", Enum.RenderPriority.Camera.Value + 1, function()
	local zone = current
	local load = backpack
	local camera = workspace.CurrentCamera
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if
		not zone
		or not camera
		or not load
		or load.Value == 0
		or not root
		or not root:IsA("BasePart")
		or (root.Position - zone.Position).Magnitude > SHOW_DISTANCE
		or workspace:GetAttribute("MatchState") ~= "playing"
	then
		outline.Enabled = false
		return
	end
	outline.Enabled = true
	for _, e in edges do
		local a = camera:WorldToViewportPoint(e.start)
		local b = camera:WorldToViewportPoint(e.finish)
		local line = e.line
		-- Не растягивать линию на весь экран, когда игрок проходит через границу.
		line.Visible = a.Z > 1 and b.Z > 1
		if line.Visible then
			local dx, dy = b.X - a.X, b.Y - a.Y
			line.Position = UDim2.fromOffset((a.X + b.X) / 2, (a.Y + b.Y) / 2)
			line.Rotation = math.deg(math.atan2(dy, dx))
			line.Size = UDim2.fromOffset(math.sqrt(dx * dx + dy * dy) + 2, 3)
		end
	end
end)
