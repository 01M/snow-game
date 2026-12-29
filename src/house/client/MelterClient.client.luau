--!strict
-- The gauge, grate and copper drain are local. Only a paid delivery starts a stroke.
local storage = game:GetService("ReplicatedStorage")
local snow = storage:WaitForChild("SnowGame")
local yard = workspace:WaitForChild("SnowYard")
local batch = snow:WaitForChild("Remotes"):WaitForChild("MelterBatch") :: RemoteEvent
local flight = require(snow:WaitForChild("Config")).MelterTossTime
local lite = require(snow:WaitForChild("ToolUse")).isLite()
local Ui = require(storage:WaitForChild("Shared"):WaitForChild("Ui"))

-- Draw the bed of coals on the existing mesh, behind the actual iron bars.
local function hearth(part: BasePart)
	local glass = Ui.new("SurfaceGui", {
		Name = "Firebox",
		Face = Enum.NormalId.Front,
		SizingMode = Enum.SurfaceGuiSizingMode.FixedSize,
		CanvasSize = Vector2.new(240, 104),
		MaxDistance = 36,
		LightInfluence = 0,
		AlwaysOnTop = false,
		ClipsDescendants = true,
		Parent = part,
	})
	local bed = Ui.new("Frame", {
		Name = "Embers",
		Size = UDim2.fromScale(1, 1),
		BorderSizePixel = 0,
		BackgroundColor3 = Color3.new(1, 1, 1),
		ClipsDescendants = true,
		Parent = glass,
	}, {
		Ui.new("UIGradient", {
			Rotation = 90,
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromRGB(57, 17, 10)),
				ColorSequenceKeypoint.new(0.54, Color3.fromRGB(175, 46, 10)),
				ColorSequenceKeypoint.new(0.82, Color3.fromRGB(255, 154, 38)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(139, 36, 9)),
			}),
		}),
	})
	local flames = {}
	for i = 1, 3 do
		table.insert(
			flames,
			Ui.new("ImageLabel", {
				Name = "Flame",
				BackgroundTransparency = 1,
				Image = "rbxasset://textures/particles/fire_main.dds",
				ImageColor3 = Color3.fromRGB(255, 231, 141),
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.fromScale((i - 0.5) / 3, 1.26),
				Parent = bed,
			})
		)
	end
	return glass,
		function(t: number, heat: number)
			glass.Brightness = 1.5 + heat * 1.25
			for i, flame in flames do
				local flicker = math.noise(t * 3.2, i * 7.7)
				flame.Size = UDim2.fromScale(0.63, 1.19 + 0.6 * flicker + heat * 0.52)
			end
		end
end

local function splash(base: BasePart)
	local lip = Instance.new("Attachment")
	lip.Name = "Runoff"
	lip.Position = base.CFrame:VectorToObjectSpace(Vector3.new(-5, 0.07, 0))
	lip.Parent = base
	local drops = Instance.new("ParticleEmitter")
	drops.Name = "Drops"
	drops.Texture = "rbxasset://textures/particles/common_alpha.dds"
	drops.Color = ColorSequence.new(Color3.fromRGB(186, 226, 250))
	drops.LightInfluence = 0.3
	drops.Transparency = NumberSequence.new(0.1, 1)
	drops.Size = NumberSequence.new(0.13, 0.05)
	drops.Rate = 0
	drops.Acceleration = Vector3.new(0, -29, 0)
	drops.Speed = NumberRange.new(2.4, 4.7)
	drops.Lifetime = NumberRange.new(0.16, 0.29)
	drops.SpreadAngle = Vector2.new(58, 58)
	drops.Parent = lip
	local mist = Instance.new("ParticleEmitter")
	mist.Name = "WarmWater"
	mist.Texture = "rbxasset://textures/particles/smoke_main.dds"
	mist.Color = ColorSequence.new(Color3.fromRGB(236, 245, 255))
	mist.Size = NumberSequence.new(0.35, 1.65)
	mist.Transparency = NumberSequence.new(0.61, 1)
	mist.Lifetime = NumberRange.new(0.52, 0.87)
	mist.Speed = NumberRange.new(0.8, 1.55)
	mist.Acceleration = Vector3.new(-2, 1.2, 0)
	mist.SpreadAngle = Vector2.new(25, 25)
	mist.Rate = 0
	mist.Parent = lip
	return lip, drops, mist
end

local mounted: { [Model]: boolean } = {}
local function mount(model: Model, zone: BasePart, primary: boolean)
	if mounted[model] or not model:IsDescendantOf(yard) then
		return
	end
	mounted[model] = true
	local base = model:FindFirstChild("Melter_Concrete") :: BasePart
	local dial = model:FindFirstChild("Melter_Dial") :: BasePart
	local needle = model:FindFirstChild("Melter_Needle") :: BasePart
	local fire = model:FindFirstChild("Melter_Fire") :: BasePart
	local grille = if primary then fire:FindFirstChild("FireSpill") else zone:FindFirstChild("Grille")
	local light = grille and grille:FindFirstChildOfClass("PointLight")
	local vent = (if primary then model:FindFirstChild("SteamVent") else zone)
	local stack = vent and vent:FindFirstChildWhichIsA("ParticleEmitter", true)
	local bowl = primary and model:FindFirstChild("HopperVent")
	local steam = bowl and bowl:FindFirstChildOfClass("ParticleEmitter")
	local axis = ((dial.Position - base.Position) * Vector3.new(1, 0, 1)).Unit
	local home = needle.CFrame
	local pivot = CFrame.new(dial.Position)
	local rest = pivot:ToObjectSpace(home)
	local box, draw = hearth(fire)
	local lip, drops, mist
	if primary then
		lip, drops, mist = splash(base)
	end
	local idle = if light then light.Brightness else 0
	local last, pressure, heat = os.clock() - 10, 0, 0
	local reduced = Ui.Motion.reduced()
	local pending = false

	local function receive(target: BasePart?, _origin: Vector3, amount: number)
		if target ~= zone or not model:IsDescendantOf(yard) then
			return
		end
		-- Fold simultaneous deliveries into one bounded pulse instead of stacking steam.
		local now = os.clock()
		if pending or now - last < 0.28 then
			pressure = math.min(1, pressure + 0.16)
			return
		end
		pressure = math.min(1, 0.64 + amount / 100)
		last = now
		pending = true
		if steam and not reduced then
			steam:Emit(if lite then 2 else 4)
		end
	end
	local connection = batch.OnClientEvent:Connect(receive)
	local function update()
		local now = os.clock()
		local age = now - last - (if primary and not reduced then flight else 0)
		if pending and age >= 0 then
			pending = false
			if not reduced and age < 0.4 then
				if steam then
					steam:Emit(if lite then 3 else 9)
				end
				if stack then
					stack:Emit(if lite then 2 else 6)
				end
			end
		end
		if age >= 0 then
			local rise = math.min(1, age / 0.34)
			local cool = math.clamp((age - 0.52) / 1.98, 0, 1)
			heat = pressure * (1 - (1 - rise) ^ 3) * (1 - cool * cool * (3 - 2 * cool))
		end
		local t = if reduced then 0 else now
		local kick = if reduced or age < 0 or age > 1 then 0 else math.sin(age * 20) * math.exp(-age * 3) * 0.22
		local angle = 118 - 132 * heat * (1 - kick) + 3.2 * math.noise(t, 0.3)
		needle.CFrame = pivot * CFrame.fromAxisAngle(axis, math.rad(angle)) * rest
		draw(t, heat)
		if light then
			light.Brightness = idle * (1 + 3.6 * heat + 0.28 * math.noise(t * 5, 1.6))
		end
		if drops and mist then
			local runoff = if not reduced and age > 0.22 then heat else 0
			drops.Rate = runoff * (if lite then 12 else 30)
			mist.Rate = runoff * (if lite then 4 else 9)
		end
	end

	-- The atomic model may stream out during a cycle. Never leave a client effect behind.
	local live = true
	local ancestry: RBXScriptConnection
	ancestry = model.AncestryChanged:Connect(function()
		if model:IsDescendantOf(yard) then
			return
		end
		live = false
		mounted[model] = nil
		ancestry:Disconnect()
		connection:Disconnect()
		needle.CFrame = home
		if light then
			light.Brightness = idle
		end
		if lip then
			lip:Destroy()
		end
		box:Destroy()
	end)
	update()
	while live do
		local camera = workspace.CurrentCamera
		local near = camera and (camera.CFrame.Position - fire.Position).Magnitude < (if primary then 56 else 29)
		if near or heat > 0 or pending then
			update()
		end
		task.wait(if heat > 0 or pending then 1 / 35 elseif near and not reduced then 1 / 12 else 0.34)
	end
end

local function added(child: Instance)
	if child.Name == "Snowmelter" and child:IsA("Model") then
		mount(child, child:FindFirstChild("SellZone") :: BasePart, true)
	elseif child.Name == "LateSnowDrop" and child:IsA("BasePart") then
		local model = child:WaitForChild("LateDropModel", 8)
		if model and model:IsA("Model") then
			child:WaitForChild("Flue", 5)
			mount(model, child, false)
		end
	end
end
yard.ChildAdded:Connect(added)
for _, child in yard:GetChildren() do
	task.spawn(added, child)
end
