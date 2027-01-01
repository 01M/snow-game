--!strict
-- House server. Work only on private grids. No live cuts, saves or random seed.
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsServer() and game.PlaceId == 77433112786408, "House server only")
local source = game:GetService("ReplicatedStorage"):WaitForChild("SnowGame")
local config = require(source:WaitForChild("Config"))
local zones = require(source:WaitForChild("ZoneConfig"))
local Field = require(game:GetService("ServerScriptService"):WaitForChild("SnowGame"):WaitForChild("SnowField"))

local tested = 0
for _, spec in zones.Fields do
	local f = Field.new(spec, config)
	local origin = f:pointPos(1)
	local index, score = f:cleanupPatch(origin)
	assert(not index and score == 0, "Empty field")
	-- Consecutive indices across a row boundary are not adjacent in space.
	local last = f.nz
	f.h[last], f.h[last + 1] = 1, 1
	local atEnd, endScore = f:cleanupPatch(f:pointPos(last))
	assert(atEnd == last and endScore == 2, "Wrapped end of row")
	local atStart, startScore = f:cleanupPatch(f:pointPos(last + 1))
	assert(atStart == last + 1 and startScore == 2, "Wrapped start of row")
	assert(f.h[last] == 1 and f.h[last + 1] == 1 and not next(f.dirty), "Guide modified the field")
	tested += 1
end

local f = Field.new(zones.Fields[1], config)
local seed = 12 * f.nz + 10
local nextDoor, far = seed + 4, seed + 70
local here = f:pointPos(seed)
f.h[nextDoor], f.h[far] = 0.6, 1.1
assert(f:cleanupPatch(here) == nextDoor, "Avoid crossing the yard for a slightly taller patch")
f.h[nextDoor] = 0.04
assert(f:cleanupPatch(here) == far, "Do not fixate on isolated crumbs")
f.h[nextDoor] = 0.11
for _, offset in { 1, -1, f.nz, -f.nz } do
	f.h[nextDoor + offset] = 0.11
end
assert(f:cleanupPatch(here) == nextDoor, "Aim at the centre of a cluster")
f.h[nextDoor] = 0.105
f:remove(nextDoor, 0.12, 0.1)
assert(f.h[nextDoor] > 0 and not f:visibleAt(nextDoor), "Bag filled with a sub-pixel remainder")
assert(f:cleanupPatch(here) ~= nextDoor, "Skip the invisible centre")
f.h[nextDoor] = config.SnowHeightQuant / 2
assert(f:visibleAt(nextDoor), "Half-step rounds up in SnowSync")
f:clear()
assert(f:cleanupPatch(here) == nil, "No target after finish")
return string.format("OK %d fields, row boundaries, distance, density and finish", tested)
