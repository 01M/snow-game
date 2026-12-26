--!strict
-- Run in a Studio server. The test uses its own clock, flat snow and isolated scores.
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsServer(), "Use a Studio server")
local Weather = require(game:GetService("ReplicatedStorage"):WaitForChild("SnowGame"):WaitForChild("Weather"))
local Round = require(game:GetService("ServerScriptService"):WaitForChild("SnowGame"):WaitForChild("WeatherRound"))
local snow: { number } = table.create(121 * 191, 1)
local field = { x0 = -60, z0 = -145, nx = 121, nz = 191, res = 1, h = snow }
local score = Instance.new("IntValue")
local zone = {
	state = "active",
	cleared = false,
	config = { Name = "Yard" },
	fields = { field },
	score = score,
	portions = 100,
	portionVolume = 4,
}
local events: { Weather.Event } = {}
local function capture(e: Weather.Event?)
	table.clear(events)
	if e then
		table.insert(events, table.clone(e))
	end
end
local function event(): Weather.Event
	return assert(events[1], "Expected a weather event")
end
local variants: { [string]: boolean } = {}

for seed = 1, 32 do
	local round = Round.new(Random.new(seed), capture)
	zone.config.Name = "Yard"
	score.Value = 0
	round.update({ zone }, 0)
	assert(#events == 0, "No event at spawn")
	score.Value = 40
	round.update({ zone }, 1)
	local front = event()
	local mask = assert(round.target(field, 1), "No valid target")
	assert(not round.target(table.clone(field), 1), "Credit from another field")
	assert(not mask[1] and next(mask), "Empty or out of bounds")
	round.record(mask, 0.6, 2)
	round.record(mask, 0.5, 2)
	round.update({ zone }, 2.5)
	assert(event().count == 1, "Fractional cuts should accumulate")
	round.record(mask, front.goal, front.endsAt)
	round.update({ zone }, front.endsAt)
	round.update({ zone }, 90)
	assert(#events == 0 and round.power(90) == 1, "Timeout, repeats or late reward")

	zone.config.Name = "Driveway"
	round.update({ zone }, 100)
	if #events == 0 then
		zone.config.Name = "SideYard"
		round.update({ zone }, 100)
	end
	local mid = event()
	assert(mid.kind ~= front.kind and mid.zone == zone.config.Name, "Expected the other weather pattern")
	variants[front.kind .. mid.zone] = true
	local points = assert(round.target(field, 101), "Missing second mark")
	round.record(mask, 999, 102)
	round.update({ zone }, 102)
	assert(event().count == 0, "Expired target contributed")
	round.record(points, mid.goal, 103)
	round.record(points, mid.goal, 109)
	assert(round.power(110) == Weather.Power and event().endsAt == 103 + Weather.BoostSeconds, "Power or duration")
	assert(round.power(event().endsAt) == 1, "Boost outlived its deadline")
	round.update({ zone }, 160)
	zone.config.Name = "Backyard"
	round.update({ zone }, 161)
	local seen: { [Vector2]: boolean } = {}
	for k = 1, 3 do
		local e = event()
		local center = Vector2.new(e.x, e.z)
		assert(e.step == k and not seen[center] and e.kind == "Aurora", "Wrong or duplicate step")
		seen[center] = true
		local target = assert(round.target(field, 161 + k), "Missing light")
		round.record(target, 100, 161 + k)
	end
	assert(event().phase == "boost", "No reward for last light")
	round.stop()
	assert(#events == 0 and round.power(166) == 1, "Match end did not reset")
end
local n = 0
for _ in variants do
	n += 1
end
assert(n == 4, "Missing match variant")
zone.config.Name = "Yard"
local empty = Round.new(Random.new(33), capture)
table.clear(snow)
field.h = table.create(121 * 191, 0)
empty.update({ zone }, 0)
assert(#events == 0, "Empty snow should never offer an impossible job")
score:Destroy()
return "OK: 32 rounds, 4 combinations, 96 distinct steps, expired or stale targets, reset, empty field"
