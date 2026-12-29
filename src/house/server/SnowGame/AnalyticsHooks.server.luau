-- AnalyticsHooks: аналитика матча без правок игровых скриптов — по атрибутам игрока, leaderstats.Cash и состояниям зон.
-- Воронка новичка (шаги 4–9): загрузился → первый снег (SnowCollected) → первая продажа (Cash вырос)
-- → первая покупка (Cash уменьшился) → двор очищен (SnowYard.Yard.State) → матч закончен (workspace.MatchState).
-- Экономика: любое изменение Cash. Откуда/на что — по атрибуту, который поменялся вместе с Cash:
--   приход: IapCash вырос → пачка Cash за Robux (IAP, "CashPack"), ManholeCash вырос → "Manhole", TaskCash вырос → "TaskReward", FindCash вырос → "Find",
--   MatchState = "finished" → "MatchEndSale", иначе "SnowMelter";
--   расход: новый id в OwnedTools → "Tool:<Id>", уровень в ToolUpgrades → "ToolUpgrade:<Tool>.<Upgrade>",
--   BackpackUpgradeLevel вырос → "Backpack". Если появится новый источник или трата Cash — добавить сюда.
-- Поездки: загрузка, первый личный срез и начало работы всей группы на одном сервере.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

local storage = game:GetService("ReplicatedStorage")
local Career = require(storage:WaitForChild("Shared"):WaitForChild("Career"))
local zones = require(storage:WaitForChild("SnowGame"):WaitForChild("ZoneConfig")).Zones
local Analytics = require(ServerScriptService:WaitForChild("Shared"):WaitForChild("Analytics"))
local ECONOMY = Enum.AnalyticsEconomyTransactionType

local function idSet(list: string?)
	local set = {}
	for id in string.gmatch(list or "", "[^,]+") do
		set[id] = true
	end
	return set
end

local function decodeLevels(json: string?)
	local ok, levels = pcall(HttpService.JSONDecode, HttpService, json or "{}")
	return if ok and type(levels) == "table" then levels else {}
end

local function snapshot(player: Player)
	return {
		ownedTools = player:GetAttribute("OwnedTools"),
		toolUpgrades = player:GetAttribute("ToolUpgrades"),
		backpackLevel = player:GetAttribute("BackpackUpgradeLevel") or 0,
		manholeCash = player:GetAttribute("ManholeCash") or 0,
		iapCash = player:GetAttribute("IapCash") or 0,
		taskCash = player:GetAttribute("TaskCash") or 0,
		findCash = player:GetAttribute("FindCash") or 0,
	}
end

-- Что куплено между двумя снимками атрибутов
local function purchaseSku(before, after): string
	if after.ownedTools ~= before.ownedTools then
		local had = idSet(before.ownedTools)
		for id in idSet(after.ownedTools) do
			if not had[id] then
				return "Tool:" .. id
			end
		end
	end
	if after.toolUpgrades ~= before.toolUpgrades then
		local old, new = decodeLevels(before.toolUpgrades), decodeLevels(after.toolUpgrades)
		for toolId, levels in new do
			for upgradeId, level in levels do
				local was = type(old[toolId]) == "table" and tonumber(old[toolId][upgradeId]) or 0
				if tonumber(level) and tonumber(level) > was then
					return "ToolUpgrade:" .. toolId .. "." .. upgradeId
				end
			end
		end
	end
	if after.backpackLevel > before.backpackLevel then
		return "Backpack"
	end
	return "Unknown"
end

-- Lobby and replay passengers use the same readiness and first-cut criteria.
local CrewReplay = require(script.Parent:WaitForChild("CrewReplay"))
local arrivals = CrewReplay.new()
local cutConnections: { [Player]: RBXScriptConnection } = {}

local function stopWatching(player: Player)
	local connection = cutConnections[player]
	if connection then
		connection:Disconnect()
		cutConnections[player] = nil
	end
end

local function recordArrival(player: Player, joinedAt: number, loadedAt: number, baseline: number)
	if player.Parent ~= Players then
		return
	end
	local join = player:GetJoinData()
	local data = join.TeleportData
	if typeof(data) ~= "table" or data.map ~= "House" then
		return
	end
	local info = CrewReplay.fromLobby(join, joinedAt) or CrewReplay.read(join)
	if not info then
		return
	end
	local result = arrivals.arrive(player.UserId, info, baseline)
	if not result then
		return
	end
	local order = if workspace:GetAttribute("HouseOrder") == "Departure" then "Departure" else "Full"
	local fields = { tostring(info.confirmed), info.source, order }
	if result.first then
		Analytics.custom(player, "TripLoaded", 1, fields)
	end
	if info.source == "Replay" then
		if result.first then
			Analytics.replay(player, info.replayId, 3)
		end
		local sizes = { tostring(info.crewSize), tostring(info.confirmed), order }
		if result.pair then
			Analytics.custom(player, "CrewPairArrived", 1, sizes)
		end
		if result.all then
			Analytics.custom(player, "CrewAllArrived", 1, sizes)
		end
	elseif result.all then
		Analytics.custom(player, "CrewTogether", 1, fields)
	end

	-- A returning player can still complete the team's start, even after a personal first cut.
	local function checkCut()
		if not cutConnections[player] or player.Parent ~= Players then
			return
		end
		local cut = arrivals.cut(player.UserId, info, player:GetAttribute("SnowCut") or 0)
		if not cut then
			return
		end
		stopWatching(player)
		if cut.first then
			Analytics.custom(player, "TripFirstCut", math.floor(os.clock() - loadedAt), fields)
		end
		if cut.started then
			Analytics.custom(player, "CrewStarted", 1, fields)
		end
	end
	cutConnections[player] = player:GetAttributeChangedSignal("SnowCut"):Connect(checkCut)
	checkCut()
end

local function onPlayerAdded(player: Player)
	-- Apply the 90-second Lobby ticket window to entry, not to profile loading.
	local joinedAt = os.time()
	-- leaderstats появляются после загрузки сохранения (PlayerData может ждать блокировку)
	local leaderstats = player:WaitForChild("leaderstats", 120)
	local cash = leaderstats and leaderstats:WaitForChild("Cash", 10)
	if not cash or player.Parent ~= Players then
		return
	end
	-- LeaderstatsServer restores MatchCache before parenting leaderstats.
	task.defer(recordArrival, player, joinedAt, os.clock(), player:GetAttribute("SnowCut") or 0)
	-- атрибуты инструментов ставит ToolServer в том же цикле, что и leaderstats — снимок берём чуть позже
	task.wait()
	if player.Parent ~= Players then
		return
	end
	Analytics.onboarding(player, "Arrived in match")

	local function checkSnow()
		if (player:GetAttribute("SnowCollected") or 0) >= 1 then
			Analytics.onboarding(player, "First snow")
		end
	end
	player:GetAttributeChangedSignal("SnowCollected"):Connect(checkSnow)
	checkSnow()

	local last = snapshot(player)
	local lastCash = cash.Value
	cash.Changed:Connect(function(value)
		local delta = value - lastCash
		lastCash = value
		if delta == 0 then
			return
		end
		-- атрибуты покупки/люка меняются в том же коде, что и Cash, — смотрим на них после него
		task.defer(function()
			local now = snapshot(player)
			if delta > 0 and now.iapCash > last.iapCash then
				Analytics.cash(player, true, delta, value, ECONOMY.IAP, "CashPack")
			elseif delta > 0 then
				local sku = "SnowMelter"
				if now.manholeCash > last.manholeCash then
					sku = "Manhole"
				elseif now.taskCash > last.taskCash then
					sku = "TaskReward"
				elseif now.findCash > last.findCash then
					sku = "Find"
				elseif workspace:GetAttribute("MatchState") == "finished" then
					sku = "MatchEndSale"
				end
				Analytics.cash(player, true, delta, value, ECONOMY.Gameplay, sku)
				if sku == "SnowMelter" or sku == "Manhole" then
					Analytics.onboarding(player, "First sale")
				end
			else
				Analytics.cash(player, false, -delta, value, ECONOMY.Shop, purchaseSku(last, now))
				Analytics.onboarding(player, "First purchase")
			end
			last = now
		end)
	end)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

-- Не считаем выход из итогов, повторный выезд и незавершённую загрузку.
Players.PlayerRemoving:Connect(function(player)
	stopWatching(player)
	arrivals.leave(player.UserId)
	local yard = workspace:FindFirstChild("SnowYard")
	if not yard or workspace:GetAttribute("MatchState") ~= "playing" then
		return
	end
	local profile = Career.read(player)
	if not profile or not player:FindFirstChild("leaderstats") then
		return
	end
	local stage = 0
	for _, def in zones do
		local zone = yard:FindFirstChild(def.Name)
		local state = zone and zone:FindFirstChild("State")
		if state and state:IsA("StringValue") and state.Value == "active" then
			stage = math.max(stage, def.Stage)
		end
	end
	if stage > 0 then
		Analytics.custom(
			player,
			"ExitStage",
			1,
			{ tostring(stage), tostring(#Players:GetPlayers()), if profile.Finishes > 0 then "returning" else "first" }
		)
	end
end)

-- Двор (первая зона) очищен — шаг для всех, кто сейчас в матче
task.spawn(function()
	local state = workspace:WaitForChild("SnowYard"):WaitForChild("Yard"):WaitForChild("State")
	local function check()
		if state.Value == "finished" then
			for _, player in Players:GetPlayers() do
				Analytics.onboarding(player, "Yard cleared")
			end
		end
	end
	state.Changed:Connect(check)
	check()
end)

-- Конец матча: шаг воронки и длительность (MatchEndTime ставит MatchServer сразу при конце)
workspace:GetAttributeChangedSignal("MatchState"):Connect(function()
	if workspace:GetAttribute("MatchState") ~= "finished" then
		return
	end
	task.defer(function()
		local startTime = workspace:GetAttribute("MatchStartTime")
		local endTime = workspace:GetAttribute("MatchEndTime") or workspace:GetServerTimeNow()
		for _, player in Players:GetPlayers() do
			if workspace:GetAttribute("HouseOrder") == "Departure" then
				if startTime then
					Analytics.custom(
						player,
						"DepartureDuration",
						math.floor(endTime - startTime),
						{ tostring(#Players:GetPlayers()) }
					)
				end
				continue
			end
			Analytics.onboarding(player, "Match finished")
			if startTime then
				Analytics.custom(player, "MatchDuration", math.floor(endTime - startTime))
			end
		end
	end)
end)
