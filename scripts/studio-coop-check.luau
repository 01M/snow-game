--!strict
-- Run on the House Map Studio server in TestSave. No live player, zone or reward is modified.
local run = game:GetService("RunService")
assert(
	run:IsStudio() and run:IsRunning() and run:IsServer() and workspace:GetAttribute("TestSave") == true,
	"Run on the Studio server with TestSave enabled"
)
local server = game:GetService("ServerScriptService"):WaitForChild("SnowGame")
local work = require(server:WaitForChild("ZoneWork"))
local finds = require(server:WaitForChild("FindServer"))
local rules = require(game:GetService("ReplicatedStorage"):WaitForChild("SnowGame"):WaitForChild("Finds"))
local piles = require(server:WaitForChild("PileServer"))
local firstContributions = 0

local function zone(stage: number, portions: number)
	return {
		config = { Stage = stage },
		portions = portions,
		work = {} :: { [number]: number },
		onContribution = function()
			firstContributions += 1
		end,
	}
end

local function contributor(id: number): Player
	return ({ UserId = id } :: any) :: Player
end

local yard, shed, porch, driveway = zone(1, 1200), zone(1, 16), zone(1, 26), zone(2, 180)
local zones = { yard, shed, porch, driveway }
local a, b, c, d = contributor(1), contributor(2), contributor(3), contributor(4)
local function rewards(stage: number, player: Player)
	return work.rewards(zones, stage, player.UserId, 20, 0.5)
end

work.record(shed, a, 15.5)
work.record(porch, b, 14.4)
assert(rewards(1, a) == 3 and rewards(1, b) == 0 and rewards(1, c) == 0, "small zone or idle player")
work.record(yard, b, 5.6)
local count, finish = rewards(2, b)
assert(rewards(1, b) == 3 and count == 0 and finish, "stage boundaries")

-- The first cutter takes half the merged pile. Only the other cutter's share counts as assistance.
work.record(driveway, c, 60)
work.record(driveway, d, 40)
local pile, other = {}, {}
work.addSource(pile, driveway, 3, 60)
work.addSource(other, driveway, 4, 40)
work.merge(pile, other)
work.deliver(pile, c, 0.5)
assert(driveway.work[3] == 80 and driveway.work[4] == 40, "own snow counted twice")
work.deliver(pile, a, 1)
assert(driveway.work[1] == 50 and rewards(2, a) == 1 and firstContributions == 6, "remaining pile")

local part = Instance.new("Part")
for id = 1, 4 do
	part:SetAttribute("Eligible_" .. id, true)
end
assert(not finds.reserveLost(part, 5, false), "unearned find")
assert(finds.reserveLost(part, 1, false) and not finds.reserveLost(part, 1, true), "personal claim")
assert(not finds.reserveLost(part, 2, true, true) and not part:GetAttribute("DuplicatePaid"), "auto-paid duplicate")
assert(finds.reserveLost(part, 2, true) and not finds.reserveLost(part, 3, true), "duplicate Cash")
assert(finds.reserveLost(part, 4, false, true) and not finds.reserveLost(part, 2, false), "new slot after duplicate")
assert(not finds.reserveLost(part, 4, false, true), "double final claim")
part:Destroy()

for roll = 0, 200 do
	local chosen: { [string]: boolean } = {}
	for _ = 1, rules.LostPerMatch do
		local item = rules.pickLost(roll / 201, chosen)
		assert(item and not item.Hidden and not chosen[item.Id], "repeated or hidden find")
		chosen[item.Id] = true
	end
end

-- The two test loads and actors are isolated beyond the map. Clean up even if an assertion fails.
local origin, look = Vector3.new(4096, 0, 4096), Vector3.xAxis
local function nearby(x: number, z: number): boolean
	return math.abs(x - origin.X) < 30 and math.abs(z - origin.Z) < 30
end
assert(not piles.firstIn(nearby), "fixture space in use")
local left = contributor(-71001)
local stats: { [string]: number } = {}
local right = (
	{
		UserId = -71002,
		GetAttribute = function(_, key: string)
			return stats[key]
		end,
		SetAttribute = function(_, key: string, value: number)
			stats[key] = value
		end,
	} :: any
) :: Player
local folder = workspace:WaitForChild("SnowYard"):WaitForChild("Piles")
local before = workspace:GetAttribute("TeamAssisted")
assert(typeof(before) == "number", "missing team assist counter")
local function loadFor(actor: Player): Instance?
	for _, load in folder:GetChildren() do
		if load:GetAttribute("PusherId") == actor.UserId then
			return load
		end
	end
	return nil
end
local function pushed(actor: Player): number?
	local load = loadFor(actor)
	return if load then load:GetAttribute("Portions") :: number else nil
end
local ok, err = pcall(function()
	local source, extra = {}, {}
	local test = zone(1, 20)
	work.addSource(source, test, left.UserId, 3)
	work.addSource(extra, test, right.UserId, 4)
	piles.push(left, origin, look, 3, source)
	local first = assert(loadFor(left))
	assert(first:GetAttribute("SoleSourceId") == left.UserId, "missing source")
	assert(not piles.push(right, origin, look, 0), "stole occupied pile")
	piles.push(right, origin, look, 4, extra)
	piles.push(left, origin, look, 0)
	assert(pushed(left) == 3 and pushed(right) == 4, "merged two moving piles")
	piles.release(left)
	assert(
		first:GetAttribute("PusherId") == nil and first:GetAttribute("SoleSourceId") == left.UserId,
		"released origin"
	)
	piles.push(right, origin, look, 0)
	assert(not pushed(left) and pushed(right) == 7, "released pile did not merge")
	local merged = assert(loadFor(right))
	assert(merged:GetAttribute("SoleSourceId") == 0, "missing mixed marker")
	piles.release(right)
	piles.push(left, origin, look, 0)
	assert(pushed(left) == 7 and not pushed(right), "handoff")
	assert(loadFor(left) == merged and merged:GetAttribute("SoleSourceId") == 0, "driver replaced authors")
	piles.release(left)
	assert(piles.take(right, origin, look, 10, 0.5, 7) == 7, "missing portions")
	assert(stats.MatchAssisted == 3 and test.work[right.UserId] == 3, "assist on merged cargo")
	assert(workspace:GetAttribute("TeamAssisted") == before, "fixture affected the live team")
end)
piles.release(left)
piles.release(right)
piles.take(right, origin, look, 10, 0.5, 100)
assert(not piles.firstIn(nearby), "test piles left behind")
assert(ok, tostring(err))
return "Co-op checks passed: stages, distinct finds, final claim, contention, merge, handoff, assist"
