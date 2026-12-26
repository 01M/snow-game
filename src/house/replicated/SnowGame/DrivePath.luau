--!strict
-- Расстояние в studs от места стоянки. Прямой разгон, дуга до ближней полосы и отъезд по улице.
local DrivePath = {}
local radius = 14
local turn = 65.5
local arc = radius * math.pi / 2
local speed = 14
local ramp = 1.6
local endTurn = (turn + arc) / speed + ramp / 2
DrivePath.duration = endTurn + 5.5
DrivePath.warning = 2

function DrivePath.pose(t: number): CFrame
	t = math.clamp(t, 0, DrivePath.duration)
	local d = if t < ramp then speed * t * t / (2 * ramp) else speed * (t - ramp / 2)
	local angle = math.clamp((d - turn) / radius, 0, math.pi / 2)
	local street = math.max(0, t - endTurn)
	local x = 42.5 + radius * (1 - math.cos(angle)) + speed * street + 2.5 * street ^ 2
	local z = -28 + math.min(d, turn) + radius * math.sin(angle)
	return CFrame.new(x, 1, z) * CFrame.Angles(0, angle, 0)
end

return DrivePath
