--!strict
-- Только телеметрия. Пользователи нужны для устранения повторов внутри сервера.
-- Между серверами передаются идентификатор голосования и две численности, без списка игроков.
local CrewReplay = {}

type Info = { replayId: string, crewSize: number, confirmed: number }
type Group = {
	crewSize: number,
	confirmed: number,
	seen: { [number]: boolean },
	active: { [number]: boolean },
	arrivals: number,
	current: number,
	peak: number,
}

local function validCount(n: any): boolean
	return typeof(n) == "number" and n >= 1 and n <= 100 and n == math.floor(n)
end

local function validId(id: any): boolean
	return typeof(id) == "string" and #id == 36 and string.match(id, "^%x+%-%x+%-%x+%-%x+%-%x+$") ~= nil
end

-- A Lobby departure is distinct from a results vote. Every passenger is expected,
-- including those sent in a later attempt. Only count arrivals in the first 90s.
function CrewReplay.fromLobby(join: any, now: number): Info?
	if join.SourceGameId ~= game.GameId or join.SourcePlaceId ~= 91608833946402 then
		return nil
	end
	local data = join.TeleportData
	if typeof(data) ~= "table" or data.map ~= "House" or typeof(data.departure) ~= "table" then
		return nil
	end
	local trip = data.departure
	if not validId(trip.id) or not validCount(trip.size) or trip.size > 4 then
		return nil
	end
	if typeof(trip.sent) ~= "number" or trip.sent % 1 ~= 0 or trip.sent > now or now - trip.sent > 90 then
		return nil
	end
	return { replayId = trip.id, crewSize = trip.size, confirmed = trip.size }
end

function CrewReplay.read(join: any): Info?
	if join.SourceGameId ~= game.GameId or join.SourcePlaceId ~= game.PlaceId then
		return nil
	end
	local data = join.TeleportData
	if typeof(data) ~= "table" then
		return nil
	end
	local id = data.replayId
	if
		not validId(id)
		or not validCount(data.crewSize)
		or not validCount(data.confirmed)
		or data.confirmed > data.crewSize
	then
		return nil
	end
	return { replayId = id, crewSize = data.crewSize, confirmed = data.confirmed }
end

function CrewReplay.new()
	local offered: { [number]: boolean } = {}
	local count = 0
	local groups: { [string]: Group } = {}
	local tracker = {}

	-- Исходный состав — все, кому предложили выбор, включая затем ушедших в лобби.
	function tracker.offer(userId: number): boolean
		if offered[userId] then
			return false
		end
		offered[userId] = true
		count += 1
		return true
	end

	function tracker.size(): number
		return count
	end

	function tracker.leave(userId: number)
		for _, group in groups do
			if group.active[userId] then
				group.active[userId] = nil
				group.current -= 1
			end
		end
	end

	-- Пороги считаются за одну сессию на одном сервере. Доехавшие в разное время
	-- без пересечения дают два личных прибытия, но не совместный повтор.
	function tracker.arrive(userId: number, info: Info): { first: boolean, pair: boolean, all: boolean }?
		local group: Group = groups[info.replayId]
			or {
				crewSize = info.crewSize,
				confirmed = info.confirmed,
				seen = {},
				active = {},
				arrivals = 0,
				current = 0,
				peak = 0,
			}
		if group.active[userId] or group.crewSize ~= info.crewSize or group.confirmed ~= info.confirmed then
			return nil
		end
		groups[info.replayId] = group
		local first = not group.seen[userId]
		if first then
			if group.arrivals >= info.confirmed then
				return nil
			end
			group.seen[userId] = true
			group.arrivals += 1
		end
		group.active[userId] = true
		group.current += 1
		local before = group.peak
		group.peak = math.max(before, group.current)
		return {
			first = first,
			pair = before < 2 and group.peak == 2,
			all = info.crewSize >= 2 and before < info.crewSize and group.peak == info.crewSize,
		}
	end

	return tracker
end

return CrewReplay
