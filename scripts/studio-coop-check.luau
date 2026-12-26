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
assert(finds.reserveLost(part, 2, true) and not finds.reserveLost(part, 3, true), "duplicate Cash")
assert(finds.reserveLost(part, 4, false) and not finds.reserveLost(part, 2, false), "new slot after duplicate")
part:Destroy()
return "Co-op checks passed"
