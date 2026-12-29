--!strict
-- Localized ink for imported shelf plaques. Geometry stays in the place, outside Rojo.
-- The client owns the localized print; ToolShopClient still owns the existing purchase prompt.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local shared = ReplicatedStorage:WaitForChild("Shared")
local Ui = require(shared:WaitForChild("Ui"))
local L = require(shared:WaitForChild("Locale")).t

local WorldUi = require(script.Parent:WaitForChild("WorldUi"))
local Plaque = {}
export type Update = (name: string, price: number, owned: boolean, affordable: boolean, offer: string?) -> ()

function Plaque.create(anchor: BasePart): (Update, SurfaceGui)
	local shelf = anchor.Parent
	assert(shelf, "Prompt anchor has no shelf")
	local gui = WorldUi.plaque(
		anchor,
		shelf,
		"Print",
		"ShedPricePlaque_ArtPrototype",
		"Plaque_CreamEnamel",
		Vector2.new(530, 150)
	)

	local title = Ui.label({
		Name = "Title",
		Position = UDim2.fromOffset(46, 0),
		Size = UDim2.fromOffset(438, 74),
		Text = "",
		FontFace = Ui.Font.bold,
		TextScaled = true,
		TextColor3 = Ui.Color.ink,
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = gui,
	}, { Ui.new("UITextSizeConstraint", { MaxTextSize = 68 }) })
	Ui.new("Frame", {
		Name = "PrintedRule",
		Position = UDim2.fromOffset(46, 75),
		Size = UDim2.fromOffset(438, 1),
		BackgroundColor3 = Ui.Color.ink,
		BackgroundTransparency = 0.72,
		BorderSizePixel = 0,
		Parent = gui,
	})
	-- These columns and their children never move when Cash or ownership changes.
	local row = Ui.new("Frame", {
		Name = "PriceRow",
		Position = UDim2.fromOffset(30, 74),
		Size = UDim2.fromOffset(200, 76),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	local cashMark = Ui.icon("CashS", {
		Name = "Cash",
		Position = UDim2.fromOffset(2, 6),
		Size = UDim2.fromOffset(64, 64),
		Parent = row,
	})
	cashMark.ImageColor3 = Ui.Color.ink
	local detail = Ui.label({
		Name = "Price",
		Position = UDim2.fromOffset(72, 0),
		Size = UDim2.fromOffset(128, 76),
		Text = "",
		FontFace = Ui.Font.numbers,
		TextScaled = true,
		TextColor3 = Ui.Color.ink,
		Parent = row,
	}, { Ui.new("UITextSizeConstraint", { MaxTextSize = 68 }) })
	local state = Ui.new("Frame", {
		Name = "State",
		Position = UDim2.fromOffset(246, 74),
		Size = UDim2.fromOffset(254, 76),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	local check = Ui.icon("Check", {
		Name = "Check",
		Position = UDim2.fromOffset(0, 10),
		Size = UDim2.fromOffset(56, 56),
		Parent = state,
	})
	check.ImageColor3 = Ui.Color.ink
	local alert = WorldUi.warning(state, 7)
	local status = Ui.label({
		Name = "Label",
		Position = UDim2.fromOffset(64, 0),
		Size = UDim2.fromOffset(190, 76),
		FontFace = Ui.Font.bold,
		Text = "",
		TextScaled = true,
		TextColor3 = Ui.Color.ink,
		Parent = state,
	}, { Ui.new("UITextSizeConstraint", { MaxTextSize = 44 }) })
	local function update(name: string, price: number, owned: boolean, affordable: boolean, offer: string?)
		title.Text = name
		-- Keep the list price as reference after purchase; ownership is communicated in its own column.
		detail.Text = Ui.number(price)
		detail.TextColor3 = if owned then Ui.Color.ink:Lerp(Ui.Color.inkSoft, 0.55) else Ui.Color.ink
		cashMark.ImageTransparency = if owned then 0.2 else 0
		status.Position = UDim2.fromOffset(if offer then 0 else 64, 0)
		status.Size = UDim2.fromOffset(if offer then 254 else 190, 76)
		status.TextColor3 = if offer then Ui.Color.blueDark else Ui.Color.ink
		status.Text = offer
			or L(if owned then "Shop.Owned" elseif affordable then "Shop.Buy" else "World.Purchase.Insufficient")
		check.Visible = owned
		alert.Visible = not owned and not affordable and not offer
	end
	return update, gui
end

return Plaque
