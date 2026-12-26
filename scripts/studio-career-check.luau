--!strict
-- Run on either Studio server. All profiles, timestamps and attributes belong to these fixtures.
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsServer(), "Use a Studio server")
local Career = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Career"))
local Schema = require(game:GetService("ServerScriptService"):WaitForChild("Shared"):WaitForChild("SaveSchema"))

for _, version in { 0, 4 } do
	local save: { [string]: any } = {
		Crystals = 315,
		Collection = { "Keys", "Mitten" },
		Daily = { First = 21000, Claimed = { 1, 3 }, Total = 2 },
		Stats = { Boots = 3 },
		MatchSaveId = "previous",
		Purchases = { "receipt" },
	}
	if version > 0 then
		save.SchemaVersion = version
	end
	local status, from = Schema.upgrade(save)
	assert(status == "ok" and from == version and save.SchemaVersion == 5, "Career migration failed")
	assert(save.Career.Cut == 0 and save.Career.Tasks == 0, "Expected clean career")
	assert(save.Crystals == 315 and save.Collection[2] == "Mitten" and save.Stats.Boots == 3, "Old progress lost")
	assert(save.Daily.Total == 2 and save.Daily.Claimed[2] == 3, "Daily gifts changed")
	assert(save.Purchases[1] == "receipt" and save.MatchSaveId == "previous", "Save markers lost")
	save.Career.Cut = 70
	assert(Schema.upgrade(save) == "ok" and save.Career.Cut == 70, "Migration reset career")
end
local future: { [string]: any } = { SchemaVersion = 999 }
assert(
	Schema.upgrade(future) == "newer" and future.SchemaVersion == 999 and future.Career == nil,
	"Future save modified"
)
local invalid = Career.clean({ Cut = -3, Sold = math.huge, DaySold = 0 / 0, DayCut = "invalid", Finishes = 3.8 })
assert(
	invalid.Cut == 0 and invalid.Sold == 0 and invalid.DayCut == 0 and invalid.DaySold == 0 and invalid.Finishes == 3,
	"Invalid counters"
)

local midnight = 21001 * 86400 -- Cut → Both → Sold
local profile = Career.clean(nil)
assert(Career.add(profile, "Cut", 150, midnight - 1), "Missed last second of Cut day")
local nextDay = Career.view(profile, midnight)
assert(
	nextDay.today.kind == "Both" and nextDay.today.share == 0 and nextDay.tomorrow.kind == "Sold",
	"Wrong UTC rollover"
)
assert(not Career.add(profile, "Cut", 90, midnight), "Both needs two actions")
assert(not Career.add(profile, "Sold", 59, midnight + 1), "Credit before delivery")
local saved = table.clone(profile)
local resumed = Career.clean(saved)
assert(Career.add(resumed, "Sold", 1, midnight + 2), "Partial daily lost across load")
assert(saved.DaySold == 59 and saved.Tasks == 1, "In-flight snapshot was changed")
local again = Career.clean(table.clone(resumed))
assert(not Career.add(again, "Cut", 5, midnight + 3) and again.Tasks == 2, "Duplicate daily on rejoin")
assert(Career.add(again, "Sold", 120, midnight + 86400), "Sold day not credited")
assert(not Career.add(again, "Sold", 1, midnight + 86401), "Daily paid twice")
assert(not Career.add(again, "Finishes", 1, midnight + 86402), "Finish paid another daily")
assert(
	again.Cut == 245 and again.Sold == 181 and again.Finishes == 1 and again.Tasks == 3,
	"Incorrect lifetime counters"
)

-- Only GetAttribute/SetAttribute are used here. Keep every change off real players.
local fixture = Instance.new("Folder")
local surrogate = fixture :: any
assert(Career.read(surrogate) == nil, "Missing profile should be loading")
fixture:SetAttribute("Collection", "Mitten,Unknown,Keys,Mitten")
Career.publish(surrogate, again)
local loaded = assert(Career.read(surrogate), "Snapshot did not round trip")
local v = Career.view(loaded, midnight + 86402)
assert(loaded.Finds == 2 and v.xp == 245 + 300 + 3 * 150 + 2 * 50, "Duplicate or unknown finds counted")
fixture:Destroy()

local before = Career.view(Career.clean({ Cut = 199 }), midnight)
local after = Career.view(Career.clean({ Cut = 200 }), midnight)
assert(before.level == 1 and before.into == 199 and before.needed == 200, "Early level")
assert(after.level == 2 and after.into == 0 and after.needed == 600, "XP boundary")
for tier, cut in { 100, 2500, 10000 } do
	local badge = Career.view(Career.clean({ Cut = cut }), midnight).badges[1]
	assert(badge.id == "Cut" and badge.tier == tier, "Wrong cut badge tier")
end
local full = Career.clean({ Cut = 39200, Sold = 8000, Finishes = 20, Tasks = 7 })
full.Finds = 9
local max = Career.view(full, midnight)
assert(#max.badges == 6 and max.earned == 18, "Expected all 18 tiers")
for _, item in max.badges do
	assert(item.tier == 3 and item.share == 1, "Mastered badge must have full progress")
end
return "OK: migrations 0/4, future refusal, UTC, snapshots, one daily, XP, collection, 18 tiers"
