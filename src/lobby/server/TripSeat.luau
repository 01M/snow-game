--!strict
-- One hold per departure. The public invitation tag identifies a trip, never grants a seat.
local Seat = {}
local WAIT = 45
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
		remaining = math.max(5, q.deadline - now),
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
	return Seat.minimum(q) < q.maxPlayers or Seat.expected(q, userId, now)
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
