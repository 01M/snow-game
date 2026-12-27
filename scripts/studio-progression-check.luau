--!strict
-- House Map Studio server. Simulate identical fixed routes using the previous and current capacity tables.
-- No account, match or currency is changed. The final partial bag is paid automatically.
local RunService = game:GetService("RunService")
assert(RunService:IsStudio() and RunService:IsServer(), "Run in Studio on the server")
local config = require(game:GetService("ReplicatedStorage"):WaitForChild("SnowGame"):WaitForChild("Config"))
local previous = { 30, 40, 50, 60, 70, 90, 115, 145, 180 }
local capacity = {}
local totalPrice = 0
for level = 0, config.BackpackMaxLevel do
	local current = config.getBackpackCapacity(level)
	table.insert(capacity, current)
	assert(config.getBackpackCapacity(level, 2, 5) == (current + 5) * 2, "Deep Pockets and Big Backpack")
	local price, gain = config.getBackpackUpgrade(level)
	if level == config.BackpackMaxLevel then
		assert(price == nil and gain == 0, "last backpack upgrade")
	else
		assert(
			price and price > 0 and gain > 0 and current + gain == config.getBackpackCapacity(level + 1),
			"backpack step"
		)
		totalPrice += price
	end
end
local hand: any = assert(config.getTool("Hand"), "missing Hand")
local handLevels: { [string]: number } = {}
for _, upgrade in hand.Upgrades do
	handLevels[upgrade.Id] = upgrade.MaxLevel
end
local scoop = hand.PileTake * config.getToolStats(hand, handLevels).Speed
local shovel: any = assert(config.getTool("Shovel"), "missing Shovel")
assert(shovel.PileTake > scoop, "Shovel must scoop faster than an upgraded Hand")

-- No task Cash, passes, boosts, finds or manholes. Buy immediately after a full sale in this order.
local hold = assert(config.getToolUpgrade("Hand", "Hold"), "missing Hold")
local credit = assert(config.getToolUpgradePrice(hold, 0))
local opening = 5 + config.Onboarding[1].Reward + config.Onboarding[2].Reward
local thirdSale = opening + capacity[1] * 2
for _, withHold in { false, true } do
	local spent = if withHold then credit else 0
	assert(opening >= spent and config.toolPrice(shovel, withHold) + spent == thirdSale, "5 + 30 + 30")
end
assert(config.toolPrice(shovel, false) == shovel.Price and config.toolPrice(shovel, true) == 62)
local order: { number | "Bag" } = {
	assert(config.getToolUpgradePrice(hold, 0), "Hold price"),
	config.toolPrice(shovel, true),
	"Bag",
	"Bag",
	"Bag",
	assert(config.getTool("Blower"), "missing Blower").Price,
	"Bag",
	assert(config.getTool("Vacuum"), "missing Vacuum").Price,
	"Bag",
	"Bag",
	"Bag",
	"Bag",
}

local function trips(bags: { number }, portions: number): number
	local cash, level, nextBuy, sales = 0, 0, 1, 0
	while portions >= bags[level + 1] do
		sales += 1
		portions -= bags[level + 1]
		cash += bags[level + 1]
		while nextBuy <= #order do
			local entry = order[nextBuy]
			local cost = if entry == "Bag" then config.getBackpackUpgrade(level) else entry
			if not cost or cash < cost then
				break
			end
			cash -= cost
			if entry == "Bag" then
				level += 1
			end
			nextBuy += 1
		end
	end
	return sales
end

local rows = {}
for players = 1, 4 do
	local snow = math.floor(4586 / players)
	local before, after = trips(previous, snow), trips(capacity, snow)
	assert(after <= before, "more full bag trips")
	table.insert(rows, { players = players, before = before, after = after })
end
return { bags = capacity, backpackCost = totalPrice, hand = scoop, shovel = shovel.PileTake, fullSales = rows }
