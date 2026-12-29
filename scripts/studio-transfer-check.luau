--!strict
-- Synthetic members only. No real players, saves, reservations or teleports.
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsServer(), "Use a House Studio server")
local gameScripts = game:GetService("ServerScriptService"):WaitForChild("SnowGame")
local CrewReplay = require(gameScripts:WaitForChild("CrewReplay"))

local function loadProfile(member: Instance)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	stats.Parent = member
end

type Target = { order: string }
local replay: Target = { order = "Departure" }
local lobby: Target = { order = "Lobby" }
local first = Instance.new("Folder")
local late = Instance.new("Folder")
local gone = Instance.new("Folder")
local sent: { Target } = {}
local extras = 0
local function unexpected()
	extras += 1
end

loadProfile(first)
local pending = assert(CrewReplay.prepare(late, nil, replay, function(request: { read Target: Target })
	table.insert(sent, request.Target)
end))
local canceled = assert(CrewReplay.prepare(gone, nil, lobby, unexpected))
assert(pending.Pending and canceled.Pending, "Hold only unready profiles")
assert(not CrewReplay.prepare(late, pending, replay, unexpected), "Reject a second send while waiting")
assert(not CrewReplay.prepare(late, pending, lobby, unexpected), "No destination change")
local immediate = assert(CrewReplay.prepare(first, nil, replay, unexpected))
assert(not immediate.Pending and immediate.Target == replay and immediate.Saving, "Ready voter can leave immediately")
assert(not CrewReplay.prepare(first, immediate, replay, unexpected), "Reject in-flight duplicates")

local unrelated = Instance.new("Folder")
unrelated.Parent = late
CrewReplay.cancelPending(canceled)
loadProfile(gone)
task.wait()
assert(#sent == 0 and not canceled.Pending, "Leave cancels transfer, unrelated children ignored")

loadProfile(late)
loadProfile(late)
task.wait()
assert(#sent == 1 and sent[1] == immediate.Target and not pending.Pending, "One late send to the original reservation")
assert(not CrewReplay.prepare(late, pending, replay, unexpected), "Deferred send still in flight")
pending.Saving = false
assert(not CrewReplay.prepare(late, pending, lobby, unexpected), "Failed save still locks the route")
local retry = assert(CrewReplay.prepare(late, pending, replay, unexpected))
assert(not retry.Pending and retry.Target == immediate.Target and retry.Saving, "Retry rejoins original replay")
assert(extras == 0, "No callback on cancellation or immediate transfer")
first:Destroy()
late:Destroy()
gone:Destroy()
return "OK: immediate solo, late same destination, cancellation, duplicate suppression and retry"
