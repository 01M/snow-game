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
assert(not CrewReplay.read(join(5, 5)), "Replay exceeds the truck capacity")

local lobby = {
	SourcePlaceId = 91608833946402,
	SourceGameId = game.GameId,
	TeleportData = {
		map = "House",
		departure = { id = game:GetService("HttpService"):GenerateGUID(false), size = 2, sent = 100 },
		tripId = "original",
	},
}
local firstTrip = CrewReplay.new()
local info = assert(CrewReplay.fromLobby(lobby, 100))
assert(info.source == "Lobby", "Unreserved Lobby trip")
assert(not CrewReplay.read(lobby) and not CrewReplay.fromLobby(join(2, 2), 100), "Ticket source mismatch")
assert(not assert(firstTrip.arrive(1, info)).all, "First passenger alone")
assert(not firstTrip.cut(1, info, 0) and not firstTrip.cut(2, info, 1), "Empty tool or absent passenger")
local early = assert(firstTrip.cut(1, info, 1))
assert(early.first and not early.started and not firstTrip.cut(1, info, 4), "First cutter before partner loads")
lobby.TeleportData.tripId = "retry"
assert(assert(firstTrip.arrive(2, assert(CrewReplay.fromLobby(lobby, 190)))).all, "Retry completes crew at 90 seconds")
local ready = assert(firstTrip.cut(2, info, 1))
assert(ready.first and ready.started and not firstTrip.cut(2, info, 2), "Entire Lobby crew works once after retry")
firstTrip.leave(2)
assert(not assert(firstTrip.arrive(2, info, 2)).first, "No second arrival on rejoin")
local again = assert(firstTrip.cut(2, info, 3))
assert(not again.first and not again.started, "No repeat credit for a rejoining worker")
assert(not CrewReplay.fromLobby(lobby, 191) and not CrewReplay.fromLobby(lobby, 99), "Arrival window")
lobby.TeleportData.departure.invited = true
local invite = assert(CrewReplay.fromLobby(lobby, 100))
assert(invite.source == "Invite", "Reserved friend on board")
local friends = CrewReplay.new()
assert(friends.arrive(1, invite, 21), "First guest")
assert(not friends.arrive(2, info) and not friends.cut(1, info, 22), "Changed invitation on same ticket")
assert(not friends.cut(1, invite, 21), "Restored snow cannot count as a new cut")
friends.leave(1)
assert(not friends.cut(1, invite, 22), "Stale listener")
assert(
	friends.arrive(2, invite) and not assert(friends.cut(2, invite, 1)).started,
	"Disjoint visits cannot complete the crew"
)
assert(not assert(friends.arrive(1, invite, 21)).first, "Returning before first cut")
local returned = assert(friends.cut(1, invite, 22))
assert(returned.first and returned.started, "First work only on a later valid visit")
lobby.TeleportData.departure.size = 1
assert(assert(CrewReplay.fromLobby(lobby, 100)).source == "Lobby", "A solo ride cannot include a friend")
lobby.TeleportData.departure.size = 5
assert(not CrewReplay.fromLobby(lobby, 100), "Invalid departure size")
lobby.TeleportData.departure.size = 2
lobby.SourceGameId += 1
assert(not CrewReplay.fromLobby(lobby, 100), "Different experience")

local destination = CrewReplay.new()
local otherServer = CrewReplay.new()
local complete = assert(CrewReplay.read(join(source.size(), 4)))
assert(complete.source == "Replay", "Replay channel")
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
assert(not assert(otherServer.cut(2, complete, 1)).started, "One arrival on a separate server")
for _, id in { 1, 3, 4 } do
	assert(not assert(destination.cut(id, complete, 1)).started, "A cut on a different server cannot complete a team")
end
destination.leave(4)
assert(not assert(destination.cut(2, complete, 1)).started, "Departed workers cannot complete an active team")
local rejoin = assert(destination.arrive(4, complete, 1))
assert(not rejoin.first and not rejoin.pair and not rejoin.all, "Duplicate threshold after rejoin")
assert(not destination.cut(4, complete, 1), "Restored score on fourth passenger")
local reunited = assert(destination.cut(4, complete, 2))
assert(not reunited.first and reunited.started, "All four working after a fresh cut")

local subset = assert(CrewReplay.read(join(4, 2)))
assert(destination.arrive(5, subset), "First returning voter")
local two = assert(destination.arrive(6, subset))
assert(two.pair and not two.all and not destination.arrive(7, subset), "Two votes out of four")
assert(not assert(destination.cut(5, subset, 1)).started, "Partial crew still waiting for a worker")
assert(assert(destination.cut(6, subset, 1)).started, "Two voters can start without the other two")
local one = assert(CrewReplay.read(join(1, 1)))
local solo = assert(destination.arrive(8, one))
assert(solo.first and not solo.pair and not solo.all, "Solo")
local singleCut = assert(destination.cut(8, one, 1))
assert(singleCut.first and not singleCut.started, "Solo only counts individual work")
destination.leave(9)
local apart = assert(destination.arrive(10, unrelated))
assert(apart.first and not apart.pair and not apart.all, "Disjoint visits")
local backTogether = assert(destination.arrive(9, unrelated))
assert(not backTogether.first and backTogether.pair and backTogether.all, "Two-person reunion")
return "OK: Lobby, Invite and Replay arrivals and first cuts, solo, split servers, partial votes, retries, restored counts, active group starts"
