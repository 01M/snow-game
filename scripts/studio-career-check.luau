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
	assert(status == "ok" and from == version and save.SchemaVersion == Schema.CURRENT, "Career migration failed")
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
-- A v5 player can finish an old goal, but a paid v5 day stays paid on both paths.
for _, sold in { 59, 60 } do
	local old: { [string]: any } = {
		SchemaVersion = 5,
		Career = { Day = 21001, DayCut = 90, DaySold = sold, Tasks = 2, Cut = 1234 },
	}
	assert(Schema.upgrade(old) == "ok" and old.SchemaVersion == Schema.CURRENT, "Migration from v5")
	assert(old.Career.Assisted == 0 and old.Career.DayAlt == 0, "Missing new counters")
	local state = Career.clean(old.Career)
	assert(state.Cut == 1234 and state.Sold == 0 and state.Tasks == 2, "Legacy counters")
	assert(Career.view(state, midnight).today.done == (sold == 60), "Legacy status")
	assert(Career.add(state, "Sold", 1, midnight) == (sold == 59), "Legacy progress")
	assert(not Career.add(state, "Assisted", 12, midnight) and state.Assisted == 12, "Legacy replay")
end

local team = Career.clean(nil)
assert(Career.add(team, "Route", 1, midnight - 1), "Team route")
assert(not Career.add(team, "Cut", 150, midnight - 1) and team.Tasks == 1, "Route paid twice")
assert(not Career.add(team, "Assisted", 9, midnight), "Partial assist")
assert(not Career.add(team, "Weather", 5, midnight), "Wrong day")
local partial = Career.view(team, midnight)
assert(
	partial.today.altKind == "Assisted" and partial.today.alt == 9 and partial.today.share == 0.75,
	"Assist progress"
)
assert(partial.tomorrow.altKind == "Weather" and partial.tomorrow.alt == 0, "Tomorrow")
team = Career.clean(table.clone(team))
assert(Career.add(team, "Assisted", 3, midnight) and team.Tasks == 2, "Assist lost after reload")
assert(not Career.add(team, "Assisted", 20, midnight) and team.Assisted == 32, "Lifetime assistance")
assert(not Career.add(team, "Weather", 4, midnight + 86400), "Weather needed five")
assert(not Career.add(team, "Route", 1, midnight - 1) and team.DayAlt == 4, "Stale UTC event")
assert(Career.add(team, "Weather", 1, midnight + 86400), "Weather completion")
team = Career.clean(table.clone(team))
assert(not Career.add(team, "Sold", 120, midnight + 86400) and team.Tasks == 3, "Sold after weather")
local totals = Career.view(team, midnight + 86400)
assert(totals.xp == 150 + 32 + 3 * 150 and totals.today.done and totals.today.share == 1, "Assist XP or daily")
assert(team.Cut == 150 and totals.badges[1].value == 150, "Assist changed cut badge")
assert(Career.view(team, midnight + 2 * 86400).today.alt == 0, "Expired progress")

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
return "OK: migrations 0/4/5, future refusal, UTC, both daily paths, assist XP, snapshots, collection, 18 tiers"
