-- Tool and backpack prices belong to the local player. The server validates each purchase.
local CollectionService = game:GetService("CollectionService")
local player = game:GetService("Players").LocalPlayer
local storage = game:GetService("ReplicatedStorage")
local gameFolder = storage:WaitForChild("SnowGame")
local shared = storage:WaitForChild("Shared")
local config = require(gameFolder:WaitForChild("Config"))
local Guidance = require(gameFolder:WaitForChild("Guidance"))
local ShedPricePlaque = require(gameFolder:WaitForChild("ShedPricePlaque"))
local StallSigns = require(gameFolder:WaitForChild("UpgradeStallSigns"))
local Shop = require(shared:WaitForChild("Shop"))
local localeModule = shared:WaitForChild("Locale")
local L = require(localeModule).t
local Ui = require(shared:WaitForChild("Ui"))
local entries = {}

-- Обе кнопки используют одну полку и один радиус. Закрепление цели не расходует пробу.
local function addTrial(buy: ProximityPrompt): ProximityPrompt
	local button = Instance.new("ProximityPrompt")
	button.Name = "TrialPrompt"
	button.Enabled = false
	button.AutoLocalize = false
	button.KeyboardKeyCode = Enum.KeyCode.F
	button.GamepadKeyCode = Enum.KeyCode.DPadUp
	button.HoldDuration = buy.HoldDuration
	button.RequiresLineOfSight = buy.RequiresLineOfSight
	button.MaxActivationDistance = buy.MaxActivationDistance
	button.UIOffset = buy.UIOffset + Vector2.new(0, 94)
	button.Triggered:Connect(function()
		if button.Enabled and not Ui.hasOpenWindow() and Guidance.trialReady(player) then
			gameFolder.Remotes.RequestVacuumTrial:FireServer()
		end
	end)
	button.Parent = buy.Parent
	return button
end

local function refresh()
	local stats = player:FindFirstChild("leaderstats")
	local cash = stats and stats:FindFirstChild("Cash")
	local balance = if cash then cash.Value else 0
	for prompt, entry in entries do
		local tool = entry.tool
		if tool then
			local have = Guidance.ownsTool(player, tool.Id)
			local price = Guidance.price(player, tool)
			local ready = entry.trial
				and Guidance.trialReady(player)
				and workspace:GetAttribute("MatchState") == "playing"
			if entry.trial then
				entry.trial.ActionText = L("Trial.Try", { n = config.VacuumTrialDuration })
				entry.trial.Enabled = ready and not Ui.hasOpenWindow()
			end
			local offer = if ready then L("Trial.Plaque", { n = config.VacuumTrialDuration }) else nil
			entry.print(L("Tool." .. tool.Id), price, have, balance >= price, offer)
			prompt.Enabled = not have
		else
			local level = player:GetAttribute("BackpackUpgradeLevel") or 0
			local price, gain = config.getBackpackUpgrade(level)
			local amount = if price
				then gain * Shop.backpackMultiplier(player)
				else player:GetAttribute("BackpackCapacity") or config.BackpackCapacity
			prompt.Enabled = price ~= nil
			entry.print(amount, price, price ~= nil and balance >= price)
		end
	end
end

local function mount(prompt: Instance)
	local anchor = prompt.Parent
	if
		entries[prompt]
		or not prompt:IsA("ProximityPrompt")
		or not anchor
		or not anchor:IsA("BasePart")
		or not anchor:IsDescendantOf(workspace)
	then
		return
	end
	if prompt.Name == "UpgradePrompt" then
		local update, gui = StallSigns.upgrade(anchor)
		entries[prompt] = { print = update, gui = gui }
	elseif prompt.Name == "BuyPrompt" then
		local tool = config.getTool(anchor:GetAttribute("ShopToolId"))
		if tool then
			local update, gui = ShedPricePlaque.create(anchor)
			entries[prompt] = {
				tool = tool,
				print = update,
				gui = gui,
				trial = if tool.Id == "Vacuum" then addTrial(prompt) else nil,
			}
		end
	end
	refresh()
end

CollectionService:GetInstanceAddedSignal("PricePrompt"):Connect(mount)
CollectionService:GetInstanceRemovedSignal("PricePrompt"):Connect(function(prompt)
	local entry = entries[prompt]
	if entry then
		entries[prompt] = nil
		entry.gui:Destroy()
		if entry.trial then
			entry.trial:Destroy()
		end
	end
end)
for _, prompt in CollectionService:GetTagged("PricePrompt") do
	mount(prompt)
end
for _, attribute in { "HasHold", "OwnedTools", "BackpackUpgradeLevel", "BackpackCapacity", "Pass_BigBackpack" } do
	player:GetAttributeChangedSignal(attribute):Connect(refresh)
end
localeModule:GetAttributeChangedSignal("ForceLanguage"):Connect(refresh)
Ui.windowChanged:Connect(refresh)
workspace:GetAttributeChangedSignal("MatchState"):Connect(refresh)
player:GetAttributeChangedSignal("VacuumTrialState"):Connect(refresh)
local cash = player:WaitForChild("leaderstats"):WaitForChild("Cash")
cash.Changed:Connect(refresh)
refresh()
