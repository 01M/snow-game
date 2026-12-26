--!strict
-- Run on the House Map Studio server. No actual player, pile, cache entry or save is modified.
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsServer() and run:IsRunning(), "Run on the Studio server")
local server = game:GetService("ServerScriptService"):WaitForChild("SnowGame")
local work = require(server:WaitForChild("ZoneWork"))
local cache = require(server:WaitForChild("MatchCache"))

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
return "OK: solo, merged zones, partial take, different helper, carry across rejoin, no double credit"
