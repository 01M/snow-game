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
piles:Destroy()
area:Destroy()
return "OK: both tracks, thin snow, pile clearance, completion"
