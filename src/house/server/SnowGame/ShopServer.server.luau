-- ShopServer (матч): геймпассы и покупки за Robux. Список товаров и бонусы — ReplicatedStorage.Shared.Shop.
-- Пассы: при входе UserOwnsGamePassAsync → атрибут Pass_<Key>; купил в игре (PromptGamePassPurchaseFinished) — сразу.
-- Разовые покупки: ProcessReceipt → PlayerData.grantReceipt (товар выдаётся один раз, чек сразу сохраняется).
-- В лобби свой ShopServer: там покупки пишутся прямо в DataStore.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Shop = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Shop"))
local Crystals = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Crystals"))
local config = require(ReplicatedStorage:WaitForChild("SnowGame"):WaitForChild("Config"))
local PlayerData = require(script.Parent:WaitForChild("PlayerData"))
local ShopDelivery = require(ServerScriptService:WaitForChild("Shared"):WaitForChild("ShopDelivery"))

local function onPlayerAdded(player: Player)
	-- Большой рюкзак: пасс может появиться после загрузки или быть куплен в игре — пересчитать вместимость
	player:GetAttributeChangedSignal("Pass_BigBackpack"):Connect(function()
		local level = player:GetAttribute("BackpackUpgradeLevel")
		if level ~= nil then
			player:SetAttribute(
				"BackpackCapacity",
				config.getBackpackCapacity(level, Shop.backpackMultiplier(player), Crystals.backpackBonus(player))
			)
		end
	end)
end

ShopDelivery.startPasses(onPlayerAdded)

-- Выдать разовую покупку в матче (вызывается из PlayerData.grantReceipt ровно один раз на чек)
local function applyProduct(player: Player, product)
	if product.Cash then
		-- IapCash — чтобы AnalyticsHooks записал этот приход как покупку, а не продажу снега
		player:SetAttribute("IapCash", (player:GetAttribute("IapCash") or 0) + product.Cash)
		local leaderstats = (player :: any).leaderstats
		leaderstats.Cash.Value += product.Cash
	end
	if product.BoostMinutes then
		local current = player:GetAttribute("BoostUntil") or 0
		player:SetAttribute("BoostUntil", math.max(os.time(), current) + product.BoostMinutes * 60)
	end
	if product.BlizzardMinutes then
		local current = workspace:GetAttribute("BlizzardUntil") or 0
		workspace:SetAttribute(
			"BlizzardUntil",
			math.max(workspace:GetServerTimeNow(), current) + product.BlizzardMinutes * 60
		)
		workspace:SetAttribute("BlizzardBy", player.DisplayName)
	end
end

MarketplaceService.ProcessReceipt = function(info)
	local player = Players:GetPlayerByUserId(info.PlayerId)
	local product = Shop.productById(info.ProductId)
	if not player or not product then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	-- На входе Roblox может прислать чек раньше данных игрока. После NotProcessedYet повтора по таймеру нет.
	-- Leaderstats публикуются только после восстановления Cash и буста, в конце LeaderstatsServer.onPlayerAdded.
	local deadline = os.clock() + 30
	while player.Parent == Players and os.clock() < deadline do
		if player:FindFirstChild("leaderstats") and (not product.MatchOnly or workspace:GetAttribute("MatchState")) then
			break
		end
		task.wait(0.2)
	end
	if not PlayerData.isLoaded(player) or player.Parent ~= Players then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local ok, granted = pcall(PlayerData.grantReceipt, player, info.PurchaseId, product.Key, function()
		-- Состояние могло измениться во время ожидания предыдущего сохранения.
		local stats = player:FindFirstChild("leaderstats")
		if not stats or not stats:FindFirstChild("Cash") then
			return false
		end
		if product.MatchOnly and workspace:GetAttribute("MatchState") ~= "playing" then
			return false
		end
		applyProduct(player, product)
		return true
	end)
	if ok and granted then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	if not ok then
		warn("[ShopServer] ошибка выдачи покупки", product.Key, granted)
	end
	return Enum.ProductPurchaseDecision.NotProcessedYet
end
