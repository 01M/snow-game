--!strict
-- House, Play Server. Изолированное поле, состояние матча и кучи игроков остаются нетронутыми.
local Rink = require(game.ReplicatedStorage.SnowGame.Rink)
local Lane = require(game.ServerScriptService.SnowGame.RinkLane)
local piles = Instance.new("Folder")
local field = { x0 = -60, z0 = -140, res = 1, nz = 59, h = table.create(121 * 59, 0) }
local function put(x: number, z: number, h: number)
	field.h[(x - field.x0) * field.nz + z - field.z0 + 1] = h
end

put(0, -117, 3)
put(0, -114, 0.16)
assert(Lane.gap(field, piles) == nil)
for _, x in { -16, 0, 14 } do
	put(x, -116, 0.17)
	local target, isPile = Lane.gap(field, piles)
	assert(target == Vector3.new(x, 1, -116) and not isPile)
	put(x, -116, 0)
end
local obstruction = Instance.new("Part")
obstruction.Size = Vector3.new(4, 2, 4)
obstruction.Position = Vector3.new(6, 2, -113)
obstruction:SetAttribute("Portions", 4)
obstruction.Parent = piles
local gap, pile = Lane.gap(field, piles)
assert(pile and gap == obstruction.Position)
obstruction.Position = Vector3.new(20, 2, -115)
assert(Lane.gap(field, piles) == nil)
piles:Destroy()
assert(Rink.position(-1) == Rink.Start and Rink.position(Rink.Impact) == Rink.Net)
assert(Rink.position(5) == Rink.Rest and Rink.Rest.X > Rink.Line)
for step = 1, 100 do
	local point = Rink.position(Rink.Duration * step / 100)
	assert(point.Y == Rink.Start.Y and math.abs(point.Z - Rink.Start.Z) <= 1)
end
return "OK - snow, piles, net and rebound"
