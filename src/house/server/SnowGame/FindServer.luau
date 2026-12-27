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
local PlayerData = require(script.Parent:WaitForChild("PlayerData")) :: any

local MIN_SNOW = 0.3 -- находка лежит только там, где снег есть
local POINT_TRIES = 200
local PROMPT_DISTANCE = 8
local SPARKLE_RADIUS = 2 -- снег снят в этих studs от золотой снежинки — она начинает блестеть

local FindServer = {}

local folder: Folder
local centers: { [any]: { [number]: any } } = {} -- [поле][точка] = находка, снята до земли — показать
local nearGold: { [any]: { [number]: any } } = {} -- [поле][точка] = золотая снежинка рядом
local gnomeFound: { [Player]: boolean } = {}
local revealed: { [any]: { BasePart } } = {}

local function itemById(id: any): any
	for _, item in finds.Items do
		if item.Id == id then
			return item
		end
	end
	return nil
end

local function makePart(name: string, size: Vector3, cf: CFrame, color: Color3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = folder
	return p
end

local function makeSparkle(part: BasePart, rate: number, color: Color3): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = "Sparkle"
	e.Rate = rate
	e.Lifetime = NumberRange.new(0.4, 0.8)
	e.Speed = NumberRange.new(0.5, 1.5)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Size = NumberSequence.new(0.35, 0)
	e.Color = ColorSequence.new(color)
	e.LightEmission = 1
	e.Parent = part
	return e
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
	if part:GetAttribute(key) ~= true or (duplicate and (newOnly or part:GetAttribute("DuplicatePaid"))) then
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
		find.part:Destroy()
		local amount = Shop.cashFor(player, finds.GoldCash)
		addCash(player, amount)
		local crystals = PlayerData.addCrystals(player, finds.GoldCrystals, "Find:GoldSnowflake")
		if crystals > 0 then
			PlayerData.checkpoint(player)
		end
		findEvent:FireClient(player, "Gold", nil, amount, crystals)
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
		part.Transparency = 0
		local icon = Instance.new("BillboardGui")
		icon.Size = UDim2.fromOffset(56, 56)
		icon.StudsOffset = Vector3.new(0, 1.3, 0)
		icon.MaxDistance = 40
		Ui.icon(find.item.Icon, { Size = UDim2.fromScale(1, 1), Parent = icon })
		icon.Parent = part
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
local function openPoint(field: any, i: number): boolean
	if field.h[i] < MIN_SNOW or field.edgeDist[i] < 2 or centers[field][i] then
		return false
	end
	local pos = field:pointPos(i)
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
			local ground = field.zc.GroundTopY
			local height = pos.Y - ground + 0.8 -- наклонённая макушка торчит из снега
			local cf = CFrame.new(pos.X, ground + height / 2 - 0.1, pos.Z)
				* CFrame.Angles((math.random() - 0.5) * 1.2, math.random() * 6.28, (math.random() - 0.5) * 1.2)
			local part = makePart("Ice", Vector3.new(1.1, height, 0.9), cf, Color3.fromRGB(170, 225, 255))
			part.Material = Enum.Material.Ice
			part.Transparency = 0.15
			makeSparkle(part, 0.6, Color3.fromRGB(220, 245, 255))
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
	local cf = CFrame.new(pos.X, field.zc.GroundTopY + 0.15, pos.Z)
	local part = makePart("GoldSnowflake", Vector3.new(0.5, 0.5, 0.5), cf, Color3.fromRGB(255, 205, 70))
	part.Shape = Enum.PartType.Ball
	part.Material = Enum.Material.Neon
	local find = { kind = "Gold", part = part, sparkle = makeSparkle(part, 12, Color3.fromRGB(255, 225, 120)) }
	find.sparkle.Enabled = false
	centers[field][i] = find
	-- Блеск начинается, когда снег рядом уже сняли
	field:forEachNear(pos, SPARKLE_RADIUS, function(k)
		nearGold[field][k] = find
	end)
end

local function spawnLost(zone: any, item: any): boolean
	local field, i = randomPoint(zone)
	if not i then
		return false
	end
	local pos = field:pointPos(i)
	local cf = CFrame.new(pos.X, field.zc.GroundTopY + 0.3, pos.Z)
	local part = makePart("Lost_" .. item.Id, Vector3.new(0.9, 0.6, 0.9), cf, item.Color)
	part.Transparency = 1 -- появится, когда снег над ней снимут
	centers[field][i] = { kind = "Lost", part = part, item = item, zone = zone }
	return true
end

-- Снеговик-гном: шар, шар, красный колпак, морковка
local function spawnGnome()
	local spot = finds.GnomeSpots[math.random(#finds.GnomeSpots)]
	local item = itemById("Gnome")
	local white = Color3.fromRGB(240, 244, 250)
	local body = makePart("Gnome", Vector3.new(1.3, 1.3, 1.3), CFrame.new(spot + Vector3.new(0, 0.6, 0)), white)
	body.Shape = Enum.PartType.Ball
	local head = makePart("GnomeHead", Vector3.new(0.9, 0.9, 0.9), CFrame.new(spot + Vector3.new(0, 1.5, 0)), white)
	head.Shape = Enum.PartType.Ball
	local hat = Instance.new("CornerWedgePart")
	hat.Name = "GnomeHat"
	hat.Size = Vector3.new(0.8, 1, 0.8)
	hat.CFrame = CFrame.new(spot + Vector3.new(0, 2.25, 0))
	hat.Color = Color3.fromRGB(200, 50, 50)
	hat.Anchored = true
	hat.CanCollide = false
	hat.CanTouch = false
	hat.CanQuery = false
	hat.CastShadow = false
	hat.Parent = folder
	makePart(
		"GnomeNose",
		Vector3.new(0.14, 0.14, 0.5),
		CFrame.new(spot + Vector3.new(0, 1.5, 0.55)),
		Color3.fromRGB(240, 130, 40)
	)
	addPrompt(body, item, function(player: Player)
		if not gnomeFound[player] and closeEnough(player, body) and collect(player, item) then
			gnomeFound[player] = true
		end
	end)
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
	local debugFinds = RunService:IsStudio() and workspace:GetAttribute("DebugFinds") == true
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
end

-- BlowServer: игрок срезал снег в точке поля
function FindServer.onCut(player: Player, field: any, i: number)
	local gold = nearGold[field] and nearGold[field][i]
	if gold then
		gold.sparkle.Enabled = true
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

Players.PlayerRemoving:Connect(function(player)
	gnomeFound[player] = nil
end)

-- Studio: атрибут игрока DebugCollect = "<Id вещи>" кладёт её в коллекцию тем же путём, что подбор промптом
-- (награды и сохранение как в игре); атрибут сам сбрасывается. Для проверки наград за находки без поиска под снегом
if RunService:IsStudio() then
	local function watch(player: Player)
		player:GetAttributeChangedSignal("DebugCollect"):Connect(function()
			local item = itemById(player:GetAttribute("DebugCollect"))
			if item then
				player:SetAttribute("DebugCollect", nil)
				collect(player, item)
			end
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
end

return FindServer
