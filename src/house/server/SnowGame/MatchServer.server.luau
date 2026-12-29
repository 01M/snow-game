-- Читает, какую карту выбрали в лобби, и записывает её в атрибут workspace.MatchMap.
-- Когда BlowServer ставит workspace.MatchState = "finished", продаёт остаток рюкзаков и открывает окно выбора
-- (workspace.ReturnCountdown, CHOICE_TIME сек): «Ещё раз» или «В лобби» (remote MatchAction).
-- Окно закрывается раньше, если выбрали все. Нажавшие «Ещё раз» вместе едут на новый reserved-сервер House Map,
-- остальные — в лобби. «В лобби» работает и во время матча (кнопка в журнале).
-- Телепорт возможен только после подтверждённого сохранения со снятием блокировки.
local Players = game:GetService("Players")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerData = require(script.Parent:WaitForChild("PlayerData"))
local CrewReplay = require(script.Parent:WaitForChild("CrewReplay"))
local Shared = game:GetService("ServerScriptService"):WaitForChild("Shared")
local SaveStore = require(Shared:WaitForChild("SaveStore"))
local Analytics = require(Shared:WaitForChild("Analytics"))
local Shop = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Shop"))
local Locale = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Locale"))
local MatchAction = ReplicatedStorage:WaitForChild("SnowGame"):WaitForChild("Remotes"):WaitForChild("MatchAction")

local LOBBY_PLACE_ID = 91608833946402
local REVEAL_TIME = 2 -- секунды на огни двора до автоматического показа итогов
local CHOICE_TIME = 20 -- полный срок выбора после показа
local TELEPORT_RETRIES = 3 -- попыток вызова TeleportAsync подряд
local INIT_FAILED_RETRIES = 3 -- повторов на игрока после TeleportInitFailed
local ACTION_COOLDOWN = 0.3

local KNOWN_MAPS = { House = true }
local DEFAULT_MAP = "House"
local crew = CrewReplay.new()

workspace:SetAttribute("MatchMap", DEFAULT_MAP)

local function recordArrival(player, info)
	if not player:WaitForChild("leaderstats", 120) or player.Parent ~= Players or not PlayerData.isLoaded(player) then
		return
	end
	local arrival = crew.arrive(player.UserId, info)
	if not arrival then
		return
	end
	if arrival.first then
		Analytics.replay(player, info.replayId, 3)
	end
	local sizes = { tostring(info.crewSize), tostring(info.confirmed) }
	if arrival.pair then
		Analytics.custom(player, "CrewPairArrived", 1, sizes)
	end
	if arrival.all then
		Analytics.custom(player, "CrewAllArrived", 1, sizes)
	end
end

local function onPlayerAdded(player)
	-- TeleportData идёт через клиента, поэтому принимаем только известные id карт
	local join = player:GetJoinData()
	local data = join.TeleportData
	if typeof(data) == "table" and typeof(data.map) == "string" and KNOWN_MAPS[data.map] then
		workspace:SetAttribute("MatchMap", data.map)
		-- Только метрика, без влияния на прогресс. Успех — загрузка на новом сервере,
		-- а не принятый запрос TeleportAsync на старом.
		local info = CrewReplay.read(join)
		if info then
			task.spawn(recordArrival, player, info)
		end
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in ipairs(Players:GetPlayers()) do
	onPlayerAdded(player)
end

-- ============================================================
-- Конец матча: выбор и телепорт
-- ============================================================
local choice = {} -- [player] = "again", пока идёт окно выбора
local departed = {} -- [player] = true: финальная запись подтверждена
local transfers = {} -- [player] = { Target, Saving }; после ошибки цель сохраняется для повтора
local lobbyTarget = { PlaceId = LOBBY_PLACE_ID }
local trips = {} -- [player] = текущая попытка телепорта после успешного сохранения
local replayId = HttpService:GenerateGUID(false) -- сессия итогов этого матча, общая для всей команды
local lastAction = {}
local matchEnding = false
local choosing = false

local function offerReplay(player)
	if not departed[player] and not transfers[player] and crew.offer(player.UserId) then
		Analytics.replay(player, replayId, 1)
	end
end

local function sellBackpack(player)
	if not PlayerData.isLoaded(player) then
		return
	end
	local ls = player:FindFirstChild("leaderstats")
	local bp = ls and ls:FindFirstChild("Backpack")
	local cash = ls and ls:FindFirstChild("Cash")
	if bp and cash and bp.Value > 0 then
		local amount = bp.Value
		local earned = Shop.cashFor(player, amount)
		bp.Value = 0
		cash.Value += earned
		-- В итогах учитываем и остаток. SnowSold не меняем: его читает задача «Продай снег».
		player:SetAttribute("MatchEndSold", amount)
		PlayerData.recordCareer(player, "Sold", amount)
		player:SetAttribute("MatchCashEarned", (player:GetAttribute("MatchCashEarned") or 0) + earned)
	end
end

-- Рекорд матча: срезанный снег (SnowCut) в таблицу рекордов, если он больше прежнего. С TestSave не пишем
local function submitRecord(player)
	local cut = math.floor(tonumber(player:GetAttribute("SnowCut")) or 0)
	if SaveStore.TEST_SAVE or cut <= 0 then
		return
	end
	task.spawn(function()
		local ok, err = pcall(function()
			SaveStore.records:UpdateAsync(tostring(player.UserId), function(old)
				local best = tonumber(old) or 0
				if cut <= best then
					return nil -- прежний рекорд не хуже: ничего не пишем
				end
				return cut
			end)
		end)
		if not ok then
			warn("[MatchServer] рекорд " .. player.Name .. " не записан: " .. tostring(err))
		end
	end)
end

-- Сколько игроков ещё здесь и сколько из них нажали «Ещё раз» — для карточки итогов
local function updateVotes()
	local votes, total = 0, 0
	for _, player in ipairs(Players:GetPlayers()) do
		if not departed[player] and not transfers[player] then
			total += 1
			if choice[player] == "again" then
				votes += 1
			end
		end
	end
	workspace:SetAttribute("PlayAgainVotes", votes)
	workspace:SetAttribute("PlayAgainTotal", total)
end

-- За время ожидания игрок мог выйти, а TeleportInitFailed — уже забрать его на отдельный повтор.
local function present(players, trip)
	local list = {}
	for _, player in players do
		if player.Parent == Players and departed[player] and trips[player] == trip then
			table.insert(list, player)
		end
	end
	return list
end

local failed
local function sendGroup(players, target, size, retries, retryOptions)
	local trip = nil
	for attempt = 1, TELEPORT_RETRIES do
		players = present(players, trip)
		if #players == 0 then
			return
		end
		trip = { id = HttpService:GenerateGUID(false), target = target, size = size, retries = retries }
		for _, player in players do
			trips[player] = trip
			if target == lobbyTarget then
				player:SetAttribute("EndChoice", "lobby")
			end
		end
		-- Не покидаем тестовый слот при переходе в Studio. Проверяем штатный отказ и возврат.
		if SaveStore.TEST_SAVE then
			print("[MatchServer] TestSave: simulated failed departure, no teleport")
			failed(players, trip, "TestSave")
			return
		end
		local ok, err = pcall(function()
			local options = retryOptions or Instance.new("TeleportOptions")
			if target ~= lobbyTarget then
				options.ReservedServerId = target.Reservation
			end
			options:SetTeleportData({
				map = target.Map,
				order = target.Order,
				replayId = target.ReplayId,
				crewSize = target.CrewSize,
				confirmed = target.Size,
				tripId = trip.id,
			})
			TeleportService:TeleportAsync(target.PlaceId, players, options)
		end)
		if ok then
			return -- запрос принят; фактическое прибытие отметит только следующий сервер
		end
		warn(
			string.format(
				"[MatchServer] телепорт в %d не удался (попытка %d): %s",
				target.PlaceId,
				attempt,
				tostring(err)
			)
		)
		if attempt < TELEPORT_RETRIES then
			task.wait(2)
		end
	end
	failed(present(players, trip), trip, "Call")
end

-- Учитываем только окончательный сбой направления, а не каждую неудачную попытку.
-- После срыва повтора в лобби уходим с новым лимитом попыток и без replayId.
failed = function(players, trip, reason)
	local lobby = trip.target == lobbyTarget
	for _, player in players do
		trips[player] = nil
		Analytics.custom(
			player,
			"TripFailed",
			1,
			{ if lobby then "ToLobby" else "Replay", reason, tostring(trip.size) }
		)
		if lobby and not SaveStore.TEST_SAVE then
			-- Данные уже сохранены, при перезаходе игрок попадёт в стартовое место.
			player:Kick(Locale.forPlayer(player, "Kick.TeleportFailed"))
		end
	end
	if not lobby and #players > 0 then
		sendGroup(players, lobbyTarget, #players, 0)
	end
end

-- Одна цель для «Ещё раз», включая тех, кто успешно сохранится позже.
local function replayTarget(size)
	return {
		PlaceId = game.PlaceId,
		Reservation = HttpService:GenerateGUID(false),
		Map = workspace:GetAttribute("MatchMap"),
		Order = workspace:GetAttribute("HouseOrder"),
		ReplayId = replayId,
		CrewSize = crew.size(),
		Size = size,
	}
end

local function saveAndTransfer(players, target)
	local list = {}
	for _, player in ipairs(players) do
		local transfer = transfers[player]
		if
			player.Parent == Players
			and not departed[player]
			and (not transfer or (transfer.Target == target and not transfer.Saving))
		then
			transfers[player] = { Target = target, Saving = true }
			-- Выбор уже зафиксирован, в том числе при смене «Ещё раз» на «В лобби».
			-- При ошибке сохранения повтор пойдёт ровно по этому маршруту.
			player:SetAttribute("EndChoice", if target == lobbyTarget then "lobby" else "again")
			player:SetAttribute("MatchSaveStatus", "Saving")
			table.insert(list, player)
		end
	end
	updateVotes()
	local results = PlayerData.saveAll(list, true)
	local ready = {}
	for _, player in ipairs(list) do
		local transfer = transfers[player]
		if transfer and player.Parent == Players then
			if results[player] then
				transfers[player] = nil
				departed[player] = true
				player:SetAttribute("MatchSaveStatus", "Saved")
				table.insert(ready, player)
			else
				transfer.Saving = false
				player:SetAttribute("MatchSaveStatus", "Failed")
			end
		end
	end
	updateVotes()
	sendGroup(ready, target, target.Size or #list, 0)
end

local function everyoneChose()
	for _, player in ipairs(Players:GetPlayers()) do
		if not departed[player] and not transfers[player] and choice[player] == nil then
			return false
		end
	end
	return true
end

local function onMatchFinished()
	if matchEnding or workspace:GetAttribute("MatchState") ~= "finished" then
		return
	end
	matchEnding = true
	local finishedAt = workspace:GetServerTimeNow()
	workspace:SetAttribute("MatchEndTime", finishedAt)

	for _, player in ipairs(Players:GetPlayers()) do
		sellBackpack(player)
		submitRecord(player)
	end

	-- При досрочном открытии уже можно голосовать. Отсчёт начинается только после волны огней.
	choosing = true
	updateVotes()
	for _, player in Players:GetPlayers() do
		offerReplay(player)
	end
	local resultsAt = finishedAt + REVEAL_TIME
	-- Машина пересекает границу участка через пять секунд после начала движения.
	-- «Итоги» доступны весь выезд, на голосование по-прежнему даём полные 20 секунд.
	if workspace:GetAttribute("HouseOrder") == "Departure" then
		local departure = workspace.SnowYard.Driveway:GetAttribute("DepartureAt")
		if typeof(departure) == "number" then
			resultsAt = math.max(resultsAt, departure + 5.5)
		end
	end
	workspace:SetAttribute("ResultsAt", resultsAt)
	local deadline = resultsAt + CHOICE_TIME
	while true do
		local left = math.clamp(math.ceil(deadline - workspace:GetServerTimeNow()), 0, CHOICE_TIME)
		if workspace:GetAttribute("ReturnCountdown") ~= left then
			workspace:SetAttribute("ReturnCountdown", left)
		end
		if left <= 0 or everyoneChose() then
			break
		end
		task.wait(0.1)
	end
	choosing = false
	workspace:SetAttribute("ReturnCountdown", 0)

	local again, lobby = {}, {}
	for _, player in ipairs(Players:GetPlayers()) do
		if not departed[player] and not transfers[player] then
			table.insert(if choice[player] == "again" then again else lobby, player)
		end
	end
	if #again > 0 then
		-- Считаем окончательный выбор, без промежуточных отмен и повторов сохранения.
		for _, player in again do
			Analytics.replay(player, replayId, 2)
		end
		if crew.size() >= 2 then
			Analytics.custom(again[1], "CrewReplayAttempt", 1, { tostring(crew.size()), tostring(#again) })
		end
		task.spawn(saveAndTransfer, again, replayTarget(#again))
	end
	saveAndTransfer(lobby, lobbyTarget)
end

MatchAction.OnServerEvent:Connect(function(player, action)
	if typeof(action) ~= "string" or departed[player] then
		return
	end
	local now = os.clock()
	if lastAction[player] and now - lastAction[player] < ACTION_COOLDOWN then
		return
	end
	lastAction[player] = now

	local transfer = transfers[player]
	if transfer then
		if action == "retry" and not transfer.Saving then
			saveAndTransfer({ player }, transfer.Target)
		end
		return
	end

	if action == "lobby" then
		choice[player] = nil
		saveAndTransfer({ player }, lobbyTarget)
	elseif action == "again" and choosing then
		choice[player] = "again"
		player:SetAttribute("EndChoice", "again")
		updateVotes()
	elseif action == "cancel" and choosing then
		choice[player] = nil
		player:SetAttribute("EndChoice", nil)
		updateVotes()
	end
end)

-- Копия TeleportOptions из события содержит исходную метку попытки. Запоздалый сбой
-- старого рейса не может отменить новый (например возврат в лобби после срыва повтора).
TeleportService.TeleportInitFailed:Connect(function(player, result, errorMessage, placeId, options)
	local trip = trips[player]
	if not trip or trip.target.PlaceId ~= placeId then
		return
	end
	local data = options:GetTeleportData()
	if typeof(data) ~= "table" or data.tripId ~= trip.id then
		return
	end
	trips[player] = nil
	warn("[MatchServer] TeleportInitFailed", result, errorMessage)
	local retryable = result == Enum.TeleportResult.Flooded or result == Enum.TeleportResult.Failure
	if retryable and trip.retries < INIT_FAILED_RETRIES then
		task.wait(if result == Enum.TeleportResult.Flooded then 15 else 2)
		-- Публичный сервер лобби уже мог быть выбран для группы. Для повтора матча
		-- всегда берём исходный ReservedServerId, в том числе после ручного повтора записи.
		local lobbyOptions = if trip.target == lobbyTarget then options else nil
		sendGroup({ player }, trip.target, trip.size, trip.retries + 1, lobbyOptions)
	else
		failed({ player }, trip, result.Name)
	end
end)

-- При позднем входе сначала ждём загрузку данных, затем используем общий путь выхода.
Players.PlayerAdded:Connect(function(player)
	if choosing then
		offerReplay(player)
		updateVotes()
	elseif workspace:GetAttribute("ReturnCountdown") == 0 and player:WaitForChild("leaderstats", 120) then
		saveAndTransfer({ player }, lobbyTarget)
	end
end)

Players.PlayerRemoving:Connect(function(player)
	crew.leave(player.UserId)
	choice[player] = nil
	departed[player] = nil
	transfers[player] = nil
	trips[player] = nil
	lastAction[player] = nil
	if choosing then
		-- в PlayerRemoving игрок ещё в списке Players
		task.defer(updateVotes)
	end
end)

-- Таймер матча в HUD: клиент считает GetServerTimeNow() - MatchStartTime, после конца — до MatchEndTime
workspace:SetAttribute("MatchStartTime", workspace:GetServerTimeNow())
workspace:SetAttribute("MatchState", "playing")
workspace:GetAttributeChangedSignal("MatchState"):Connect(onMatchFinished)
