--!strict
-- Printed ink only. The physical counter plaque is an imported mesh stored in the place.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local shared = ReplicatedStorage:WaitForChild("Shared")
local Ui = require(shared:WaitForChild("Ui"))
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
	local title = Ui.label({
		Name = "Title",
		Position = UDim2.fromOffset(40, 0),
		Size = UDim2.fromOffset(704, 76),
		FontFace = Ui.Font.bold,
		Text = "",
		TextScaled = true,
		TextColor3 = Ui.Color.ink,
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = gui,
	}, { Ui.new("UITextSizeConstraint", { MaxTextSize = 68 }) })
	Ui.new("Frame", {
		Name = "PrintedRule",
		Position = UDim2.fromOffset(40, 78),
		Size = UDim2.fromOffset(704, 1),
		BackgroundColor3 = Ui.Color.ink,
		BackgroundTransparency = 0.72,
		BorderSizePixel = 0,
		Parent = gui,
	})
	local cashIcon = Ui.icon(
		"CashS",
		{ Name = "Cash", Position = UDim2.fromOffset(36, 85), Size = UDim2.fromOffset(64, 64), Parent = gui }
	)
	cashIcon.ImageColor3 = Ui.Color.ink
	local price = Ui.label({
		Name = "Price",
		Position = UDim2.fromOffset(112, 78),
		Size = UDim2.fromOffset(250, 76),
		Text = "",
		FontFace = Ui.Font.numbers,
		TextScaled = true,
		TextColor3 = Ui.Color.ink,
		Parent = gui,
	}, { Ui.new("UITextSizeConstraint", { MaxTextSize = 68 }) })
	local state = Ui.new("Frame", {
		Name = "State",
		Position = UDim2.fromOffset(418, 85),
		Size = UDim2.fromOffset(326, 64),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	local alert = WorldUi.warning(state, 0)
	local status = Ui.label({
		Name = "Label",
		Position = UDim2.fromOffset(64, 0),
		Size = UDim2.fromOffset(262, 64),
		FontFace = Ui.Font.bold,
		Text = "",
		TextScaled = true,
		TextColor3 = Ui.Color.ink,
		Parent = state,
	}, { Ui.new("UITextSizeConstraint", { MaxTextSize = 44 }) })
	local maximum = Ui.label({
		Name = "Maximum",
		Position = UDim2.fromOffset(40, 85),
		Size = UDim2.fromOffset(704, 64),
		FontFace = Ui.Font.bold,
		Text = "",
		TextSize = 44,
		TextColor3 = Ui.Color.ink,
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
		Parent = gui,
	})
	local function update(capacity: number, amount: number?, affordable: boolean)
		local maxed = amount == nil
		title.Text = L(if maxed then "World.Backpack.Capacity" else "World.Backpack.Add", { n = capacity })
		cashIcon.Visible = not maxed
		price.Visible = not maxed
		state.Visible = not maxed
		maximum.Visible = maxed
		if amount then
			price.Text = Ui.number(amount)
			status.Text = L(if affordable then "Shop.Buy" else "World.Purchase.Insufficient")
			alert.Visible = not affordable
		else
			maximum.Text = L("Upgrade.MaxButton")
		end
	end
	return update, gui
end

return Signs
