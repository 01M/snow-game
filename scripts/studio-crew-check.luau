--!strict
-- House, Studio server. Synthetic joins and isolated trackers. No live players, saves or teleports.
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsServer(), "Use a Studio server")
local server = game:GetService("ServerScriptService"):WaitForChild("SnowGame")
local CrewReplay = require(server:WaitForChild("CrewReplay"))

local source = CrewReplay.new()
for id = 1, 4 do
	assert(source.offer(id), "First offer")
end
assert(not source.offer(1) and source.size() == 4, "Duplicate offer")

local function join(size: number, confirmed: number)
	return {
		SourcePlaceId = game.PlaceId,
		SourceGameId = game.GameId,
		TeleportData = {
			replayId = game:GetService("HttpService"):GenerateGUID(false),
			crewSize = size,
			confirmed = confirmed,
		},
	}
end

local foreign = join(2, 2)
foreign.SourcePlaceId += 1
assert(not CrewReplay.read(foreign), "Lobby arrival")
local invalid = join(2, 2)
invalid.TeleportData.replayId = "not a replay"
assert(not CrewReplay.read(invalid) and not CrewReplay.read({}), "Missing session")
assert(not CrewReplay.read(join(2, 3)) and not CrewReplay.read(join(2, 1.5)), "Bad counts")

local destination = CrewReplay.new()
local otherServer = CrewReplay.new()
local complete = assert(CrewReplay.read(join(source.size(), 4)))
local first = assert(destination.arrive(1, complete))
assert(first.first and not first.pair and not first.all, "First arrival")
assert(not destination.arrive(1, complete), "Duplicate join")
assert(not assert(otherServer.arrive(2, complete)).pair, "Split servers")
local unrelated = assert(CrewReplay.read(join(2, 2)))
assert(not assert(destination.arrive(9, unrelated)).pair, "Separate replay IDs")
local inconsistent = table.clone(complete)
inconsistent.crewSize = 5
assert(not destination.arrive(2, inconsistent), "Changed original size")
local second = assert(destination.arrive(2, complete))
assert(second.first and second.pair and not second.all, "Pair threshold")
local third = assert(destination.arrive(3, complete))
assert(not third.pair and not third.all, "Duplicate pair")
local last = assert(destination.arrive(4, complete))
assert(not last.pair and last.all, "All four after delayed transfer")
destination.leave(4)
local rejoin = assert(destination.arrive(4, complete))
assert(not rejoin.first and not rejoin.pair and not rejoin.all, "Duplicate threshold after rejoin")

local subset = assert(CrewReplay.read(join(4, 2)))
assert(destination.arrive(5, subset))
local two = assert(destination.arrive(6, subset))
assert(two.pair and not two.all and not destination.arrive(7, subset), "Two votes out of four")
local solo = assert(destination.arrive(8, assert(CrewReplay.read(join(1, 1)))))
assert(solo.first and not solo.pair and not solo.all, "Solo")
destination.leave(9)
local apart = assert(destination.arrive(10, unrelated))
assert(apart.first and not apart.pair and not apart.all, "Disjoint visits")
local backTogether = assert(destination.arrive(9, unrelated))
assert(not backTogether.first and backTogether.pair and backTogether.all, "Two-person reunion")
return "OK: solo, split servers, separate sessions, partial and full crew, delayed joins, rejoin, invalid data"
