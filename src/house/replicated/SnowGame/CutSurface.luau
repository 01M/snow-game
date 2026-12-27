--!strict
-- Только клиент. Пыль и комья читают ту же сглаженную поверхность, что и
-- направляющие снегоуборщика. До первой сетки остаётся серверная точка.
type Sampler = (Vector3) -> number?
local sample: Sampler? = nil
local CutSurface = {}

function CutSurface.bind(read: Sampler)
	sample = read
end

function CutSurface.height(point: Vector3): number?
	local read = sample
	return if read then read(point) else nil
end

function CutSurface.contact(point: Vector3): Vector3
	-- При разборе кучи сервер присылает её вершину. Не опускать её к сетке.
	local y = CutSurface.height(point)
	return if y and y > point.Y then Vector3.new(point.X, y, point.Z) else point
end

return CutSurface
