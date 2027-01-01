--!strict
-- Единый выбор цели для карточки, заголовка рюкзака и указателя. Решения о продаже принимает MelterServer.
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local config = require(script.Parent:WaitForChild("Config"))
local zoneConfig = require(script.Parent:WaitForChild("ZoneConfig"))
local ZoneProgress = require(script.Parent:WaitForChild("ZoneProgress"))

local Guidance = {}

-- Player data can arrive well after the character. Bind once, regardless of replication order.
function Guidance.onStatReady(player: Player, name: string, callback: (IntValue) -> ())
	local pending: RBXScriptConnection?
	local function bind()
		local stats = player:FindFirstChild("leaderstats")
		local value = stats and stats:FindFirstChild(name)
		if value and value:IsA("IntValue") then
			if pending then
				pending:Disconnect()
				pending = nil
			end
			callback(value)
		end
	end
	pending = player.DescendantAdded:Connect(function(child)
		if pending and (child.Name == name or child.Name == "leaderstats") then
			bind()
		end
	end)
	bind()
end

-- На гибридном устройстве кнопка уборки и подписи в HUD должны переключаться вместе.
function Guidance.inputMode(): Enum.PreferredInput
	if RunService:IsStudio() and workspace:GetAttribute("DebugTouchButton") == true then
		return Enum.PreferredInput.Touch
	end
	if UserInputService.PreferredInput == Enum.PreferredInput.MicroGamepad and UserInputService.TouchEnabled then
		return Enum.PreferredInput.Touch
	end
	return UserInputService.PreferredInput
end

function Guidance.watchInput(refresh: () -> ())
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refresh)
	local function gamepadChanged(_: Enum.UserInputType)
		refresh()
	end
	UserInputService.GamepadConnected:Connect(gamepadChanged)
	UserInputService.GamepadDisconnected:Connect(gamepadChanged)
	if RunService:IsStudio() then
		workspace:GetAttributeChangedSignal("DebugTouchButton"):Connect(refresh)
	end
	refresh()
end

function Guidance.price(player: Player, tool): number
	return config.toolPrice(tool, player:GetAttribute("HasHold") == true)
end

function Guidance.ownsTool(player: Player, toolId: string): boolean
	local owned = (player:GetAttribute("OwnedTools") or "") :: string
	return string.find("," .. owned .. ",", "," .. toolId .. ",", 1, true) ~= nil
end

-- Проба не открывает модификации и не снимает цель накопить на собственную машину.
function Guidance.trialReady(player: Player): boolean
	return player:GetAttribute("VacuumTrialState") == "ready" and not Guidance.ownsTool(player, "Vacuum")
end

function Guidance.trialSeconds(player: Player): number?
	local deadline = player:GetAttribute("VacuumTrialEndsAt")
	if player:GetAttribute("VacuumTrialState") == "active" and typeof(deadline) == "number" then
		return math.max(0, math.ceil(deadline - workspace:GetServerTimeNow()))
	end
	return nil
end

local function waitingHere(player: Player): boolean
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return false
	end
	local zone = zoneConfig.zoneAt(root.Position.X, root.Position.Z)
	return zone ~= nil and ZoneProgress.read(zone.Name).waitingForPiles
end

function Guidance.wantsShovel(player: Player): boolean
	local done = player:GetAttribute("OnboardingStep")
	if typeof(done) ~= "number" or Guidance.ownsTool(player, "Shovel") then
		return false
	end
	local step = config.Onboarding[done + 1]
	if step then
		-- Первая покупка остаётся заданием с наградой, даже если игрок пропустил лопату.
		return step.Id == "BuyShovel"
	end
	if Guidance.ownsTool(player, "Blower") or Guidance.ownsTool(player, "Vacuum") then
		return false
	end
	-- Когда у ног осталось только разобрать кучи, не отвлекать игрока поездкой в сарай.
	return not waitingHere(player)
end

-- Выбор живёт только на клиенте. Покупка по-прежнему требует подхода к полке в сарае.
local targetId: string? = nil

function Guidance.toggleTarget(toolId: string)
	local tool = config.getTool(toolId)
	if tool and tool.Price > 0 then
		targetId = if targetId == toolId then nil else toolId
	end
end

function Guidance.target(player: Player): string?
	if targetId and Guidance.ownsTool(player, targetId) then
		targetId = nil
	end
	return targetId
end

function Guidance.shedGoal(player: Player): string?
	local wanted = Guidance.target(player)
	if wanted then
		local done = player:GetAttribute("OnboardingStep")
		local step = if typeof(done) == "number" then config.Onboarding[done + 1] else nil
		if step and (step.Id == "Collect" or step.Id == "Sell") then
			return nil
		end
		-- Как и карточка Full, откладываем полку для куч в зоне задания или игрока. Звезда остаётся.
		if workspace:GetAttribute("HouseOrder") == "Full" then
			local taskZone = step and step.Zone
			if (taskZone and ZoneProgress.read(taskZone).waitingForPiles) or waitingHere(player) then
				return nil
			end
		end
		if wanted == "Vacuum" and Guidance.trialReady(player) then
			return wanted
		end
	end
	-- В выезде с машиной можно закончить работу без лопаты. Явный выбор из журнала сохраняем.
	if
		not wanted
		and (
			workspace:GetAttribute("OrderStep") == "Tracks"
			or (workspace:GetAttribute("HouseOrder") == "Departure" and Guidance.ownsTool(player, "Vacuum"))
		)
	then
		return nil
	end
	if not wanted and Guidance.wantsShovel(player) then
		wanted = "Shovel"
	end
	local tool = wanted and config.getTool(wanted)
	local stats = player:FindFirstChild("leaderstats")
	local cash = stats and stats:FindFirstChild("Cash")
	if tool and cash and cash:IsA("IntValue") and cash.Value >= Guidance.price(player, tool) then
		return wanted
	end
	return nil
end

local function horizontalDistance(a: Vector3, b: Vector3): number
	return Vector2.new(a.X - b.X, a.Z - b.Z).Magnitude
end

function Guidance.sellZone(position: Vector3): BasePart?
	local yard = workspace:FindFirstChild("SnowYard")
	local melter = yard and yard:FindFirstChild("Snowmelter")
	local zone = melter and melter:FindFirstChild("SellZone")
	local front = if zone and zone:IsA("BasePart") then zone else nil
	local late = yard and yard:FindFirstChild("LateSnowDrop")
	if not late or not late:IsA("BasePart") then
		return front
	end
	if not front then
		return late
	end

	local blockout = workspace:FindFirstChild("Blockout")
	local fences = blockout and blockout:FindFirstChild("Fences")
	local sideGate = fences and fences:FindFirstChild("Gate_SideYard")
	local backGate = fences and fences:FindFirstChild("Gate_Backyard")
	if backGate and backGate:IsA("BasePart") and position.Z < backGate.Position.Z then
		return late
	end
	-- За мастерской появился короткий поперечный проход. Сравниваем путь через него
	-- с нижней оценкой пути к фасаду, не ведём через запертую калитку или сквозь дом.
	local shortcut = fences and fences:FindFirstChild("Shortcut_SideYard")
	if
		shortcut
		and shortcut:IsA("BasePart")
		and not shortcut.CanCollide
		and position.X >= shortcut.Position.X
		and position.X <= -25
		and position.Z <= -52
	then
		local viaShortcut = horizontalDistance(position, shortcut.Position)
			+ horizontalDistance(shortcut.Position, late.Position)
		if viaShortcut < horizontalDistance(position, front.Position) then
			return late
		end
	end
	if sideGate and sideGate:IsA("BasePart") and position.X < sideGate.Position.X then
		local viaGate = horizontalDistance(position, sideGate.Position)
			+ horizontalDistance(sideGate.Position, front.Position)
		if horizontalDistance(position, late.Position) < viaGate then
			return late
		end
	end
	return front
end

return Guidance
