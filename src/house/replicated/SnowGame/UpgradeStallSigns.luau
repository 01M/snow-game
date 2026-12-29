--!strict
-- Printed ink only. The physical counter plaque is an imported mesh stored in the place.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local shared = ReplicatedStorage:WaitForChild("Shared")
local L = require(shared:WaitForChild("Locale")).t
local WorldUi = require(script.Parent:WaitForChild("WorldUi"))

local Signs = {}

function Signs.upgrade(anchor: BasePart): ((number, number?, boolean) -> (), SurfaceGui)
	local gui = WorldUi.plaque(
		anchor,
		anchor,
		"CounterPlaquePrint",
		"CounterPlaque",
		"Counter_CreamEnamel",
		Vector2.new(784, 156)
	)
	local paint = WorldUi.pricePrint(gui)
	local function update(capacity: number, amount: number?, affordable: boolean)
		local maxed = amount == nil
		local name = L(if maxed then "World.Backpack.Capacity" else "World.Backpack.Add", { n = capacity })
		local note = if maxed then L("Upgrade.MaxButton") elseif affordable then L("Shop.Buy") else nil
		paint(name, amount, note, maxed)
	end
	return update, gui
end

return Signs
