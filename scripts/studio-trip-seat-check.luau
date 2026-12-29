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
assert(Seat.canBoard(quick, 2, 11.99) and not Seat.canBoard(quick, 2, 12), "No boarding at countdown zero")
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
setup.order = "Departure"
setup.friendsOnly = true
local original = setup.owner
assert(Seat.remove(setup, original, 7) and not Seat.remove(setup, original, 7), "Remove host once")
assert(setup.owner == setup.players[1] and setup.owner.UserId == 3, "Oldest passenger takes over")
assert(setup.phase == "setup" and setup.order == "Departure" and setup.friendsOnly, "Keep job and admission")
assert(not Seat.resolve({ setup }, 2, ticket, 7) and not Seat.canWait(setup, 7), "Old hold and prompt invalid")
assert(setup.deadline == 17 and Seat.minimum(setup) == 1, "Setup resumes without a reserved seat")

local relay = queue("starting")
relay.maxPlayers = 4
table.insert(relay.players, { UserId = 2 })
table.insert(relay.players, { UserId = 3 })
assert(Seat.remove(relay, relay.owner, 11) and relay.deadline == 16, "Five seconds for a late handover")
assert(Seat.remove(relay, relay.owner, 15) and relay.deadline == 16, "No repeated extensions")
assert(relay.phase == "starting" and not Seat.canBoard(relay, 4, 16), "Countdown still expires")

local guest: any = { UserId = 2 }
local other: any = { UserId = 3 }
for _, leaveHost in { true, false } do
	local pair = queue("starting")
	pair.maxPlayers = 3
	assert(Seat.begin(pair, 5, "pair"))
	pair.hold.guest = guest.UserId
	assert(not Seat.acceptInvite(pair, other, 6), "Public seat does not consume invitation")
	table.insert(pair.players, other)
	assert(Seat.acceptInvite(pair, guest, 7) and not pair.hold and pair.deadline == 14, "Guest resumes countdown")
	table.insert(pair.players, guest)
	assert(Seat.remove(pair, other, 8) and pair.invited == guest, "Both friends still aboard")
	assert(Seat.remove(pair, if leaveHost then pair.owner else guest, 9) and not pair.invited, "Pair separated")
end

local departed = queue("teleporting")
assert(not Seat.begin(departed, 0, "late") and not Seat.canBoard(departed, 2, 0), "Departed")
table.insert(departed.players, guest)
assert(Seat.remove(departed, departed.owner, 15) and departed.deadline == 12, "No reopening a departing truck")
return "OK: invites, deadlines, held/public places, expiry, full, host handover, separated pair and departure"
