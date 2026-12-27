--!strict
-- Run on either Studio server. No prompts, live players, datastore requests or receipt callbacks.
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsServer(), "Use a Studio server")
local services = game:GetService("ServerScriptService"):WaitForChild("Shared")
local Shop = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Shop"))
local Schema = require(services:WaitForChild("SaveSchema"))
local Store = require(services:WaitForChild("SaveStore"))
local Delivery = require(services:WaitForChild("ShopDelivery"))

local hidden: any = Shop.productById(3723261166)
assert(hidden.Key == "CashL" and hidden.Cash == 3600 and hidden.MatchOnly, "Legacy receipt lost")
assert(not Shop.isOffered(hidden, true) and not Shop.isOffered(hidden, false), "CashL for sale")
local house, lobby = {}, {}
for _, product in Shop.Products do
	if Shop.isOffered(product, true) then
		table.insert(house, product.Key)
	end
	if Shop.isOffered(product, false) then
		table.insert(lobby, product.Key)
	end
end
assert(table.concat(house, ",") == "CashS,CashM,Boost,Blizzard" and table.concat(lobby) == "Boost", "Catalogue")

local fake = Instance.new("Folder") :: any
fake:SetAttribute("IapCash", 1400)
fake:SetAttribute("BoostUntil", 1234567890)
fake:SetAttribute(Shop.deliveryAttribute("CashM"), 1)
assert(Shop.deliveryCount(fake, "CashM") == 1 and Shop.deliveryCount(fake, "CashS") == 0, "Wrong pack")
assert(Shop.deliveryCount(fake, "Boost") == 0 and Shop.deliveryCount(fake, "Blizzard") == 0, "Unrelated effect")
fake:Destroy()

local ids: { string } = {}
for index = 1, 50 do
	table.insert(ids, "receipt-" .. index)
end
local old: { [string]: any } = {
	SchemaVersion = 6,
	Crystals = 78,
	Career = { Cut = 64 },
	Purchases = ids,
	MatchSaveId = "before",
}
assert(Schema.upgrade(old) == "ok" and old.SchemaVersion == Schema.CURRENT, "Migration")
assert(old.Crystals == 78 and old.Career.Cut == 64 and old.MatchSaveId == "before", "Progress lost")
assert(#old.Purchases == 50 and next(old.PurchaseArchive) == nil, "History changed")
local history = old :: Delivery.History
local nextHistory = assert(Delivery.record(history, "receipt-51"))
assert(#nextHistory.Purchases == 50 and nextHistory.Purchases[1] == "receipt-2", "Window")
assert(nextHistory.PurchaseArchive["receipt-1"] == true, "Oldest receipt lost")
assert(history.Purchases[1] == "receipt-1" and next(history.PurchaseArchive) == nil, "Previous snapshot changed")
for index = 52, 106 do
	nextHistory = assert(Delivery.record(nextHistory, "receipt-" .. index))
end
for index = 1, 106 do
	local updated, reason = Delivery.record(nextHistory, "receipt-" .. index)
	assert(not updated and reason == "duplicate", "Repeat granted " .. index)
end

local now = 10000
old.Session = { Job = "previous", Time = now - Store.LOCK_TIMEOUT + 1 }
for _ = 1, 6 do
	assert(Store.locked(old.Session, "new", now), "Fresh lock stolen")
end
assert(not Store.locked(old.Session, "previous", now), "Owner cannot retry")
assert(Delivery.applyBoost(old, "boost", 15, now) == "locked", "Lobby wrote under a fresh lock")
assert(old.BoostUntil == nil and old.Session.Job == "previous" and old.Purchases[1] == "receipt-1", "Locked mutation")
assert(not Store.locked(old.Session, "new", now + 1), "Expired lock")
assert(Delivery.applyBoost(old, "boost", 15, now + 1) == "granted", "Boost")
assert(old.Session == nil and old.BoostUntil == now + 901, "Stale owner or wrong duration")
-- Simulate an omitted acknowledgement and a late repeat of a prior match-only receipt.
assert(Delivery.applyBoost(old, "boost", 15, now + 2) == "duplicate", "Retry extended boost")
assert(Delivery.applyBoost(old, "receipt-1", 15, now + 3) == "duplicate", "Archived receipt repeated")
assert(old.BoostUntil == now + 901 and #old.Purchases == 50 and old.PurchaseArchive["receipt-1"], "Replay mutation")
assert(Delivery.applyBoost(old, "another", 15, now + 4) == "granted" and old.BoostUntil == now + 1801, "Stacking")
assert(Schema.upgrade(old) == "ok" and old.PurchaseArchive["receipt-1"], "Archive lost on upgrade")
print("[ReceiptCheck] OK — catalogue, product counters, v6 migration, 106 repeats, lease boundary and boost retry")
