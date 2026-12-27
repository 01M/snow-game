-- ShopServer (лобби): геймпассы и покупки за Robux. Список товаров — ReplicatedStorage.Shared.Shop.
-- Пассы: UserOwnsGamePassAsync → атрибут Pass_<Key> (для окна магазина и метки VIP в чате).
-- Разовые покупки лобби пишет прямо в сохранение House Map (тот же store и ключ, что PlayerData):
-- UpdateAsync продлевает BoostUntil и записывает id чека в Purchases (повтор чека ничего не даёт); пачки Cash — MatchOnly.
-- Если данные сейчас держит сервер матча (свежая Session) или товар только для матча — NotProcessedYet:
-- Roblox повторит чек позже, и его выдаст сервер, где игрок будет тогда.
-- Перед записью сохранение доводится до текущей схемы (Shared.SaveSchema); сохранение новее — тоже NotProcessedYet.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shop = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Shop"))
local ShopDelivery = require(script.Parent:WaitForChild("Shared"):WaitForChild("ShopDelivery"))
local SaveStore = require(script.Parent:WaitForChild("Shared"):WaitForChild("SaveStore"))
local SaveSchema = require(script.Parent:WaitForChild("Shared"):WaitForChild("SaveSchema"))

local store = SaveStore.store
ShopDelivery.startPasses(nil)

-- Помним незавершённые записи до подтверждения или выхода. При потере ответа повтор увидит уже выданный чек.
local uncertain = setmetatable({}, { __mode = "k" })

local function grantInStore(player: Player, purchaseId: string, product)
	SaveStore.prepare(player)
	local pending = uncertain[player] or {}
	uncertain[player] = pending
	for attempt = 1, 3 do
		if player.Parent ~= Players then
			break
		end
		local status, boostUntil = "", 0
		local ok, saved = pcall(function()
			return store:UpdateAsync(SaveStore.key(player), function(old)
				-- Только итог последнего вызова преобразования имеет силу.
				old = typeof(old) == "table" and old or {}
				status = SaveSchema.upgrade(old)
				if status ~= "ok" then
					return nil
				end
				status = ShopDelivery.applyBoost(old, purchaseId, product.BoostMinutes, os.time())
				boostUntil = tonumber(old.BoostUntil) or 0
				return if status == "granted" then old else nil
			end)
		end)
		if ok then
			local written = status == "granted" and typeof(saved) == "table"
			if written or status == "duplicate" then
				local notify = written or pending[purchaseId]
				pending[purchaseId] = nil
				if player.Parent == Players then
					player:SetAttribute(
						"BoostUntil",
						math.max(tonumber(player:GetAttribute("BoostUntil")) or 0, boostUntil)
					)
					if notify then
						ShopDelivery.confirm(player, product.Key)
					end
				end
				return true
			end
			if status ~= "locked" then
				warn("[ShopServer] выдача буста отложена", status)
				break
			end
		else
			if status == "granted" then
				pending[purchaseId] = true
			end
			warn("[ShopServer] запись покупки не подтверждена", saved)
		end
		if attempt < 3 then
			task.wait(2 * attempt)
		end
	end
	return false
end

MarketplaceService.ProcessReceipt = function(info)
	local player = Players:GetPlayerByUserId(info.PlayerId)
	local product = Shop.productById(info.ProductId)
	if player and product and not product.MatchOnly and product.BoostMinutes then
		if grantInStore(player, info.PurchaseId, product) then
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
	end
	return Enum.ProductPurchaseDecision.NotProcessedYet
end
