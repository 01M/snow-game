--!strict
-- Localized ink for imported shelf plaques. Geometry stays in the place, outside Rojo.
-- The client owns the localized print; ToolShopClient still owns the existing purchase prompt.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local shared = ReplicatedStorage:WaitForChild("Shared")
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

	local paint = WorldUi.pricePrint(gui)
	local function update(name: string, price: number, owned: boolean, affordable: boolean, offer: string?)
		local note = if owned then L("Shop.Owned") elseif offer then offer elseif affordable then L("Shop.Buy") else nil
		paint(name, price, note, owned)
	end
	return update, gui
end

return Plaque
