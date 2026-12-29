--!strict
-- Блики на катке повторяют волну гирлянды из RewardLightsClient.
-- Пока лампы погашены, нет ни лучей, ни покадрового обработчика.
local tags = game:GetService("CollectionService")
local run = game:GetService("RunService")

local WASH = "SkateWash"
local BULB = "RewardLight"
local key = NumberSequenceKeypoint.new
local haze = NumberSequence.new({ key(0, 1), key(0.37, 0.69), key(0.6, 0.41), key(1, 1) })
local glint = NumberSequence.new({
	key(0, 1),
	key(0.22, 0.95),
	key(0.34, 0.68),
	key(0.385, 0.91),
	key(0.46, 0.37),
	key(0.49, 0.72),
	key(0.55, 0.03),
	key(0.59, 0.13),
	key(0.645, 0.88),
	key(0.716, 0.54),
	key(0.83, 0.91),
	key(1, 1),
})

type Reflection = { a: Attachment, b: Attachment, halo: Beam, core: Beam, scale: number }
local ice: BasePart? = nil
local watched: { [BasePart]: RBXScriptConnection } = {}
local reflections: { [BasePart]: Reflection } = {}
local drawing: RBXScriptConnection? = nil
local lastEye: Vector3? = nil

local function make(part: BasePart, bulb: BasePart): Reflection
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Name, b.Name = "GlintStart", "GlintEnd"
	a.Parent, b.Parent = part, part
	local function streak(name: string, color: Color3, fade: NumberSequence): Beam
		local beam = Instance.new("Beam")
		beam.Name = name
		beam.Enabled = false
		beam.Attachment0, beam.Attachment1 = a, b
		-- Ось луча лежит в вертикальной плоскости взгляда, ширина идёт вдоль льда.
		beam.FaceCamera = true
		beam.Segments = 18
		beam.LightInfluence = 0
		beam.Texture = "rbxasset://textures/particles/smoke_main.dds"
		beam.TextureMode = Enum.TextureMode.Stretch
		beam.LightEmission = 0.8
		beam.Color = ColorSequence.new(color)
		beam.Transparency = fade
		beam.Parent = a
		return beam
	end
	local warm = bulb:GetAttribute("OnColor") :: Color3
	local halo = streak("Scatter", warm:Lerp(Color3.fromRGB(255, 155, 60), 0.58), haze)
	local core = streak("Glint", warm:Lerp(Color3.fromRGB(255, 172, 60), 0.5), glint)
	core.LightEmission = 1
	return { a = a, b = b, halo = halo, core = core, scale = 1 + 0.24 * math.sin(bulb.Position.X * 3.7) }
end

local function draw()
	local part, camera = ice, workspace.CurrentCamera
	if not part or not camera then
		return
	end
	local eye = camera.CFrame.Position
	if eye == lastEye then
		return
	end
	lastEye = eye
	local y = part.Position.Y + part.Size.Y * 0.5
	local height = eye.Y - y
	local nearby = height > 0.1 and (eye - part.Position).Magnitude < 90
	for bulb, r in reflections do
		local p = bulb.Position
		-- Пересечение луча от глаза к зеркальной копии лампочки с горизонтальной плоскостью.
		local t = if nearby then height / (height + p.Y - y) else 0
		local delta = Vector3.new(p.X - eye.X, 0, p.Z - eye.Z)
		local hit = Vector3.new(eye.X, y + 0.012, eye.Z) + delta * t
		local radius = ((hit.X + 4) / 20.55) ^ 2 + ((hit.Z + 115) / 11.25) ^ 2
		local fade = math.clamp((0.82 - radius) / 0.26, 0, 1)
		local distance = delta.Magnitude
		local visible = nearby and fade > 0 and distance > 0.01
		if r.core.Enabled ~= visible then
			r.halo.Enabled, r.core.Enabled = visible, visible
		end
		if visible then
			local span = delta.Unit * (0.57 + 1.82 * (1 - t)) * r.scale * fade
			r.a.WorldPosition = hit - span * 1.13
			r.b.WorldPosition = hit + span * 0.87
			r.halo.Width0, r.halo.Width1 = 0.79 * fade, 0.61 * fade
			r.core.Width0, r.core.Width1 = 0.29 * fade, 0.18 * fade
		end
	end
end

local function refresh(bulb: BasePart)
	local part, old = ice, reflections[bulb]
	if part and watched[bulb] and bulb.Material == Enum.Material.Neon then
		if not old then
			reflections[bulb] = make(part, bulb)
			lastEye = nil
			drawing = drawing or run.PreRender:Connect(draw)
		end
	elseif old then
		old.a:Destroy()
		old.b:Destroy()
		reflections[bulb] = nil
		if drawing and not next(reflections) then
			drawing:Disconnect()
			drawing = nil
		end
	end
end

local function watch(part: Instance)
	if
		not part:IsA("BasePart")
		or part.Name ~= "Filament"
		or part:GetAttribute("Zone") ~= "Backyard"
		or watched[part]
	then
		return
	end
	watched[part] = part:GetPropertyChangedSignal("Material"):Connect(function()
		refresh(part)
	end)
	refresh(part)
end

local function mount(part: Instance)
	if part:IsA("BasePart") then
		ice = part
		for bulb in watched do
			refresh(bulb)
		end
	end
end

tags:GetInstanceAddedSignal(BULB):Connect(watch)
tags:GetInstanceRemovedSignal(BULB):Connect(function(part)
	if part:IsA("BasePart") and watched[part] then
		watched[part]:Disconnect()
		watched[part] = nil
		refresh(part)
	end
end)
tags:GetInstanceAddedSignal(WASH):Connect(mount)
tags:GetInstanceRemovedSignal(WASH):Connect(function(part)
	if ice == part then
		ice = nil
		for bulb in reflections do
			refresh(bulb)
		end
	end
end)
for _, part in tags:GetTagged(WASH) do
	mount(part)
end
for _, part in tags:GetTagged(BULB) do
	watch(part)
end
