--!strict
-- One hold per departure. The public invitation tag identifies a trip, never grants a seat.
local Seat = {}
local WAIT = 45
local HANDOVER = 5
local PREFIX = "SCS1:"

type Hold = {
	tag: string,
	guest: number?,
	checking: boolean,
	remaining: number,
}
type Queue = {
	owner: Player?,
	players: { Player },
	phase: string,
	deadline: number,
	maxPlayers: number,
	waitSpent: boolean,
	hold: Hold?,
	invited: Player?,
	graceUsed: boolean?,
}

function Seat.minimum(q: Queue): number
	return #q.players + (if q.hold then 1 else 0)
end

function Seat.canWait(q: Queue, now: number): boolean
	return not q.waitSpent
		and q.owner ~= nil
		and (q.phase == "setup" or q.phase == "starting")
		and now < q.deadline
		and #q.players < q.maxPlayers
end

function Seat.begin(q: Queue, now: number, tag: string): boolean
	if not Seat.canWait(q, now) then
		return false
	end
	q.waitSpent = true
	q.hold = {
		tag = PREFIX .. tostring(os.time() + WAIT) .. ":" .. tag,
		remaining = math.max(HANDOVER, q.deadline - now),
		checking = false,
	}
	q.deadline = now + WAIT
	return true
end

function Seat.release(q: Queue, now: number)
	local hold = q.hold
	if hold then
		q.deadline = now + hold.remaining
		q.hold = nil
	end
end

function Seat.expected(q: Queue, userId: number, now: number): boolean
	local hold = q.hold
	return hold ~= nil and hold.guest == userId and now < q.deadline
end

function Seat.canBoard(q: Queue, userId: number, now: number): boolean
	if q.phase == "teleporting" or #q.players >= q.maxPlayers then
		return false
	end
	-- The pad scan runs before the timer scan. At zero the old queue may
	-- still be marked starting for one tick, but its passenger list is closed.
	if q.phase == "starting" and not q.hold and now >= q.deadline then
		return false
	end
	return Seat.minimum(q) < q.maxPlayers or Seat.expected(q, userId, now)
end

function Seat.acceptInvite(q: Queue, player: Player, now: number): boolean
	if not Seat.expected(q, player.UserId, now) then
		return false
	end
	Seat.release(q, now)
	q.invited = player
	return true
end

function Seat.remove(q: Queue, player: Player, now: number): boolean
	local index = table.find(q.players, player)
	if not index then
		return false
	end
	table.remove(q.players, index)
	if q.invited == player or q.owner == player then
		q.invited = nil
	end
	if q.owner == player then
		Seat.release(q, now)
		q.owner = q.players[1]
		-- Preserve the chosen job and phase. A succession of owners cannot
		-- repeatedly delay everyone at the end of the countdown.
		if
			q.owner
			and (q.phase == "setup" or q.phase == "starting")
			and not q.graceUsed
			and q.deadline < now + HANDOVER
		then
			q.deadline = now + HANDOVER
			q.graceUsed = true
		end
	end
	return true
end

function Seat.isInvite(tag: unknown): boolean
	return type(tag) == "string" and string.sub(tag, 1, #PREFIX) == PREFIX
end

function Seat.resolve(queues: { Queue }, userId: number, tag: string, now: number): (Queue?, string?)
	for _, q in queues do
		local hold = q.hold
		if not hold or hold.tag ~= tag then
			continue
		end
		if now >= q.deadline then
			return nil, "Lobby.Menu.WaitExpired"
		end
		if not q.owner or hold.guest ~= userId or (q.phase ~= "setup" and q.phase ~= "starting") then
			break
		end
		if not Seat.canBoard(q, userId, now) then
			return nil, "Lobby.Menu.TripFull"
		end
		return q, nil
	end
	-- A different server has no record of the hold. This timestamp only selects the message.
	local expires = tonumber(string.match(tag, "^SCS1:(%d+):") or "")
	return nil, if expires and os.time() >= expires then "Lobby.Menu.WaitExpired" else "Lobby.Menu.TripGone"
end

return Seat
