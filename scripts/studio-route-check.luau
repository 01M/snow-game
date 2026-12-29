--!strict
-- Run on the Studio server. All fixtures stay outside the live yard.
assert(game:GetService("RunService"):IsStudio() and game:GetService("RunService"):IsServer(), "Run in a Studio server")
local RouteProgress =
	require(game:GetService("ServerScriptService"):WaitForChild("SnowGame"):WaitForChild("RouteProgress"))
local heights: { number } = table.create(21 * 84, 0)
local field = { x0 = 32, z0 = -52, res = 1, nz = 84, h = heights }
local area = Instance.new("Folder")
local piles = Instance.new("Folder")
area.Name = "SideYard"
assert(RouteProgress.new(field, area, piles) == nil, "Unexpected SideYard route")
area.Name = "Driveway"
local check = assert(RouteProgress.new(field, area, piles), "Missing Driveway route")
for _, x in { 40, 41, 44, 45 } do
	local key = (x - field.x0) * field.nz - field.z0 + 1
	heights[key] = 1
	check()
	assert(
		area:GetAttribute("RouteMask") == 5 and area:GetAttribute("RoutePercent") == 98,
		"Clear the entire width of both tracks"
	)
	local gap = area:GetAttribute("RouteGap")
	assert(
		typeof(gap) == "Vector3" and gap.X == (if x < 42 then 40.5 else 44.5) and gap.Z == 0,
		"Wrong position for the missed snow"
	)
	heights[key] = 0.12
end

local pile = Instance.new("Part")
pile.Position = Vector3.new(42.5, 1, 17)
pile:SetAttribute("Portions", 2)
pile.Parent = piles
check()
assert(
	area:GetAttribute("RouteMask") == 3 and area:GetAttribute("RoutePercent") == 99,
	"A pile should block the last section"
)
assert(area:GetAttribute("RoutePile") == true, "Missing pile hint")
pile.Position = Vector3.new(50, 1, 17)
check()
assert(
	area:GetAttribute("RouteMask") == 7 and area:GetAttribute("RoutePercent") == 100,
	"Thin snow or a pile outside the route blocked the car"
)
assert(area:GetAttribute("RoutePile") == nil and area:GetAttribute("RouteGap") == nil, "Stale marker on completion")
pile.Position = Vector3.new(42.5, 1, 17)
check()
assert(area:GetAttribute("RouteMask") == 7, "Completion should persist")

-- A straight cut must not skip the outer edge of either bend.
local shared = game:GetService("ReplicatedStorage"):WaitForChild("SnowGame")
local routes = require(shared:WaitForChild("Routes"))
local yard = routes.byZone.Yard
local lawn = require(shared:WaitForChild("ZoneConfig")).Zones[1].Fields[1]
area.Name = "Yard"
local snow: { number } = table.create(9 * 73, 1)
local path = { x0 = -4, z0 = -42, res = 1, nz = 73, h = snow }
local function keyAt(x: number, z: number): number
	return (x - path.x0) * path.nz + z - path.z0 + 1
end
for z = -42, 30 do
	local x = math.round(2.4 * math.sin((30 - z) * 2 * math.pi / 72))
	assert(routes.offset(yard, z) == x, "Path missed the paving")
	for dx = -1, 1 do
		assert(routes.imprint(yard, x + dx, z) > 0, "Missing visible imprint")
		local depth = lawn:depthAt(x + dx, z)
		assert(depth > 0 and depth < 1, "Missing or buried path")
		snow[keyAt(x + dx, z)] = 0
	end
	assert(routes.imprint(yard, x + 2, z) == 0, "Imprint wider than the job")
end
assert(lawn:depthAt(4, 12) < lawn:depthAt(-4, 12), "First bend missing from snow profile")
assert(lawn:depthAt(-4, -24) < lawn:depthAt(4, -24), "Second bend missing from snow profile")
local walk = assert(RouteProgress.new(path, area, piles), "Missing Yard route")
snow[keyAt(3, 12)] = 1
snow[keyAt(-3, -24)] = 1
walk()
assert(area:GetAttribute("RouteMask") == 2, "Both bends need clearing")
assert(area:GetAttribute("RouteGap") == Vector3.new(2, 1, 12), "Wrong first bend hint")
snow[keyAt(3, 12)] = 0
walk()
assert(area:GetAttribute("RouteGap") == Vector3.new(-2, 1, -24), "Wrong second bend hint")
snow[keyAt(-3, -24)] = 0
pile.Size = Vector3.new(2, 1, 2)
pile.Position = Vector3.new(-3, 1, -24)
walk()
assert(area:GetAttribute("RouteMask") == 3 and area:GetAttribute("RoutePile") == true, "Pile on the bend")
pile.Position = Vector3.new(0, 1, -24)
walk()
assert(area:GetAttribute("RouteMask") == 7 and area:GetAttribute("RouteGap") == nil, "Clear curve still blocked")
-- Late joins are evaluated directly from the departure timestamp, with no accumulated spin.
local drive = require(shared:WaitForChild("DrivePath"))
local enter = 0.8 + 65.6 / 14
local halfArc = 16.5 * math.pi / (4 * 14)
local start = drive.pose(-1)
local mid, distance, angle, steering = drive.pose(enter + halfArc)
local exit = drive.pose(enter + 2 * halfArc)
local finish, _, _, straight = drive.pose(drive.duration + 1)
assert(start.Position == Vector3.new(42.5, 1, -28) and drive.warning == 2, "Departure alignment")
assert(math.abs(drive.duration - 12.549367755) < 1e-6, "Departure duration changed")
local axle = mid * Vector3.new(0, 0, -4.7)
local center = Vector3.new(59, 1, 32.9)
assert(math.abs((axle - center).Magnitude - 16.5) < 0.001 and math.abs(angle - math.pi / 4) < 1e-6, "Rear axle arc")
assert((exit.Position - Vector3.new(63.7, 1, 49.4)).Magnitude < 0.001, "Missed street")
assert(math.abs(finish.Z - 49.4) < 0.001 and finish.ZVector.X > 0.999 and straight == 0, "Street heading")
local _, _, _, lead = drive.pose(enter)
assert(lead > 0 and lead < steering and math.abs(steering - math.rad(16)) < 1e-6, "Steering transition")
for _, x in { -2.807, 2.807 } do
	for _, z in { -4.7, 4.7 } do
		local rest = CFrame.new(x, 1.1, z) * CFrame.Angles(0, if x > 0 then math.pi else 0, 0)
		local quarter = drive.wheelPose(rest, 0.55 * math.pi, 0, 0)
		assert(quarter.YVector.Z > 0.999 and quarter.XVector:Dot(rest.XVector) > 0.999, "Wheel rolling backwards")
		local wheel = drive.wheelPose(rest, distance, angle, steering)
		local radius = math.sqrt((16.5 - x) ^ 2 + (z + 4.7) ^ 2)
		local roll = (65.6 + radius * math.pi / 4) / 1.1
		assert(wheel.Position == rest.Position and math.abs(wheel.YVector.Y - math.cos(roll)) < 0.001, "Wheel arc")
		local turn = -wheel.XVector.Z * rest.XVector.X
		assert(
			if z < 0 then math.abs(turn) < 0.001 else turn > 0.15 and turn <= math.sin(steering) + 0.001,
			"Wheel steering"
		)
	end
end
piles:Destroy()
area:Destroy()
return "OK: both tracks, thin snow, both front bends, imprint, pile clearance, completion, departure, wheel poses"
