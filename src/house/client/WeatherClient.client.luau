--!strict
-- Погода только для House Map. Используем снегопад над камерой и оставляем его частоту под контролем FPS.
local Lighting = game:GetService("Lighting")
local storage = game:GetService("ReplicatedStorage")
local Ui = require(storage:WaitForChild("Shared"):WaitForChild("Ui"))
local Motion = Ui.Motion
local snowGame = storage:WaitForChild("SnowGame")
local Weather = require(snowGame:WaitForChild("Weather"))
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
local AuroraSky = require(snowGame:WaitForChild("AuroraSky"))
local setSky = AuroraSky.new(anchor)
local twilight = Instance.new("ColorCorrectionEffect")
twilight.Name = "AuroraBlue"
twilight.Enabled = false
twilight.Parent = Lighting

local current: string? = nil
local function refresh()
	local event = Weather.read()
	local kind = if event
			and workspace:GetAttribute("MatchState") ~= "finished"
			and event.endsAt > workspace:GetServerTimeNow()
		then event.kind
		else nil
	setSky(if kind == "Aurora" and event then event.step else 0)
	if current == kind then
		return
	end
	local polar = kind == "Aurora" or current == "Aurora"
	local duration = if polar then AuroraSky.duration else 1.5
	current = kind
	Ui.Sound.setAurora(kind == "Aurora")
	if kind == "Aurora" then
		twilight.Enabled = true
		Motion.tween(
			twilight,
			duration,
			{ TintColor = Color3.fromRGB(246, 248, 255), Contrast = 0.008, Saturation = 0.015, Brightness = 0.002 }
		)
	elseif twilight.Enabled then
		local restore = Motion.tween(
			twilight,
			duration,
			{ TintColor = Color3.new(1, 1, 1), Contrast = 0, Saturation = 0, Brightness = 0 }
		)
		restore.Completed:Once(function(state)
			if state == Enum.PlaybackState.Completed and current ~= "Aurora" then
				twilight.Enabled = false
			end
		end)
	end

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
		palette.OutdoorAmbient = Color3.fromRGB(105, 143, 166)
		palette.Ambient = Color3.fromRGB(93, 99, 126)
		palette.ColorShift_Top = Color3.fromRGB(38, 115, 110)
		palette.Brightness = 1.28
		palette.EnvironmentDiffuseScale = 0.27
		palette.ExposureCompensation = -0.42
		snow.Color = ColorSequence.new(Color3.fromRGB(236, 255, 249), Color3.fromRGB(229, 227, 255))
	end
	if polar then
		Motion.tween(Lighting, duration, palette, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	else
		Motion.tween(Lighting, duration, palette)
	end
	Motion.tween(snow, 1, { Acceleration = acceleration })
end

workspace:GetAttributeChangedSignal("SnowEvent"):Connect(refresh)
workspace:GetAttributeChangedSignal("MatchState"):Connect(refresh)
refresh()
