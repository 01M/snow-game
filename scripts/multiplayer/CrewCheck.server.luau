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

-- Server-staged cargo, real players and client acknowledgements. The zone cannot pay a normal reward.
local function handoff(team: { Player }, cuts: { number }, notices: { [Player]: { string } }, checkMarker: () -> ())
	stage = "mixed pile"
	local gameScripts = game.ServerScriptService.SnowGame
	local work = require(gameScripts.ZoneWork)
	local piles = require(gameScripts.PileServer)
	local origin, look = Vector3.new(-11, 0, 15), -Vector3.zAxis
	local function nearby(x: number, z: number): boolean
		return math.abs(x - origin.X) < 30 and math.abs(z - origin.Z) < 30
	end
	assert(not piles.firstIn(nearby), "test area occupied")
	local zone =
		{ config = { Stage = 1 }, portions = 4, work = {} :: { [number]: number }, onContribution = function() end }
	local sources = {}
	work.addSource(sources, zone, team[1].UserId, 2)
	work.addSource(sources, zone, team[2].UserId, 2)
	assert(piles.push(team[1], origin, look, 4, sources), "missing mixed pile")
	piles.release(team[1])
	checkMarker()
	assert(piles.take(team[2], origin, look, 10, 0.5, 0.5) == 0.5, "partial pickup")
	assert(workspace:GetAttribute("TeamAssisted") == 0, "early credit")
	assert(piles.take(team[2], origin, look, 10, 0.5, 3.5) == 3.5 and not piles.firstIn(nearby), "mixed cargo")
	assert(workspace:GetAttribute("TeamAssisted") == 2, "wrong team assistance")
	for i, p in team do
		assert((p:GetAttribute("MatchAssisted") or 0) == (if i == 2 then 2 else 0), "wrong helper")
		assert(p:GetAttribute("SnowCut") == cuts[i], "delivery counted as a second cut")
	end
	untilTrue("handoff notices", 8, function()
		return #notices[team[1]] > 0 and #notices[team[2]] > 0
	end)
end

local function finish(departure: boolean)
	stage = "accelerated finish"
	local yard = workspace:WaitForChild("SnowYard")
	local zones = if departure
		then { "Yard", "Veranda", "Driveway" }
		else { "Yard", "Veranda", "Shed", "Driveway", "SideYard", "Backyard" }
	for _, zone in zones do
		-- DebugFinishZone alone leaves both routes blocked on a short job.
		if departure and zone ~= "Veranda" then
			yard:WaitForChild(zone):SetAttribute("RouteMask", 7)
		end
		workspace:SetAttribute("DebugFinishZone", zone)
		task.wait(0.45)
	end
	assert(workspace:GetAttribute("MatchState") == "finished", "zones")
	assert(not departure or workspace:GetAttribute("OrderStep") == "Sent", "incomplete Departure")
end

-- Observe the real outgoing tickets on the server. TestSave immediately falls back
-- to Lobby, so EndChoice alone cannot distinguish a replay from a direct return.
type Trip = { place: number, ticket: any, reservation: string?, saved: boolean }
local function observe(team: { Player })
	local history: { [Player]: { Trip } } = {}
	for _, p in team do
		history[p] = {}
	end
	local observer = Instance.new("BindableEvent")
	observer.Name = "CrewCheckTrip"
	observer.Event:Connect(function(group, place, ticket, reservation)
		for _, p in group do
			table.insert(history[p], {
				place = place,
				ticket = ticket,
				reservation = reservation,
				saved = p:GetAttribute("MatchSaveStatus") == "Saved",
			})
		end
	end)
	observer.Parent = game:GetService("ServerStorage")
	return history
end

local function verifyTrips(team: { Player }, history: { [Player]: { Trip } }, order: string, votes: number)
	local split = votes < #team
	local first = if not split then 1 elseif #team == 2 then 2 else 3
	untilTrue("TestSave replay and fallback", 5, function()
		for i, p in team do
			if #history[p] < (if split and i == 1 then 1 else 2) then
				return false
			end
		end
		return true
	end)
	local original = history[team[first]][1]
	assert(original.reservation and #original.reservation == 36, "missing reservation")
	for i, p in team do
		local trips = history[p]
		local direct = split and i == 1
		for _, trip in trips do
			assert(trip.saved, "dispatch before save confirmation")
		end
		assert(#trips == (if direct then 1 else 2), "extra or missing dispatch")
		local lobby = trips[#trips]
		assert(
			lobby.place == 91608833946402 and not lobby.reservation and not lobby.ticket.replayId,
			"bad lobby ticket"
		)
		if not direct then
			local replay = trips[1]
			local ticket = replay.ticket
			assert(replay.place == game.PlaceId and replay.reservation == original.reservation, "split reservation")
			assert(ticket.map == "House" and ticket.order == order, "different order")
			assert(ticket.confirmed == votes and ticket.crewSize == #team, "wrong crew")
			assert(ticket.replayId and ticket.replayId == original.ticket.replayId, "different vote")
			local arrival = require(game.ServerScriptService.SnowGame.CrewReplay).read({
				SourceGameId = game.GameId,
				SourcePlaceId = game.PlaceId,
				TeleportData = ticket,
			})
			assert(arrival and arrival.confirmed == votes and arrival.crewSize == #team, "rejected replay ticket")
			assert(ticket.tripId ~= lobby.ticket.tripId, "fallback reused attempt")
			assert(
				(ticket.tripId ~= original.ticket.tripId) == (i == 2 and first ~= 2),
				"only retry travels separately"
			)
		end
	end
end

local function run()
	local store = require(game.ServerScriptService.Shared.SaveStore)
	assert(store.TEST_SAVE, "TestSave is required")
	local channel = Instance.new("RemoteEvent")
	channel.Name = "CrewCheck"
	local reports: { [Player]: string } = {}
	local notices: { [Player]: { string } } = {}
	channel.OnServerEvent:Connect(function(p, result, role)
		if result == "handoff" then
			table.insert(notices[p], tostring(role))
		else
			reports[p] = tostring(result)
		end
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
	local order = if args.departure then "Departure" else "Full"
	assert(workspace:GetAttribute("HouseOrder") == order, "unexpected order")
	for _, p in team do
		assert(p:GetAttribute("Crystals") == 2000, "TestSave seed missing")
	end
	for i, p in team do
		notices[p] = {}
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
	handoff(team, cuts, notices, function()
		send(team[2], "marker")
		untilTrue("visible released pile", 8, function()
			return reports[team[2]] == "marker"
		end)
	end)
	untilTrue("both toasts", 8, function()
		return reports[team[1]] == "source" and reports[team[2]] == "helper"
	end)
	local helper = team[2]
	helper:SetAttribute("DebugRejoin", true)
	untilTrue("restored helper", 4, function()
		return helper:GetAttribute("DebugRejoin") == nil
			and helper:GetAttribute("MatchAssisted") == 2
			and helper:GetAttribute("SnowCut") == cuts[2]
	end)
	assert(workspace:GetAttribute("TeamAssisted") == 2, "team assistance changed on rejoin")
	local before = {}
	for _, p in team do
		before[p] = p:GetAttribute("Crystals")
	end
	finish(args.departure)
	for i, p in team do
		if args.departure then
			assert(
				p:GetAttribute("Crystals") == before[p] + require(rs.Shared.Crystals).Match.Departure,
				"Departure reward"
			)
		end
		assert(
			table.concat(notices[p], ",") == (if i == 1 then "source" elseif i == 2 then "helper" else ""),
			"misdirected or duplicate handoff"
		)
	end
	local trips = observe(team)
	local retry = team[2]
	local split = #team == 4 or args.pair == "split"
	local votes = if split then #team - 1 else #team
	local function checkVote(n: number, eligible: number)
		untilTrue("vote " .. n .. "/" .. eligible, 4, function()
			return workspace:GetAttribute("PlayAgainVotes") == n
				and workspace:GetAttribute("PlayAgainTotal") == eligible
		end)
		assert(workspace:GetAttribute("ReplayOfferedTotal") == #team, "changed original team")
		assert(workspace:GetAttribute("FinalReplayVotes") == nil, "vote closed early")
		local left = tonumber(workspace:GetAttribute("ReturnCountdown")) or 0
		assert(left > 0 and left <= 20, "vote clock")
	end
	checkVote(0, #team)
	send(retry, "again")
	checkVote(1, #team)
	send(team[1], "results")
	untilTrue("team result cards and invitation", 11, function()
		return reports[team[1]] == "results"
	end)
	if args.pair == "disconnect" then
		local remaining = team[1]
		local keys = { store.key(remaining), store.key(retry) }
		send(retry, "disconnect")
		untilTrue("left after yes", 8, function()
			return retry.Parent ~= Players
		end)
		checkVote(0, 1)
		untilTrue("timeout and return", 35, function()
			return workspace:GetAttribute("FinalReplayVotes") == 0
				and remaining:GetAttribute("MatchSaveStatus") == "Saved"
				and #trips[remaining] == 1
		end)
		local back = trips[remaining][1]
		assert(
			back.saved and not back.reservation and not back.ticket.replayId and back.place == 91608833946402,
			"return route"
		)
		assert(workspace:GetAttribute("ReplayOfferedTotal") == 2 and #trips[retry] == 0, "disconnected passenger")
		local fresh = Instance.new("DataStoreGetOptions")
		fresh.UseCache = false
		for i, key in keys do
			assert(key:sub(1, 5) == "test_", "unsafe slot")
			local data = store.store:GetAsync(key, fresh)
			assert(data and not data.Session and data.MatchSaveId, "left with a lock or missing receipt")
			assert(data.Career.Cut == cuts[i] and data.Career.Assisted == (if i == 2 then 2 else 0), "lost work")
			assert(
				data.Career.Departure == 1
					and data.Crystals == before[team[i]] + require(rs.Shared.Crystals).Match.Departure,
				"lost reward"
			)
		end
		return "House Departure: restored helper, voter left, timed out 0/2, only Lobby, no lost work or lock x2"
	end
	task.wait(0.45) -- MatchAction cooldown
	send(retry, "cancel")
	checkVote(0, #team)
	assert(retry:GetAttribute("EndChoice") == nil, "not cancelled")
	team[1]:SetAttribute("DebugMatchSaveFailure", "AfterFinal")
	retry:SetAttribute("DebugMatchSaveFailure", "BeforeFinal")
	if split then
		send(team[1], "lobby")
		checkVote(0, #team - 1)
	end
	task.wait(0.45)
	for i, p in team do
		if i ~= 1 or not split then
			send(p, "again")
		end
	end
	all("votes", function(p)
		return p:GetAttribute("EndChoice") ~= nil
	end)
	untilTrue("vote close", 4, function()
		return workspace:GetAttribute("FinalReplayVotes") == votes and workspace:GetAttribute("ReturnCountdown") == 0
	end)
	untilTrue("blocked final", 32, function()
		return retry:GetAttribute("MatchSaveStatus") == "Failed"
	end)
	send(retry, "lobby")
	untilTrue("client attempted reroute", 4, function()
		return reports[retry] == "sent:lobby"
	end)
	task.wait(0.45)
	assert(retry:GetAttribute("MatchSaveStatus") == "Failed" and retry:GetAttribute("EndChoice") == "again", "rerouted")
	assert(#trips[retry] == 0, "sent before save")
	retry:SetAttribute("DebugMatchSaveFailure", nil)
	send(retry, "retry")
	all("save", function(p)
		return p:GetAttribute("MatchSaveStatus") == "Saved"
	end, 32)
	verifyTrips(team, trips, order, votes)
	assert(
		workspace:GetAttribute("FinalReplayVotes") == votes and workspace:GetAttribute("ReplayOfferedTotal") == #team,
		"fallback changed vote"
	)
	assert(team[1]:GetAttribute("DebugMatchSaveFailure") == nil, "missing recovery")
	stage = "verify stored finishes"
	local options = Instance.new("DataStoreGetOptions")
	options.UseCache = false
	for i, p in team do
		local key = store.key(p)
		assert(key:sub(1, 5) == "test_", "unsafe slot")
		local data = store.store:GetAsync(key, options)
		assert(data and not data.Session and data.MatchSaveId, "missing receipt or lock")
		local earned = if i == 4 then 0 else 1
		assert(data.Crystals == 2000 + (tonumber(p:GetAttribute("MatchCrystals")) or 0), "mismatched final balance")
		assert(data.Career.Cut == cuts[i] and data.Career.Assisted == (if i == 2 then 2 else 0), "career work")
		assert(data.Career.Finishes == (if args.departure then 0 else earned), "Full total")
		assert(data.Career.Departure == (if args.departure then earned else 0), "Departure total")
		assert(data.SchemaVersion == require(game.ServerScriptService.Shared.SaveSchema).CURRENT, "migration")
	end
	return "House "
		.. order
		.. ": cuts "
		.. table.concat(cuts, ", ")
		.. ", mixed pile, votes "
		.. votes
		.. "/"
		.. #team
		.. (if votes > 1 then ", retry in same reservation" else ", solo replay after retry")
		.. ", TestSave fallback, recovered lost reply, correct rewards and no lock x"
		.. #team
end

task.delay(160, function()
	tests:EndTest("watchdog: " .. stage)
end)
local ok, result = pcall(run)
tests:EndTest((if ok then "PASS " else "FAIL " .. stage .. " ") .. tostring(result))
