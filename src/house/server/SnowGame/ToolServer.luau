-- ToolServer: какие инструменты есть у игрока и выдача их в Backpack.
-- Модели — ServerStorage.SnowTools (Tool с атрибутом SnowToolId), список и цены — Config.Tools.
-- Инструменты с Price 0 есть у всех и не сохраняются. Атрибут игрока OwnedTools ("Id,Id") — для UI.
-- Апгрейды инструментов (Config.Tools[].Upgrades): уровни тут, в атрибуте ToolUpgrades (JSON) для UI,
-- покупка — RemoteEvent BuyToolUpgrade(toolId, upgradeId), все проверки здесь.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local HttpService = game:GetService("HttpService")

local snowGame = ReplicatedStorage:WaitForChild("SnowGame")
local config = require(snowGame:WaitForChild("Config"))
local buyToolUpgrade = snowGame:WaitForChild("Remotes"):WaitForChild("BuyToolUpgrade")
-- Короткий ответ игроку на покупку (тост у клиента, NoticeClient): "NotEnough", "BoughtTool", "BoughtUpgrade"
local notice = snowGame:WaitForChild("Remotes"):WaitForChild("Notice")
local toolFolder = ServerStorage:WaitForChild("SnowTools")
local serverShared = game:GetService("ServerScriptService"):WaitForChild("Shared")
local SaveStore = require(serverShared:WaitForChild("SaveStore"))
local Analytics = require(serverShared:WaitForChild("Analytics"))
local Crystals = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Crystals"))
local VacuumTrial = require(script.Parent:WaitForChild("VacuumTrial"))

local ToolServer = {}

-- owned[player] = { [id] = true } — только купленные (без бесплатных); есть только у загруженных игроков
local owned: { [Player]: { [string]: boolean } } = {}
-- upgrades[player][toolId][upgradeId] = уровень (>0)
local upgrades: { [Player]: { [string]: { [string]: number } } } = {}
-- Время последней покупки (кулдаун против спама)
local lastBuy: { [Player]: number } = {}
local BUY_COOLDOWN = 0.3

local function templateFor(id: string): Tool?
	for _, t in toolFolder:GetChildren() do
		if t:IsA("Tool") and t:GetAttribute("SnowToolId") == id then
			return t
		end
	end
	return nil
end

function ToolServer.owns(player: Player, id: string): boolean
	local tool = config.getTool(id)
	if not tool then
		return false
	end
	if tool.Price <= 0 then
		return owned[player] ~= nil
	end
	return owned[player] ~= nil and owned[player][id] == true
end

-- Список купленных id для сохранения (nil, если игрок не загружен)
function ToolServer.ownedList(player: Player): { string }?
	local set = owned[player]
	if not set then
		return nil
	end
	local list = {}
	for _, t in config.Tools do
		if set[t.Id] then
			table.insert(list, t.Id)
		end
	end
	return list
end

local function updateAttribute(player: Player)
	local ids = {}
	for _, t in config.Tools do
		if ToolServer.owns(player, t.Id) then
			table.insert(ids, t.Id)
		end
	end
	player:SetAttribute("OwnedTools", table.concat(ids, ","))
	local hand = upgrades[player] and upgrades[player].Hand
	player:SetAttribute("HasHold", hand ~= nil and (hand.Hold or 0) > 0)
	player:SetAttribute("ToolUpgrades", HttpService:JSONEncode(upgrades[player] or {}))
end

-- Уровни апгрейдов инструмента для Config.getToolStats
function ToolServer.levels(player: Player, toolId: string): { [string]: number }
	local byTool = upgrades[player]
	return byTool and byTool[toolId] or {}
end

-- Копия уровней для сохранения (nil, если игрок не загружен)
function ToolServer.upgradesTable(player: Player)
	local byTool = upgrades[player]
	if not byTool then
		return nil
	end
	local copy = {}
	for toolId, lv in byTool do
		copy[toolId] = table.clone(lv)
	end
	return copy
end

-- Из DataStore: только известные инструменты/апгрейды, уровни в [1, MaxLevel]
local function sanitizeUpgrades(raw: any)
	local result = {}
	if type(raw) ~= "table" then
		return result
	end
	for toolId, lv in raw do
		local tool = config.getTool(toolId)
		if tool and type(lv) == "table" then
			for upgradeId, level in lv do
				local u = config.getToolUpgrade(tool.Id, upgradeId)
				local n = math.floor(tonumber(level) or 0)
				if u and n > 0 then
					result[tool.Id] = result[tool.Id] or {}
					result[tool.Id][u.Id] = math.min(n, u.MaxLevel)
				end
			end
		end
	end
	return result
end

-- Выдать один инструмент, если его ещё нет в Backpack или в руках
local function giveTool(player: Player, id: string)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not backpack then
		return
	end
	for _, container in { backpack, player.Character } do
		if container then
			for _, t in container:GetChildren() do
				if t:IsA("Tool") and t:GetAttribute("SnowToolId") == id then
					return
				end
			end
		end
	end
	local template = templateFor(id)
	if not template then
		warn("[ToolServer] нет модели инструмента", id)
		return
	end
	template:Clone().Parent = backpack
end

-- Все инструменты игрока по порядку Config.Tools (порядок = слоты хотбара); Bare — не предмет, не выдаётся
local function giveAll(player: Player)
	for _, t in config.Tools do
		if not t.Bare and ToolServer.owns(player, t.Id) then
			giveTool(player, t.Id)
		end
	end
end

-- Проба не даёт прав собственности. В ownedList/апгрейды попадает только покупка.
local minimum = Crystals.Match.MinWork
local trials = VacuumTrial.new(config.VacuumTrialDuration, minimum)
local borrowed: { [Player]: Tool } = {}
local requests: { [Player]: number } = {}
local trialShelf: ProximityPrompt?
local sideOpen = false
local testCrewUntil = 0

local function participating(player: Player): boolean
	return player.Parent == Players and owned[player] ~= nil and player:GetAttribute("MatchSaveStatus") == nil
end

local function work(player: Player): number
	return (player:GetAttribute("SnowCut") or 0) + (player:GetAttribute("MatchAssisted") or 0)
end

local function context(player: Player): VacuumTrial.Context
	local count = 0
	for _, member in Players:GetPlayers() do
		if participating(member) then
			count += 1
		end
	end
	return {
		owned = ToolServer.owns(player, "Vacuum"),
		unlocked = sideOpen,
		crew = if os.clock() < testCrewUntil then math.max(count, 2) else count,
		work = work(player),
	}
end

local function release(player: Player, purchased: boolean)
	local item = borrowed[player]
	if not item then
		return
	end
	borrowed[player] = nil
	if
		purchased
		and item.Parent
		and (item.Parent == player.Character or item.Parent == player:FindFirstChildOfClass("Backpack"))
	then
		-- Покупка не прерывает экипировку и не создаёт вторую копию в хотбаре.
		item:SetAttribute("VacuumTrial", nil)
		local original = templateFor("Vacuum")
		item.CanBeDropped = original ~= nil and original.CanBeDropped
	else
		item:Destroy()
	end
end

local function refreshTrial(player: Player)
	local state, deadline
	if trialShelf and participating(player) and workspace:GetAttribute("MatchState") == "playing" then
		state, deadline = trials.state(player.UserId, workspace:GetServerTimeNow(), context(player))
	end
	if state == "active" then
		local bag = player:FindFirstChildOfClass("Backpack")
		local item = borrowed[player]
		if item and (not item.Parent or (item.Parent ~= bag and item.Parent ~= player.Character)) then
			release(player, false)
		end
		if bag and player.Character and not borrowed[player] then
			local original = templateFor("Vacuum")
			if original then
				local copy = original:Clone()
				copy.CanBeDropped = false
				copy:SetAttribute("VacuumTrial", true)
				borrowed[player] = copy
				copy.Parent = bag
			end
		end
	else
		release(player, ToolServer.owns(player, "Vacuum"))
	end
	player:SetAttribute("VacuumTrialEndsAt", deadline)
	player:SetAttribute("VacuumTrialState", state)
end

local function refreshCrew()
	for _, member in Players:GetPlayers() do
		refreshTrial(member)
	end
end

-- Серверный срок проверяется и в момент среза, независимо от планировщика и UI.
function ToolServer.canUse(player: Player, item: Tool, id: string): boolean
	if item:GetAttribute("VacuumTrial") == true then
		return id == "Vacuum"
			and borrowed[player] == item
			and workspace:GetAttribute("MatchState") == "playing"
			and trials.active(player.UserId, workspace:GetServerTimeNow())
	end
	return ToolServer.owns(player, id)
end

local function expire(userId: number, deadline: number)
	local left = deadline - workspace:GetServerTimeNow()
	if left > 0 then
		task.delay(left, expire, userId, deadline)
		return
	end
	-- За время пробы игрок мог вернуться с новым объектом Player.
	local current = Players:GetPlayerByUserId(userId)
	if current then
		refreshTrial(current)
	end
end

local function requestTrial(player: Player, ...: any)
	local now = os.clock()
	if select("#", ...) ~= 0 or now - (requests[player] or -math.huge) < BUY_COOLDOWN then
		return
	end
	requests[player] = now
	local prompt = trialShelf
	local anchor = prompt and prompt.Parent
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if
		not participating(player)
		or workspace:GetAttribute("MatchState") ~= "playing"
		or not prompt
		or not anchor
		or not anchor:IsA("BasePart")
		or not anchor:IsDescendantOf(workspace)
		or not humanoid
		or humanoid.Health <= 0
		or not root
		or not root:IsA("BasePart")
		or (root.Position - anchor.Position).Magnitude > prompt.MaxActivationDistance
		or not player:FindFirstChildOfClass("Backpack")
		or not templateFor("Vacuum")
	then
		return
	end
	local deadline = trials.claim(player.UserId, workspace:GetServerTimeNow(), context(player))
	if deadline then
		expire(player.UserId, deadline)
		refreshTrial(player)
		local item = borrowed[player]
		if item then
			humanoid:EquipTool(item)
			Analytics.custom(player, "MachineTrialTaken", 1, { tostring(#Players:GetPlayers()) })
		end
	end
end

function ToolServer.bindTrial(prompt: ProximityPrompt)
	if trialShelf then
		return
	end
	trialShelf = prompt
	snowGame:WaitForChild("Remotes"):WaitForChild("RequestVacuumTrial").OnServerEvent:Connect(requestTrial)
	workspace:GetAttributeChangedSignal("MatchState"):Connect(refreshCrew)
	-- BlowServer создаёт State после загрузки ToolServer. Не задерживаем остальные полки.
	task.spawn(function()
		local side = workspace:WaitForChild("SnowYard"):WaitForChild("SideYard"):WaitForChild("State")
		local function update()
			sideOpen = side.Value == "active" or side.Value == "finished"
			refreshCrew()
		end
		side.Changed:Connect(update)
		update()
	end)
end

if SaveStore.TEST_SAVE then
	-- Только в TestSave. Добавляем к соло одного напарника без изменения прогресса.
	workspace:GetAttributeChangedSignal("DebugTrialCrew"):Connect(function()
		local enabled = workspace:GetAttribute("DebugTrialCrew")
		if typeof(enabled) ~= "boolean" then
			return
		end
		workspace:SetAttribute("DebugTrialCrew", nil)
		testCrewUntil = if enabled then os.clock() + 90 else 0
		refreshCrew()
		if enabled then
			task.delay(90, refreshCrew)
		end
	end)
end

-- Вызывает LeaderstatsServer после загрузки сохранения. ids — из DataStore, фильтруем по Config.Tools
function ToolServer.setLoaded(player: Player, ids: { any }?, rawUpgrades: any)
	upgrades[player] = sanitizeUpgrades(rawUpgrades)
	local set = {}
	for _, id in (type(ids) == "table" and ids or {}) :: { any } do
		local tool = config.getTool(id)
		if tool and tool.Price > 0 then
			set[tool.Id] = true
		end
	end
	owned[player] = set
	if set.Vacuum then
		trials.purchase(player.UserId)
	end
	updateAttribute(player)
	giveAll(player)
	refreshCrew()
end

-- Добавить купленный инструмент (проверки цены — у вызывающего)
function ToolServer.grant(player: Player, id: string)
	local tool = config.getTool(id)
	if not tool or not owned[player] then
		return
	end
	if tool.Price > 0 then
		owned[player][tool.Id] = true
	end
	updateAttribute(player)
	if tool.Id == "Vacuum" then
		trials.purchase(player.UserId)
		refreshTrial(player)
	end
	giveTool(player, tool.Id)
end

local function onPlayerAdded(player: Player)
	-- Изменение состава проверяем только при пересечении порога, не на каждом срезе.
	local eligible = false
	local function checkWork()
		local enough = work(player) >= minimum
		if enough ~= eligible then
			eligible = enough
			refreshTrial(player)
		end
	end
	player:GetAttributeChangedSignal("SnowCut"):Connect(checkWork)
	player:GetAttributeChangedSignal("MatchAssisted"):Connect(checkWork)
	player:GetAttributeChangedSignal("MatchSaveStatus"):Connect(refreshCrew)
	player.CharacterRemoving:Connect(function()
		release(player, false)
	end)
	player.CharacterAdded:Connect(function(character)
		-- Backpack пересоздаётся при респауне; до загрузки сохранения ничего не выдаём
		if owned[player] and player:WaitForChild("Backpack", 10) and player.Character == character then
			giveAll(player)
			refreshTrial(player)
		end
	end)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	onPlayerAdded(player)
end
Players.PlayerRemoving:Connect(function(player)
	-- данные для сохранения читаются в PlayerRemoving LeaderstatsServer — чистим чуть позже
	lastBuy[player] = nil
	requests[player] = nil
	release(player, false)
	task.defer(refreshCrew)
	task.delay(30, function()
		owned[player] = nil
		upgrades[player] = nil
	end)
end)

-- Покупка инструмента в сарае (ToolShopServer). Возвращает true, если куплено.
function ToolServer.buyTool(player: Player, toolId: any): boolean
	if workspace:GetAttribute("MatchState") ~= "playing" then
		return false
	end
	local tool = config.getTool(toolId)
	if not tool or tool.Price <= 0 or not owned[player] or owned[player][tool.Id] then
		return false
	end
	local now = os.clock()
	if lastBuy[player] and now - lastBuy[player] < BUY_COOLDOWN then
		return false
	end
	local ls = player:FindFirstChild("leaderstats")
	local cash = ls and ls:FindFirstChild("Cash")
	if not cash then
		return false
	end
	lastBuy[player] = now
	local price = config.toolPrice(tool, (ToolServer.levels(player, "Hand").Hold or 0) > 0)
	if cash.Value < price then
		notice:FireClient(player, "NotEnough", price)
		return false
	end
	cash.Value -= price
	ToolServer.grant(player, tool.Id)
	if tool.Id == "Shovel" then
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local bag = player:FindFirstChildOfClass("Backpack")
		if humanoid and humanoid.Health > 0 and character and not character:FindFirstChildOfClass("Tool") and bag then
			for _, item in bag:GetChildren() do
				if item:IsA("Tool") and item:GetAttribute("SnowToolId") == tool.Id then
					humanoid:EquipTool(item)
					break
				end
			end
		end
	end
	notice:FireClient(player, "BoughtTool", tool.Id)
	return true
end

-- Покупка уровня апгрейда. Возвращает true, если куплено.
function ToolServer.buyUpgrade(player: Player, toolId: any, upgradeId: any): boolean
	if workspace:GetAttribute("MatchState") ~= "playing" then
		return false
	end
	local u = config.getToolUpgrade(toolId, upgradeId)
	if not u or not upgrades[player] or not ToolServer.owns(player, toolId) then
		return false
	end
	local now = os.clock()
	if lastBuy[player] and now - lastBuy[player] < BUY_COOLDOWN then
		return false
	end
	local ls = player:FindFirstChild("leaderstats")
	local cash = ls and ls:FindFirstChild("Cash")
	if not cash then
		return false
	end
	local byTool = upgrades[player][toolId] or {}
	local level = byTool[upgradeId] or 0
	local price = config.getToolUpgradePrice(u, level)
	if not price then
		return false
	end
	lastBuy[player] = now
	if cash.Value < price then
		notice:FireClient(player, "NotEnough", price)
		return false
	end
	cash.Value -= price
	byTool[upgradeId] = level + 1
	upgrades[player][toolId] = byTool
	updateAttribute(player)
	notice:FireClient(player, "BoughtUpgrade", toolId, upgradeId)
	return true
end

buyToolUpgrade.OnServerEvent:Connect(function(player: Player, toolId: any, upgradeId: any)
	if type(toolId) ~= "string" or type(upgradeId) ~= "string" then
		return
	end
	ToolServer.buyUpgrade(player, toolId, upgradeId)
end)

return ToolServer
