--!strict
-- Одинаковая проверка пассов и подтверждение выданных покупок на обоих серверах.
local MarketplaceService = game:GetService("MarketplaceService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shop = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Shop"))
local Analytics = require(script.Parent:WaitForChild("Analytics"))
local SaveStore = require(script.Parent:WaitForChild("SaveStore"))

local ShopDelivery = {}

export type History = {
	Purchases: { string },
	PurchaseArchive: { [string]: boolean },
}

-- Не обрезаем архив. Оставляем в ключе запас для остального профиля и откладываем новую выдачу.
local HISTORY_BUDGET = 2 * 1024 * 1024

-- Возвращаем новый снимок. Нельзя менять предыдущий, пока UpdateAsync может запросить его повторно.
function ShopDelivery.record(data: History, id: string): (History?, string?)
	local purchases: { string } = data.Purchases or {}
	local archive: { [string]: boolean } = data.PurchaseArchive or {}
	if typeof(purchases) ~= "table" or typeof(archive) ~= "table" or type(id) ~= "string" or id == "" then
		return nil, "invalid"
	end
	if table.find(purchases, id) or archive[id] then
		return nil, "duplicate"
	end
	local recent: { string } = table.clone(purchases)
	table.insert(recent, id)
	if #recent > SaveStore.MAX_PURCHASES then
		archive = table.clone(archive)
		while #recent > SaveStore.MAX_PURCHASES do
			local oldest = table.remove(recent, 1)
			if type(oldest) ~= "string" then
				return nil, "invalid"
			end
			archive[oldest] = true
		end
	end
	local history = { Purchases = recent, PurchaseArchive = archive }
	if #HttpService:JSONEncode(history) > HISTORY_BUDGET then
		return nil, "full"
	end
	return history, nil
end

-- Вызывается только внутри UpdateAsync лобби. Повторный вызов с тем же id не продлевает буст.
function ShopDelivery.applyBoost(data: { [string]: any }, id: string, minutes: number, now: number): string
	local history, reason = ShopDelivery.record(data :: History, id)
	if not history then
		return reason or "invalid"
	end
	if SaveStore.locked(data.Session, nil, now) then
		return "locked"
	end
	-- Устаревший владелец не должен впоследствии затереть покупку своим снимком.
	data.Session = nil
	data.BoostUntil = math.max(now, tonumber(data.BoostUntil) or 0) + minutes * 60
	data.Purchases = history.Purchases
	data.PurchaseArchive = history.PurchaseArchive
	return "granted"
end

local function checkPass(player: Player, id: number, key: string)
	for attempt = 1, 3 do
		if player.Parent ~= Players or Shop.hasPass(player, key) then
			return
		end
		local ok, owns = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, id)
		if ok then
			if owns and player.Parent == Players then
				player:SetAttribute("Pass_" .. key, true)
			end
			return
		end
		if attempt < 3 then
			task.wait(2 * attempt)
		else
			warn("[Shop] проверка пасса не удалась", key, owns)
		end
	end
end

function ShopDelivery.startPasses(onJoin: ((Player) -> ())?)
	local function checkPasses(player: Player)
		if onJoin then
			onJoin(player)
		end
		for _, pass in Shop.Passes do
			if pass.Id ~= 0 then
				task.spawn(checkPass, player, pass.Id, pass.Key)
			end
		end
	end

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		local pass = Shop.passById(passId)
		if purchased and pass and player.Parent == Players then
			player:SetAttribute("Pass_" .. pass.Key, true)
			Analytics.custom(player, "BuyPass_" .. pass.Key)
		end
	end)
	Players.PlayerAdded:Connect(checkPasses)
	for _, player in Players:GetPlayers() do
		checkPasses(player)
	end
end

-- Только после записи нового чека. Идентификатор покупки остаётся на сервере.
function ShopDelivery.confirm(player: Player, key: string)
	if player.Parent == Players then
		player:SetAttribute(Shop.deliveryAttribute(key), Shop.deliveryCount(player, key) + 1)
		Analytics.custom(player, "BuyProduct_" .. key)
	end
end

return ShopDelivery
