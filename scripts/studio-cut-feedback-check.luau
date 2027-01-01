--!strict
-- House Edit or TestSave. Synthetic cut packets, no changes to the scene or player.
assert(game:GetService("RunService"):IsStudio() and game.PlaceId == 77433112786408, "House Studio only")
local shared = game:GetService("ReplicatedStorage"):WaitForChild("SnowGame")
local feedback = require(shared:WaitForChild("CutFeedback"))
local config = require(shared:WaitForChild("Config"))
local deep = config.SnowBaseDepth * 1.25
local checked = 0

local function check(label: string, points: { unknown }, before: unknown, expected: number, heavy: boolean)
	local pressure, actual = feedback.measure(points, before)
	assert(math.abs(pressure - expected) < 1e-5, label .. " pressure " .. tostring(pressure))
	assert(actual == heavy, label .. " heavy " .. tostring(actual))
	checked += 1
end

-- A quarter-layer at each local floor. A single floor for the whole
-- packet would make a cut from the pavement to the porch sound heavy.
local street = Vector3.new(0, 1 + deep / 4, 0)
local lower = Vector3.new(0, 1.47 + deep / 4, -43.5)
local upper = Vector3.new(0, 1.93 + deep / 4, -44.5)
local porch = Vector3.new(0, 2.4 + deep / 4, -48)
local shed = Vector3.new(-20, 1.4 + deep / 4, -46)
for _, point in { street, lower, upper, porch, shed } do
	check("Local floor " .. tostring(point), { point }, nil, 0.25, false)
end
check("Across levels", { street, lower, upper, porch }, 0, 0.4, false)
check("Reverse", { porch, upper, lower, street }, 0, 0.4, false)

-- The first cut may empty a cell. Its weight comes from the same
-- server tick, even when no sampled point still carries snow.
local bare = Vector3.new(0, 1, 0)
local pile = Vector3.new(0, 2.4 + deep * 1.5, -48)
check("First stroke in a drift", { bare }, deep * 1.2, 0.85, true)
check("Next stroke in powder", { bare }, deep / 4, 0.25, false)
check("Exactly at threshold", { bare }, deep, 0.85, false)
check("Pile only", { pile }, 0, 0.85, true)
check("Pile and shallow field", { pile, bare }, deep * 1.5, 0.9, true)
check("Pile displaced from sample", { bare }, deep * 1.5, 0.85, true)
local grazing = feedback.contact(2 * deep, 0.0001, 0.1)
check("Grazing a bank", { pile, pile, pile, pile }, grazing, 0.2064, false)
check("Full blade", { bare }, feedback.contact(1.5 * deep, 0.1, 0.1), 0.85, true)
check("Quarter rate", { bare }, feedback.contact(deep, 0.025, 0.1), 0.85, false)
check("Pre-cut depth wins", { porch, lower, upper, bare }, deep * 2, 1, true)
check("No carry-over", { street }, nil, 0.25, false)
check("Empty packet", {}, deep * 2, 0, false)
check("Invalid packet", { "bad" }, deep * 2, 0, false)
check("Bad depth", { "bad", upper }, math.huge, 0.25, false)
local mist, bits = feedback.discharge(4, 1)
assert(mist == 54 and bits == 29, "preserve peak particle rates")
local thinMist, thinBits = feedback.discharge(4, 0.25)
assert(thinMist == 24 and thinBits == 11, "thin strip")
local edgeMist, edgeBits = feedback.discharge(1, 0.25)
assert(edgeMist < thinMist and edgeBits < thinBits, "one point")
return string.format("OK %d cut feedback cases and 3 discharge cases", checked)
