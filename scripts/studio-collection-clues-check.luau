--!strict
-- House Studio server, TestSave. Synthetic inventories and a detached prize only.
local run = game:GetService("RunService")
assert(
	run:IsStudio() and run:IsRunning() and run:IsServer() and workspace:GetAttribute("TestSave") == true,
	"Run on the House Studio server with TestSave"
)
local code = game:GetService("ServerScriptService")
local server = code:WaitForChild("SnowGame")
local schema = require(code:WaitForChild("Shared"):WaitForChild("SaveSchema"))
local clues = require(server:WaitForChild("CollectionClues"))
local rewards = require(server:WaitForChild("FindServer"))
local rules = require(game:GetService("ReplicatedStorage"):WaitForChild("SnowGame"):WaitForChild("Finds"))

local old: { [string]: any } = {
	SchemaVersion = 7,
	Career = { Cut = 32, Finishes = 3, Assisted = 12, Day = 20000, DayAlt = 7 },
	Collection = { "Clock" },
	Crystals = 59,
	PurchaseArchive = { previous = true },
}
assert(schema.upgrade(old) == "ok" and old.SchemaVersion == schema.CURRENT, "Upgrade from v7")
local career = old.Career
assert(
	career.CollectionDryRuns == 0 and career.Departure == 0 and career.Route == 0 and career.Weather == 0,
	"Missing v8 counters"
)
assert(career.Cut == 32 and career.Finishes == 3 and career.Assisted == 12 and career.DayAlt == 7, "Career lost")
assert(old.Collection[1] == "Clock" and old.Crystals == 59 and old.PurchaseArchive.previous, "Old data lost")
career.CollectionDryRuns = 2
assert(schema.upgrade(old) == "ok" and old.Career.CollectionDryRuns == 2, "Repeated migration")
local newer: { [string]: any } = { SchemaVersion = schema.CURRENT + 1 }
assert(schema.upgrade(newer) == "newer" and newer.Career == nil, "Future profile changed")

local function without(missing: string?): { [string]: boolean }
	local known = {}
	for _, item in rules.Items do
		if not (item :: any).Hidden and item.Id ~= missing then
			known[item.Id] = true
		end
	end
	return known
end

local inventory = without("Trumpet")
assert(clues.afterFinish(0, false, inventory) == 1, "First dry finish")
inventory.Gnome = true
assert(clues.afterFinish(1, false, inventory) == 2, "The hidden item broke the streak")
assert(clues.afterFinish(2, false, inventory) == 2, "Uncollected clue should survive")
assert(clues.afterFinish(2, true, inventory) == 0, "New ordinary item")
assert(clues.afterFinish(2, false, without(nil)) == 0, "Only the gnome remains")
assert(not clues.choose(2, without(nil), {}, 0), "Gnome under snow")

local slots: { clues.Slot } = {
	{ id = "Keys", available = true, replaceable = true, personal = false },
	{ id = "Mitten", available = true, replaceable = true, personal = false },
}
assert(not clues.choose(1, inventory, slots, 0), "Early protection")
local function assign(id: string): string
	local action, index, item = clues.choose(2, without(id), slots, 0.75)
	assert(action and item == id, "Wrong protected item")
	if index then
		local slot = slots[index]
		if action == "existing" then
			assert(slot.id == id, "Switched a promised model")
		else
			assert(slot.replaceable, "Replaced a promised model")
			slot.id = id
		end
		slot.replaceable = false
	else
		table.insert(slots, { id = id, available = true, replaceable = false, personal = true })
	end
	return action
end
assert(assign("Trumpet") == "replace" and assign("Clock") == "replace", "Two shared positions")
assert(assign("Clock") == "existing" and #slots == 2, "Compatible clues should share")
assert(assign("Scarf") == "personal" and assign("Keys") == "personal" and #slots == 4, "Four distinct targets")
assert(assign("Keys") == "existing" and #slots == 4, "Unnecessary extra target")
slots[1].available = false
slots[2].replaceable = true
assert(clues.choose(2, without(slots[1].id), slots, 0) == "personal", "Copied a finished item into a shared slot")

local part = Instance.new("Part")
part:SetAttribute("PrivateClue", true)
part:SetAttribute("Eligible_1", true)
assert(not rewards.reserveLost(part, 2, false), "Other player took personal reward")
assert(not rewards.reserveLost(part, 1, true) and not part:GetAttribute("DuplicatePaid"), "Personal duplicate paid")
assert(rewards.reserveLost(part, 1, false, true) and not rewards.reserveLost(part, 1, false), "Paid twice")
part:Destroy()
return "OK: v7, streak, gnome, shared clues, 4 distinct targets, late join, private reward"
