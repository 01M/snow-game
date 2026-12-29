--!strict
-- Финал во дворе. Провод и лампочки висят на снежных шапках забора и не участвуют в физике.
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Motion = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Ui")).Motion
local GOLD = Color3.fromRGB(255, 178, 72)
local CREAM = Color3.fromRGB(255, 236, 168)

local SAG = 1.4
local COLORS = { CREAM, Color3.fromRGB(255, 111, 77), GOLD, Color3.fromRGB(100, 255, 210) }

local function anchor(cap: BasePart, position: Vector3): Attachment
	local point = Instance.new("Attachment")
	point.Name = "GarlandAnchor"
	point.Parent = cap
	point.WorldCFrame = CFrame.new(position) * CFrame.Angles(0, 0, -math.pi / 2)
	return point
end

local function hang(cap: BasePart, along: Vector3, inward: Vector3)
	if not cap.Parent or cap:FindFirstChild("GarlandAnchor") then
		return
	end
	local center = cap.Position + inward * 0.52 - Vector3.yAxis * 0.54
	local wire = Instance.new("Beam")
	wire.Name = "GarlandWire"
	wire.Attachment0 = anchor(cap, center - along)
	wire.Attachment1 = anchor(cap, center + along)
	wire.CurveSize0 = SAG
	wire.CurveSize1 = -SAG
	wire.FaceCamera = true
	wire.Segments = 12
	wire.Color = ColorSequence.new(Color3.fromRGB(68, 47, 29))
	wire.Width0, wire.Width1 = 0.04, 0.04
	wire.Transparency = NumberSequence.new(0)
	wire.Parent = wire.Attachment0
	-- Лампочки на кривой Безье провода. Четыре на пролёт, без динамических источников света.
	for i, t in { 0.22, 0.416, 0.584, 0.78 } do
		local bulb = Instance.new("Part")
		bulb.Name = "GarlandBulb"
		bulb.Shape = Enum.PartType.Ball
		bulb.Size = Vector3.new(0.41, 0.48, 0.41)
		bulb.Color = COLORS[i]
		bulb.Material = Enum.Material.Neon
		bulb.Anchored = true
		bulb.CanCollide = false
		bulb.CanTouch = false
		bulb.CanQuery = false
		bulb.CastShadow = false
		bulb.Position = center + along * (2 * t * t * (3 - 2 * t) - 1) - Vector3.yAxis * (3 * SAG * t * (1 - t) + 0.18)
		bulb.Parent = cap
	end
end

-- Снежинки в мире по краям поля зрения. Ничего не прикрепляем к камере или аватару.
local function celebrate()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	for _, side in { -1, 1 } do
		local point = Instance.new("Attachment")
		point.Name = "FinalSnow"
		point.Parent = workspace.Terrain
		point.WorldPosition = camera.CFrame * Vector3.new(side * 2.6, -1.55, -4)
		local stars = Instance.new("ParticleEmitter")
		stars.Enabled = false
		stars.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		stars.Color = ColorSequence.new(CREAM, GOLD)
		stars.LightEmission = 0.6
		stars.LightInfluence = 0
		stars.Lifetime = NumberRange.new(0.85, 1.55)
		stars.Speed = NumberRange.new(2, 5)
		stars.SpreadAngle = Vector2.new(32, 32)
		stars.Acceleration = Vector3.new(0, -3.5, 0)
		stars.Size = NumberSequence.new(0.32, 0.08)
		stars.Transparency = NumberSequence.new(0.06, 1)
		stars.Parent = point
		stars:Emit(14)
		Debris:AddItem(point, 1.8)
	end
end

return function()
	local blockout = workspace:WaitForChild("Blockout")
	local shown = false
	local function finish(animate: boolean)
		if
			shown
			or workspace:GetAttribute("HouseOrder") == "Departure"
			or workspace:GetAttribute("MatchState") ~= "finished"
		then
			return
		end
		shown = true
		local wave = animate and not Motion.reduced()
		if wave then
			task.delay(0.15, celebrate)
		end

		local function decorate(obj: Instance, chase: boolean)
			if not obj:IsA("BasePart") or not obj.Parent then
				return
			end
			if obj.Name == "House_Light" and obj.Parent.Name == "HouseModel" then
				if chase then
					Motion.tween(obj, 0.75, { Color = GOLD })
				else
					obj.Color = GOLD
				end
				return
			end
			if obj.Name ~= "Snow" or obj.Parent.Name ~= "Plank" then
				return
			end
			local x, z = obj.Position.X, obj.Position.Z
			local along, inward, delay
			if math.abs(z + 141) < 1 then
				along, inward = Vector3.xAxis, Vector3.zAxis
				delay = 0.5 + 0.6 * (1 - math.min(1, math.abs(x) / 60))
			elseif z < -85 and math.abs(math.abs(x) - 61) < 1 then
				along, inward = Vector3.zAxis, -math.sign(x) * Vector3.xAxis
				delay = 0.5 * (-z - 85) / 56
			else
				return
			end
			local span = along * math.max(obj.Size.X, obj.Size.Z) / 2
			task.delay(if chase then delay else 0, hang, obj, span, inward)
		end

		-- Повторная подгрузка секций после финиша сразу восстанавливает итоговый вид.
		blockout.DescendantAdded:Connect(function(obj)
			decorate(obj, false)
		end)
		for _, obj in blockout:GetDescendants() do
			decorate(obj, wave)
		end
	end
	workspace:GetAttributeChangedSignal("MatchState"):Connect(function()
		finish(true)
	end)
	finish(false)
end
