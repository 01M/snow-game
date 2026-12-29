--!strict
-- Lobby Studio server. Synthetic queues only. No live invitations, players or saves.
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsServer(), "Use a Studio server")
local Seat = require(game:GetService("ServerScriptService"):WaitForChild("TripSeat"))

local function queue(phase: string): any
	local owner = { UserId = 1 }
	return {
		phase = phase,
		deadline = 12,
		owner = owner,
		players = { owner },
		maxPlayers = 2,
		waitSpent = false,
	}
end

local quick = queue("starting")
assert(not Seat.canWait(quick, 12), "Already departing")
assert(Seat.begin(quick, 10, "quick") and quick.deadline == 55, "45 second hold")
assert(not Seat.begin(quick, 20, "again") and quick.deadline == 55, "No extension")
assert(Seat.minimum(quick) == 2 and not Seat.canBoard(quick, 2, 20), "Held while picking")
quick.hold.guest = 2
local tag = quick.hold.tag
assert(Seat.isInvite(tag) and not Seat.isInvite(nil) and not Seat.isInvite("other"), "Invitation format")
assert(Seat.canBoard(quick, 2, 20) and not Seat.canBoard(quick, 3, 20), "Protected last place")
assert(Seat.resolve({ quick }, 2, tag, 21) == quick, "Expected guest")
assert(not Seat.resolve({ quick }, 3, tag, 21), "Wrong guest")
assert(not Seat.resolve({}, 2, tag, 21), "Different lobby")
assert(not Seat.resolve({ quick }, 2, tag .. "other", 21), "Old invitation")
assert(not Seat.canBoard(quick, 2, 55), "Expired")
local _, expired = Seat.resolve({ quick }, 2, tag, 55)
assert(expired == "Lobby.Menu.WaitExpired", "Expiry message")
Seat.release(quick, 55)
assert(quick.deadline == 60 and not Seat.canWait(quick, 56), "Countdown resumes once")
assert(Seat.canBoard(quick, 3, 56) and not Seat.resolve({ quick }, 2, tag, 56), "Released")

local setup = queue("setup")
setup.maxPlayers = 3
assert(Seat.begin(setup, 2, "setup") and Seat.canBoard(setup, 3, 4), "Another public seat")
setup.hold.guest = 2
local ticket = setup.hold.tag
table.insert(setup.players, { UserId = 3 })
assert(not Seat.canBoard(setup, 4, 5), "Last place protected in setup")
table.insert(setup.players, { UserId = 4 })
local _, full = Seat.resolve({ setup }, 2, ticket, 6)
assert(full == "Lobby.Menu.TripFull", "Full message")
table.remove(setup.players)
setup.owner = nil
assert(not Seat.resolve({ setup }, 2, ticket, 7), "Owner left")
Seat.release(setup, 8)
assert(setup.deadline == 18 and Seat.minimum(setup) == 2, "Setup resumes")
local departed = queue("teleporting")
assert(not Seat.begin(departed, 0, "late") and not Seat.canBoard(departed, 2, 0), "Departed")
return "OK: setup, countdown, one use, held/public places, wrong lobby/guest/tag, full, expired, owner left and departure"
