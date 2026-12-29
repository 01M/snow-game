--!strict
-- Installed temporarily by the release check. No test remotes in a published place.
local Players = game:GetService("Players")
local tests = game:GetService("StudioTestService")
local rs = game:GetService("ReplicatedStorage")
if not game:GetService("RunService"):IsStudio() or workspace:GetAttribute("TestSave") ~= true then
	return
end
local okArgs, args = pcall(function()
	return tests:GetTestArgs()
end)
if not okArgs or type(args) ~= "table" or args.scenario ~= "SCS-crew" then
	return
end
local stage = "boot"
local function untilTrue(label: string, seconds: number, check: () -> boolean)
	stage = label
	local untilTime = os.clock() + seconds
	repeat
		if check() then
			return
		end
		task.wait(0.1)
	until os.clock() > untilTime
	error("timeout at " .. label)
end

local function run()
	local store = require(game.ServerScriptService.Shared.SaveStore)
	assert(store.TEST_SAVE, "TestSave is required")
	local channel = Instance.new("RemoteEvent")
	channel.Name = "CrewCheck"
	local reports: { [Player]: string } = {}
	channel.OnServerEvent:Connect(function(p, result)
		reports[p] = tostring(result)
	end)
	channel:SetAttribute("Count", args.count)
	channel.Parent = rs
	local function ready()
		if #Players:GetPlayers() ~= args.count then
			return false
		end
		for _, p in Players:GetPlayers() do
			if reports[p] ~= "ready" or not p.Character or not p.Character.PrimaryPart then
				return false
			end
			if args.place == "house" then
				if not p:FindFirstChild("leaderstats") then
					return false
				end
			elseif p:GetAttribute("Crystals") == nil then
				return false
			end
		end
		return true
	end
	untilTrue("profiles and clients", 55, ready)
	local team = Players:GetPlayers()
	local function send(p: Player, command: string, option: number?)
		reports[p] = nil
		channel:FireClient(p, command, option)
	end
	local function all(label: string, condition: (Player) -> boolean, seconds: number?)
		untilTrue(label, seconds or 12, function()
			for _, p in team do
				if not condition(p) then
					return false
				end
			end
			return true
		end)
	end
	if args.place == "lobby" then
		local pad = (workspace :: any).Blockout.QueuePads.Queue3.Pad
		local function board(i: number)
			local pos = pad.CFrame * CFrame.new((i % 2 - 0.5) * 4, 3, if i <= 2 then 2 else -2)
			local character = assert(team[i].Character, "character")
			character:PivotTo(pos)
		end
		board(1)
		untilTrue("owner", 6, function()
			return reports[team[1]] == "owner"
		end)
		send(team[1], "order")
		untilTrue("departure", 6, function()
			return reports[team[1]] == "ordered"
		end)
		for i = 2, #team do
			board(i)
			task.wait(0.38)
		end
		all("board", function(p)
			return reports[p] == "aboard"
		end)
		send(team[1], "confirm")
		all("countdown", function(p)
			return reports[p] == "starting"
		end)
		task.wait(6.6)
		send(team[1], "disconnect")
		untilTrue("disconnect", 5, function()
			return team[1].Parent ~= Players
		end)
		table.remove(team, 1)
		untilTrue("succession", 4, function()
			return reports[team[1]] == "succeeded"
		end)
		all("test trip", function(p)
			return reports[p] == "TestSave"
		end, 15)
		return "Lobby: Departure, owner left, successor, TestSave x" .. #team
	end
	for i, p in team do
		send(p, "dig", i)
	end
	local minimum = require(rs.Shared.Crystals).Match.MinWork
	all("cut", function(p)
		return reports[p] == "dug" and (tonumber(p:GetAttribute("SnowCut")) or 0) > 0
	end, 38)
	local cuts = {}
	for i, p in team do
		local cut = tonumber(p:GetAttribute("SnowCut")) or 0
		table.insert(cuts, cut)
		assert((cut >= minimum) == (i ~= 4), "cut " .. i .. "=" .. cut)
	end
	for _, zone in { "Yard", "Veranda", "Shed", "Driveway", "SideYard", "Backyard" } do
		workspace:SetAttribute("DebugFinishZone", zone)
		task.wait(0.45)
	end
	assert(workspace:GetAttribute("MatchState") == "finished", "zones")
	team[1]:SetAttribute("DebugMatchSaveFailure", "AfterFinal")
	for i, p in team do
		send(p, if i == 1 and #team > 2 then "lobby" else "again")
	end
	all("votes", function(p)
		return p:GetAttribute("EndChoice") ~= nil
	end)
	all("save", function(p)
		return p:GetAttribute("MatchSaveStatus") == "Saved"
	end, 32)
	assert(team[1]:GetAttribute("DebugMatchSaveFailure") == nil, "missing recovery")
	stage = "verify stored finishes"
	local options = Instance.new("DataStoreGetOptions")
	options.UseCache = false
	for i, p in team do
		local key = store.key(p)
		assert(key:sub(1, 5) == "test_", "unsafe slot")
		local data = store.store:GetAsync(key, options)
		assert(data and not data.Session and data.MatchSaveId, "missing receipt or lock")
		assert(data.Career.Cut == cuts[i] and data.Career.Finishes == (if i == 4 then 0 else 1), "career totals")
	end
	return "House: cuts "
		.. table.concat(cuts, ", ")
		.. ", recovered lost reply, correct rewards and no lock x"
		.. #team
end

task.delay(160, function()
	tests:EndTest("watchdog: " .. stage)
end)
local ok, result = pcall(run)
tests:EndTest((if ok then "PASS " else "FAIL " .. stage .. " ") .. tostring(result))
