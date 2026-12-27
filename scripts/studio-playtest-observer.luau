--!strict
-- Run before playing in a solo Studio TestSave match. The Client pass records named finds.
local CLIENT_LOG_TAG = ""

local players = game:GetService("Players")
local rs = game:GetService("RunService")
local hs = game:GetService("HttpService")
local replicated = game:GetService("ReplicatedStorage")
assert(rs:IsStudio() and workspace:GetAttribute("TestSave") == true, "Use a Studio TestSave session")
local snowGame = replicated:WaitForChild("SnowGame")
if rs:IsClient() then
	assert(CLIENT_LOG_TAG ~= "", "Set CLIENT_LOG_TAG to the server observer tag")
	local findEvent = snowGame:WaitForChild("Remotes"):WaitForChild("FindEvent") :: RemoteEvent
	findEvent.OnClientEvent:Connect(function(kind: string, item: string?, amount: number, crystals: number?)
		if kind == "Ice" or kind == "Gold" or kind == "New" or kind == "Duplicate" or kind == "SetDone" then
			print(CLIENT_LOG_TAG .. hs:JSONEncode({
				kind = "findFeedback",
				find = kind,
				item = item,
				amount = amount,
				crystals = crystals,
				serverTime = workspace:GetServerTimeNow(),
			}))
		end
	end)
	print(
		CLIENT_LOG_TAG
			.. hs:JSONEncode({ key = "client", kind = "findObserverReady", serverTime = workspace:GetServerTimeNow() })
	)
	return "Find observer ready"
end
local storage = game:GetService("ServerStorage")
local config = require(snowGame:WaitForChild("Config")) :: any
local zoneConfig = require(snowGame:WaitForChild("ZoneConfig")) :: any
local shop = require(replicated:WaitForChild("Shared"):WaitForChild("Shop")) :: any
assert(#players:GetPlayers() == 1 and workspace:GetAttribute("MatchState") == "playing", "Start a solo match first")
assert(not storage:FindFirstChild("ProgressionPlaytestRead"), "Observer already running")
local p = players:GetPlayers()[1]
local ls = p:WaitForChild("leaderstats")
local bag = ls:WaitForChild("Backpack") :: IntValue
local cash = ls:WaitForChild("Cash") :: IntValue
local yard = workspace:WaitForChild("SnowYard")
type Zone = { name: string, folder: Instance, state: StringValue, score: IntValue, total: IntValue }
local zones: { Zone } = {}
for _, definition in zoneConfig.Zones do
	local folder = yard:WaitForChild(definition.Name)
	table.insert(zones, {
		name = definition.Name,
		folder = folder,
		state = folder:WaitForChild("State") :: StringValue,
		score = folder:WaitForChild("Score") :: IntValue,
		total = folder:WaitForChild("Total") :: IntValue,
	})
end
local function mapProgress(): (number, number, number)
	local score, total = 0, 0
	for _, zone in zones do
		score += zone.score.Value
		total += zone.total.Value
	end
	return score, total, if total > 0 then math.round(10000 * score / total) / 100 else 0
end
local function zoneAt(pos: Vector3?): string?
	if not pos then
		return nil
	end
	local z = zoneConfig.zoneAt(pos.X, pos.Z)
	return z and z.Name
end
local function toolLevels(): { [string]: { [string]: number } }
	return hs:JSONDecode((p:GetAttribute("ToolUpgrades") or "{}") :: string)
end
local front = yard:WaitForChild("Snowmelter"):WaitForChild("SellZone") :: BasePart
local logTag = "[SnowPlaytest:" .. hs:GenerateGUID(false) .. "] "
local function equipped()
	local item = p.Character and p.Character:FindFirstChildOfClass("Tool")
	return item and item:GetAttribute("SnowToolId") or "Hand"
end
local function serverTime()
	return workspace:GetServerTimeNow()
end
local function count(key: string): number
	return (p:GetAttribute(key) or 0) :: number
end
local function round(n: number)
	return math.round(n * 100) / 100
end
local function xyz(v: Vector3)
	return { round(v.X), round(v.Y), round(v.Z) }
end
local function planar(a: Vector3, b: Vector3)
	return Vector2.new(a.X - b.X, a.Z - b.Z).Magnitude
end
local function position()
	local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position else nil
end
local function contains(part: BasePart, pos: Vector3): boolean
	local d = pos - part.Position
	local h = part.Size / 2
	return math.abs(d.X) <= h.X and math.abs(d.Y) <= h.Y and math.abs(d.Z) <= h.Z
end
local function stopAt(pos: Vector3?): string?
	if not pos then
		return nil
	end
	if contains(front, pos) then
		return "front"
	end
	local late = yard:FindFirstChild("LateSnowDrop")
	return if late and late:IsA("BasePart") and contains(late, pos) then "late" else nil
end
local armedAt = serverTime()
type Point = { pos: Vector3?, time: number, studs: number, breaks: number }
type Load = { pos: Vector3, time: number, studs: number, breaks: number, full: boolean }
type Sale = { id: number, station: string, amount: number, cash: number, at: Point, load: Load }
type Empty = { time: number, amount: number, load: Load? }
local events: { [number]: { [string]: any } } = {}
local seq, first = 0, 1
local origin = assert(position())
local lastPoint: Point = { pos = origin, time = armedAt, studs = 0, breaks = 0 }
local activeSince: number? = nil
local saleCount, cycleCount = 0, 0
local lastLoad: Load? = nil
local pending: Sale? = nil
local emptied: Empty? = nil
local function point()
	local now, pos = serverTime(), position()
	local studs, breaks = lastPoint.studs, lastPoint.breaks
	if pos and lastPoint.pos then
		local step = planar(pos, lastPoint.pos)
		if step > math.max(8, 30 * (now - lastPoint.time)) then
			breaks += 1
		elseif step >= 0.03 then
			studs += step
		end
	elseif pos ~= lastPoint.pos then
		breaks += 1
	end
	lastPoint = { pos = pos, time = now, studs = studs, breaks = breaks }
	return lastPoint
end
local function values(): { [string]: any }
	local score, total, percent = mapProgress()
	return {
		snowCut = count("SnowCut"),
		snowSold = count("SnowSold"),
		bag = bag.Value,
		cash = cash.Value,
		crystals = count("Crystals"),
		matchCrystals = count("MatchCrystals"),
		backpackLevel = count("BackpackUpgradeLevel"),
		capacity = count("BackpackCapacity"),
		mapScore = score,
		mapTotal = total,
		mapPercent = percent,
		zone = zoneAt(position()),
		tool = equipped(),
		levels = toolLevels(),
		findCash = count("FindCash"),
		manholeCash = count("ManholeCash"),
		taskCash = count("TaskCash"),
	}
end
local function add(kind: string, at: number, data: { [string]: any }?)
	seq += 1
	local e: { [string]: any } = data or {}
	e.id = seq
	e.kind = kind
	e.t = round(at - armedAt)
	e.serverTime = at
	if activeSince then
		e.activeT = round(at - activeSince)
	end
	events[seq] = e
	-- Studio writes each record to its local log before the server can teleport away.
	print(logTag .. hs:JSONEncode(e))
	if seq - first >= 1800 then
		events[first] = nil
		first += 1
	end
end
local function start(q: Point, reason: string)
	if not activeSince then
		activeSince = q.time
		add("start", q.time, { reason = reason, pos = q.pos and xyz(q.pos), values = values() })
	end
end
local function closeCycle(q: Point, reason: string)
	local s = pending
	pending = nil
	if not s then
		return
	end
	cycleCount += 1
	local clean = q.breaks == s.load.breaks
	add("cycle", q.time, {
		saleId = s.id,
		station = s.station,
		amount = s.amount,
		reason = reason,
		cash = s.cash,
		snowCut = count("SnowCut"),
		departurePos = xyz(s.load.pos),
		fromZone = zoneAt(s.load.pos),
		returnPos = q.pos and xyz(q.pos),
		packWasFull = s.load.full,
		outboundSeconds = round(s.at.time - s.load.time),
		outboundStuds = clean and round(s.at.studs - s.load.studs) or nil,
		returnSeconds = round(q.time - s.at.time),
		returnStuds = clean and round(q.studs - s.at.studs) or nil,
		cycleSeconds = round(q.time - s.load.time),
		cycleStuds = clean and round(q.studs - s.load.studs) or nil,
		pathDiscontinuity = not clean,
	})
end
local function abortCycle(q: Point, reason: string)
	if pending then
		add("cycleIncomplete", q.time, { saleId = pending.id, station = pending.station, reason = reason })
		pending = nil
	end
end
local function tryReturn(q: Point, resumed: boolean)
	if not pending or not q.pos or stopAt(q.pos) then
		return
	end
	if planar(q.pos, pending.load.pos) <= 8 then
		closeCycle(q, "returnedWithin8Studs")
	elseif resumed then
		closeCycle(q, "resumedClearingElsewhere")
	end
end
local current = values()
current.pos = xyz(origin)
current.ownedTools = p:GetAttribute("OwnedTools")
current.onboardingStep = p:GetAttribute("OnboardingStep")
current.matchStart = workspace:GetAttribute("MatchStartTime")
add("baseline", armedAt, current)
for _, zone in zones do
	add(
		"zoneInitial",
		armedAt,
		{ zone = zone.name, state = zone.state.Value, score = zone.score.Value, total = zone.total.Value }
	)
end

local function purchase(sku: string, price: number?, level: number?)
	local data = values()
	data.sku = sku
	data.price = price
	data.level = level
	add("purchase", serverTime(), data)
end

local knownTools: { [string]: boolean } = {}
for id in string.gmatch((p:GetAttribute("OwnedTools") or "") :: string, "[^,]+") do
	knownTools[id] = true
end
p:GetAttributeChangedSignal("OwnedTools"):Connect(function()
	local currentTools: { [string]: boolean } = {}
	for id in string.gmatch((p:GetAttribute("OwnedTools") or "") :: string, "[^,]+") do
		currentTools[id] = true
		local tool = config.getTool(id)
		if not knownTools[id] and tool and tool.Price > 0 then
			purchase("Tool:" .. id, tool.Price)
		end
	end
	knownTools = currentTools
end)
local knownLevels = toolLevels()
p:GetAttributeChangedSignal("ToolUpgrades"):Connect(function()
	local currentLevels = toolLevels()
	for toolId, levels in currentLevels do
		for upgradeId, level in levels do
			local previous = (knownLevels[toolId] or {})[upgradeId] or 0
			if level > previous then
				local upgrade = config.getToolUpgrade(toolId, upgradeId)
				purchase(
					"ToolUpgrade:" .. toolId .. "." .. upgradeId,
					upgrade and config.getToolUpgradePrice(upgrade, previous),
					level
				)
			end
		end
	end
	knownLevels = currentLevels
end)
local backpackLevel = count("BackpackUpgradeLevel")
p:GetAttributeChangedSignal("BackpackUpgradeLevel"):Connect(function()
	local level = count("BackpackUpgradeLevel")
	if level > backpackLevel then
		purchase("Backpack", config.getBackpackUpgrade(backpackLevel), level)
	end
	backpackLevel = level
end)

local previousTool = equipped()
local function observeCharacter(character: Model)
	local function track(item: Instance)
		if p.Character == character and item:IsA("Tool") then
			task.defer(function()
				local tool = equipped()
				if tool ~= previousTool then
					previousTool = tool
					add("equip", serverTime(), values())
				end
			end)
		end
	end
	character.ChildAdded:Connect(track)
	character.ChildRemoved:Connect(track)
end
if p.Character then
	observeCharacter(p.Character)
end
p.CharacterAdded:Connect(observeCharacter)

local incomeSources: { [string]: string } =
	{ FindCash = "find", ManholeCash = "manhole", TaskCash = "onboarding", IapCash = "iap" }
for attribute, source in incomeSources do
	local previous = count(attribute)
	p:GetAttributeChangedSignal(attribute):Connect(function()
		local total = count(attribute)
		if total > previous then
			add(
				"income",
				serverTime(),
				{ source = source, cash = total - previous, total = total, zone = zoneAt(position()) }
			)
		end
		previous = total
	end)
end
local prevBag, prevCash, prevSold, prevCut = bag.Value, cash.Value, count("SnowSold"), count("SnowCut")
bag.Changed:Connect(function(n)
	local q = point()
	if n > prevBag and q.pos then
		start(q, "collection")
		tryReturn(q, true)
		lastLoad = {
			pos = q.pos,
			time = q.time,
			studs = q.studs,
			breaks = q.breaks,
			full = n >= count("BackpackCapacity"),
		}
	elseif n == 0 and prevBag > 0 then
		emptied = { time = q.time, amount = prevBag, load = lastLoad }
		lastLoad = nil
	end
	prevBag = n
end)
cash.Changed:Connect(function(n)
	add("cash", serverTime(), { before = prevCash, after = n, delta = n - prevCash })
	prevCash = n
end)
p:GetAttributeChangedSignal("SnowCut"):Connect(function()
	local n = count("SnowCut")
	if n > prevCut then
		local q = point()
		start(q, "snowCut")
		tryReturn(q, true)
	end
	prevCut = n
end)
p:GetAttributeChangedSignal("SnowSold"):Connect(function()
	local total = count("SnowSold")
	local amount = total - prevSold
	prevSold = total
	if amount <= 0 then
		return
	end
	local q = point()
	local station = stopAt(q.pos)
	local trace = emptied
	local fromBag = trace and trace.amount == amount and q.time - trace.time < 0.5 and bag.Value == 0
	if not station or not trace or not fromBag then
		add("snowSoldOther", q.time, { amount = amount, total = total, station = station, pos = q.pos and xyz(q.pos) })
		return
	end
	emptied = nil
	abortCycle(q, "newSaleBeforeReturn")
	saleCount += 1
	local earned = shop.cashFor(p, amount)
	add("sale", q.time, {
		station = station,
		amount = amount,
		fromZone = trace.load and zoneAt(trace.load.pos),
		soldTotal = total,
		cash = earned,
		wallet = cash.Value,
		pos = q.pos and xyz(q.pos),
		snowCut = count("SnowCut"),
	})
	if trace.load then
		pending = { id = seq, station = station, amount = amount, cash = earned, at = q, load = trace.load }
	else
		add("cycleIncomplete", q.time, { saleId = seq, station = station, reason = "noLoadPoint" })
	end
end)
for _, zone in zones do
	local reached: { [number]: boolean } = {}
	for _, threshold in { 90, 95, 99 } do
		reached[threshold] = zone.score.Value * 100 >= zone.total.Value * threshold
	end
	zone.score.Changed:Connect(function(score)
		for _, threshold in { 90, 95, 99 } do
			if score * 100 >= zone.total.Value * threshold and not reached[threshold] then
				reached[threshold] = true
				add(
					"zoneProgress",
					serverTime(),
					{ zone = zone.name, percent = threshold, score = score, total = zone.total.Value }
				)
			end
		end
	end)
	zone.state.Changed:Connect(function(state)
		local _, _, percent = mapProgress()
		add("zone", serverTime(), {
			zone = zone.name,
			state = state,
			score = zone.score.Value,
			total = zone.total.Value,
			mapPercent = percent,
		})
	end)
	zone.folder:GetAttributeChangedSignal("WaitingForPiles"):Connect(function()
		add(
			"zonePiles",
			serverTime(),
			{ zone = zone.name, waiting = zone.folder:GetAttribute("WaitingForPiles") == true }
		)
	end)
end
workspace:GetAttributeChangedSignal("MatchState"):Connect(function()
	local q = point()
	local state = workspace:GetAttribute("MatchState")
	add("match", q.time, { state = state, values = values(), endBag = emptied and emptied.amount })
	if state ~= "playing" then
		abortCycle(q, "matchEnded")
		task.defer(function()
			local started = workspace:GetAttribute("MatchStartTime") :: number?
			local ended = (workspace:GetAttribute("MatchEndTime") or q.time) :: number
			local data = values()
			data.matchCashEarned = count("MatchCashEarned")
			data.durationSeconds = started and round(ended - started)
			data.activeDurationSeconds = activeSince and round(ended - activeSince)
			add("settlement", serverTime(), data)
		end)
	end
end)
local elapsed, nextSample = 0, armedAt
rs.Heartbeat:Connect(function(dt)
	elapsed += dt
	if elapsed < 0.15 or workspace:GetAttribute("MatchState") ~= "playing" then
		return
	end
	elapsed = 0
	local q = point()
	if not activeSince and q.pos and planar(q.pos, origin) >= 2 then
		start(q, "movement")
	end
	tryReturn(q, false)
	if activeSince and q.time >= nextSample then
		nextSample = q.time + 5
		local s = values()
		s.pos = q.pos and xyz(q.pos)
		s.studs = round(q.studs)
		add("sample", q.time, s)
	end
end)
local reader = Instance.new("BindableFunction")
reader.Name = "ProgressionPlaytestRead"
reader.OnInvoke = function(after, limit)
	if after == "probe" then
		add("probe", serverTime(), {})
		return events[seq]
	end
	local from = math.max(first, (tonumber(after) or 0) + 1)
	local last = math.min(seq, from + math.clamp(tonumber(limit) or 100, 1, 250) - 1)
	local page = {}
	for i = from, last do
		table.insert(page, events[i])
	end
	return {
		events = page,
		total = seq,
		first = first,
		active = activeSince ~= nil,
		sales = saleCount,
		cycles = cycleCount,
		pending = pending and pending.id,
		values = values(),
	}
end
reader.Parent = storage
return logTag .. reader:GetFullName()
