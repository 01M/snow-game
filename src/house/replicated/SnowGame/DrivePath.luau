--!strict
-- Ведём заднюю ось по прямой, затем по четверти окружности до ближней полосы.
local DrivePath = {}
local axle = 4.7
local tire = 1.1
local startZ = -28 - axle
local radius = 16.5
local turn = 49.4 - radius - startZ
local arc = radius * math.pi / 2
local speed = 14
local ramp = 1.6
local endTurn = (turn + arc) / speed + ramp / 2
-- Время удаления машины осталось прежним. Более широкая дуга отняла часть последней прямой.
DrivePath.duration = (65.5 + 14 * math.pi / 2) / speed + ramp / 2 + 5.5
DrivePath.warning = 2

function DrivePath.pose(t: number): (CFrame, number, number, number)
	t = math.clamp(t, 0, DrivePath.duration)
	local d = if t < ramp then speed * t * t / (2 * ramp) else speed * (t - ramp / 2)
	local angle = math.clamp((d - turn) / radius, 0, math.pi / 2)
	local street = math.max(0, t - endTurn)
	local extra = 2.5 * street ^ 2
	local x = 42.5 + radius * (1 - math.cos(angle)) + speed * street + extra
	local z = startZ + math.min(d, turn) + radius * math.sin(angle)
	local frame = CFrame.new(x, 1, z) * CFrame.Angles(0, angle, 0) * CFrame.new(0, 0, axle)
	-- В арках есть место для выворота до 16°. Начинаем крутить руль чуть до поворота.
	local k = math.clamp(0.5 + math.min(d - turn, turn + arc - d) / (speed * 0.38), 0, 1)
	return frame, d + extra, angle, math.rad(16) * k * k * (3 - 2 * k)
end

-- Длина дуги у каждого колеса своя. Считаем от позы покоя даже при подгрузке посреди выезда.
function DrivePath.wheelPose(rest: CFrame, distance: number, angle: number, steering: number): CFrame
	local p = rest.Position
	local front = p.Z > 0
	local trackRadius = radius - p.X
	local wheelRadius = if front then math.sqrt(trackRadius ^ 2 + (2 * axle) ^ 2) else trackRadius
	local spin = (distance + angle * (wheelRadius - radius)) / tire
	local yaw = if front then steering * (radius - math.abs(p.X)) / trackRadius else 0
	return CFrame.new(p) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(spin, 0, 0) * rest.Rotation
end

return DrivePath
