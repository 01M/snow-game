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
local entries = {}

local function refresh()
	local stats = player:FindFirstChild("leaderstats")
	local cash = stats and stats:FindFirstChild("Cash")
	local balance = if cash then cash.Value else 0
	for prompt, entry in entries do
		local tool = entry.tool
		if tool then
			local have = Guidance.ownsTool(player, tool.Id)
			local price = Guidance.price(player, tool)
			entry.print(L("Tool." .. tool.Id), price, have, balance >= price)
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
			entries[prompt] = { tool = tool, print = update, gui = gui }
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
	end
end)
for _, prompt in CollectionService:GetTagged("PricePrompt") do
	mount(prompt)
end
for _, attribute in { "HasHold", "OwnedTools", "BackpackUpgradeLevel", "BackpackCapacity", "Pass_BigBackpack" } do
	player:GetAttributeChangedSignal(attribute):Connect(refresh)
end
localeModule:GetAttributeChangedSignal("ForceLanguage"):Connect(refresh)
local cash = player:WaitForChild("leaderstats"):WaitForChild("Cash")
cash.Changed:Connect(refresh)
refresh()
