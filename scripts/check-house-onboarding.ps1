# Offline House onboarding checks. Run in PowerShell 7 with -Luau <path to luau.exe>.
# The match clock and players are fixtures. Roblox saves, sales and teleports require separate Studio checks.
param([string]$Luau = 'luau')
$ErrorActionPreference = 'Stop'
$exe = (Get-Command -Name $Luau -CommandType Application -ErrorAction Stop).Source
$root = Split-Path -Parent $PSScriptRoot
$modules = [ordered]@{
    Config     = 'src/house/replicated/SnowGame/Config.luau'
    MatchCache = 'src/house/server/SnowGame/MatchCache.luau'
    Onboarding = 'src/house/server/SnowGame/Onboarding.luau'
    Worker     = 'src/house/server/SnowGame/OnboardingServer.server.luau'
}
# Wrap the checked-out modules verbatim. Only their Roblox dependencies are supplied below.
$source = [Text.StringBuilder]::new("--!strict" + [Environment]::NewLine)
foreach ($module in $modules.GetEnumerator()) {
    [void]$source.AppendLine("local function load$($module.Key)(game, workspace, script, require, os, task)")
    [void]$source.AppendLine([IO.File]::ReadAllText((Join-Path $root $module.Value)))
    [void]$source.AppendLine('end')
}

[void]$source.AppendLine(@'
local config = loadConfig()
local function node(fields)
	fields.FindFirstChild = function(self, key) return self[key] end
	fields.WaitForChild = function(self, key) return assert(self[key], "Missing fixture child " .. key) end
	return fields
end

local function player(id, step)
	local attributes = { OnboardingStep = step }
	return node({
		UserId = id,
		loaded = true,
		tools = {},
		leaderstats = node({ Cash = { Value = 0 }, Backpack = { Value = 0 } }),
		GetAttribute = function(_, key) return attributes[key] end,
		SetAttribute = function(_, key, value) attributes[key] = value end,
	})
end

local function expect(p, step, reward, context)
	assert(p:GetAttribute("OnboardingStep") == step, context .. " (step)")
	assert((p:GetAttribute("TaskCash") or 0) == reward, context .. " (task income)")
	assert(p.leaderstats.Cash.Value == reward, context .. " (balance)")
end

local function match(order)
	local yard = node({})
	for _, name in { "Veranda", "Shed", "Yard" } do
		yard[name] = node({ Score = { Value = 100 }, Total = { Value = 100 }, State = { Value = "finished" } })
	end
	local m = { roster = {}, time = 0, yard = yard, cache = loadMatchCache(), state = "playing" }
	local players = { GetPlayers = function() return m.roster end }
	local services = {
		Players = players,
		ReplicatedStorage = node({ SnowGame = node({ Config = config }) }),
	}
	local world = node({
		SnowYard = yard,
		GetAttribute = function(_, name)
			if name == "MatchState" then return m.state end
			if name == "HouseOrder" then return order or "Full" end
		end,
	})
	local server = node({
		PlayerData = { isLoaded = function(p) return p.loaded end },
		ToolServer = { owns = function(p, id) return p.tools[id] == true end },
	})
	local game = { GetService = function(_, name) return assert(services[name], name) end }
	local script, resolve, clock = { Parent = server }, function(module) return module end, { clock = function() return m.time end }
	m.tasks = loadOnboarding(game, world, script, resolve, clock)
	server.Onboarding = m.tasks
	local worker = coroutine.create(function()
		loadWorker(game, world, script, resolve, clock, { wait = coroutine.yield })
	end)
	function m.poll()
		local ok, delay = coroutine.resume(worker)
		assert(ok, tostring(delay))
		if m.state == "finished" then
			assert(coroutine.status(worker) == "dead", "polling continued after finish")
		else
			assert(delay == 0.25, "unexpected poll delay")
			m.time += delay
		end
	end
	m.poll()
	return m
end

-- Carry only the match allowlist and the persistent step, never the HUD or the original Player object.
local function leave(m, p)
	local fields = {}
	for _, key in m.cache.ATTRIBUTES do
		fields[key] = p:GetAttribute(key)
	end
	assert(fields.OnboardingStep == nil, "match cache must not overwrite the profile step")
	m.cache.store(p.UserId, {
		Cash = p.leaderstats.Cash.Value, Backpack = p.leaderstats.Backpack.Value,
		OwnedTools = {}, ToolUpgrades = {}, Attributes = fields,
	})
	p.loaded = false
end

local function enter(m, previous)
	local p = player(previous.UserId, previous:GetAttribute("OnboardingStep"))
	local snapshot = assert(m.cache.take(p.UserId), "missing match snapshot")
	assert(m.cache.take(p.UserId) == nil, "snapshot must be consumed")
	for key, value in snapshot.Attributes do p:SetAttribute(key, value) end
	p.leaderstats.Cash.Value = snapshot.Cash
	p.leaderstats.Backpack.Value = snapshot.Backpack
	m.tasks.update(p)
	return p
end

for _, case in {
	{ name = "Collect", stat = "SnowCollected", step = 0, reward = 2 },
	{ name = "Sell", stat = "SnowSold", step = 1, reward = 1 },
} do
	local m = match()
	local direct = player(10, case.step)
	m.roster = { direct }
	m.poll()
	direct:SetAttribute(case.stat, 3)
	m.poll()
	leave(m, direct)
	direct = enter(m, direct)
	assert(direct:GetAttribute("OnboardingProgress") == 3, case.name .. " direct 3/5")
	m.roster = { direct }
	direct:SetAttribute(case.stat, 5)
	m.poll()
	m.poll()
	expect(direct, case.step + 1, case.reward, case.name .. " direct +2 on worker")
	leave(m, direct)
	direct = enter(m, direct)
	expect(direct, case.step + 1, case.reward, case.name .. " rejoin after payout")
	local a, b = player(11, case.step), player(12, case.step)
	m.tasks.update(a)
	m.tasks.update(b)
	a:SetAttribute(case.stat, 3)
	b:SetAttribute(case.stat, 1)
	m.tasks.update(a)
	m.tasks.update(b)
	assert(a:GetAttribute("OnboardingProgress") == 3 and a:GetAttribute("OnboardingGoal") == 5, case.name)
	leave(m, a)
	leave(m, b)
	b = enter(m, b)
	a = enter(m, a)
	assert(a:GetAttribute("OnboardingProgress") == 3, case.name .. " lost 3/5")
	assert(b:GetAttribute("OnboardingProgress") == 1, case.name .. " leaked between players")
	-- One more portion between polls must be recovered from the counter and its base.
	a:SetAttribute(case.stat, 4)
	leave(m, a)
	a = enter(m, a)
	assert(a:GetAttribute("OnboardingProgress") == 4, case.name .. " lost unpolled portion")
	expect(a, case.step, 0, case.name .. " paid early")
	a:SetAttribute(case.stat, 5)
	-- Disconnect before the poll that would have awarded the step.
	leave(m, a)
	a = enter(m, a)
	expect(a, case.step + 1, case.reward, case.name .. " fifth portion during disconnect")
	leave(m, a)
	a = enter(m, a)
	expect(a, case.step + 1, case.reward, case.name .. " rejoin at completion")
	expect(b, case.step, 0, case.name .. " paid the other player")

	local control = player(13, case.step)
	m.tasks.update(control)
	control:SetAttribute(case.stat, 5)
	m.tasks.update(control)
	expect(control, case.step + 1, case.reward, case.name .. " uninterrupted")

	leave(m, b)
	m.cache.clear()
	assert(m.cache.take(b.UserId) == nil, "finish retained old snapshot")
	leave(m, b)
	assert(m.cache.take(b.UserId) == nil, "late disconnect reopened a closed match")
	local replay = match()
	local fresh = player(b.UserId, b:GetAttribute("OnboardingStep"))
	replay.tasks.update(fresh)
	assert(fresh:GetAttribute("OnboardingProgress") == 0, case.name .. " carried to replay")
	expect(fresh, case.step, 0, case.name .. " replay")
	print(case.name .. " controls, separate users, two rejoins, replay OK")
end

do
	local m = match()
	local p = player(21, 0)
	p.loaded = false
	p:SetAttribute("SnowCollected", 5)
	p:SetAttribute("SnowSold", 9)
	m.tasks.update(p)
	expect(p, 0, 0, "unloaded player")
	p.loaded = true
	m.tasks.update(p)
	expect(p, 1, 2, "collection before first poll")
	assert(p:GetAttribute("OnboardingProgress") == 0, "old sales counted for Sell")
	p:SetAttribute("SnowSold", 12)
	m.tasks.update(p)
	leave(m, p)
	p = enter(m, p)
	assert(p:GetAttribute("OnboardingProgress") == 3, "nonzero Sell baseline lost")
	p:SetAttribute("SnowSold", 14)
	leave(m, p)
	p = enter(m, p)
	expect(p, 2, 3, "unpolled sale on a nonzero baseline")
	leave(m, p)
	p = enter(m, p)
	expect(p, 2, 3, "five new sales")
	print("Collect to Sell with previous sales OK")
end

do
	local m = match()
	local p = player(22, 2)
	p.tools.Shovel = true
	p:SetAttribute("BackpackUpgradeLevel", 1)
	local stats = p.leaderstats
	p.leaderstats = nil
	m.tasks.update(p)
	p.leaderstats = stats
	expect(p, 2, 0, "reward before leaderstats are ready")
	m.tasks.update(p)
	expect(p, 7, 51, "completed conditions in one poll")
	m.time = 0.25
	m.roster = { p }
	m.tasks.finish()
	expect(p, 7, 51, "finish paid completed steps twice")
	local replay = match()
	local fresh = player(p.UserId, p:GetAttribute("OnboardingStep"))
	replay.tasks.update(fresh)
	expect(fresh, 7, 0, "replay must retain steps without match income")
	print("Ready tasks, missing leaderstats and completed replay OK")
end

do
	local m = match()
	local a, b, c = player(31, 2), player(32, 2), player(33, 2)
	local blocked, partial, pending = player(34, 2), player(35, 3), player(36, 3)
	m.roster = { a, b, c, blocked, partial, pending }
	pending.loaded = false
	for _, p in { a, b, c, blocked, pending } do
		p:SetAttribute("BackpackUpgradeLevel", 1)
	end
	-- The shovel is bought one server tick before the end. ClearVeranda is still pending.
	m.yard.Veranda.State.Value = "active"
	for _, p in { a, b, c } do
		p.tools.Shovel = true
	end
	m.roster = { a, b, c }
	m.poll()
	for _, p in m.roster do
		expect(p, 3, 2, "100% score without zone completion")
	end
	m.roster = { a, b, c, blocked, partial, pending }
	m.yard.Veranda.State.Value = "finished"
	m.tasks.finish()
	for _, p in { a, b, c } do expect(p, 7, 2 + 49, "settlement before exit") end
	expect(blocked, 2, 0, "missing shovel")
	expect(partial, 4, 8, "missing backpack")
	expect(pending, 3, 0, "unloaded at finish")
	a.loaded = false
	blocked.tools.Shovel = true
	partial:SetAttribute("BackpackUpgradeLevel", 1)
	pending.loaded = true
	-- A checkpoint can run before the finished signal. No more inputs should count here.
	for _, p in m.roster do m.tasks.update(p) end
	m.tasks.finish()
	expect(blocked, 2, 0, "late shovel during final write")
	expect(partial, 4, 8, "late upgrade during final write")
	expect(pending, 3, 0, "late join during final write")
	m.state = "finished"
	m.poll()
	for tick = 1, 48 do
		m.time += 0.25
		for _, p in m.roster do m.tasks.update(p) end
		if tick == 12 then b.loaded = false end
	end
	c.loaded = false
	for _, p in { a, b, c } do expect(p, 7, 51, "immediate, +3 s or +12 s exit") end
	expect(blocked, 2, 0, "late tool")
	expect(partial, 4, 8, "late backpack")
	expect(pending, 3, 0, "late profile")
	print("Full settlement, exit timing and incomplete conditions OK")
end

do
	local m = match("Departure")
	m.yard.Yard.State.Value = "active"
	m.yard.Shed.State.Value = "active"
	local a, b = player(41, 3), player(42, 1)
	a:SetAttribute("BackpackUpgradeLevel", 1)
	b:SetAttribute("SnowSold", 3)
	m.roster = { a, b }
	m.tasks.finish()
	expect(a, 5, 14, "short order must not credit uncleared zones")
	m.state = "finished"
	b:SetAttribute("MatchEndSold", 15)
	m.tasks.update(b)
	assert(b:GetAttribute("OnboardingProgress") == 3, "end sale must not complete Sell")
	expect(b, 1, 0, "automatic sale")
	local late = match()
	late.state = "finished"
	local p = player(43, 0)
	p:SetAttribute("SnowCollected", 5)
	late.tasks.update(p)
	expect(p, 0, 0, "poll after game over")
	print("Short order, automatic sale and post-finish poll OK")
end
'@)

$path = Join-Path ([IO.Path]::GetTempPath()) ("house-onboarding-" + [guid]::NewGuid().ToString('N') + '.luau')
try {
    [IO.File]::WriteAllText($path, $source.ToString(), [Text.UTF8Encoding]::new($false))
    & $exe $path
    if ($LASTEXITCODE -ne 0) { throw "House onboarding checks failed ($LASTEXITCODE)" }
} finally {
    if (Test-Path -LiteralPath $path -PathType Leaf) { Remove-Item -LiteralPath $path }
}
