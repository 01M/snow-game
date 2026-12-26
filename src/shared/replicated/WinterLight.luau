--!strict
-- Дневной свет задаёт сама карта. В старых местах оставляем зимние сумерки.
local Lighting = game:GetService("Lighting")
local rgb = Color3.fromRGB

local function apply()
	if workspace:GetAttribute("DayShift") then
		return
	end
	Lighting.Ambient = rgb(90, 96, 130)
	Lighting.OutdoorAmbient = rgb(136, 158, 199)
	Lighting.ColorShift_Top = rgb(255, 165, 115)
	Lighting.ColorShift_Bottom = rgb(48, 60, 118)
	Lighting.GeographicLatitude = 27
	Lighting.ClockTime = 16.63
	Lighting.Brightness = 1.04
	Lighting.ShadowSoftness = 0.33
	Lighting.EnvironmentDiffuseScale = 0.32
	Lighting.EnvironmentSpecularScale = 0.5
	Lighting.ExposureCompensation = -0.16

	local air = Lighting:FindFirstChildOfClass("Atmosphere")
	if air then
		air.Density = 0.34
		air.Offset = 0.11
		air.Haze = 1.89
		air.Color = rgb(172, 193, 238)
		air.Decay = rgb(131, 144, 205)
		air.Glare = 0
	end
	local bloom = Lighting:FindFirstChild("Bloom")
	if bloom and bloom:IsA("BloomEffect") then
		bloom.Intensity = 0.36
		bloom.Size = 37
		bloom.Threshold = 1.66
	end
	local grade = Lighting:FindFirstChild("WinterColor")
	if grade and grade:IsA("ColorCorrectionEffect") then
		grade.Contrast = 0.079
		grade.Saturation = 0.035
		grade.Brightness = 0
		grade.TintColor = rgb(255, 250, 246)
	end
end

return { apply = apply }
