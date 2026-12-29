-- Очередь на площадках лобби: хозяин настраивает игру, затем группа телепортируется на карту
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")

local Shared = script.Parent:WaitForChild("Shared")
local SaveStore = require(Shared:WaitForChild("SaveStore"))
local Analytics = require(Shared:WaitForChild("Analytics"))
local PlayerPresence = require(Shared:WaitForChild("PlayerPresence"))
local Seat = require(script.Parent:WaitForChild("TripSeat"))

local LobbyFolder = ReplicatedStorage:WaitForChild("Lobby")
local Maps = require(LobbyFolder:WaitForChild("Maps"))
local Remotes = LobbyFolder:WaitForChild("Remotes")
local QueueAction = Remotes:WaitForChild("QueueAction")
local QueueState = Remotes:WaitForChild("QueueState")

local PadsFolder = workspace:WaitForChild("Blockout"):WaitForChild("QueuePads")

local CHECK_INTERVAL = 0.2
local PAD_HEIGHT = 8 -- насколько выше площадки игрок ещё считается на ней

-- pads[i] = { index, pad, phase, owner, players = {Player}, maxPlayers, mapId, order, deadline }
local pads = {}
local trips = {} -- [player] = текущая попытка отправки, включая ожидание повтора
local pendingQuick = {} -- запрос отменяется при любой успешной посадке
local checkingInvite = {} -- любое самостоятельное попадание на площадку отменяет автопосадку

local function resetPad(q)
	q.phase = "empty"
	q.owner = nil
	q.players = {}
	q.maxPlayers = Maps.MaxPlayers
	q.mapId = Maps.List[1].Id
	q.order = Maps.List[1].Orders[1]
	q.deadline = 0
	q.friendsOnly = false
	q.hold = nil
	q.waitSpent = false
	q.invited = nil
	q.graceUsed = false
end

-- Друзья хозяина: IsFriendsWithAsync ждёт ответа, поэтому считаем в фоне и кэшируем.
-- Возвращает true/false, или nil пока ответа нет.
local friendCache = {}
local function isFriendOf(owner, player)
	local cache = friendCache[player] or {}
	friendCache[player] = cache
	local entry = cache[owner]
	if not entry or entry.expires < os.clock() then
		entry = { expires = os.clock() + 10 }
		cache[owner] = entry
		task.spawn(function()
			local ok, res = pcall(player.IsFriendsWithAsync, player, owner.UserId)
			entry.value = ok and res == true
			entry.expires = os.clock() + (if ok then 60 else 3)
		end)
	end
	return entry.value
end

for _, folder in ipairs(PadsFolder:GetChildren()) do
	local pad = folder:FindFirstChild("Pad")
	if pad and pad:GetAttribute("QueueIndex") then
		local q = { index = pad:GetAttribute("QueueIndex"), pad = pad }
		resetPad(q)
		pads[q.index] = q
	end
end

local function findPadOf(player)
	for _, q in pairs(pads) do
		if table.find(q.players, player) then
			return q
		end
	end
	return nil
end

local function snapshot(q)
	local ids = {}
	for _, p in ipairs(q.players) do
		table.insert(ids, p.UserId)
	end
	local timeLeft = q.deadline > 0 and math.max(0, math.ceil(q.deadline - os.clock())) or 0
	return {
		phase = q.phase,
		ownerUserId = q.owner and q.owner.UserId or 0,
		players = ids,
		maxPlayers = q.maxPlayers,
		mapId = q.mapId,
		order = q.order,
		timeLeft = timeLeft,
		friendsOnly = q.friendsOnly,
		waiting = q.hold ~= nil,
		canWait = Seat.canWait(q, os.clock()),
	}
end

local function broadcast(q)
	QueueState:FireAllClients(q.index, snapshot(q))
end

-- Выталкиваем игрока с площадки к спавну
local function pushOff(player, q)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root then
		-- У каждой машины свой курс. Выводим за нижний край её трапа.
		root.CFrame = q.pad.CFrame * CFrame.new(0, 1, q.pad.Size.Z / 2 + 9)
	end
end

local function removePlayer(q, player)
	if not Seat.remove(q, player, os.clock()) then
		return
	end
	if #q.players == 0 then
		resetPad(q)
	end
	broadcast(q)
end

local function addPlayer(q, player)
	if player.Presence ~= Enum.PlayerPresence.Connected or findPadOf(player) or trips[player] then
		return
	end
	local now = os.clock()
	if not Seat.canBoard(q, player.UserId, now) then
		pushOff(player, q)
		return
	end
	local expected = Seat.acceptInvite(q, player, now)
	if q.friendsOnly and q.owner and not expected then
		local friend = isFriendOf(q.owner, player)
		if friend == nil then
			return -- ждём ответа, попробуем на следующей проверке
		elseif not friend then
			pushOff(player, q)
			return
		end
	end
	if expected then
		QueueAction:FireClient(q.owner, "holdNotice", "Lobby.Menu.FriendAboard")
	end
	pendingQuick[player] = nil
	checkingInvite[player] = nil
	table.insert(q.players, player)
	Analytics.onboarding(player, "Joined a pad")
	if q.phase == "empty" then
		q.phase = "setup"
		q.owner = player
		q.deadline = os.clock() + Maps.SetupTime
	end
	broadcast(q)
end

local function isOnPad(root, pad)
	local rel = pad.CFrame:PointToObjectSpace(root.Position)
	local half = pad.Size / 2
	return math.abs(rel.X) <= half.X and math.abs(rel.Z) <= half.Z and rel.Y >= -half.Y and rel.Y <= PAD_HEIGHT
end

local function startCountdown(q)
	q.phase = "starting"
	q.deadline = os.clock() + Maps.StartTime
	broadcast(q)
end

-- Ошибка одной попытки не должна снимать с другой площадки или отзывать новый рейс.
local function releaseSeat(player)
	local q = findPadOf(player)
	if q and q.phase == "teleporting" then
		removePlayer(q, player)
		pushOff(player, q)
	end
end

local function failed(player, trip, reason)
	trips[player] = nil
	releaseSeat(player)
	QueueAction:FireClient(player, "tripFailed", reason)
	Analytics.custom(player, "TripFailed", 1, { "ToMatch", reason, tostring(trip.size) })
end

-- Весь рейс и все его повторы идут в один reserved-сервер. Метка попытки нужна отдельно:
-- TeleportInitFailed может принести копию TeleportOptions уже после новой посадки.
local function sendGroup(map, order, group, reservation, departure, retries)
	local id = HttpService:GenerateGUID(false)
	for _, player in group do
		pendingQuick[player] = nil
		trips[player] = {
			id = id,
			reservation = reservation,
			map = map,
			order = order,
			size = departure.size,
			departure = departure,
			retries = retries,
		}
		if retries > 0 then
			QueueAction:FireClient(player, "retrySending")
		end
	end
	-- В новом месте Studio не наследует TestSave исходного Workspace.
	if SaveStore.TEST_SAVE then
		print("[LobbyServer] TestSave: simulated failed departure, no teleport", map.Id, order)
		for _, player in group do
			failed(player, trips[player], "TestSave")
		end
		return
	end
	local ok, err = pcall(function()
		local options = Instance.new("TeleportOptions")
		options.ReservedServerId = reservation
		-- The attempt changes on retry. The departure stays the same for every passenger.
		options:SetTeleportData({ map = map.Id, order = order, tripId = id, departure = departure })
		TeleportService:TeleportAsync(map.PlaceId, group, options)
	end)
	if not ok then
		warn(
			"[LobbyServer] Телепорт не удался (в Studio это нормально): " .. tostring(err)
		)
		for _, player in group do
			local trip = trips[player]
			if trip and trip.id == id and not trip.waiting then
				failed(player, trip, "Call")
			end
		end
	end
end

local function teleport(q)
	q.phase = "teleporting"
	q.deadline = 0
	broadcast(q)
	local group = table.clone(q.players)
	for _, p in group do
		Analytics.onboarding(p, "Teleport to match")
	end
	local departure = {
		id = HttpService:GenerateGUID(false),
		size = #group,
		sent = os.time(),
		invited = if q.invited then true else nil,
	}
	Analytics.custom(
		group[1],
		"CrewDeparture",
		1,
		{ tostring(#group), if departure.invited then "Invite" else "Lobby", q.order }
	)
	sendGroup(Maps.ById[q.mapId], q.order, group, HttpService:GenerateGUID(false), departure, 0)
end

local INIT_FAILED_RETRIES = 2
TeleportService.TeleportInitFailed:Connect(function(player, result, errorMessage, placeId, options)
	local trip = trips[player]
	if not trip or trip.waiting or trip.map.PlaceId ~= placeId then
		return
	end
	local data = options:GetTeleportData()
	if typeof(data) ~= "table" or data.tripId ~= trip.id then
		return
	end
	warn("[LobbyServer] TeleportInitFailed", result, errorMessage)
	local retryable = result == Enum.TeleportResult.Flooded or result == Enum.TeleportResult.Failure
	if not retryable or trip.retries >= INIT_FAILED_RETRIES then
		failed(player, trip, result.Name)
		return
	end
	trip.waiting = true
	releaseSeat(player)
	local delaySeconds = if result == Enum.TeleportResult.Flooded then 15 else 2
	QueueAction:FireClient(player, "retryWaiting", trip.id, workspace:GetServerTimeNow() + delaySeconds)
	task.wait(delaySeconds)
	if trips[player] == trip and player.Parent == Players and not findPadOf(player) then
		sendGroup(trip.map, trip.order, { player }, trip.reservation, trip.departure, trip.retries + 1)
	end
end)

-- Быстрый вход (кнопка «ИГРАТЬ» в LobbyHudClient): игрок встаёт на площадку набирающейся группы
-- (сначала там, где уже идёт отсчёт, потом там, где хозяин настраивает), а если такой нет —
-- занимает свободную площадку, и отсчёт StartTime идёт сразу, без настройки
local QUICK_COOLDOWN = 1
local lastQuick = {}
local PHASE_RANK = { starting = 1, setup = 2 }

local function moveOnPad(player, q)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root or player.Presence ~= Enum.PlayerPresence.Connected then
		return false
	end
	local half = q.pad.Size / 2
	local offset = Vector3.new((math.random() - 0.5) * half.X, half.Y + 3, (math.random() - 0.5) * half.Z)
	root.CFrame = q.pad.CFrame * CFrame.new(offset)
	return true
end

local function bestQueue(player)
	local best, pending = nil, false
	local now = os.clock()
	for _, q in pairs(pads) do
		local rank = PHASE_RANK[q.phase]
		if not rank or not Seat.canBoard(q, player.UserId, now) then
			continue
		end
		if Seat.expected(q, player.UserId, now) then
			return q, false
		end
		-- Короткую смену выбирают у машины или по приглашению.
		if q.hold or q.order ~= "Full" then
			continue
		end
		if q.friendsOnly then
			local friend = isFriendOf(q.owner, player)
			if friend == nil then
				pending = true
			end
			if not friend then
				continue
			end
		end
		local bestRank = best and PHASE_RANK[best.phase]
		if
			not best
			or rank < bestRank
			or (
				rank == bestRank
				and (#q.players > #best.players or (#q.players == #best.players and q.deadline < best.deadline))
			)
		then
			best = q
		end
	end
	return best, pending
end

local function quickPlay(player, request)
	local now = os.clock()
	if typeof(request) ~= "number" or not (request >= 1 and request % 1 == 0) then
		return
	end
	if findPadOf(player) or trips[player] then
		return
	end
	if pendingQuick[player] or (lastQuick[player] and now - lastQuick[player] < QUICK_COOLDOWN) then
		QueueAction:FireClient(player, "quickBusy", request)
		return
	end
	lastQuick[player] = now
	Analytics.custom(player, "QuickPlay")

	-- Первый запрос дружбы ещё не даёт ответа. Проверяем заново и хозяина, и места,
	-- ручная посадка отменяет поиск. Ответ об отсутствии мест отправляет только сервер.
	pendingQuick[player] = now
	local best, pending = bestQueue(player)
	while pending and os.clock() - now < 3 do
		task.wait(0.05)
		if pendingQuick[player] ~= now or player.Parent ~= Players or findPadOf(player) then
			return
		end
		best, pending = bestQueue(player)
	end
	pendingQuick[player] = nil
	if best then
		if moveOnPad(player, best) then
			addPlayer(best, player)
		end
		if not findPadOf(player) then
			QueueAction:FireClient(player, "quickBusy", request)
		end
		return
	end

	for _, q in pairs(pads) do
		if q.phase == "empty" then
			if moveOnPad(player, q) then
				addPlayer(q, player)
				if q.owner == player and (q.phase :: string) == "setup" then
					startCountdown(q)
				end
			else
				QueueAction:FireClient(player, "quickBusy", request)
			end
			return
		end
	end
	QueueAction:FireClient(player, "noFreePads", request)
end

local function stopWaiting(q, message)
	Seat.release(q, os.clock())
	broadcast(q)
	if message then
		QueueAction:FireClient(q.owner, "holdNotice", message)
	end
end

local function selectFriend(q, player, userId)
	local hold = q.hold
	if not hold or hold.checking or hold.guest or q.deadline <= os.clock() then
		return
	end
	if
		typeof(userId) ~= "number"
		or not (userId > 0 and userId % 1 == 0 and userId <= 2 ^ 53 - 1)
		or userId == player.UserId
	then
		return
	end
	hold.checking = true
	local ok, friend = pcall(player.IsFriendsWithAsync, player, userId)
	if q.hold ~= hold or q.owner ~= player or q.deadline <= os.clock() then
		return
	end
	if not ok or not friend or Players:GetPlayerByUserId(userId) then
		stopWaiting(q, "Lobby.Menu.FriendUnavailable")
		return
	end
	for _, other in pads do
		if Seat.expected(other, userId, os.clock()) then
			stopWaiting(q, "Lobby.Menu.FriendUnavailable")
			return
		end
	end
	hold.guest = userId
	QueueAction:FireClient(player, "inviteReady", userId, hold.tag)
end

-- LaunchData может прийти уже после появления персонажа. На другом сервере лобби
-- не подбираем похожий рейс. Резерв существует только у конкретного хозяина.
local function checkArrival(player)
	local tag
	local deadline = os.clock() + 10
	while checkingInvite[player] and player.Parent == Players and not trips[player] and not pendingQuick[player] do
		if not tag then
			local data = player:GetJoinData().LaunchData
			if not data or data == "" then
				if os.clock() >= deadline then
					break
				end
				task.wait(1)
				continue
			end
			tag = data
			if not Seat.isInvite(tag) then
				break
			end
		end
		-- Если данные пришли раньше персонажа, ждём его до конца этой брони.
		local q, message = Seat.resolve(pads, player.UserId, tag, os.clock())
		if not q then
			QueueAction:FireClient(player, "inviteNotice", message)
			break
		end
		if moveOnPad(player, q) then
			addPlayer(q, player)
			break
		end
		task.wait(CHECK_INTERVAL)
	end
	checkingInvite[player] = nil
end

-- Ограничение частоты QueueAction: каждое действие хозяина рассылается всем игрокам лобби
local ACTION_MAX_RATE = 5 -- действий в секунду на игрока
local rateWindow = {}

QueueAction.OnServerEvent:Connect(function(player, action, value)
	if typeof(action) ~= "string" then
		return
	end
	local now = os.clock()
	local w = rateWindow[player]
	if not w or now - w.start >= 1 then
		w = { start = now, count = 0 }
		rateWindow[player] = w
	end
	w.count += 1
	if w.count > ACTION_MAX_RATE then
		return
	end
	if action == "cancelRetry" then
		local trip = trips[player]
		if trip and trip.waiting and value == trip.id then
			trips[player] = nil
			QueueAction:FireClient(player, "retryCancelled", value)
		end
		return
	end
	if action == "quickPlay" then
		quickPlay(player, value)
		return
	end
	local q = findPadOf(player)
	if not q then
		return
	end

	if action == "leave" then
		if q.phase ~= "teleporting" then
			removePlayer(q, player)
			pushOff(player, q)
		end
		return
	end

	-- Одну паузу может взять и хозяин, начавший с быстрой посадки.
	if q.owner ~= player then
		return
	end
	if action == "waitForFriend" then
		if Seat.begin(q, now, HttpService:GenerateGUID(false)) then
			broadcast(q)
		elseif not q.hold then
			QueueAction:FireClient(
				player,
				"holdNotice",
				if #q.players >= q.maxPlayers then "Lobby.Menu.TripFull" else "Lobby.Menu.TripGone"
			)
		end
		return
	elseif action == "stopWaiting" and q.hold then
		stopWaiting(q)
		return
	elseif action == "selectFriend" then
		selectFriend(q, player, value)
		return
	end
	if q.phase ~= "setup" or now >= q.deadline then
		return
	end
	if action == "setMaxPlayers" then
		if
			typeof(value) == "number"
			and value == math.floor(value)
			and value >= Seat.minimum(q)
			and value <= Maps.MaxPlayers
			and value ~= q.maxPlayers
		then
			q.maxPlayers = value
			broadcast(q)
		end
	elseif action == "setMap" then
		if typeof(value) == "string" and Maps.ById[value] and value ~= q.mapId then
			q.mapId = value
			q.order = Maps.ById[value].Orders[1]
			broadcast(q)
		end
	elseif action == "setOrder" then
		if typeof(value) == "string" and value ~= q.order and table.find(Maps.ById[q.mapId].Orders, value) then
			q.order = value
			broadcast(q)
		end
	elseif action == "setFriendsOnly" then
		if typeof(value) == "boolean" and value ~= q.friendsOnly then
			q.friendsOnly = value
			broadcast(q)
		end
	elseif action == "confirm" and not q.hold then
		startCountdown(q)
	end
end)

Players.PlayerRemoving:Connect(function(player)
	local q = findPadOf(player)
	if q then
		removePlayer(q, player)
	end
	lastQuick[player] = nil
	checkingInvite[player] = nil
	pendingQuick[player] = nil
	rateWindow[player] = nil
	trips[player] = nil
	friendCache[player] = nil
	for _, cache in friendCache do
		cache[player] = nil
	end
end)

-- Подождём до фактического входа, чтобы не израсходовать проверку
-- LaunchData при загрузке клиента. Срок брони на самой машине не продлеваем.
PlayerPresence.onConnected(function(player)
	Analytics.onboarding(player, "Joined lobby")
	for _, q in pairs(pads) do
		QueueState:FireClient(player, q.index, snapshot(q))
	end
	checkingInvite[player] = true
	task.spawn(checkArrival, player)
end)

local acc = 0
local lastSecond = {}
RunService.Heartbeat:Connect(function(dt)
	acc += dt
	if acc < CHECK_INTERVAL then
		return
	end
	acc = 0

	for _, player in ipairs(Players:GetPlayers()) do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local current = findPadOf(player)
		if current and current.phase == "teleporting" then
			continue
		end
		local standing = nil
		if root then
			for _, q in pairs(pads) do
				if isOnPad(root, q.pad) then
					standing = q
					break
				end
			end
		end
		if current and standing ~= current then
			removePlayer(current, player)
		end
		if standing and standing ~= current then
			addPlayer(standing, player)
		end
	end

	for _, q in pairs(pads) do
		if q.phase == "setup" or q.phase == "starting" then
			local left = math.ceil(q.deadline - os.clock())
			if left <= 0 then
				if q.hold then
					stopWaiting(q, "Lobby.Menu.WaitExpired")
				elseif q.phase == "setup" then
					startCountdown(q)
				else
					task.spawn(teleport, q)
				end
			elseif lastSecond[q] ~= left then
				lastSecond[q] = left
				broadcast(q)
			end
		end
	end
end)
