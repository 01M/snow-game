-- BlowServer: снег зон — карты высот (SnowField), у зоны их несколько (ZoneConfig). Сопло срезает снег в конусе перед игроком.
-- Зона делится на «порции» (весь снег зоны / Config.SnowPortionVolume):
-- каждая собранная порция = +1 в рюкзак, +1 к Score зоны. Число порций — в IntValue Total зоны.
-- Зоны открываются этапами (ZoneConfig Stage, State "locked" → "active" → "finished"), с открытием зоны исчезают её ворота.
-- Клиенты рисуют снег сами (SnowMeshClient), сервер шлёт им изменения высот через SnowSync.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Analytics = require(ServerScriptService:WaitForChild("Shared"):WaitForChild("Analytics"))
local snowGame = ReplicatedStorage:WaitForChild("SnowGame")
local config = require(snowGame:WaitForChild("Config"))
local zoneConfig = require(snowGame:WaitForChild("ZoneConfig"))
local LateDrop = require(snowGame:WaitForChild("LateDrop"))
local Crystals = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Crystals"))
local Career = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Career"))
local Shop = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Shop"))
local SnowField = require(script.Parent:WaitForChild("SnowField"))
local ToolServer = require(script.Parent:WaitForChild("ToolServer"))
local PileServer = require(script.Parent:WaitForChild("PileServer"))
local ZoneWork = require(script.Parent:WaitForChild("ZoneWork"))
local RouteProgress = require(script.Parent:WaitForChild("RouteProgress"))
local RinkLane = require(script.Parent:WaitForChild("RinkLane"))
local StageFlow = require(script.Parent:WaitForChild("StageFlow"))
local HouseOrder = require(script.Parent:WaitForChild("HouseOrder"))
local DrivewayExit = require(script.Parent:WaitForChild("DrivewayExit"))
local cutAim = require(snowGame:WaitForChild("CutAim"))
local cutFeedback = require(snowGame:WaitForChild("CutFeedback"))
local FindServer = require(script.Parent:WaitForChild("FindServer"))
local PlayerData = require(script.Parent:WaitForChild("PlayerData"))
local MatchCache = require(script.Parent:WaitForChild("MatchCache"))
local Onboarding = require(script.Parent:WaitForChild("Onboarding"))
local remotes = snowGame:WaitForChild("Remotes")
local findEvent = remotes:WaitForChild("FindEvent") :: RemoteEvent
local blowState = remotes:WaitForChild("BlowState")
local blowParticles = remotes:WaitForChild("BlowParticles")
local snowSync = remotes:WaitForChild("SnowSync")
local toolClick = remotes:WaitForChild("ToolClick")

local yard = workspace:WaitForChild("SnowYard")
local globalScore = yard:WaitForChild("Score") :: IntValue

-- Зона считается очищенной, когда осталось меньше этой доли снега (чтобы не искать крошки)
local FINISH_REMAINING_RATIO = 0.01
-- В маленькой зоне (веранда, сарай) 1% — несколько точек, поэтому не меньше этой доли порции
local FINISH_REMAINING_PORTIONS = 0.5
local CLEANUP_RATIO = 0.05

-- Детали, под которыми снега нет: атрибут SnowBlock. Предмет без атрибута просто стоит в снегу,
-- атрибут нужен там, куда инструментом не дотянуться (под машиной, лавкой, плавилкой)
local function collectObstacles(): { BasePart }
	local list = {}
	for _, p in workspace:GetDescendants() do
		if p:IsA("BasePart") and p:GetAttribute("SnowBlock") then
			table.insert(list, p)
		end
	end
	return list
end

-- Ворота зоны исчезают (сами детали не удаляем, только прячем на время матча) вместе с табличкой «Закрыто».
local function hideGatePart(part: BasePart)
	part.Transparency = 1
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
end

-- Сама деталь ворот — невидимая коллизия, видимые меши лежат внутри неё
local function openGate(gateName: string?)
	local blockout = workspace:FindFirstChild("Blockout")
	if not gateName or not blockout then
		return
	end
	local parts = {}
	local fences = blockout:FindFirstChild("Fences")
	local caps = blockout:FindFirstChild("SnowCaps")
	table.insert(parts, fences and fences:FindFirstChild(gateName))
	-- Боковая калитка открывается с главными воротами и даёт обратный путь по участку.
	local shortcut = string.gsub(gateName, "^Gate_", "Shortcut_")
	table.insert(parts, fences and fences:FindFirstChild(shortcut))
	table.insert(parts, caps and caps:FindFirstChild(gateName .. "_Snow"))
	for _, p in parts do
		if p and p:IsA("BasePart") then
			hideGatePart(p)
			for _, child in p:GetDescendants() do
				if child:IsA("BasePart") then
					hideGatePart(child)
				end
			end
		end
	end
end

-- ============================================================
-- Zone setup
-- ============================================================
local zonesByName = {}
local zones = {}
local mapPortions = 0
local allFields = {} -- в порядке ZoneConfig.Fields: индекс — номер поля в SnowSync
local obstacles = collectObstacles()
PileServer.configure(obstacles)
local manholeParts = PileServer.manholeParts()
local snowSeed = math.random() * 1000 -- общий для всех полей: снег совпадает на общих линиях

for zoneIndex, zc in ipairs(zoneConfig.Zones) do
	local initialState = zc.Stage == 1 and "active" or "locked"

	local zoneFolder = Instance.new("Folder")
	zoneFolder.Name = zc.Name
	zoneFolder:SetAttribute("DisplayName", zc.DisplayName or zc.Name)
	zoneFolder:SetAttribute("Order", zoneIndex)
	zoneFolder.Parent = yard

	-- Per-zone score (собранные порции в текущем цикле)
	local zoneScore = Instance.new("IntValue")
	zoneScore.Name = "Score"
	zoneScore.Value = 0
	zoneScore.Parent = zoneFolder

	-- Per-zone state ("locked", "active" or "finished")
	local zoneState = Instance.new("StringValue")
	zoneState.Name = "State"
	zoneState.Value = initialState
	zoneState.Parent = zoneFolder

	local fields = {}
	local total = 0
	for _, fc in zc.Fields do
		local field = SnowField.new(fc, config)
		field:blockParts(obstacles, 0)
		-- На тёплых люках теплотрассы снег не лежит
		field:meltDiscs(manholeParts, 0.5, 3)
		-- Учесть тепло до подсчёта порций и размещения находок, даже пока двор закрыт.
		if fc.Name == "SideYard" then
			local center, radius = LateDrop.WarmCenter, LateDrop.WarmRadius
			local outer = math.max(radius.X, radius.Y) * (1 + LateDrop.WarmFade)
			field:forEachNear(Vector3.new(center.X, 0, center.Y), outer, function(i, x, z)
				field:meltPoint(i, LateDrop.warmDistance(x, z) - 1, LateDrop.WarmFade)
			end)
		end
		field:fill(snowSeed)
		total += field.total
		table.insert(fields, field)
		table.insert(allFields, field)
	end

	local portions = math.max(1, math.floor(total / config.SnowPortionVolume + 0.5))
	mapPortions += portions
	local zoneTotal = Instance.new("IntValue")
	zoneTotal.Name = "Total"
	zoneTotal.Value = portions
	zoneTotal.Parent = zoneFolder

	table.insert(zones, {
		index = zoneIndex,
		checkRoute = RouteProgress.new(fields[1], zoneFolder, yard:WaitForChild("Piles")),
		checkRink = if zc.Name == "Backyard"
			then RinkLane.new(fields[1], zoneFolder, yard:WaitForChild("Piles"))
			else nil,
		work = {},
		onContribution = FindServer.onContribution,
		config = zc,
		folder = zoneFolder,
		score = zoneScore,
		stateValue = zoneState,
		fields = fields,
		total = total, -- сумма высот всех полей в начале цикла
		portions = portions,
		portionVolume = total / portions,
		state = initialState,
		cleared = false, -- снег снят; зона завершится, когда в ней не останется куч
	})
end

for _, zone in zones do
	zonesByName[zone.config.Name] = zone
end
-- Билет ждёт первого игрока. Зоны нужны остальным серверам уже при запуске.
local departure = HouseOrder.current() == "Departure"
FindServer.start(zones)
local leaveDriveway = DrivewayExit.prepare()

local WeatherRound = require(script.Parent:WaitForChild("WeatherRound"))
workspace:SetAttribute("SnowEvent", nil)
local weather = WeatherRound.new(Random.new(), function(event)
	workspace:SetAttribute("SnowEvent", if event then HttpService:JSONEncode(event) else nil)
end)

-- ============================================================
-- Завершение зоны и матча
-- ============================================================
-- Считаем только новые целые порции. Выход не вычитает вклад, а MatchCache
-- восстанавливает SnowCut при возврате игрока без повторного вызова addCut.
local teamCut = 0
workspace:SetAttribute("TeamAssisted", 0)

-- SnowCut включает работу Движка. Забранный из кучи снег повторно в рекорд не входит.
local function addCut(player: Player, portions: number)
	local previous = player:GetAttribute("SnowCut")
	local added = MatchCache.takeWhole(player, "CutCarry", portions)
	teamCut += added
	if added > 0 or previous == nil then
		player:SetAttribute("SnowCut", (previous or 0) + added)
		PlayerData.recordCareer(player, "Cut", added)
	end
end

-- Первые три зоны дают одну награду при открытии ворот. Дальше у каждого этапа своя зона.
local function rewardStage(zone, matchFinished: boolean)
	local rules = Crystals.Match
	local stage = zone.config.Stage
	local name = if stage == 1 then "FirstStage" else zone.config.Name
	for _, player in Players:GetPlayers() do
		local count, earnedFinish =
			ZoneWork.rewards(zones, stage, player.UserId, rules.MinWork, FINISH_REMAINING_PORTIONS)
		local got = 0
		if count > 0 then
			local n = PlayerData.addCrystals(player, count * rules.ZoneClear, "ZoneClear:" .. name)
			got += n
			if n > 0 then
				findEvent:FireClient(player, "ZoneCrystals", name, n)
			end
		end
		if matchFinished and earnedFinish then
			FindServer.finishFull(player)
			PlayerData.recordCareer(player, "Finishes", 1)
			local n = PlayerData.addCrystals(player, rules.MatchFinish, "MatchFinish")
			got += n
			if n > 0 then
				findEvent:FireClient(player, "MatchCrystals", nil, n)
			end
		end
		if got > 0 or (matchFinished and earnedFinish) then
			PlayerData.checkpoint(player)
		end
	end
end

local function activate(z)
	z.state = "active"
	z.stateValue.Value = "active"
	openGate(z.config.Gate)
end

-- Короткий заказ не подменяет состояние зон. Снег вне маршрута остаётся на участке.
local function advanceDeparture()
	local front, porch, drive = zonesByName.Yard, zonesByName.Veranda, zonesByName.Driveway
	local step = HouseOrder.step(
		front.folder:GetAttribute("RouteMask") == 7,
		porch.state == "finished",
		drive.folder:GetAttribute("RouteMask") == 7
	)
	if workspace:GetAttribute("OrderStep") == step then
		return
	end
	workspace:SetAttribute("OrderStep", step)
	if step == "Tracks" then
		activate(drive)
	elseif step == "Sent" then
		Onboarding.finish()
		-- Ровно одна выплата за полезную работу на пути. Сарай и чужие непринятые кучи не учитываем.
		for _, player in Players:GetPlayers() do
			local id = player.UserId
			local work = (front.work[id] or 0) + (porch.work[id] or 0) + (drive.work[id] or 0)
			if work + 1e-6 >= Crystals.Match.MinWork and PlayerData.isLoaded(player) then
				PlayerData.recordCareer(player, "Departure", 1)
				PlayerData.addCrystals(player, Crystals.Match.Departure, "Departure")
				PlayerData.checkpoint(player)
			end
		end
		workspace:SetAttribute("TeamSnow", teamCut)
		workspace:SetAttribute("MatchState", "finished")
	end
end

local function routeCompleted(zone)
	if zone.config.Name == "Driveway" then
		leaveDriveway(zone.folder)
	elseif zone.config.Name == "Yard" and workspace:GetAttribute("PorchShortcut") and StageFlow.early(zones) then
		for _, candidate in zones do
			if candidate.config.Name == "Driveway" then
				candidate.folder:SetAttribute("OpenedEarly", true)
				activate(candidate)
				break
			end
		end
	end
	-- Засчитываем заказ только тем, кто помогал убирать эту зону к завершению пути.
	for _, player in Players:GetPlayers() do
		if (zone.work[player.UserId] or 0) >= 1 then
			PlayerData.recordCareer(player, "Route", 1)
		end
	end
end

-- Одна стабильная цель на бригаду. После среза продолжаем рядом с ней.
local function pointToSnow(zone)
	local field, index = zone.targetField, zone.targetIndex
	if not field or not field:visibleAt(index) then
		local origin = if field then field:pointPos(index) else zone.tailOrigin
		field, index = nil, nil
		local best = 0
		for _, candidate in zone.fields do
			local i, score = candidate:cleanupPatch(origin)
			if i and score > best then
				field, index, best = candidate, i, score
			end
		end
		zone.targetField, zone.targetIndex = field, index
	end
	if field then
		local pos = field:pointPos(index) + Vector3.yAxis * field.h[index] * (config.SnowVisualDepth - 1)
		zone.folder:SetAttribute("CleanupPile", false)
		zone.folder:SetAttribute("CleanupTarget", pos)
	else
		zone.folder:SetAttribute("CleanupTarget", nil)
		zone.folder:SetAttribute("CleanupPile", nil)
	end
end

local function finishZone(zone)
	if zone.state ~= "active" then
		return
	end
	zone.state = "finished"
	zone.stateValue.Value = "finished"
	zone.folder:SetAttribute("WaitingForPiles", nil)
	zone.folder:SetAttribute("CleanupTarget", nil)
	zone.folder:SetAttribute("CleanupPile", nil)
	if zone.tailStarted then
		local team = Players:GetPlayers()
		local player = Players:GetPlayerByUserId(zone.tailUserId) or team[1]
		if player then
			Analytics.custom(player, "FinishTail", workspace:GetServerTimeNow() - zone.tailStarted, {
				zone.config.Name,
				tostring(#team),
				if zone.waitedForPiles then "piles" else "snow",
			})
		end
	end

	if departure then
		advanceDeparture()
		return
	end
	local pay, nextStage, finished = StageFlow.after(zones, zone)
	if not pay then
		return
	end
	if nextStage then
		for _, z in zones do
			if z.state == "locked" and z.config.Stage == nextStage then
				activate(z)
			end
		end
	end
	if finished then
		-- До checkpoint наград и до сигнала завершения, который запускает финальное сохранение.
		Onboarding.finish()
		FindServer.claimRemaining()
	end
	rewardStage(zone, finished)
	if not finished then
		return
	end

	weather.stop()
	-- Score округляет высоту поля отдельно от персональных остатков CutCarry.
	workspace:SetAttribute("TeamSnow", teamCut)
	workspace:SetAttribute("MatchState", "finished")
end

-- Снег зоны снят: зона завершается, когда в ней не осталось куч (их тоже надо убрать)
local function tryFinish(zone)
	if zone.state ~= "active" or workspace:GetAttribute("MatchState") == "finished" then
		return
	end
	-- Общий опрос раз в полсекунды и последняя проверка при доочистке. Заказ не задерживает ворота.
	if zone.checkRink then
		zone.checkRink()
	end
	if zone.checkRoute then
		zone.checkRoute()
		if zone.folder:GetAttribute("RouteMask") == 7 then
			zone.checkRoute = nil
			routeCompleted(zone)
			if departure then
				advanceDeparture()
				if workspace:GetAttribute("OrderStep") == "Sent" then
					return
				end
			end
		end
	end
	if not zone.cleared then
		if zone.tailStarted then
			pointToSnow(zone)
		end
		return
	end
	-- Куча, задвинутая за пределы формы (в стену дома), зону не держит: её оттуда не достать
	local pile = PileServer.firstIn(function(x: number, z: number): boolean
		for _, fc in zone.config.Fields do
			if fc:depthAt(x, z) > 0 then
				return true
			end
		end
		return false
	end)
	if not pile then
		finishZone(zone)
	else
		zone.waitedForPiles = true
		zone.folder:SetAttribute("CleanupPile", true)
		zone.folder:SetAttribute("CleanupTarget", pile)
		zone.folder:SetAttribute("WaitingForPiles", true)
	end
end

-- Studio: атрибут workspace DebugFinishZone = "<имя зоны>" сразу завершает открытую зону (награды, следующий этап,
-- конец матча — как в игре; снег остаётся лежать). Атрибут сам сбрасывается
if RunService:IsStudio() then
	workspace:GetAttributeChangedSignal("DebugFinishZone"):Connect(function()
		local name = workspace:GetAttribute("DebugFinishZone")
		if name == nil then
			return
		end
		workspace:SetAttribute("DebugFinishZone", nil)
		for _, zone in ipairs(zones) do
			if zone.config.Name == name and zone.state == "active" then
				finishZone(zone)
			end
		end
	end)
end

task.spawn(function()
	while true do
		task.wait(0.5)
		for _, zone in ipairs(zones) do
			tryFinish(zone)
		end
		if not departure and workspace:GetAttribute("MatchState") == "playing" then
			weather.update(zones, workspace:GetServerTimeNow())
		end
	end
end)

-- ============================================================
-- Blow state tracking
-- ============================================================
-- Игрок → время последнего BlowState(true) (os.clock); дутьё гаснет без keepalive дольше BlowKeepAlive
local blowingPlayers: { [Player]: number } = {}
-- Ограничение частоты BlowState: счётчик сообщений в текущей секунде
local rateWindow: { [Player]: { start: number, count: number } } = {}
-- Последнее направление взгляда от клиента (unit Vector3, проверено по типу и длине)
local aimDirs: { [Player]: Vector3 } = {}
-- Инструмент, которым игрок сейчас убирает (для проверки, что он всё ещё в руках); у Руки его нет
local blowTools: { [Player]: Tool } = {}
-- Observers animate the equipped instance (the character for bare hands).
-- Retain the start time on release so even a tap within one replication frame is visible.
local working: { [Player]: Instance } = {}

-- Чем игрок убирает: свой Tool с SnowToolId из Config.Tools или выданная ему пробная машина.
-- Пустые руки — Рука (Config.BareTool): Tool = nil, конфиг есть. Нечем убирать — nil, nil.
local function getSnowTool(player: Player): (Tool?, any)
	local character = player.Character
	if not character then
		return nil, nil
	end
	local tool = character:FindFirstChildOfClass("Tool")
	if not tool then
		local bare = config.BareTool
		if ToolServer.owns(player, bare.Id) then
			return nil, bare
		end
		return nil, nil
	end
	local id = tool:GetAttribute("SnowToolId")
	local toolCfg = config.getTool(id)
	if not toolCfg or not ToolServer.canUse(player, tool, toolCfg.Id) then
		return nil, nil
	end
	return tool, toolCfg
end

-- Параметры инструмента с учётом купленных игроком апгрейдов и стата Strong Arms
local function toolStats(player: Player, toolCfg)
	return config.getToolStats(toolCfg, ToolServer.levels(player, toolCfg.Id), Crystals.cutMultiplier(player))
end

-- Удержание (зажал — тянет) или клики. Рука кликает, пока не куплен апгрейд «Удержание»
local function isHoldMode(player: Player, toolCfg): boolean
	return toolStats(player, toolCfg).Hold
end

-- Счёт зоны = сколько целых порций убрано с начала цикла (по карте высот, общий для всех игроков)
local function zoneRemaining(zone): number
	local sum = 0
	for _, field in zone.fields do
		sum += field.remaining
	end
	return sum
end

-- По одному событию на инструмент и UserId за матч, включая перезаходы.
-- Только срез поля: пустой взмах или разбор кучи не доказывают начало работы инструментом.
local firstCuts: { [string]: { [number]: boolean } } = { Shovel = {}, Vacuum = {}, Trial = {} }
local function recordFirstCut(player: Player, id: string, amount: number, now: number)
	-- Первый срез после покупки учитывается отдельно, даже если игрок уже брал пробу.
	local trial = id == "Vacuum" and not ToolServer.owns(player, id)
	local sent = firstCuts[if trial then "Trial" else id]
	if not sent or sent[player.UserId] or amount <= 0 then
		return
	end
	sent[player.UserId] = true
	local career = Career.read(player)
	local fields = {
		tostring(#Players:GetPlayers()),
		if career and career.Finishes > 0 then "returning" else "first",
		if Shop.cashMultiplier(player) > 1 then "cashBoost" else "baseCash",
	}
	if id == "Shovel" then
		local started = workspace:GetAttribute("MatchStartTime")
		if typeof(started) == "number" then
			Analytics.custom(player, "ShovelFirstCut", math.max(0, now - started), fields)
		end
	else
		-- Сколько порций на всей карте было до этого среза, включая ещё закрытые зоны.
		local remaining = amount
		for _, zone in zones do
			remaining += zoneRemaining(zone) / zone.portionVolume
		end
		local event = if trial then "MachineTrialStart" else "MachineStart"
		Analytics.custom(player, event, math.clamp(100 * remaining / mapPortions, 0, 100), fields)
	end
end

local function updateZoneScore(zone)
	local remaining = zoneRemaining(zone)
	local cleared = remaining <= 0 and zone.portions or math.floor((zone.total - remaining) / zone.portionVolume + 1e-6)
	local score = math.clamp(cleared, 0, zone.portions)
	local delta = score - zone.score.Value
	if delta ~= 0 then
		zone.score.Value = score
		local before = globalScore.Value
		globalScore.Value += delta
		-- Stop advertising the match-only timer in the last tenth of field work.
		-- Existing boosts and receipts in flight still use the normal delivery path.
		if before < mapPortions * 0.9 and globalScore.Value >= mapPortions * 0.9 then
			workspace:SetAttribute("BlizzardOfferClosed", true)
		end
	end
end

local function stopBlowing(player: Player)
	local subject = working[player]
	if subject then
		subject:SetAttribute("SnowWorking", nil)
		working[player] = nil
	end
	blowingPlayers[player] = nil
	blowTools[player] = nil
	PileServer.release(player)
end

local function getRootPart(player: Player): BasePart?
	local character = player.Character
	if not character then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

blowState.OnServerEvent:Connect(function(player: Player, isBlowing: any, aim: any)
	if typeof(isBlowing) ~= "boolean" then
		return
	end
	if not isBlowing then
		-- Выключение принимаем всегда, даже при превышении лимита
		stopBlowing(player)
		return
	end

	local now = os.clock()
	local w = rateWindow[player]
	if not w or now - w.start >= 1 then
		w = { start = now, count = 0 }
		rateWindow[player] = w
	end
	w.count += 1
	if w.count > config.BlowStateMaxRate then
		return
	end
	-- Направление взгляда: только Vector3 длины ~1 без NaN; угол к корню проверяется в тике
	if typeof(aim) == "Vector3" and aim == aim then
		local m = aim.Magnitude
		if m > 0.9 and m < 1.1 then
			aimDirs[player] = aim / m
		end
	end

	local tool, toolCfg = getSnowTool(player)
	if not toolCfg or not isHoldMode(player, toolCfg) then
		stopBlowing(player)
		return
	end
	local subject = tool or player.Character
	if not subject then
		return
	end
	if blowTools[player] ~= tool or (working[player] and working[player] ~= subject) then
		-- Сменил инструмент на ходу: гасим старый
		stopBlowing(player)
	end
	if not working[player] then
		working[player] = subject
		subject:SetAttribute("SnowWorkStart", workspace:GetServerTimeNow())
		subject:SetAttribute("SnowWorking", true)
	end

	blowTools[player] = tool
	blowingPlayers[player] = now
end)

Players.PlayerRemoving:Connect(function(player)
	working[player] = nil
	blowingPlayers[player] = nil
	aimDirs[player] = nil
	rateWindow[player] = nil
	blowTools[player] = nil
end)

-- ============================================================
-- Snow sync: полная карта по запросу клиента, изменения всем по таймеру
-- ============================================================
local lastFullRequest: { [Player]: number } = {}

snowSync.OnServerEvent:Connect(function(player: Player, kind: any)
	if kind ~= "full" then
		return
	end
	local now = os.clock()
	if lastFullRequest[player] and now - lastFullRequest[player] < 2 then
		return
	end
	lastFullRequest[player] = now
	for fieldIndex, field in allFields do
		snowSync:FireClient(player, "full", fieldIndex, field:serializeFull())
	end
end)

Players.PlayerRemoving:Connect(function(player)
	lastFullRequest[player] = nil
end)

local function flushDeltas()
	for fieldIndex, field in allFields do
		local kind, update = field:collectUpdate()
		if update then
			snowSync:FireAllClients(kind, fieldIndex, update)
		end
	end
end

-- Изменения от среза уходят в том же тике (см. конец melt loop); этот цикл — для регенерации и clear()
task.spawn(function()
	while true do
		task.wait(config.SnowSyncInterval)
		flushDeltas()
	end
end)

-- Мягкий край среза: у границ конуса (полосы), у дальности и у MinDistance срез сходит на нет плавно
-- (smoothstep) на полосе шириной CUT_EDGE_SOFT studs, поделенной пополам границей. Снятое за тик почти
-- не меняется: сколько не добрали внутри полосы, столько добавили снаружи
local CUT_EDGE_SOFT = 1.5
local CUT_EDGE_HALF = CUT_EDGE_SOFT / 2

-- 1 далеко внутри границы, 0 далеко снаружи; d — расстояние за границу (studs, внутри — отрицательное)
local function edgeFade(d: number): number
	local t = math.clamp(0.5 - d / CUT_EDGE_SOFT, 0, 1)
	return t * t * (3 - 2 * t)
end

-- ============================================================
-- Срез снега одним инструментом: конус от взгляда, порции в рюкзак, комья, счёт зон.
-- rateMax — сколько снега снимается в центре конуса за один вызов (тик удержания или клик),
-- dt — сколько секунд за ним стоит (для PileTake).
-- Инструмент с Pile (Движок) складывает снег в кучу перед игроком (PileServer), а не в рюкзак;
-- инструмент с PileTake (Рука, Лопата) сначала берёт из куч в конусе.
-- tool = nil — Рука, сопла у неё нет.
-- ============================================================
local function cutSnow(player: Player, tool: Tool?, toolCfg, stats, rateMax: number, dt: number)
	if player:GetAttribute("MatchSaveStatus") ~= nil or workspace:GetAttribute("MatchState") ~= "playing" then
		return
	end
	local range = stats.Range
	local coneAngle = math.rad(math.min(stats.HalfAngle, 85))
	local coneCos = math.cos(coneAngle)
	-- Полоса (Снегоуборщик): прямоугольник шириной StripWidth перед соплом вместо конуса
	local strip = toolCfg.Shape == "strip" and stats.StripWidth ~= nil
	local halfWidth = strip and stats.StripWidth / 2 or 0
	local toPile = toolCfg.Pile == true

	local root = getRootPart(player)
	if not root then
		return
	end

	local origin = root.Position
	local look, reach, apex, minDist = cutAim(root.CFrame, aimDirs[player], range, toolCfg)
	if not look then
		return
	end

	-- Backpack capacity check
	local leaderstats = player:FindFirstChild("leaderstats")
	local backpack = leaderstats and leaderstats:FindFirstChild("Backpack") :: IntValue
	local capacity = player:GetAttribute("BackpackCapacity") or config.BackpackCapacity
	-- Пока PlayerData не создал leaderstats (ждёт блокировку сохранения), снег не тает
	if not backpack then
		return
	end

	-- Сколько порций ещё влезет в рюкзак: больше этого не срезаем,
	-- иначе снег пропадёт мимо рюкзака. Движку рюкзак не нужен.
	local freePortions = math.huge
	if not toPile then
		if backpack.Value >= capacity then
			return
		end
		freePortions = capacity - backpack.Value - (player:GetAttribute("BackpackCarry") or 0)
		if freePortions <= 0 then
			return
		end
	end

	local nozzle = tool and tool:FindFirstChild("Nozzle")
	local nozzlePos = nozzle and nozzle:IsA("BasePart") and nozzle.Position
		or (origin + look * 2 + Vector3.new(0, 1.5, 0))

	local gained = 0 -- собрано, в порциях (у зон разный объём порции)
	local fromPile = 0 -- из них взято из куч (уже срезано раньше — в работу не считается)
	local samples = {}
	local peakDepth = 0
	local touched = 0
	local hitZones = {}
	local sources = if toPile then {} else nil

	-- Из кучи берётся сразу много (PileTake порций/с), остаток рюкзака — со снега
	if toolCfg.PileTake and not toPile then
		local took, at = PileServer.take(
			player,
			origin,
			look,
			reach,
			coneCos,
			math.min(toolCfg.PileTake * stats.Speed * dt, freePortions)
		)
		if took > 0 then
			gained += took
			fromPile = took
			if at then
				peakDepth = math.max(0, at.Y - zoneConfig.groundAt(at.X, at.Z))
			end
			touched += 1
			table.insert(samples, at)
		end
	end
	local scanRadius = (strip and math.sqrt(reach * reach + halfWidth * halfWidth) + 1 or reach) + CUT_EDGE_HALF

	-- Бонус усиливает срез, не умножает объём снега, продажу или разбор куч.
	local cutTime = workspace:GetServerTimeNow()
	rateMax *= weather.power(cutTime)
	-- Зона определяется по точке снега, а не по ногам: можно чистить с тротуара или через границу зон.
	-- Закрытые (locked) и завершённые зоны не трогаем.
	for _, zone in ipairs(zones) do
		if zone.state ~= "active" or gained >= freePortions then
			continue
		end
		local pv = zone.portionVolume
		local before = gained

		for _, field in zone.fields do
			local center = field.zc.Center
			if
				math.abs(origin.X - center.X) > field.sx / 2 + scanRadius
				or math.abs(origin.Z - center.Z) > field.sz / 2 + scanRadius
			then
				continue
			end

			local target = weather.target(field, cutTime)
			local eventCut = 0
			field:forEachNear(origin, scanRadius, function(i, wx, wz)
				if gained >= freePortions or field.h[i] <= 0 then
					return
				end
				-- Дистанция — от игрока, угол — от вершины конуса у сопла
				local rx, rz = wx - origin.X, wz - origin.Z
				local distRoot = math.sqrt(rx * rx + rz * rz)
				-- fade — мягкий край (edgeFade) у каждой границы формы
				local fade = edgeFade(minDist - distRoot)
				if fade <= 0 then
					return
				end
				local dx, dz = wx - apex.X, wz - apex.Z
				local t
				if strip then
					-- Полоса: впереди сопла, не дальше reach от игрока по взгляду, сбоку не дальше halfWidth
					local fwd = dx * look.X + dz * look.Z
					local side = math.abs(dx * look.Z - dz * look.X)
					fade *= edgeFade(-fwd) * edgeFade(rx * look.X + rz * look.Z - reach) * edgeFade(side - halfWidth)
					if fade <= 0 then
						return
					end
					t = math.max(0, 1 - side / halfWidth)
				else
					fade *= edgeFade(distRoot - reach)
					local dist = math.sqrt(dx * dx + dz * dz)
					if fade <= 0 or dist < 0.05 then
						return
					end
					local dot = (dx * look.X + dz * look.Z) / dist
					-- Боковой край конуса: расстояние от точки до его образующей (внутри — отрицательное)
					local beyond = math.acos(math.clamp(dot, -1, 1)) - coneAngle
					fade *= edgeFade(if beyond < math.pi / 2 then dist * math.sin(beyond) else dist)
					if fade <= 0 then
						return
					end
					t = math.max(0, (dot - coneCos) / (1 - coneCos))
				end

				-- Сильнее в центре конуса (полосы) и ближе к соплу
				local d = math.min(distRoot / range, 1)
				local rate = rateMax
					* fade
					* (config.EdgeMeltRatio + (1 - config.EdgeMeltRatio) * t)
					* (1 - 0.5 * d * d)

				local got = field:remove(i, rate, (freePortions - gained) * pv)
				if got > 0 then
					-- Толщина до среза. Точки частиц уже описывают поверхность после него.
					peakDepth = math.max(peakDepth, cutFeedback.contact(field.h[i] + got, got, rateMax))
					gained += got / pv
					if target and target[i] then
						eventCut += got
					end
					FindServer.onCut(player, field, i)
					-- Случайные точки для комьев снега (reservoir sampling, до 4 штук)
					touched += 1
					if #samples < 4 then
						table.insert(samples, field:pointPos(i))
					else
						local j = math.random(touched)
						if j <= 4 then
							samples[j] = field:pointPos(i)
						end
					end
				end
			end)
			if target and eventCut > 0 then
				local fresh = eventCut / pv
				weather.record(target, fresh, cutTime)
				-- Сохраняем долю до накопления целой порции, не округляем каждый взмах.
				local total = (player:GetAttribute("WeatherCarry") or 0) + fresh
				local whole = math.floor(total + 1e-6)
				player:SetAttribute("WeatherCarry", math.max(0, total - whole))
				if whole > 0 then
					PlayerData.recordCareer(player, "Weather", whole)
				end
			end
		end

		if gained > before then
			local amount = gained - before
			ZoneWork.record(zone, player, amount)
			if sources then
				ZoneWork.addSource(sources, zone, player.UserId, amount)
			end
			table.insert(hitZones, zone)
		end
	end

	if gained <= 0 then
		if toPile then
			-- Снега впереди нет, но кучу Движок всё равно толкает
			PileServer.push(player, origin, look, 0)
		end
		return
	end

	-- В рекорд идёт только срез. Зачёт помощи с кучами хранится в ZoneWork.
	addCut(player, gained - fromPile)
	recordFirstCut(player, toolCfg.Id, gained - fromPile, cutTime)

	if toPile then
		-- Движок: всё в кучу перед игроком, комья летят в неё
		local at = PileServer.push(player, origin, look, gained, sources)
		if at then
			nozzlePos = Vector3.new(at.X, zoneConfig.groundAt(at.X, at.Z) + 1, at.Z)
		end
	else
		-- Место под срез зарезервировано в freePortions. Ледышка могла уже заполнить
		-- рюкзак сверх лимита прямо в onCut — вычесть её ещё раз значило бы потерять груз.
		local got = MatchCache.takeWhole(player, "BackpackCarry", gained)
		if got > 0 then
			backpack.Value += got
			-- Итог матча: сколько снега игрок собрал в рюкзак
			player:SetAttribute("SnowCollected", (player:GetAttribute("SnowCollected") or 0) + got)
		end
	end

	-- Комья снега только игрокам рядом (дальше их всё равно не видно)
	for _, other in Players:GetPlayers() do
		local otherRoot = getRootPart(other)
		if otherRoot and (otherRoot.Position - nozzlePos).Magnitude <= config.ParticleRenderDistance then
			blowParticles:FireClient(other, player, nozzlePos, samples, peakDepth)
		end
	end

	for _, zone in hitZones do
		-- Зона почти пуста → доочищаем крошки; завершится, когда уберут и кучи (tryFinish)
		local finishAt = math.max(zone.total * FINISH_REMAINING_RATIO, zone.portionVolume * FINISH_REMAINING_PORTIONS)
		local remaining = zoneRemaining(zone)
		if remaining <= zone.total * CLEANUP_RATIO and not zone.tailStarted then
			zone.tailStarted = cutTime
			zone.tailUserId = player.UserId
			zone.tailOrigin = origin
		end
		if remaining <= finishAt then
			for _, field in zone.fields do
				field:clear()
			end
			FindServer.claimZone(player, zone)
			updateZoneScore(zone)
			zone.cleared = true
			tryFinish(zone)
		else
			updateZoneScore(zone)
		end
	end
end

-- ============================================================
-- Удержание (Mode "hold"): срез каждый тик (throttled to MeltTickRate)
-- ============================================================
local lastTick = 0

RunService.Heartbeat:Connect(function()
	local now = os.clock()
	if now - lastTick < config.MeltTickRate then
		return
	end
	lastTick = now

	for player, lastPing in blowingPlayers do
		-- Стоп: клиент перестал подтверждать дутьё, инструмент снят или персонаж мёртв
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local tool, toolCfg = getSnowTool(player)
		if
			now - lastPing > config.BlowKeepAlive
			or not character
			or not toolCfg
			or tool ~= blowTools[player]
			or working[player] ~= (tool or character)
			or not isHoldMode(player, toolCfg)
			or not humanoid
			or humanoid.Health <= 0
		then
			stopBlowing(player)
			continue
		end

		local stats = toolStats(player, toolCfg)
		cutSnow(player, tool, toolCfg, stats, stats.MeltRate, config.MeltTickRate)
	end

	-- Срез этого тика сразу к клиентам (15 Гц), чтобы яма росла без ступенек
	flushDeltas()
end)

-- ============================================================
-- Клик (Mode "click"): один клик = один срез ClickRate, не чаще Cooldown
-- ============================================================
local lastClick: { [Player]: number } = {}

toolClick.OnServerEvent:Connect(function(player: Player, aim: any)
	local tool, toolCfg = getSnowTool(player)
	if not toolCfg or isHoldMode(player, toolCfg) then
		return
	end
	local now = os.clock()
	-- Небольшой допуск на неровную доставку сообщений по сети
	if lastClick[player] and now - lastClick[player] < toolCfg.Cooldown * 0.8 then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	lastClick[player] = now
	local subject = tool or character
	if subject then
		subject:SetAttribute("SnowWorkStart", workspace:GetServerTimeNow())
	end
	if typeof(aim) == "Vector3" and aim == aim then
		local m = aim.Magnitude
		if m > 0.9 and m < 1.1 then
			aimDirs[player] = aim / m
		end
	end
	local stats = toolStats(player, toolCfg)
	cutSnow(player, tool, toolCfg, stats, stats.ClickRate, toolCfg.Cooldown)
	flushDeltas()
end)

Players.PlayerRemoving:Connect(function(player)
	lastClick[player] = nil
end)
