--!strict
-- Билеты, ожидание загрузки перед выездом и учёт повторов внутри сервера.
-- Между серверами передаются идентификатор голосования и две численности, без списка игроков.
local CrewReplay = {}

type Source = "Invite" | "Lobby" | "Replay"
type Info = { replayId: string, crewSize: number, confirmed: number, source: Source }
type Group = {
	crewSize: number,
	confirmed: number,
	source: Source,
	-- nil = не приезжал, false = загрузился, true = уже засчитан первый срез.
	firstCut: { [number]: boolean },
	active: { [number]: { baseline: number, cut: boolean } },
	started: boolean,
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
	local source: Source = if trip.invited == true and trip.size >= 2 then "Invite" else "Lobby"
	return { replayId = trip.id, crewSize = trip.size, confirmed = trip.size, source = source }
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
		or data.confirmed > 4
		or data.confirmed > data.crewSize
	then
		return nil
	end
	return { replayId = id, crewSize = data.crewSize, confirmed = data.confirmed, source = "Replay" }
end

type Transfer<T> = {
	Target: T,
	Saving: boolean,
	Pending: RBXScriptConnection?,
}

function CrewReplay.cancelPending<T>(request: Transfer<T>)
	local pending = request.Pending
	if pending then
		request.Pending = nil
		pending:Disconnect()
	end
end

-- Цель фиксируем при выборе, даже если профиль ещё не загружен. У готовых
-- игроков нет дополнительного ожидания, их отправят одной группой.
function CrewReplay.prepare<T>(
	member: Instance,
	previous: Transfer<T>?,
	target: T,
	ready: (Transfer<T>) -> ()
): Transfer<T>?
	if previous and (previous.Target ~= target or previous.Saving) then
		return nil
	end
	local request: Transfer<T> = { Target = target, Saving = true }
	if not member:FindFirstChild("leaderstats") then
		request.Pending = member.ChildAdded:Connect(function(child)
			if request.Pending and child.Name == "leaderstats" and child.Parent == member then
				CrewReplay.cancelPending(request)
				ready(request)
			end
		end)
	end
	return request
end

function CrewReplay.new()
	local offered: { [number]: boolean } = {}
	local count = 0
	local groups: { [string]: Group } = {}
	local tracker = {}

	local function matches(group: Group, info: Info): boolean
		return group.crewSize == info.crewSize and group.confirmed == info.confirmed and group.source == info.source
	end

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
	function tracker.arrive(
		userId: number,
		info: Info,
		baseline: number?
	): { first: boolean, pair: boolean, all: boolean }?
		local group: Group = groups[info.replayId]
			or {
				crewSize = info.crewSize,
				confirmed = info.confirmed,
				source = info.source,
				firstCut = {},
				active = {},
				started = false,
				arrivals = 0,
				current = 0,
				peak = 0,
			}
		if group.active[userId] or not matches(group, info) then
			return nil
		end
		groups[info.replayId] = group
		local first = group.firstCut[userId] == nil
		if first then
			if group.arrivals >= info.confirmed then
				return nil
			end
			group.firstCut[userId] = false
			group.arrivals += 1
		end
		group.active[userId] = { baseline = baseline or 0, cut = false }
		group.current += 1
		local before = group.peak
		group.peak = math.max(before, group.current)
		return {
			first = first,
			pair = before < 2 and group.peak == 2,
			all = info.crewSize >= 2 and before < info.crewSize and group.peak == info.crewSize,
		}
	end

	-- Личный срез учитывается один раз за рейс. Для общего старта каждый из
	-- отправленных должен работать в текущем подключении и оставаться на сервере.
	function tracker.cut(userId: number, info: Info, total: number): { first: boolean, started: boolean }?
		local group = groups[info.replayId]
		if not group or not matches(group, info) then
			return nil
		end
		local visit = group.active[userId]
		if not visit or visit.cut or total < visit.baseline + 1 then
			return nil
		end
		visit.cut = true
		local first = not group.firstCut[userId]
		group.firstCut[userId] = true
		local started = not group.started and group.confirmed >= 2 and group.current == group.confirmed
		if started then
			for _, member in group.active do
				if not member.cut then
					started = false
					break
				end
			end
			group.started = started
		end
		return { first = first, started = started }
	end

	return tracker
end

return CrewReplay
