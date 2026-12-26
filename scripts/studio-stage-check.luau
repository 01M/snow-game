--!strict
-- Run in a Studio server. Only the synthetic zones below are mutated.
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsServer(), "Run in a Studio server")
local StageFlow = require(game:GetService("ServerScriptService"):WaitForChild("SnowGame"):WaitForChild("StageFlow"))

local function zone(name: string, stage: number)
	return { config = { Name = name, Stage = stage }, state = if stage == 1 then "active" else "locked" }
end

-- earlyAfter is the number of finished stage-one zones when the porch opens the driveway.
-- driveAfter counts the same zones when the driveway itself finishes.
local cases = 0
local function check(order: { number }, earlyAfter: number?, driveAfter: number)
	local first = { zone("Yard", 1), zone("Veranda", 1), zone("Shed", 1) }
	local drive = zone("Driveway", 2)
	local side, back = zone("SideYard", 3), zone("Backyard", 4)
	-- Scramble storage order to verify that stage numbers determine gate order.
	local zones = { back, first[3], drive, first[1], side, first[2] }
	local paid: { [number]: boolean } = {}
	local function finish(current: typeof(drive), reward: boolean, expectedNext: number?, last: boolean)
		assert(current.state == "active", "A required gate stayed closed")
		current.state = "finished"
		local pay, nextStage, done = StageFlow.after(zones, current)
		assert(pay == reward and nextStage == expectedNext and done == last, current.config.Name .. " transition")
		if pay then
			local stage = current.config.Stage
			assert(not paid[stage], "Duplicate stage reward")
			paid[stage] = true
		end
		for _, z in zones do
			if z.config.Stage == nextStage then
				assert(z.state == "locked", "Reopened a stage")
				z.state = "active"
			end
		end
	end
	for i = 0, 3 do
		assert(StageFlow.early(zones) == (i < 3 and drive.state == "locked"), "Early gate eligibility")
		if i == earlyAfter then
			drive.state = "active"
			assert(not StageFlow.early(zones), "Opened twice")
		end
		if i == driveAfter then
			finish(drive, true, if i == 3 then 3 else nil, false)
		end
		if i < 3 then
			assert(side.state == "locked", "SideYard opened before stage one")
			local nextStage = if i < 2 then nil elseif earlyAfter == nil then 2 elseif driveAfter < 3 then 3 else nil
			finish(first[order[i + 1]], i == 2, nextStage, false)
		end
	end
	finish(side, true, 4, false)
	finish(back, true, nil, true)
	assert(paid[1] and paid[2] and paid[3] and paid[4], "Lost a stage reward")
	cases += 1
end

for a = 1, 3 do
	for b = 1, 3 do
		if b ~= a then
			local order = { a, b, 6 - a - b }
			check(order, nil, 3)
			for early = 0, 2 do
				for drive = early, 3 do
					check(order, early, drive)
				end
			end
		end
	end
end
assert(cases == 60, "Missing orders")
return "OK: 6 regular and 54 replay orders, each stage paid once, SideYard waits for both"
