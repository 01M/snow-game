--!strict
-- Solo House TestSave client after the final sale. Exercise two ordinary Cash purchases.
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsClient() and run:IsRunning() and game.PlaceId == 77433112786408, "House client only")
assert(
	workspace:GetAttribute("TestSave") == true and workspace:GetAttribute("MatchState") == "finished",
	"Finish TestSave"
)
local players = game:GetService("Players")
assert(#players:GetPlayers() == 1, "Solo test only")
local p = players.LocalPlayer
local snow = game:GetService("ReplicatedStorage"):WaitForChild("SnowGame")
local config = require(snow:WaitForChild("Config"))
local remotes = snow:WaitForChild("Remotes")
local bag = remotes:WaitForChild("BuyUpgrade") :: RemoteEvent
local tool = remotes:WaitForChild("BuyToolUpgrade") :: RemoteEvent
local stats = p:WaitForChild("leaderstats")
local cash = stats:WaitForChild("Cash") :: IntValue
local balance = cash.Value
local level = p:GetAttribute("BackpackUpgradeLevel")
local upgrades = p:GetAttribute("ToolUpgrades")
local price = assert(config.getBackpackUpgrade(level), "Use a non-maxed backpack")
local hold = assert(config.getToolUpgrade("Hand", "Hold"), "Missing Hold")
assert(balance >= price + assert(config.getToolUpgradePrice(hold, 0), "Missing price"), "Use StartCash 1000")
assert(type(upgrades) == "string" and not upgrades:find('"Hold"'), "Leave Hold unbought")
local step, reward = p:GetAttribute("OnboardingStep"), p:GetAttribute("TaskCash")
local bought = p:GetAttribute("UpgradesBought")
local function unchanged()
	assert(cash.Value == balance and p:GetAttribute("UpgradesBought") == bought, "Late Cash transaction")
	assert(
		p:GetAttribute("ToolUpgrades") == upgrades and p:GetAttribute("BackpackUpgradeLevel") == level,
		"Late upgrade"
	)
	assert(p:GetAttribute("OnboardingStep") == step and p:GetAttribute("TaskCash") == reward, "Late task reward")
end
task.wait(0.6)
bag:FireServer("BackpackCapacity")
task.wait(0.6)
unchanged()
tool:FireServer("Hand", "Hold")
task.wait(0.6)
unchanged()
return "OK: late backpack and tool purchases left Cash, upgrades and tasks unchanged"
