--!strict
-- House Edit or TestSave. No changes to the live yard or player.
assert(game:GetService("RunService"):IsStudio() and game.PlaceId == 77433112786408, "House Studio only")
local snow = game:GetService("ReplicatedStorage"):WaitForChild("SnowGame")
local guide = require(snow:WaitForChild("CleanupGuide"))
local floorAt = require(snow:WaitForChild("ZoneConfig")).groundAt
local routes = require(snow:WaitForChild("Routes")).byZone

local checked = 0
local function check(ok: boolean, name: string)
	assert(ok, name)
	checked += 1
end

check(guide.mode(5.9, nil, false, false, 4) == "edges", "Final snow close by")
check(guide.mode(6, nil, true, false, 4) == "card", "Normal pile label")
check(guide.mode(6.7, nil, true, true, 4) == "edges", "No flicker at six studs")
check(guide.mode(7, nil, false, true, 4) == "card", "Back out to the label")
check(guide.mode(7, 0, false, false, 8) == "hidden", "Preview is not a gap")
check(guide.mode(7, 74, false, true, 8) == "hidden", "Early route stays unmarked")
check(guide.mode(7, 75, false, false, 8) == "edges", "Late gap")
check(guide.mode(7, 99, true, false, 8) == "edges", "Pile on a cleared lane")
check(guide.mode(8, 99, false, false, 8) == "card", "Normal route label")
check(guide.mode(8.9, 99, false, true, 8) == "edges", "No flicker at eight studs")
check(guide.mode(9, 99, true, true, 8) == "card", "Back away from the lane")
check(guide.mode(3, nil, false, true, 0.99) == "hidden", "No marks during a cut")
for _, threshold in { 6, 8 } do
	local progress = if threshold == 8 then 90 else nil
	local mode, near = guide.mode(threshold - 0.1, progress, false, false, 4)
	check(mode == "edges" and near, "Enter")
	for _, idle in { 0, 0.25, 0.75 } do
		mode, near = guide.mode(threshold + 0.5, progress, false, near, idle)
		check(mode == "hidden" and near, "Keep margin during cut")
	end
	mode, near = guide.mode(threshold + 0.5, progress, false, near, 1)
	check(mode == "edges" and near, "Marks return without a card flash")
	mode, near = guide.mode(threshold + 1, progress, false, near, 1)
	check(mode == "card" and not near, "Leave")
end
check(guide.mode(3, 99, true, true, 0) == "hidden", "No marks during a pickup")
check(guide.mode(3, 99, true, false, 1) == "edges", "Return after a pause")
check(guide.mode(10, 99, false, false, 0) == "card", "A cut must not remove distant guidance")

local function absent(_p: Vector3): number?
	return nil
end
local function close(a: number, b: number): boolean
	return math.abs(a - b) < 0.0001
end

-- RouteProgress reports the middle of the affected track or bent path row.
for _, x in { 40.5, 44.5, 2 } do
	local path = x == 2
	local center = Vector3.new(x, 1, if path then 12 else 0)
	local route = if path then routes.Yard else routes.Driveway
	local width = if path then 1.5 else 1
	for _, side in { -1, 1 } do
		local edge = x + side * route.halfWidth
		local cell, half = guide.row(center, route.halfWidth, Vector2.new(edge, edge))
		check(cell == Vector3.new(edge, 1, center.Z) and half == nil, "Only one dirty cell")
	end
	for _, span in { false, Vector2.new(20, 10), Vector2.new(x + 4, x + 5) } do
		local cell, half = guide.row(center, route.halfWidth, span)
		check(cell == center and half == route.halfWidth, "Ignore a missing or stale span")
	end
	if path then
		local pair, half = guide.row(center, route.halfWidth, Vector2.new(x, x + 1))
		check(pair.X == x + 0.5 and half == 0.5, "Right pair on the bend")
	end
	local function slope(p: Vector3): number
		return 1.7 + 0.2 * (p.X - x)
	end
	for _, side in { -1, 1 } do
		local a, b = guide.stroke(center, side, route.halfWidth, nil, slope, floorAt)
		check(close(a.X, x + width * side) and a.Z == center.Z and b.Z == center.Z, "Full row width")
		check((a.X - b.X) * side > 0 and (b.X - x) * side > 0, "Inward tips leave the cut visible")
		check(close(a.Y, slope(a) + 0.25) and close(b.Y, slope(b) + 0.09), "Follow the drawn snow")
	end
end

-- The same pile may be reported by the route (rounded) or cleanup (above the summit).
local rounded = Vector3.new(0, 1, -44)
local top = Vector3.new(0.35, 3.8, -44.4)
local pile = Instance.new("Part")
pile.Position = Vector3.new(0.35, 2.2, -44.4)
check(guide.pile(rounded, { pile }) == nil, "Ignore parts without snow")
pile:SetAttribute("Portions", 2)
check(guide.pile(rounded, { pile }) == pile and guide.pile(top, { pile }) == pile, "Same live mound")
pile:SetAttribute("PusherId", 42)
check(guide.pile(rounded, { pile }) == nil, "No marks on a moving pile")
pile:SetAttribute("PusherId", nil)
check(guide.pile(rounded, { pile }) == pile, "Released mound")
pile.Position += Vector3.xAxis * 2
check(guide.pile(rounded, { pile }) == nil and guide.pile(rounded, {}) == nil, "Moved or streamed out")
pile:Destroy()

for z, y in { [-43.5] = 1.47, [-44] = 1.93, [-44.5] = 1.93, [-45] = 2.4, [-48] = 2.4 } do
	local target = Vector3.new(0, 7, z)
	local a, b = guide.stroke(target, 1, nil, nil, absent, floorAt)
	check(a.X < 1 and b.X > 0 and close(b.Y, y + 0.09), "Respect local floor on step " .. z)
	for _, radius in { 0.8, 1.6 } do
		local start, tip = guide.stroke(target, -1, 0.5, radius, absent, floorAt)
		check(start.X < tip.X and tip.X < -radius and close(tip.Y, y + 0.09), "Pile radius and local base")
	end
end

return string.format("OK %d cleanup guide checks", checked)
