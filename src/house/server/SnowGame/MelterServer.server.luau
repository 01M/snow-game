-- MelterServer: SellZone первой плавилки и поздняя точка сдачи. Рюкзак продаётся по одному тарифу: 1 Cash за порцию
-- × множитель магазина (Shop.cashFor). С пассом «Автопродажа» полный рюкзак продаётся в любом месте.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shop = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Shop"))
local config = require(ReplicatedStorage:WaitForChild("SnowGame"):WaitForChild("Config"))
local LateDrop = require(ReplicatedStorage:WaitForChild("SnowGame"):WaitForChild("LateDrop"))
local PlayerData = require(script.Parent:WaitForChild("PlayerData"))
local batch = ReplicatedStorage.SnowGame.Remotes:WaitForChild("MelterBatch") :: RemoteEvent

local yard = workspace:WaitForChild("SnowYard")
local melter = yard:WaitForChild("Snowmelter")
local collector = melter:WaitForChild("SellZone") :: BasePart
local lateCollector: BasePart? = nil

local DEPOSIT_COOLDOWN = 1.0
local lastDeposit: { [Player]: number } = {}

-- Проход открыт со стороны дорожки. Столкновения только с корпусом, а не со всей зоной сдачи.
local function makeDrop(): BasePart
	local zone = Instance.new("Part")
	zone.Name = "LateSnowDrop"
	zone.Size = LateDrop.ZoneSize
	zone.Position = LateDrop.ZoneCenter
	zone.Anchored = true
	zone.Transparency = 1
	zone.CanCollide = false
	zone.CanTouch = false
	zone.CanQuery = false

	local body = Instance.new("Part")
	body.Name = "ReceiverBody"
	body.Shape = Enum.PartType.Cylinder
	body.Size = Vector3.new(4.1, 3.12, 3.12)
	body.CFrame = CFrame.new(LateDrop.Pivot + Vector3.new(0, body.Size.X / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	body.Anchored = true
	body.Transparency = 1
	body.CanTouch = false
	body.Parent = zone
	-- У шаблона в Rojo начало координат лежит на земле под центром воронки.
	local model = (script.Parent:WaitForChild("LateDropModel") :: Model):Clone()
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model:TranslateBy(LateDrop.Pivot)
	-- У слива и основания большой печи общий pivot. В старой сцене приём работает и без декора.
	local source = melter:FindFirstChild("DrainWorks")
	local base = melter:FindFirstChild("Melter_Concrete")
	local target = model:FindFirstChild("Melter_Concrete")
	if source and source:IsA("Model") and base and base:IsA("BasePart") and target and target:IsA("BasePart") then
		local drain = source:Clone()
		drain:ScaleTo(source:GetScale() * target.Size.Y / base.Size.Y)
		drain:PivotTo(target.CFrame)
		drain.Parent = model
	end
	model.Parent = zone
	zone.Parent = yard
	return zone
end

task.spawn(function()
	local state = yard:WaitForChild("SideYard"):WaitForChild("State") :: StringValue
	local function updateAvailability()
		local available = state.Value == "active" or state.Value == "finished"
		if available and not lateCollector then
			lateCollector = makeDrop()
		elseif not available and lateCollector then
			lateCollector:Destroy()
			lateCollector = nil
		end
	end
	state.Changed:Connect(updateAvailability)
	updateAvailability()
end)

local function contains(zone: BasePart, position: Vector3): boolean
	local delta = position - zone.Position
	local half = zone.Size * 0.5
	return math.abs(delta.X) <= half.X and math.abs(delta.Y) <= half.Y and math.abs(delta.Z) <= half.Z
end

-- Один расчёт и один cooldown независимо от точки продажи или AutoSell.
RunService.Heartbeat:Connect(function()
	if workspace:GetAttribute("MatchState") ~= "playing" then
		return
	end
	local now = os.clock()

	for _, player in Players:GetPlayers() do
		local character = player.Character
		if not character or not PlayerData.isLoaded(player) then
			continue
		end
		local root = character:FindFirstChild("HumanoidRootPart")
		if not root then
			continue
		end

		local last = lastDeposit[player] or 0
		if now - last < DEPOSIT_COOLDOWN then
			continue
		end

		local ls = player:FindFirstChild("leaderstats")
		local bp = ls and ls:FindFirstChild("Backpack") :: IntValue
		local cash = ls and ls:FindFirstChild("Cash") :: IntValue
		if not bp or not cash or bp.Value <= 0 then
			continue
		end

		local pos = root.Position
		local autoSell = Shop.hasPass(player, "AutoSell")
			and bp.Value >= (player:GetAttribute("BackpackCapacity") or config.BackpackCapacity)
		local late = lateCollector
		local receiver = if contains(collector, pos)
			then collector
			elseif late and late.Parent == yard and contains(late, pos) then late
			else nil

		if receiver or autoSell then
			local amount = bp.Value
			local earned = Shop.cashFor(player, amount)
			lastDeposit[player] = now
			bp.Value = 0
			cash.Value += earned
			-- продано за матч (для задачи «Продай снег» в журнале)
			player:SetAttribute("SnowSold", (player:GetAttribute("SnowSold") or 0) + amount)
			PlayerData.recordCareer(player, "Sold", amount)
			-- Cash, заработанный за матч (экран итогов MatchEndClient)
			player:SetAttribute("MatchCashEarned", (player:GetAttribute("MatchCashEarned") or 0) + earned)
			-- Only physical deliveries heat the machine. SnowSold also includes manholes and remote AutoSell.
			if receiver then
				batch:FireAllClients(receiver, pos, amount)
			end
		end
	end
end)

Players.PlayerRemoving:Connect(function(player)
	lastDeposit[player] = nil
end)
