--!strict
-- Счётчик активного шага живёт в матче. В профиль попадает только число завершённых шагов.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local config = require(ReplicatedStorage:WaitForChild("SnowGame"):WaitForChild("Config"))
local PlayerData = require(script.Parent:WaitForChild("PlayerData"))
local ToolServer = require(script.Parent:WaitForChild("ToolServer"))

local yard = workspace:WaitForChild("SnowYard")

local Onboarding = {}
local settled = false

local function measure(player: Player, step: config.OnboardingStep): (number, number, boolean)
	if step.Stat then
		local value = (player:GetAttribute(step.Stat) or 0) :: number
		local stat = player:GetAttribute("OnboardingStat")
		if stat ~= step.Stat then
			-- В начале матча учитываем и работу до первого опроса. При переходе к Sell
			-- отсчёт идёт от текущих продаж, включая уже сданное через люки.
			player:SetAttribute("OnboardingStatBase", if stat == nil then 0 else value)
			player:SetAttribute("OnboardingStat", step.Stat)
		end
		local progress = value - ((player:GetAttribute("OnboardingStatBase") or 0) :: number)
		return progress, step.Goal, progress >= step.Goal
	elseif step.Tool then
		local owned = ToolServer.owns(player, step.Tool)
		return owned and 1 or 0, 1, owned
	elseif step.BackpackLevel then
		local level = (player:GetAttribute("BackpackUpgradeLevel") or 0) :: number
		return math.min(level, step.BackpackLevel), step.BackpackLevel, level >= step.BackpackLevel
	end
	-- Зона очищается всей группой, поэтому шаг засчитывается и тем, кто помогал мало
	local zone = yard:FindFirstChild(step.Zone)
	local score = zone and zone:FindFirstChild("Score") :: IntValue?
	local total = zone and zone:FindFirstChild("Total") :: IntValue?
	local state = zone and zone:FindFirstChild("State") :: StringValue?
	if not score or not total or not state then
		return 0, 1, false
	end
	return score.Value, total.Value, state.Value == "finished"
end

function Onboarding.update(player: Player)
	local done = player:GetAttribute("OnboardingStep")
	if
		settled
		or typeof(done) ~= "number"
		or done >= #config.Onboarding
		or workspace:GetAttribute("MatchState") == "finished"
		or not PlayerData.isLoaded(player)
	then
		return
	end
	local stats = player:FindFirstChild("leaderstats")
	local cash = stats and stats:FindFirstChild("Cash") :: IntValue?
	if not cash then
		return
	end

	-- Один расчёт без ожиданий и одна выплата даже для нескольких готовых шагов.
	local count = done
	local reward = 0
	local progress, goal = 0, 1
	while count < #config.Onboarding do
		local step = config.Onboarding[count + 1]
		local value, target, complete = measure(player, step)
		if not complete then
			progress, goal = value, target
			break
		end
		count += 1
		reward += step.Reward
	end
	local nextStep = config.Onboarding[count + 1]
	if (not nextStep or not nextStep.Stat) and player:GetAttribute("OnboardingStat") ~= nil then
		player:SetAttribute("OnboardingStat", nil)
		player:SetAttribute("OnboardingStatBase", nil)
	end
	player:SetAttribute("OnboardingProgress", progress)
	player:SetAttribute("OnboardingGoal", goal)
	if count > done then
		player:SetAttribute("TaskCash", ((player:GetAttribute("TaskCash") or 0) :: number) + reward)
		player:SetAttribute("OnboardingStep", count)
		cash.Value += reward
	end
end

-- Вызывается до checkpoint и MatchState = finished. Финальная продажа не выполняет Sell.
function Onboarding.finish()
	if settled then
		return
	end
	for _, player in Players:GetPlayers() do
		Onboarding.update(player)
	end
	settled = true
end

return Onboarding
