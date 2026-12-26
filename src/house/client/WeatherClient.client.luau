--!strict
-- Погода только для House Map. Используем снегопад над камерой и оставляем его частоту под контролем FPS.
local Lighting = game:GetService("Lighting")
local storage = game:GetService("ReplicatedStorage")
local Motion = require(storage:WaitForChild("Shared"):WaitForChild("Ui")).Motion
local Weather = require(storage:WaitForChild("SnowGame"):WaitForChild("Weather"))
local anchor = workspace:WaitForChild("SnowfallAnchor") :: BasePart
local snow = anchor:WaitForChild("Snowfall") :: ParticleEmitter

-- Снимок берём после настройки двора, чтобы по окончании события вернуть его свет.
require(storage:WaitForChild("Shared"):WaitForChild("WinterLight")).apply()
local baseline = {
	OutdoorAmbient = Lighting.OutdoorAmbient,
	ColorShift_Top = Lighting.ColorShift_Top,
	Brightness = Lighting.Brightness,
}
local speed, wind, flakes = snow.Speed, snow.Acceleration, snow.Color
local sky: { Attachment } = {}
local mint = Weather.colors.Aurora
local violet = Color3.fromRGB(174, 123, 255)

-- Кривая вокруг игрока движется вместе со снегопадом, без своего RenderStepped.
-- У волн общие касательные. От широкой полупрозрачной вуали к узкой светящейся кромке.
local function aurora()
	local count = 18
	local colors: { Color3 } = {}
	local widths: { number } = {}
	local function point(t: number): Vector3
		local r = 136 + 22 * math.sin(3 * t)
		local height = 34 + 14 * math.sin(4 * t) + 9 * math.cos(2 * t) + 9 * math.sin(7 * t)
		return Vector3.new(r * math.cos(t), height, r * math.sin(t))
	end

	for i = 1, count do
		local t = 2 * math.pi * i / count
		local p = point(t)
		local tangent = point(t + 0.01) - point(t - 0.01)
		local a = Instance.new("Attachment")
		a.Name = "AuroraPoint"
		a.CFrame = CFrame.lookAt(p, p + tangent) * CFrame.Angles(0, math.pi / 2, 0)
		a.Parent = anchor
		sky[i] = a
		colors[i] = mint:Lerp(violet, (1 + math.sin(5 * t)) / 2)
		widths[i] = 27 + 17 * math.cos(5 * t)
	end
	for i, a in sky do
		local j = i % count + 1
		local length = (sky[j].Position - a.Position).Magnitude / 3
		for layer, opacity in { 0.07, 0.09, 0.13, 0.18 } do
			local beam = Instance.new("Beam")
			beam.Name = "Aurora"
			beam.Attachment0, beam.Attachment1 = a, sky[j]
			beam.CurveSize0, beam.CurveSize1 = length, length
			local ratio = 0.5 ^ (layer - 1)
			beam.Width0, beam.Width1 = widths[i] * ratio, widths[j] * ratio
			-- Соседние ленты делят одну нормаль в стыке. Поворот каждой к камере даёт щели.
			beam.FaceCamera = false
			beam.Color = ColorSequence.new(colors[i], colors[j])
			beam.Transparency = NumberSequence.new(1 - opacity)
			beam.LightInfluence = 0
			beam.LightEmission = 0.65
			beam.Parent = a
		end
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
		palette.OutdoorAmbient = baseline.OutdoorAmbient:Lerp(Color3.fromRGB(110, 232, 211), 0.45)
		palette.ColorShift_Top = mint
		palette.Brightness *= 0.8
		snow.Color = ColorSequence.new(mint, violet)
		aurora()
	end
	Motion.tween(Lighting, 1.5, palette)
	Motion.tween(snow, 1, { Acceleration = acceleration })
end

workspace:GetAttributeChangedSignal("SnowEvent"):Connect(refresh)
workspace:GetAttributeChangedSignal("MatchState"):Connect(refresh)
refresh()
