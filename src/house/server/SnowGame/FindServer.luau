--!strict
-- FindServer: находки под снегом (настройки — ReplicatedStorage.SnowGame.Finds), всё решает сервер.
-- BlowServer передаёт зоны в start и сообщает о срезанных точках снега через onCut и claimZone.
-- Находка привязана к точке поля. Точка снята до земли — ледышка и золотая снежинка сразу у того, кто снял,
-- потерянную вещь может подобрать каждый помогавший в зоне. Снеговик-гном остаётся личной находкой.
-- DebugFinds в Studio помещает потерянные вещи во двор и гарантирует появление золотой снежинки.
-- Коллекция — атрибут игрока Collection ("Id,Id"), её сохраняет PlayerData. FindCash — Cash от находок, для AnalyticsHooks.
-- Первая находка вещи даёт Crystals по редкости (Finds.Rarity), вся коллекция — Finds.SetCrystals; потерянные вещи
-- выбираются по весам редкости (Finds.pickLost).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")

local snowGame = ReplicatedStorage:WaitForChild("SnowGame")
local finds = require(snowGame:WaitForChild("Finds")) :: any
local findEvent = snowGame:WaitForChild("Remotes"):WaitForChild("FindEvent") :: RemoteEvent
local Shop = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Shop")) :: any
local Ui = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Ui"))
local visuals = require(snowGame:WaitForChild("FindVisuals"))
local poses = Random.new() -- поворот моделей не меняет розыгрыш находок
local PlayerData = require(script.Parent:WaitForChild("PlayerData")) :: any

local MIN_SNOW = 0.3 -- находка лежит только там, где снег есть
local POINT_TRIES = 200
local PROMPT_DISTANCE = 8
local GOLD_RADIUS = 2 -- снег снят в этих studs от золотой снежинки — она становится видна

local FindServer = {}

local folder: Folder
local centers: { [any]: { [number]: any } } = {} -- [поле][точка] = находка, снята до земли — показать
local nearGold: { [any]: { [number]: any } } = {} -- [поле][точка] = золотая снежинка рядом
local revealed: { [any]: { BasePart } } = {}
local clues = require(script.Parent:WaitForChild("CollectionClues"))
local fullZones: { any }? = nil
local debugFinds = false
local slots: { any } = {}
-- Никаких ссылок на Player. Перезаход в этот же матч возвращает ровно ту же цель.
type Visit = { target: any?, found: boolean, finished: boolean, gnome: boolean }
local visits: { [number]: Visit } = {}

local function knownItems(player: Player): { [string]: boolean }
	local known = {}
	for _, id in string.split((player:GetAttribute("Collection") or "") :: string, ",") do
		known[id] = true
	end
	return known
end

local function publishClue(player: Player, target: any?)
	player:SetAttribute("CollectionClueZone", if target then target.zone.config.Name else nil)
	player:SetAttribute("CollectionClueItem", if target then target.item.Id else nil)
end

-- Вызывается только за зачётный полный финиш, после автоматического подбора.
function FindServer.finishFull(player: Player)
	local visit = visits[player.UserId]
	if not visit or visit.finished then
		return
	end
	visit.finished = true
	publishClue(player, nil)
	local dry = PlayerData.collectionDryRuns(player)
	if not debugFinds and dry ~= nil then
		PlayerData.setCollectionDryRuns(player, clues.afterFinish(dry, visit.found, knownItems(player)))
	end
end

local function itemById(id: any): any
	for _, item in finds.Items do
		if item.Id == id then
			return item
		end
	end
	return nil
end

local function marker(part: BasePart, item: any)
	local icon = Instance.new("BillboardGui")
	icon.Name = "FindMarker"
	icon.Enabled = false
	icon.Size = UDim2.fromOffset(34, 34)
	icon.StudsOffsetWorldSpace = Vector3.yAxis * (part.Size.Y / 2 + 0.72)
	icon.MaxDistance = 36
	Ui.icon(item.Icon, { Size = UDim2.fromScale(1, 1), Parent = icon })
	icon.Parent = part
end

local function addCash(player: Player, amount: number)
	local leaderstats = player:FindFirstChild("leaderstats")
	local cash = leaderstats and leaderstats:FindFirstChild("Cash") :: IntValue?
	if not cash then
		return
	end
	player:SetAttribute("FindCash", ((player:GetAttribute("FindCash") or 0) :: number) + amount)
	player:SetAttribute("MatchCashEarned", ((player:GetAttribute("MatchCashEarned") or 0) :: number) + amount)
	cash.Value += amount
end

-- Состояние живёт на конкретной находке весь матч, даже если игрок выйдет и вернётся.
-- nil — не участвовал, true — доступна, false — уже подобрал.
local function unlock(part: BasePart, userId: number)
	if part:GetAttribute("PrivateClue") then
		local visit = visits[userId]
		if not visit or not visit.target or visit.target.part ~= part then
			return
		end
	end
	local key = "Eligible_" .. userId
	if part:GetAttribute(key) == nil then
		part:SetAttribute(key, true)
	end
end

-- BlowServer вызывает при первой порции работы в зоне, в том числе после раскрытия вещи.
function FindServer.onContribution(player: Player, zone: any)
	local parts = revealed[zone]
	if parts and (zone.work[player.UserId] or 0) >= 1 then
		for _, part in parts do
			unlock(part, player.UserId)
		end
	end
end

-- До выдачи награды занять личную отметку и, для повтора, единственную выплату этой вещи.
function FindServer.reserveLost(part: BasePart, userId: number, duplicate: boolean, newOnly: boolean?): boolean
	local key = "Eligible_" .. userId
	if
		part:GetAttribute(key) ~= true
		or (duplicate and (newOnly or part:GetAttribute("DuplicatePaid") or part:GetAttribute("PrivateClue")))
	then
		return false
	end
	part:SetAttribute(key, false)
	if duplicate then
		part:SetAttribute("DuplicatePaid", true)
	end
	return true
end

local function collect(player: Player, item: any, lost: BasePart?, newOnly: boolean?): boolean
	if not PlayerData.isLoaded(player) then
		return false
	end
	local list = string.split((player:GetAttribute("Collection") or "") :: string, ",")
	if list[1] == "" then
		table.remove(list, 1)
	end
	local duplicate = table.find(list, item.Id) ~= nil
	if lost and not FindServer.reserveLost(lost, player.UserId, duplicate, newOnly) then
		return false
	end
	if duplicate then
		addCash(player, finds.DuplicateCash)
		findEvent:FireClient(player, "Duplicate", item.Id, finds.DuplicateCash)
		return true
	end
	table.insert(list, item.Id)
	player:SetAttribute("Collection", table.concat(list, ","))
	local visit = visits[player.UserId]
	if visit and not debugFinds and not item.Hidden then
		visit.found = true
		-- Новый предмет и сброс серии уезжают в одну запись, даже если игрок выйдет до финиша.
		PlayerData.setCollectionDryRuns(player, 0)
		if visit.target and visit.target.item.Id == item.Id then
			visit.target = nil
			publishClue(player, nil)
		end
	end
	-- Первая находка: Crystals по редкости; вся коллекция — ещё SetCrystals. Сохраняем сразу (коллекция и Crystals)
	local got = PlayerData.addCrystals(player, finds.crystalsFor(item), "FirstFind:" .. item.Id)
	findEvent:FireClient(player, "New", item.Id, got)
	if #list >= #finds.Items then
		local bonus = PlayerData.addCrystals(player, finds.SetCrystals, "CollectionSet")
		findEvent:FireClient(player, "SetDone", item.Id, bonus)
	end
	PlayerData.checkpoint(player)
	return true
end

-- После последнего среза нажать промпт уже нельзя. Отдаём только открытые новые слоты
-- участникам их зон. Повторы за Cash и личный гном всё ещё требуют ручного подбора.
function FindServer.claimRemaining()
	local players = Players:GetPlayers()
	for _, parts in revealed do
		for _, part in parts do
			local item = itemById(part:GetAttribute("LostItem"))
			if item and part.Parent == folder then
				for _, player in players do
					collect(player, item, part, true)
				end
			end
		end
	end
end

local function closeEnough(player: Player, part: BasePart): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root ~= nil and (root.Position - part.Position).Magnitude <= PROMPT_DISTANCE + 4
end

local function addPrompt(part: BasePart, item: any, onTriggered: (Player) -> ())
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "PickPrompt"
	prompt.ActionText = "Pick up"
	prompt.ObjectText = item.Id
	prompt.HoldDuration = 0.2
	prompt.MaxActivationDistance = PROMPT_DISTANCE
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("LocaleAction", "Find.PickUp")
	prompt:SetAttribute("LocaleObject", "Find.Item." .. item.Id)
	CollectionService:AddTag(prompt, "Localized")
	prompt.Parent = part
	prompt.Triggered:Connect(onTriggered)
end

-- Снег над находкой снят
local function reveal(find: any, player: Player, dugHere: boolean)
	if find.kind == "Ice" then
		find.part:Destroy()
		local leaderstats = player:FindFirstChild("leaderstats")
		local backpack = leaderstats and leaderstats:FindFirstChild("Backpack") :: IntValue?
		if backpack then
			-- Сверх вместимости можно: снег уже снят и пропасть не должен
			backpack.Value += finds.IcePortions
			player:SetAttribute(
				"SnowCollected",
				((player:GetAttribute("SnowCollected") or 0) :: number) + finds.IcePortions
			)
			findEvent:FireClient(player, "Ice", nil, finds.IcePortions)
		end
	elseif find.kind == "Gold" then
		nearGold[find.field] = nil
		local origin = find.part.Position
		find.part:Destroy()
		local amount = Shop.cashFor(player, finds.GoldCash)
		addCash(player, amount)
		local crystals = PlayerData.addCrystals(player, finds.GoldCrystals, "Find:GoldSnowflake")
		if crystals > 0 then
			PlayerData.checkpoint(player)
		end
		findEvent:FireClient(player, "Gold", nil, amount, crystals, if dugHere then origin else nil)
	else
		local part: BasePart = find.part
		local zone = find.zone
		revealed[zone] = revealed[zone] or {}
		table.insert(revealed[zone], part)
		for userId, work in zone.work do
			if work >= 1 then
				unlock(part, userId)
			end
		end
		-- Точка могла открыться ещё до первой целой порции. Автоочистка остатков не даёт это исключение.
		if dugHere then
			unlock(part, player.UserId)
		end
		part:SetAttribute("LostItem", find.item.Id)
		marker(part, find.item)
		addPrompt(part, find.item, function(picker: Player)
			if
				workspace:GetAttribute("MatchState") == "playing"
				and part.Parent == folder
				and closeEnough(picker, part)
			then
				collect(picker, find.item, part)
			end
		end)
		CollectionService:AddTag(part, "SharedLostFind")
	end
end

-- У стен и оград, под лавкой на веранде и вплотную к другим находкам предмет теряется.
-- У лавки нет SnowBlock: снег можно срезать сбоку, находки оставляем в проходе.
local function findFloor(field: any, pos: Vector3): number?
	return visuals.floor(field.zc.Name, field.zc.GroundTopY, pos.X, pos.Z)
end

local function openPoint(field: any, i: number): boolean
	if field.h[i] < MIN_SNOW or field.edgeDist[i] < 2 or centers[field][i] then
		return false
	end
	local pos = field:pointPos(i)
	if not findFloor(field, pos) then
		return false
	end
	if field.zc.Name == "Veranda" and math.abs(pos.X) > 3 then
		return false
	end
	if field.zc.Name == "Shed" and pos.Z < -48 then
		return false -- задняя стенка мастерской и верстак
	end
	local open = true
	field:forEachNear(pos, 1, function(k: number)
		if field.blocked[k] or centers[field][k] then
			open = false
		end
	end)
	return open
end

local function randomPoint(zone: any): (any, number?)
	local field = zone.fields[1]
	for _ = 1, POINT_TRIES do
		local i = math.random(field.nx * field.nz)
		if openPoint(field, i) then
			return field, i
		end
	end
	-- На маленьком поле свободных точек может остаться мало.
	for i in field.h do
		if openPoint(field, i) then
			return field, i
		end
	end
	return field, nil
end

local function spawnIce(zone: any)
	local count = math.clamp(zone.portions // finds.IcePerPortions, 1, finds.IceMaxPerZone)
	for _ = 1, count do
		local field, i = randomPoint(zone)
		if i then
			local pos = field:pointPos(i)
			local ground = assert(findFloor(field, pos))
			local part = visuals.make("Ice", Vector3.new(pos.X, ground, pos.Z), poses:NextNumber(-math.pi, math.pi))
			part.Transparency = 1
			part:SetAttribute("FindFloor", ground)
			part:AddTag("SnowCrystal")
			part.Parent = folder
			centers[field][i] = { kind = "Ice", part = part }
		end
	end
end

local function spawnGold(zone: any)
	local field, i = randomPoint(zone)
	if not i then
		return
	end
	local pos = field:pointPos(i)
	local ground = assert(findFloor(field, pos))
	local part = visuals.make("Gold", Vector3.new(pos.X, ground, pos.Z), 0)
	part.Name = "GoldSnowflake"
	part.Transparency = 1
	part:SetAttribute("FindFloor", ground)
	part.Parent = folder
	local find = { kind = "Gold", part = part, field = field }
	centers[field][i] = find
	-- Показать снежинку только после первого среза рядом
	field:forEachNear(pos, GOLD_RADIUS, function(k)
		nearGold[field][k] = find
	end)
end

local function lostPart(field: any, i: number, item: any, personal: boolean): BasePart
	local pos = field:pointPos(i)
	local part =
		visuals.make(item.Id, Vector3.new(pos.X, assert(findFloor(field, pos)), pos.Z), poses:NextNumber(-0.56, 0.56))
	part.Name = "Lost_" .. item.Id
	part.Transparency = 1 -- открывается локально каждому участнику после среза
	if personal then
		part:SetAttribute("PrivateClue", true)
	end
	part.Parent = folder
	return part
end

local function spawnLost(zone: any, item: any, personal: boolean?): any
	local field, i = randomPoint(zone)
	if not i then
		return nil
	end
	local slot = {
		kind = "Lost",
		item = item,
		part = lostPart(field, i, item, personal == true),
		zone = zone,
		field = field,
		point = i,
		personal = personal == true,
	}
	centers[field][i] = slot
	table.insert(slots, slot)
	return slot
end

local function privateSlot(zones: { any }, item: any): any
	-- Обе обычные вещи уже открыты или обещаны. Ищем настоящее место в нетронутом снегу.
	local pool = table.clone(zones)
	while #pool > 0 do
		local zone = table.remove(pool, math.random(#pool))
		if zone.state ~= "finished" then
			local slot = spawnLost(zone, item, true)
			if slot then
				return slot
			end
		end
	end
	return nil
end

local function assign(player: Player, dry: number, zones: { any }): any
	local key = "Eligible_" .. player.UserId
	local options: { clues.Slot } = {}
	local sharedCount = 0
	for i, slot in slots do
		if not slot.personal then
			sharedCount += 1
		end
		local covered = centers[slot.field][slot.point] == slot and slot.field.h[slot.point] > 0
		local available = slot.zone.state ~= "finished" and (covered or slot.part:GetAttribute("LostItem") ~= nil)
		options[i] = {
			id = slot.item.Id,
			available = available and slot.part:GetAttribute(key) ~= false,
			replaceable = available and covered and not slot.reserved and not slot.personal,
			personal = slot.personal,
		}
	end
	local action, index, id = clues.choose(dry, knownItems(player), options, math.random())
	if not action then
		return nil
	end
	local target = if index then slots[index] else nil
	if action == "replace" then
		local item = itemById(id)
		local replacement = lostPart(target.field, target.point, item, false)
		target.part:Destroy()
		target.item = item
		target.part = replacement
	elseif action == "personal" then
		target = privateSlot(zones, itemById(id))
	end
	if not target then
		return nil -- поздний вход, снег уже снят. Не обещаем несуществующую вещь.
	end
	if target.personal then
		-- Ровно одна личная замена, а не третья награда. Сохраняем другую общую позицию.
		local replaced
		for i, slot in slots do
			if not slot.personal then
				replaced = slot
				if not options[i].available or slot.zone == target.zone then
					break
				end
			end
		end
		if replaced and sharedCount >= finds.LostPerMatch then
			replaced.part:SetAttribute(key, false)
		end
	end
	target.reserved = true
	return target
end

-- Загрузка профиля и генерация карты могут завершиться в любом порядке.
function FindServer.playerReady(player: Player)
	local zones = fullZones
	if
		not zones
		or workspace:GetAttribute("MatchState") == "finished"
		or player.Parent ~= Players
		or not player:FindFirstChild("leaderstats")
		or not PlayerData.isLoaded(player)
	then
		return
	end
	local visit = visits[player.UserId]
	if not visit then
		local dry = PlayerData.collectionDryRuns(player)
		local target = if not debugFinds and dry and dry >= finds.ClueAfter then assign(player, dry, zones) else nil
		visit = { target = target, found = false, finished = false, gnome = false }
		visits[player.UserId] = visit
	end
	if visit.gnome then
		player:SetAttribute("GnomeFound", true)
	end
	local target = visit.target
	if target and not visit.finished then
		if target.part:GetAttribute("LostItem") and (target.zone.work[player.UserId] or 0) >= 1 then
			unlock(target.part, player.UserId)
		end
		publishClue(player, target)
	end
end

-- Отдельная попытка у каждого подключённого игрока. Состояние переживает стриминг модели.
local function spawnGnome()
	local spot = finds.GnomeSpots[math.random(#finds.GnomeSpots)]
	local item = itemById("Gnome")
	local body = visuals.make("Gnome", spot.Position, math.rad(spot.Yaw))
	body:SetAttribute("FindFloor", spot.Position.Y)
	addPrompt(body, item, function(player: Player)
		if
			workspace:GetAttribute("MatchState") ~= "playing"
			or body.Parent ~= folder
			or player:GetAttribute("GnomeFound")
			or not closeEnough(player, body)
		then
			return
		end
		local visit = visits[player.UserId]
		if not visit or visit.gnome then
			return
		end
		visit.gnome = true
		player:SetAttribute("GnomeFound", true)
		if not collect(player, item) then
			visit.gnome = false
			player:SetAttribute("GnomeFound", nil)
		end
	end)
	body:AddTag("HiddenGnome")
	body.Parent = folder
end

function FindServer.start(zones: { any })
	folder = Instance.new("Folder")
	folder.Name = "Finds"
	folder.Parent = workspace:WaitForChild("SnowYard")

	for _, zone in zones do
		for _, field in zone.fields do
			centers[field] = {}
			nearGold[field] = {}
		end
	end

	for _, zone in zones do
		spawnIce(zone)
	end
	if workspace:GetAttribute("HouseOrder") ~= "Full" then
		return -- на коротком выезде есть только ледышки
	end
	debugFinds = RunService:IsStudio() and workspace:GetAttribute("DebugFinds") == true
	if debugFinds or math.random() < finds.GoldChance then
		local goldZones = {}
		for _, zone in zones do
			local name = zone.config.Name
			if name == "Driveway" or name == "SideYard" then
				table.insert(goldZones, zone)
			end
		end
		if #goldZones > 0 then
			spawnGold(goldZones[math.random(#goldZones)])
		end
	end

	local pool = table.clone(zones)
	local chosen: { [string]: boolean } = {}
	local placed = 0
	while placed < finds.LostPerMatch and #pool > 0 do
		local zone = table.remove(pool, math.random(#pool))
		local item = finds.pickLost(math.random(), chosen)
		if not item then
			break
		end
		if spawnLost(debugFinds and zones[1] or zone, item) then
			chosen[item.Id] = true
			placed += 1
		end
	end
	spawnGnome()
	fullZones = zones
	for _, zone in zones do
		zone.stateValue.Changed:Connect(function(state)
			if state ~= "finished" then
				return
			end
			-- Не вести в законченную зону тех, кто не участвовал в её уборке.
			for id, visit in visits do
				local target = visit.target
				if target and target.zone == zone and target.part:GetAttribute("Eligible_" .. id) ~= true then
					visit.target = nil
					local player = Players:GetPlayerByUserId(id)
					if player then
						publishClue(player, nil)
					end
				end
			end
		end)
	end
	for _, player in Players:GetPlayers() do
		FindServer.playerReady(player)
	end
end

-- BlowServer: игрок срезал снег в точке поля
function FindServer.onCut(player: Player, field: any, i: number)
	local gold = nearGold[field] and nearGold[field][i]
	if gold then
		gold.part:AddTag("SnowCrystal")
		nearGold[field] = nil -- одна снежинка на матч
	end
	local map = centers[field]
	local find = map and map[i]
	if find and field.h[i] <= 0 then
		map[i] = nil
		reveal(find, player, true)
	end
end

-- При доочистке ледышки и золото получает завершивший зону, потерянные вещи открываются участникам.
function FindServer.claimZone(player: Player, zone: any)
	for _, field in zone.fields do
		local map = centers[field]
		if map then
			for i, find in map do
				map[i] = nil
				reveal(find, player, false)
			end
		end
	end
end

-- Studio: атрибут игрока DebugCollect = "<Id вещи>" кладёт её в коллекцию тем же путём, что подбор промптом
-- (награды и сохранение как в игре); атрибут сам сбрасывается. Для проверки наград за находки без поиска под снегом
if RunService:IsStudio() then
	local function watch(player: Player)
		player:GetAttributeChangedSignal("DebugCollect"):Connect(function()
			local item = itemById(player:GetAttribute("DebugCollect"))
			if item then
				player:SetAttribute("DebugCollect", nil)
				if fullZones then
					collect(player, item)
				end
			end
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
end

return FindServer
