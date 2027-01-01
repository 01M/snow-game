--!strict
-- Offline only, invoked by check-receipts.ps1. Separate VM services per case, no Roblox session.
type Code = { [string]: (...any) -> any }
local function copy(t: any): any
	if type(t) ~= "table" then
		return t
	end
	local out: any = {}
	for k, v in t do
		out[k] = copy(v)
	end
	return out
end

local function signal(): any
	return {
		Connect = function(self: any, callback: any)
			self.fire = callback
		end,
	}
end

local function instance(name: string): any
	local attrs: any, events: any = {}, {}
	local obj: any = { Name = name }
	function obj:WaitForChild(child: string)
		return instance(child)
	end
	function obj:FindFirstChild(child: string)
		return self[child]
	end
	function obj:GetAttributeChangedSignal(key: string)
		events[key] = events[key] or signal()
		return events[key]
	end
	function obj:GetAttribute(key: string)
		return attrs[key]
	end
	function obj:SetAttribute(key: string, value: any)
		attrs[key] = value
		if events[key] then
			events[key].fire()
		end
	end
	return obj
end

local granted, later = "granted", "deferred"
local function session(code: Code, place: string, profile: any?): any
	local world: any = { now = 100000, drift = 0, before = 0, after = 0, writes = 0, profile = copy(profile or {}) }
	local database: any = {}
	world.attempts = 0
	function database:UpdateAsync(key: string, transform: any)
		assert(key == "u_7", "Unexpected player key")
		world.attempts += 1
		if world.before > 0 then
			world.before -= 1
			error("simulated failure before write")
		end
		local changes = transform(copy(world.profile))
		if changes ~= nil then
			world.profile = copy(changes)
			world.writes += 1
		end
		if world.after > 0 then
			world.after -= 1
			error("simulated lost reply")
		end
		return changes
	end

	local player = instance("User")
	player.UserId, player.DisplayName = 7, "Fixture"
	local players = {
		PlayerAdded = signal(),
		LocalPlayer = player,
		GetPlayers = function()
			return {}
		end,
	}
	function players:GetPlayerByUserId(id: number)
		return if id == 7 and player.Parent == players then player else nil
	end
	player.Parent = players
	local yard = instance("Workspace")
	yard:SetAttribute("MatchState", "playing")
	yard.GetServerTimeNow = function()
		return world.now
	end
	local market: any = {
		PromptGamePassPurchaseFinished = signal(),
		PromptProductPurchaseFinished = signal(),
		GetProductInfoAsync = function()
			return { PriceInRobux = 1 }
		end,
		PromptProductPurchase = function()
			world.prompts = (world.prompts or 0) + 1
		end,
	}
	local run = {
		IsStudio = function()
			return false
		end,
		IsClient = function()
			return world.client == true
		end,
		Heartbeat = signal(),
	}
	local guid = 0
	local services: any = {
		Players = players,
		ReplicatedStorage = instance("ReplicatedStorage"),
		ServerScriptService = instance("ServerScriptService"),
		MarketplaceService = market,
		RunService = run,
		DataStoreService = {
			GetDataStore = function()
				return database
			end,
			GetOrderedDataStore = function()
				return {}
			end,
		},
		HttpService = {
			-- Encoding size is outside this fixture. Studio exercises the real encoder.
			JSONEncode = function()
				return "{}"
			end,
			GenerateGUID = function()
				guid += 1
				return place .. "-" .. guid
			end,
		},
	}
	if place == "House" then
		services.ReplicatedStorage.SnowGame = instance("SnowGame")
	end
	local engine = {
		JobId = place,
		GetService = function(_, name: string)
			return assert(services[name], "Unknown service " .. name)
		end,
	}
	local modules: any = {
		Crystals = {
			cleanStats = function()
				return {}
			end,
			crystalMultiplier = function()
				return 1
			end,
		},
		Config = {},
		Career = {
			clean = function(t: any)
				return t or {}
			end,
		},
		Finds = { Items = {} },
		Analytics = { custom = function() end, crystals = function() end },
		Locale = {
			t = function(key: string, args: any)
				return key .. (if args and args.time then ":" .. args.time else "")
			end,
		},
		Ui = {},
	}
	local enums = {
		ProductPurchaseDecision = { PurchaseGranted = granted, NotProcessedYet = later },
		InfoType = { Product = 1 },
		AnalyticsEconomyTransactionType = { Gameplay = "Gameplay" },
	}
	local tasks = {
		wait = function(n: number)
			world.now += n
			local waiting = world.waiting :: (() -> ())?
			if waiting then
				waiting()
			end
		end,
		spawn = function(fn: any)
			fn()
		end,
		delay = function(seconds: number, fn: any)
			assert(seconds == 15, "Unexpected shop timeout")
			world.timeout = fn
		end,
	}
	local clock = {
		time = function()
			return math.floor(world.now + world.drift)
		end,
		clock = function()
			return world.now
		end,
	}
	local function load(name: string)
		local scriptObject = { Parent = instance(if name == "ShopGui" then "Shop" else "Shared") }
		local function lookup(node: any)
			return assert(modules[node.Name], "Missing module " .. node.Name)
		end
		modules[name] = code[name](engine, yard, scriptObject, lookup, enums, tasks, clock, function() end)
	end
	for _, name in { "SaveStore", "SaveSchema", "Shop", "ShopDelivery" } do
		load(name)
	end
	if place == "House" then
		load("PlayerData")
	end
	load(place)

	world.user, world.yard, world.data = player, yard, modules.PlayerData
	world.products = {}
	for _, item in modules.Shop.Products do
		world.products[item.Key] = item
	end
	function world.load()
		local data = assert(modules.PlayerData.load(player), "Profile load")
		player:SetAttribute("BoostUntil", data.BoostUntil)
		player.leaderstats = instance("leaderstats")
		player.leaderstats.Cash = { Value = 0 }
	end
	function world.receive(key: string, id: string)
		return market.ProcessReceipt({
			PlayerId = 7,
			ProductId = if world.products[key] then world.products[key].Id else -1,
			PurchaseId = id,
		})
	end
	function world.confirmed(key: string)
		return modules.Shop.deliveryCount(player, key)
	end
	function world.shop(key: string?)
		world.client = true
		local open = false
		local entry = { item = world.products[key or "Boost"] }
		modules.View = {
			new = function(_, buy: any)
				world.buy = function()
					buy(entry)
				end
				return {
					entries = { entry },
					window = {
						open = function()
							open = true
						end,
						close = function()
							open = false
						end,
						isOpen = function()
							return open
						end,
					},
					setPreview = function() end,
					render = function() end,
					layout = function() end,
					activeTab = function()
						return "Products"
					end,
					setStatus = function(text: string)
						world.status = text
					end,
				}
			end,
		}
		load("ShopGui")
		world.finish = function()
			market.PromptProductPurchaseFinished.fire(7, entry.item.Id, true)
		end
		world.tick = function()
			run.Heartbeat.fire(1)
		end
		return modules.ShopGui
	end
	return world
end

local function checkHouse(code: Code)
	local m = session(code, "House")
	m.waiting = function()
		m.waiting = nil
		m.load()
	end
	assert(m.receive("Unknown", "bogus") == later and m.writes == 0, "Unknown product")
	assert(m.receive("CashS", "early") == granted, "Receipt before profile ready")
	assert(m.receive("CashS", "early") == granted and m.confirmed("CashS") == 1, "Early repeat")
	local cash = m.user.leaderstats.Cash
	assert(cash.Value == 300, "Cash duplicated")
	m.before = 3
	assert(m.receive("CashM", "retry") == later and m.confirmed("CashM") == 0, "False acknowledgement")
	assert(cash.Value == 1400 and not table.find(m.profile.Purchases, "retry"), "Unconfirmed match effect")
	assert(m.receive("CashM", "retry") == granted and m.confirmed("CashM") == 1, "Retry never confirmed")
	assert(cash.Value == 1400 and m.user:GetAttribute("IapCash") == 1400, "Repeated effect")
	assert(m.receive("CashL", "legacy") == granted and cash.Value == 5000, "Retired product")
	m.yard:SetAttribute("BlizzardOfferClosed", true)
	local now = m.now
	m.after = 1
	assert(m.receive("Blizzard", "snow") == granted and m.confirmed("Blizzard") == 1, "In-flight purchase")
	assert(m.yard:GetAttribute("BlizzardUntil") == now + 600, "Lost reply extended Blizzard")
	assert(m.receive("Blizzard", "snow") == granted and m.confirmed("Blizzard") == 1, "Repeated Blizzard")
	assert(
		m.receive("Blizzard", "snow2") == granted and m.yard:GetAttribute("BlizzardUntil") == now + 1200,
		"Stacked Blizzard"
	)
	m.yard:SetAttribute("MatchState", "finished")
	assert(m.receive("Blizzard", "too-late") == later and m.receive("CashS", "ended") == later, "Grant after match")
	assert(not table.find(m.profile.Purchases, "too-late") and cash.Value == 5000, "Late purchase consumed")
	m.after = 3
	local expiry = math.floor(m.now) + 900
	assert(m.receive("Boost", "boost") == later and m.confirmed("Boost") == 0, "Unconfirmed Boost")
	assert(m.profile.BoostUntil == expiry and m.data.save(m.user, true), "Recovery by final snapshot")
	assert(m.confirmed("Boost") == 1 and not m.profile.Session, "Final acknowledgement")
	local lobby = session(code, "Lobby", m.profile)
	assert(lobby.receive("Boost", "boost") == granted and lobby.writes == 0, "Cross-place repeat")
	assert(lobby.profile.BoostUntil == expiry and lobby.confirmed("Boost") == 0, "Late duplicate changed duration")
end

local function checkCheckpointRetry(code: Code)
	local m = session(code, "House", { Crystals = 2000 })
	m.load()
	local writes, attempts, job = m.writes, m.attempts, m.profile.Session.Job
	local player, data = m.user, m.data
	assert(type(job) == "string" and job ~= "", "Missing House lock")
	assert(data.addCrystals(player, 11, "First") == 11, "First reward")

	-- The store accepted +11. Earn +5 while waiting to confirm that same snapshot.
	local firstId, insertions = "", 0
	m.after = 1
	m.waiting = function()
		m.waiting = nil
		assert(m.after == 0 and m.writes == writes + 1, "Expected one committed write with a lost reply")
		firstId = m.profile.MatchSaveId
		assert(type(firstId) == "string" and firstId ~= "" and m.profile.Session.Job == job, "Checkpoint identity")
		assert(m.profile.Crystals == 2011 and player:GetAttribute("Crystals") == 2011, "Balance before second reward")
		assert(data.addCrystals(player, 5, "Second") == 5, "Second reward")
		insertions += 1
	end
	assert(data.save(player, false), "Checkpoint retry")
	assert(insertions == 1 and m.after == 0, "Missed the reward between attempts")
	assert(m.attempts == attempts + 2, "Expected the original call and one confirmation retry")
	assert(m.writes == writes + 1 and m.profile.Crystals == 2011, "Retry applied the checkpoint twice")
	assert(m.profile.MatchSaveId == firstId and m.profile.Session.Job == job, "Retry replaced the checkpoint")
	assert(player:GetAttribute("Crystals") == 2016 and player:GetAttribute("MatchCrystals") == 16, "Lost live reward")

	assert(data.save(player, true), "Final save after checkpoint retry")
	local finalId = m.profile.MatchSaveId
	assert(type(finalId) == "string" and finalId ~= "" and finalId ~= firstId, "Missing distinct final receipt")
	assert(m.attempts == attempts + 3, "Expected one final call")
	assert(m.writes == writes + 2 and m.profile.Crystals == 2016, "Final save must add only the second reward")
	assert(m.profile.Session == nil and not data.isLoaded(player), "Session not released")
end

local function checkLobby(code: Code)
	local l = session(code, "Lobby")
	assert(l.receive("CashS", "cash") == later and l.receive("Blizzard", "snow") == later, "Match-only in lobby")
	assert(l.writes == 0, "Lobby unexpectedly wrote match data")
	local untilTime = l.now + 900
	l.after = 1
	assert(l.receive("Boost", "one") == granted and l.profile.BoostUntil == untilTime, "External boost")
	assert(l.receive("Boost", "one") == granted and l.confirmed("Boost") == 1 and l.writes == 1, "Lost lobby reply")
	assert(l.receive("Boost", "two") == granted and l.profile.BoostUntil == untilTime + 900, "Stacked boost")
	l.now += 2000
	assert(l.receive("Boost", "three") == granted and l.profile.BoostUntil == l.now + 900, "Expired boost base")
	l.profile.Session = { Job = "House", Time = l.now }
	assert(l.receive("Boost", "three") == granted and l.receive("Boost", "busy") == later, "Fresh lock")
	l.now = l.profile.Session.Time + 120
	assert(l.receive("Boost", "busy") == granted and not l.profile.Session, "Expired lock")
	l.user.Parent = nil
	assert(l.receive("Boost", "gone") == later and l.writes == 4, "Player missing")
	local future = session(code, "Lobby", { SchemaVersion = 999 })
	assert(future.receive("Boost", "future") == later and future.writes == 0, "Future schema")

	local old = session(code, "House")
	old.load()
	old.now += 120
	old.profile.Session = { Job = "other", Time = old.now }
	assert(old.receive("CashS", "expired") == later and old.user.leaderstats.Cash.Value == 0, "Old House lock")
end

local function checkShop(code: Code)
	local l = session(code, "Lobby")
	local gui = l.shop()
	gui.open()
	l.user:SetAttribute("BoostUntil", l.now + 73)
	for _, drift in { -3600, 3600, 0 } do
		l.drift = drift
		l.tick()
		assert(
			l.status == "Shop.BoostActive:01:13",
			"Client clock offset " .. drift .. " changed timer to " .. l.status
		)
	end
	l.buy()
	l.finish()
	assert(l.prompts == 1 and l.status == "Shop.ProcessingNamed", "Prompt counted as delivery")
	l.now += 15
	l.timeout()
	l.buy()
	assert(l.prompts == 1 and l.status == "Shop.DelayedNamed", "Repeated purchase while pending")
	gui.close()
	l.user:SetAttribute("Delivered_CashS", 1)
	l.user:SetAttribute("Delivered_Boost", 1)
	l.now += 3600
	gui.open()
	l.tick()
	assert(l.status == "Shop.ExpiredNamed", "Old notice claims benefit is active: " .. l.status)
	l.now += 5
	l.tick()
	l.buy()
	l.user:SetAttribute("BoostUntil", nil)
	l.user:SetAttribute("Delivered_Boost", 2)
	l.finish()
	assert(l.status == "Shop.ConfirmedNamed", "Missing timer announced an active boost")
	l.user:SetAttribute("BoostUntil", l.now + 1)
	l.tick()
	assert(l.status == "Shop.BoostActive:00:01", "Countdown not refreshed on late timer replication")
	l.now += 1
	l.tick()
	assert(l.status == "Shop.ExpiredNamed", "Confirmation did not refresh at expiry")

	local h = session(code, "House")
	h.shop("Blizzard").open()
	h.buy()
	h.finish()
	h.yard:SetAttribute("BlizzardUntil", h.now + 600)
	h.user:SetAttribute("Delivered_Blizzard", 1)
	h.tick()
	assert(h.status == "Shop.BlizzardActive:10:00", "Missing team timer")
	h.yard:SetAttribute("MatchState", "finished")
	h.tick()
	assert(h.status == "Shop.ExpiredNamed", "Ended match announced active Blizzard")
	h.now += 5
	h.tick()
	assert(h.status == "Shop.TimingHint", "Blizzard timer returned after final notice: " .. h.status)
end

return function(code: Code)
	checkHouse(code)
	print("PASS House: early receipt, write failure, lost replies, hidden pack, Blizzard, final save")
	checkCheckpointRetry(code)
	print("PASS House: lost +11 checkpoint reply, +5 during retry, 2016 on release")
	checkLobby(code)
	print("PASS Lobby: external boost, cross-place replay, stacking, expiry, locks, future schema")
	checkShop(code)
	print("PASS shop: clock offset, pending purchase, late confirmation after expiry")
end
