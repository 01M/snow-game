--!strict
-- House Studio server. Synthetic arrivals only. Never call current() or change match state.
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsServer(), "Use a House Studio server")
local server = game:GetService("ServerScriptService"):WaitForChild("SnowGame")
local Order = require(server:WaitForChild("HouseOrder"))
local http = game:GetService("HttpService")

local lobby = {
	SourceGameId = game.GameId,
	SourcePlaceId = 91608833946402,
	TeleportData = {
		map = "House",
		order = "Departure" :: string?,
		tripId = http:GenerateGUID(false),
		departure = { id = http:GenerateGUID(false), size = 2, sent = 100 },
	},
}
assert(Order.read(lobby, 100) == "Departure", "Lobby departure")
lobby.TeleportData.tripId = http:GenerateGUID(false)
assert(Order.read(lobby, 190) == "Departure", "Retry keeps the original departure")
assert(Order.read(lobby, 191) == "Full" and Order.read(lobby, 99) == "Full", "Expired or future ticket")

local replay = {
	SourceGameId = game.GameId,
	SourcePlaceId = game.PlaceId,
	TeleportData = {
		map = "House",
		order = "Departure" :: string?,
		tripId = http:GenerateGUID(false),
		replayId = http:GenerateGUID(false),
		crewSize = 3,
		confirmed = 2,
	},
}
assert(Order.read(replay, 100) == "Departure", "Partial crew replay")
replay.TeleportData.confirmed = 4
assert(Order.read(replay, 100) == "Full", "Invalid replay counts")
replay.TeleportData.confirmed = 2

for _, join in { lobby, replay } do
	local place = join.SourcePlaceId
	join.SourcePlaceId = 1
	assert(Order.read(join, 100) == "Full", "Foreign place")
	join.SourcePlaceId = place
	join.SourceGameId += 1
	assert(Order.read(join, 100) == "Full", "Foreign experience")
	join.SourceGameId = game.GameId
	join.TeleportData.map = "Lobby"
	assert(Order.read(join, 100) == "Full", "Wrong map")
	join.TeleportData.map = "House"
	assert(Order.read(join, 100) == "Departure", "Valid ticket restored")
	for _, value in { "Full", "Unknown" } do
		join.TeleportData.order = value
		assert(Order.read(join, 100) == "Full", value)
	end
	join.TeleportData.order = nil
	assert(Order.read(join, 100) == "Full", "Legacy ticket")
end
assert(Order.read({}, 100) == "Full", "Direct join")

-- The next prompt always points at the first unfinished task, regardless of work order.
local step = Order.step
assert(step(false, false, false) == "Path" and step(false, true, false) == "Path", "Porch first")
assert(step(false, false, true) == "Path" and step(false, true, true) == "Path", "Tracks first")
assert(step(true, false, false) == "Porch" and step(true, false, true) == "Porch", "Porch still covered")
assert(step(true, true, false) == "Tracks" and step(true, true, true) == "Sent", "Leave only when ready")
return "OK: Lobby, retry, replay, invalid and legacy arrivals, all eight order states"
