--!strict
-- Координаты приёмника у ворот. WarmCenter и WarmRadius заданы в плоскости XZ.
local LateDrop = {
	Pivot = Vector3.new(-34.7, 1, -76.55),
	ZoneCenter = Vector3.new(-39, 4.5, -76),
	ZoneSize = Vector3.new(8, 8, 8),
	WarmCenter = Vector2.new(-35.5, -76.48),
	WarmRadius = Vector2.new(3.7, 2.95),
	WarmFade = 1.22,
}

function LateDrop.warmDistance(x: number, z: number): number
	local delta = (Vector2.new(x, z) - LateDrop.WarmCenter) / LateDrop.WarmRadius
	return delta.Magnitude
end

return table.freeze(LateDrop)
