--!strict
-- House Studio server. Pure model with a synthetic crew and clock. No live tools, cash or profile writes.
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsServer(), "Run on the House Studio server")
local storage = game:GetService("ReplicatedStorage")
local server = game:GetService("ServerScriptService"):WaitForChild("SnowGame")
local Trial = require(server:WaitForChild("VacuumTrial"))
local config = require(storage:WaitForChild("SnowGame"):WaitForChild("Config"))
local crystals = require(storage:WaitForChild("Shared"):WaitForChild("Crystals"))
local duration = config.VacuumTrialDuration
local minimum = crystals.Match.MinWork
assert(duration > 0 and minimum > 0, "Invalid trial settings")

local trial = Trial.new(duration, minimum)
local crew = { owned = false, unlocked = false, crew = 2, work = minimum }
local start = 100
assert(not trial.claim(1, start, crew), "Locked SideYard")
crew.unlocked = true
crew.crew = 1
assert(not trial.claim(1, start, crew), "Solo match")
crew.crew = 2
crew.work -= 1
assert(not trial.claim(1, start, crew), "Below contribution threshold")
crew.work += 1
crew.owned = true
assert(not trial.claim(1, start, crew), "Already owns Vacuum")
crew.owned = false
assert(trial.state(1, start, crew) == "ready" and not trial.active(1, start), "Offering must not start a trial")
local deadline = assert(trial.claim(1, start, crew))
assert(deadline == start + duration and not trial.claim(1, start, crew), "Double request")
assert(trial.claim(2, start + 1, crew) == deadline + 1, "Separate clocks")
trial.purchase(2)
crew.owned = true
assert(not trial.state(2, start + 2, crew) and not trial.active(2, start + 2), "Purchase must supersede trial")
crew.owned = false
assert(not trial.claim(2, start + 2, crew), "Reapplying a snapshot must not reissue the tool")
crew.crew = 1
local state, remaining = trial.state(1, deadline - 0.1, crew)
assert(state == "active" and remaining == deadline, "Rejoining or losing a teammate restarted the clock")
assert(trial.active(1, deadline - 0.1) and not trial.active(1, deadline), "Exact expiration")
crew.crew = 4
assert(trial.state(1, deadline, crew) == "done" and not trial.claim(1, deadline + 20, crew), "Repeated after expiry")
assert(Trial.new(duration, minimum).state(1, deadline, crew) == "ready", "New match inherited trial")
return "OK: gate, solo, work, purchase, repeated request, two crew clocks, rejoin, expiry, fresh match"
