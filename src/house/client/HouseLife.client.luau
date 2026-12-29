--!strict
-- Постоянные изменения видны и опоздавшим. Проигрываем переход только у уже загруженной сцены.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local gameFolder = ReplicatedStorage:WaitForChild("SnowGame")
local toolUse = require(gameFolder:WaitForChild("ToolUse"))
local motion = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Ui")).Motion
local YardAudio = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("YardAudio"))
local yard = workspace:WaitForChild("SnowYard")
local rooms = workspace:WaitForChild("Lamplight")
local estate = workspace:WaitForChild("AlpineEstate")
local V = Vector3.new

local function onWork(zone: string, root: Instance, name: string, apply: (Instance, boolean) -> ())
	local field = yard:WaitForChild(zone)
	local score = field:WaitForChild("Score") :: IntValue
	local state = field:WaitForChild("State") :: StringValue
	local function worked()
		return score.Value > 0 or state.Value == "finished"
	end
	local active = worked()
	root.ChildAdded:Connect(function(child)
		if child.Name == name and active then
			apply(child, false)
		end
	end)
	local function refresh()
		if not active and worked() then
			active = true
			local model = root:FindFirstChild(name)
			if model then
				apply(model, true)
			end
		end
	end
	if active then
		local model = root:FindFirstChild(name)
		if model then
			apply(model, false)
		end
	else
		score.Changed:Once(refresh)
		state.Changed:Connect(refresh)
	end
end

local function window(zone: string, group: string, pane: string, tint: Color3, gain: number)
	onWork(zone, rooms, group, function(model, animate)
		local part = model:FindFirstChild(pane)
		local gui = part and part:FindFirstChild("Interior")
		local image = gui and gui:FindFirstChild("Cedar")
		if gui and gui:IsA("SurfaceGui") and image and image:IsA("ImageLabel") then
			if animate then
				motion.tween(gui, 1.15, { Brightness = gain }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
				motion.tween(image, 0.72, { ImageColor3 = tint })
			else
				gui.Brightness = gain
				image.ImageColor3 = tint
			end
		end
	end)
end

window("Yard", "Porch", "Landing", Color3.fromRGB(255, 191, 122), 2.65)
window("Shed", "Porch", "Library", Color3.fromRGB(255, 205, 148), 2.21)
window("Veranda", "Porch", "Balcony", Color3.fromRGB(255, 207, 157), 2.12)
window("Backyard", "Sauna", "ReadingLamp", Color3.fromRGB(255, 208, 147), 2.26)

onWork("SideYard", estate, "Cordwood", function(model, animate)
	local bulb = model:FindFirstChild("warm")
	local light = bulb and bulb:FindFirstChildOfClass("PointLight")
	if light then
		if animate then
			motion.tween(light, 0.65, { Brightness = 2.25 })
		else
			light.Brightness = 2.25
		end
	end
end)

-- С крыши поленницы осыпается снег только при работе вблизи её переднего ската.
local function dust(chunk: BasePart, lite: boolean): ParticleEmitter
	local cloud = Instance.new("ParticleEmitter")
	cloud.Texture = "rbxasset://textures/particles/smoke_main.dds"
	cloud.Color = ColorSequence.new(Color3.fromRGB(250, 252, 255), Color3.fromRGB(198, 216, 236))
	cloud.Size = NumberSequence.new(0.37, 1.86)
	cloud.Transparency = NumberSequence.new(0.39, 1)
	cloud.LightInfluence = 0.32
	cloud.Speed = NumberRange.new(1.25, 3.4)
	cloud.SpreadAngle = Vector2.new(75, 75)
	cloud.Lifetime = NumberRange.new(0.37, 0.73)
	cloud.Rotation = NumberRange.new(-180, 180)
	cloud.RotSpeed = NumberRange.new(-70, 70)
	cloud.Rate = if lite then 6 else 15
	cloud.Acceleration = V(0.45, -6.9, 0.61)
	cloud.Parent = chunk
	return cloud
end

local function shedSnow(model: Instance)
	local lite = toolUse.isLite()
	local pieces =
		{ V(1.07, 0.28, 0.62), V(0.45, 0.26, 0.44), V(0.81, 0.25, 0.49), V(0.36, 0.22, 0.24), V(0.56, 0.24, 0.45) }
	local count = if lite then 3 else #pieces
	for i = 1, count do
		task.delay((i - 1) * 0.054 + (i % 2) * 0.031, function()
			if not model.Parent or motion.reduced() then
				return
			end
			local chunk = Instance.new("Part")
			chunk.Name = "EaveSnow"
			chunk.Anchored = true
			chunk.CanCollide = false
			chunk.CanQuery = false
			chunk.CanTouch = false
			chunk.CastShadow = false
			chunk.Material = Enum.Material.Snow
			chunk.Color = Color3.fromRGB(236, 241, 249)
			chunk.Size = pieces[i]
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = chunk
			-- Наклон крыши 15.5°, край Z = -11.305 в blender/estate/carpentry.py.
			local x = -52.24 - (i - 1) * (2.56 / (count - 1))
			local start = V(x, 9.17 + (x + 56.24) * 0.277, -11.55)
			local velocity = V(-0.45 * (i % 2), 0.65, 2.1 + i * 0.27)
			chunk.CFrame = CFrame.new(start)
			chunk.Parent = model
			local cloud = dust(chunk, lite)
			Debris:AddItem(chunk, 2)
			local elapsed = 0
			while chunk.Parent and elapsed < 0.6 do
				elapsed += RunService.PreRender:Wait()
				local t = math.min(elapsed, 0.6)
				local p = start + velocity * t - V(0, 23 * t * t, 0)
				chunk.CFrame = CFrame.new(p) * CFrame.Angles(t * (4 + i), t * i, 0.27 + t)
				if p.Y < 2.55 then
					break
				end
			end
			chunk.Transparency = 1
			if chunk.Parent then
				if i == 1 then
					YardAudio.snow(chunk.Position)
				end
				chunk.CFrame = CFrame.new(chunk.Position)
				cloud.Enabled = false
				cloud.Acceleration = V(0, -1.3, 0)
				cloud:Emit(if lite then 3 else 7)
			end
		end)
	end
end

local sideState = yard:WaitForChild("SideYard"):WaitForChild("State") :: StringValue
local cuts = gameFolder:WaitForChild("Remotes"):WaitForChild("BlowParticles") :: RemoteEvent
local connection: RBXScriptConnection?
local function stop()
	local listening = connection
	if listening then
		listening:Disconnect()
		connection = nil
	end
end
local function listen()
	if sideState.Value ~= "active" then
		stop()
		return
	end
	connection = cuts.OnClientEvent:Connect(function(_, _, samples: { Vector3 })
		for _, p in samples do
			if p.X < -41 and p.Z < -3 and p.Z > -19 then
				stop()
				local model = estate:FindFirstChild("Cordwood")
				local cam = workspace.CurrentCamera
				if model and cam and (cam.CFrame.Position - p).Magnitude < 36 then
					shedSnow(model)
				end
				break
			end
		end
	end)
end
sideState.Changed:Connect(listen)
listen()
