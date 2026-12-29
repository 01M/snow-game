--!strict
-- Погода только для House Map. Используем снегопад над камерой и оставляем его частоту под контролем FPS.
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local storage = game:GetService("ReplicatedStorage")
local Motion = require(storage:WaitForChild("Shared"):WaitForChild("Ui")).Motion
local snowGame = storage:WaitForChild("SnowGame")
local Weather = require(snowGame:WaitForChild("Weather"))
local toolUse = require(snowGame:WaitForChild("ToolUse"))
local anchor = workspace:WaitForChild("SnowfallAnchor") :: BasePart
local snow = anchor:WaitForChild("Snowfall") :: ParticleEmitter

-- В конце события восстанавливаем освещение карты.
local baseline = {
	OutdoorAmbient = Lighting.OutdoorAmbient,
	ColorShift_Top = Lighting.ColorShift_Top,
	Brightness = Lighting.Brightness,
	Ambient = Lighting.Ambient,
	ExposureCompensation = Lighting.ExposureCompensation,
	EnvironmentDiffuseScale = Lighting.EnvironmentDiffuseScale,
}
local speed, wind, flakes = snow.Speed, snow.Acceleration, snow.Color
local sky: { Attachment } = {}
local drift: { Tween } = {}
local twilight = Instance.new("ColorCorrectionEffect")
twilight.Name = "AuroraBlue"
twilight.Enabled = false
twilight.Parent = Lighting
local mint = Color3.fromRGB(78, 255, 171)
local violet = Color3.fromRGB(194, 127, 255)

-- Снегопад уже следует за камерой. Мягкие вертикальные лучи сходятся вдоль
-- нижней кромки, а наверху расходятся. Нет обновления вершин по кадрам.
local function aurora()
	local lite = toolUse.isLite()
	local key = NumberSequenceKeypoint.new
	local fade = NumberSequence.new({
		key(0, 1),
		key(0.19, 0.99),
		key(0.29, 0.89),
		key(0.34, 0.01),
		key(0.45, 0.21),
		key(0.7, 0.68),
		key(1, 1),
	})
	-- Drift two groups. The anchor takes care of camera translation.
	local function layer(parent: Instance, heading: number, lift: number, duration: number)
		local group = Instance.new("Attachment")
		group.Name = "AuroraLayer"
		group.Parent = parent
		table.insert(sky, group)
		if not Motion.reduced() then
			local move = TweenService:Create(
				group,
				TweenInfo.new(duration, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
				{
					CFrame = CFrame.new(0, lift, 0) * CFrame.Angles(0, math.rad(heading), 0),
				}
			)
			move:Play()
			table.insert(drift, move)
		end
		return group
	end
	local veil = layer(anchor, 14, 4, 11)
	local streaks = if lite then veil else layer(veil, -2, 5, 6.5)
	local function point(p: Vector3, group: Attachment): Attachment
		local a = Instance.new("Attachment")
		a.Name = "AuroraPoint"
		a.Position = p
		a.Parent = group
		return a
	end
	local function ray(start: Vector3, finish: Vector3, width: number, tint: Color3, intensity: number)
		local group = if width > 10 then veil else streaks
		local a, b = point(start, group), point(finish, group)
		local beam = Instance.new("Beam")
		beam.Name = "Aurora"
		beam.Attachment0, beam.Attachment1 = a, b
		beam.Width0, beam.Width1 = width, width * 1.28
		beam.FaceCamera = true
		-- Широкое рассеянное свечение и узкие одиночные лучи поверх него.
		beam.Texture = "rbxasset://textures/particles/smoke_main.dds"
		beam.TextureMode = Enum.TextureMode.Stretch
		beam.TextureSpeed = 0
		beam.Segments = if lite then 6 else 12 -- семь ключей прозрачности
		beam.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, tint),
			ColorSequenceKeypoint.new(0.39, tint),
			ColorSequenceKeypoint.new(0.82, violet),
			ColorSequenceKeypoint.new(1, violet),
		})
		beam.Transparency = fade
		beam.LocalTransparencyModifier = 1 - intensity
		beam.LightInfluence = 0
		beam.LightEmission = 0.52
		beam.Brightness = 1.94
		beam.Parent = a
	end

	-- На слабом устройстве одна лента. Более широкие лучи перекрывают промежутки.
	local count = if lite then 54 else 108
	local width = if lite then 57 else 39
	local rng = Random.new(254)
	-- Taper the luminous hem along the folds. Varying both colour and
	-- opacity lets some stretches of the curtain dissolve into the sky.
	local hem: { Attachment } = {}
	local function edgeFade(t: number): number
		return 0.833 - 0.139 * math.sin(5 * t + math.cos(2 * t))
	end
	for i = 1, count do
		local t = 2 * math.pi * i / count
		local radial = Vector3.new(math.cos(t), 0, math.sin(t))
		local lateral = Vector3.new(-radial.Z, 0, radial.X)
		local bend = math.sin(3 * t + 0.7 * math.cos(5 * t))
		-- SnowfallAnchor находится на 30 студов выше камеры.
		local ridge = radial * (138 + 16 * bend) + Vector3.yAxis * (28 + 14 * bend + 7 * math.cos(7 * t))
		local rise = Vector3.yAxis * (57 + 16 * math.sin(5 * t)) + lateral * (11 + 12 * bend)
		local strength = (0.85 + 0.15 * math.sin(4 * t + bend)) * rng:NextNumber(0.81, 1)
		local tint = mint:Lerp(violet, 0.29 + 0.275 * math.cos(5 * t))
		table.insert(hem, point(ridge - Vector3.yAxis * 1.65, veil))
		ray(ridge - rise * 0.34, ridge + rise * 0.66, width, tint, strength)
		if not lite and i % 3 == 0 then
			ray(ridge - rise * 0.25, ridge + rise * 0.59, rng:NextNumber(4, 9.5), tint, 0.79 * strength)
		end
	end
	for i, a in hem do
		local t = 2 * math.pi * i / count
		local u = 2 * math.pi * (i + 1) / count
		local rim = Instance.new("Beam")
		rim.Name = "AuroraEdge"
		rim.Attachment0, rim.Attachment1 = a, hem[i % count + 1]
		rim.FaceCamera = true
		rim.Width0, rim.Width1 = 1.68 + 0.72 * math.sin(6 * t), 1.68 + 0.72 * math.sin(6 * u)
		rim.Color = ColorSequence.new(
			mint:Lerp(violet, 0.34 + 0.32 * math.cos(5 * t)),
			mint:Lerp(violet, 0.34 + 0.32 * math.cos(5 * u))
		)
		rim.Brightness = 1.96
		rim.LightInfluence = 0
		rim.LightEmission = 0.78
		rim.Transparency = NumberSequence.new(edgeFade(t), edgeFade(u))
		rim.Segments = 1
		rim.Parent = a
	end
end

local current: string? = nil
local function refresh()
	local event = Weather.read()
	local kind = if event
			and workspace:GetAttribute("MatchState") ~= "finished"
			and event.endsAt > workspace:GetServerTimeNow()
		then event.kind
		else nil
	if current == kind then
		return
	end
	current = kind
	for _, move in drift do
		move:Cancel()
		move:Destroy()
	end
	table.clear(drift)
	if kind == "Aurora" then
		twilight.Enabled = true
		Motion.tween(
			twilight,
			1.8,
			{ TintColor = Color3.fromRGB(209, 235, 255), Contrast = 0.064, Saturation = 0.12, Brightness = -0.028 }
		)
	elseif twilight.Enabled then
		local restore = Motion.tween(
			twilight,
			1.5,
			{ TintColor = Color3.new(1, 1, 1), Contrast = 0, Saturation = 0, Brightness = 0 }
		)
		restore.Completed:Once(function(state)
			if state == Enum.PlaybackState.Completed and current ~= "Aurora" then
				twilight.Enabled = false
			end
		end)
	end
	for _, a in sky do
		a:Destroy()
	end
	table.clear(sky)

	local palette = table.clone(baseline)
	local acceleration = wind
	snow.Speed, snow.Color = speed, flakes
	if kind == "Thaw" then
		palette.OutdoorAmbient = baseline.OutdoorAmbient:Lerp(Color3.fromRGB(255, 211, 158), 0.57)
		palette.ColorShift_Top = Color3.fromRGB(255, 182, 83)
		palette.Brightness += 0.35
		snow.Color = ColorSequence.new(Color3.fromRGB(255, 229, 162))
	elseif kind == "Gust" then
		palette.OutdoorAmbient = baseline.OutdoorAmbient:Lerp(Color3.fromRGB(115, 172, 248), 0.5)
		palette.ColorShift_Top = Color3.fromRGB(115, 184, 255)
		snow.Color = ColorSequence.new(Color3.fromRGB(185, 229, 255))
		if not Motion.reduced() then
			-- В длинных проходах снег летит вдоль подсвеченной полосы.
			acceleration = if event and event.alongX then Vector3.new(3.7, 0, -0.9) else Vector3.new(0.9, 0, -3.7)
			snow.Speed = NumberRange.new(7, 9)
		end
	elseif kind == "Aurora" then
		palette.OutdoorAmbient = Color3.fromRGB(73, 134, 161)
		palette.Ambient = Color3.fromRGB(65, 69, 106)
		palette.ColorShift_Top = Color3.fromRGB(29, 91, 112)
		palette.Brightness = 1.28
		palette.EnvironmentDiffuseScale = 0.27
		palette.ExposureCompensation = -0.73
		snow.Color = ColorSequence.new(Color3.fromRGB(236, 255, 249), Color3.fromRGB(229, 227, 255))
		aurora()
	end
	Motion.tween(Lighting, 1.5, palette)
	Motion.tween(snow, 1, { Acceleration = acceleration })
end

workspace:GetAttributeChangedSignal("SnowEvent"):Connect(refresh)
workspace:GetAttributeChangedSignal("MatchState"):Connect(refresh)
refresh()
