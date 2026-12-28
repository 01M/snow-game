--!strict
-- Run on the House Map Studio server. No actual player, pile, cache entry or save is modified.
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsServer() and run:IsRunning(), "Run on the Studio server")
local server = game:GetService("ServerScriptService"):WaitForChild("SnowGame")
local work = require(server:WaitForChild("ZoneWork"))
local cache = require(server:WaitForChild("MatchCache"))

-- The normal tool can finish a thin dusting in one cut. A hard capacity limit still wins.
local SnowField = require(server:WaitForChild("SnowField"))
local cell = { h = { 0.07 }, remaining = 0.07, dirty = {}, config = { SnowMinHeight = 0.04 } }
local function cut(room: number): number
	return SnowField.remove(cell, 1, 0.05, room)
end
assert(math.abs(cut(0.05) - 0.05) < 1e-8 and math.abs(cell.remaining - 0.02) < 1e-8, "overfilled bag")
assert(math.abs(cut(1) - 0.02) < 1e-8 and cell.remaining == 0, "missing remainder")
cell.h[1], cell.remaining = 0.07, 0.07
assert(cut(1) == 0.07 and cell.remaining == 0, "thin dusting left behind")

local function actor(id: number, previous: Player?): Player
	local attributes: { [string]: number } = {}
	if previous then
		for _, key in cache.ATTRIBUTES do
			attributes[key] = previous:GetAttribute(key) :: number?
		end
	end
	return (
		{
			UserId = id,
			GetAttribute = function(_, key: string)
				return attributes[key]
			end,
			SetAttribute = function(_, key: string, value: number)
				attributes[key] = value
			end,
		} :: any
	) :: Player
end

local function zone()
	return { config = { Stage = 1 }, portions = 100, work = {} :: { [number]: number }, onContribution = function() end }
end

local yard, shed = zone(), zone()
local a, b = actor(1), actor(2)
local solo = {}
work.addSource(solo, yard, 1, 10)
assert(work.deliver(solo, a, 0.5) == 0 and work.deliver(solo, a, 1) == 0, "own snow")
assert(work.deliver(solo, b, 1) == 0, "empty pile")

local pile, other = {}, {}
work.addSource(pile, yard, 1, 4)
work.addSource(pile, yard, 2, 5)
work.addSource(other, shed, 3, 2)
work.merge(pile, other)
local first = work.deliver(pile, a, 0.25)
assert(first == 1.75 and yard.work[1] == 1.25 and shed.work[1] == 0.5, "merged sources")
assert(work.addAssisted(a, first) == 1, "partial delivery")
a = actor(1, a)
assert(a:GetAttribute("MatchAssisted") == 1 and a:GetAttribute("AssistCarry") == 0.75, "rejoin")
local rest = work.deliver(pile, b, 1)
assert(rest == 4.5 and work.addAssisted(b, rest) == 4, "second helper or manhole")
assert(work.addAssisted(b, work.deliver(pile, b, 1)) == 0 and b:GetAttribute("MatchAssisted") == 4, "double credit")
local crumbs = {}
work.addSource(crumbs, shed, 2, 0.25)
assert(work.addAssisted(a, work.deliver(crumbs, a, 1)) == 1, "fraction lost")
assert(a:GetAttribute("MatchAssisted") == 2 and a:GetAttribute("AssistCarry") == 0, "rejoin replay")

-- A reconnect creates a new Player. Copy only fields on the real MatchCache allowlist.
-- Different fractions expose accidental pooling of cut, backpack, delivered snow and paid Cash.
local worker = actor(3)
assert(cache.takeWhole(worker, "CutCarry", 2.25) == 2, "cut before rejoin")
assert(cache.takeWhole(worker, "BackpackCarry", 1.75) == 1, "bag before rejoin")
assert(cache.takeWhole(worker, "ManholeSnowCarry", 0.5) == 0, "delivered before rejoin")
assert(cache.takeWhole(worker, "ManholeCashCarry", 0.5 * 0.85 * 2) == 0, "boosted payment before rejoin")
worker = actor(3, worker)
assert(worker:GetAttribute("BackpackCarry") == 0.75, "capacity reservation lost")
assert(cache.takeWhole(worker, "CutCarry", 0.75) == 1, "cut after rejoin")
assert(cache.takeWhole(worker, "BackpackCarry", 0.25) == 1, "bag after rejoin")
assert(cache.takeWhole(worker, "ManholeSnowCarry", 0.5) == 1, "delivered after rejoin")
assert(cache.takeWhole(worker, "ManholeCashCarry", 0.5 * 0.85) == 1, "boost expired between payments")
worker = actor(3, worker)
assert(cache.takeWhole(worker, "CutCarry", 0) == 0, "double cut")
assert(cache.takeWhole(worker, "BackpackCarry", 0) == 0, "double bag")
assert(cache.takeWhole(worker, "ManholeSnowCarry", 0) == 0, "double delivery")
assert(math.abs((worker:GetAttribute("ManholeCashCarry") :: number) - 0.275) < 1e-6, "lost payment fraction")
assert(cache.takeWhole(actor(3), "ManholeCashCarry", 0.75) == 0, "new match inherited payment")
assert(cache.takeWhole(worker, "CutCarry", 0.999999) == 1, "cut rounding")
assert(cache.takeWhole(actor(3, worker), "CutCarry", 0) == 0, "negative cut from rounding")
assert(
	cache.takeWhole(worker, "BackpackCarry", 0.9999999) == 1 and worker:GetAttribute("BackpackCarry") == 0,
	"negative backpack reservation"
)
return "OK: capacity, solo, merged zones, partial take, different helper, assist/cut/bag/manhole rejoin, no double credit"
