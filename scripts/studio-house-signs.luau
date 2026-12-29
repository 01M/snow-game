--!strict
-- House Map, Studio Edit only. Set dryRun to true to check the old or migrated scene without edits.
local dryRun = false
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsEdit() and game.PlaceId == 77433112786408, "House Map Edit only")
local shared = game:GetService("ReplicatedStorage").Shared
local Ui = require(shared.Ui)
-- Edit can cache a previous require across a Rojo sync.
local lines = shared.Locale.Strings:Clone()
local strings = require(lines)
lines:Destroy()
-- The Rojo sourcemap omits the authored scene. The pinned analysis definitions also omit Studio's SetWaypoint.
type Scene = Workspace & {
	SnowYard: {
		UpgradeShop: BasePart & { CounterPlaque: { Counter_CreamEnamel: MeshPart } },
		Snowmelter: Model & {
			SteamVent: BasePart,
			HopperVent: BasePart,
			SellZone: BasePart
				& { IndustrialNameplate: Model & { Melter_Enamel: MeshPart & { [string]: SurfaceGui } } },
		},
		Manholes: { [string]: { Lid: BasePart } },
	},
	Blockout: {
		Fences: { [string]: BasePart },
		Zones: { [string]: BasePart },
		PorchHub: { PorchGround: BasePart },
		Street: { Road: BasePart, SpawnMarker: BasePart },
	},
	ToolShop: {
		Shelves: { [string]: { PromptAnchor: BasePart, ShedPricePlaque_ArtPrototype: { Plaque_CreamEnamel: MeshPart } } },
		Structure: { Sign: { SurfaceGui: SurfaceGui & { TextLabel: TextLabel } } },
	},
}
type History = ChangeHistoryService & { SetWaypoint: (ChangeHistoryService, string) -> () }
local history = game:GetService("ChangeHistoryService") :: History
local retire: { Instance } = {}
local edits: { { any } } = {}
local removed: { string } = {}
local pricePrompts: { Instance } = {}

local function child(parent: Instance, name: string, class: string): Instance?
	local result: Instance? = nil
	for _, item in parent:GetChildren() do
		if item.Name == name then
			assert(not result and item:IsA(class), "Unexpected or duplicate " .. item:GetFullName())
			result = item
		end
	end
	return result
end

-- Refuse to remove a changed display, including one with a new non-visual child.
local function legacy(parent: Instance, name: string, expectedKeys: string, count: number)
	local gui = child(parent, name, "BillboardGui")
	if not gui then
		return
	end
	local descendants = gui:GetDescendants()
	local keys: { string } = {}
	for _, item in descendants do
		assert(item:IsA("TextLabel") or item:IsA("Frame") or item:IsA("UIComponent"), item:GetFullName())
		local key = item:GetAttribute("LocaleKey")
		if key then
			table.insert(keys, key :: string)
		end
	end
	table.sort(keys)
	assert(#descendants == count and table.concat(keys, ",") == expectedKeys, "Changed " .. gui:GetFullName())
	table.insert(retire, gui)
	table.insert(removed, gui:GetFullName())
end

local function set(item: Instance, fields: { [string]: unknown })
	for key, value in fields do
		if (item :: any)[key] ~= value then
			table.insert(edits, { item, key, value })
		end
	end
end

local function prompt(anchor: Instance, name: string, action: string, object: string)
	local p = assert(child(anchor, name, "ProximityPrompt"), "Missing " .. name .. " at " .. anchor:GetFullName())
	assert(
		p:HasTag("Localized") and p:GetAttribute("LocaleAction") == action and p:GetAttribute("LocaleObject") == object,
		p:GetFullName()
	)
	set(p, { UIOffset = Vector2.new(0, -44) })
	if not p:HasTag("PricePrompt") then
		table.insert(pricePrompts, p)
	end
end

-- SnowParticles now emits on real cuts. Only remove the old continuous emitters on the three tool templates.
local nozzles: { [string]: { tool: Tool, nozzle: Instance, sound: Instance? } } = {}
for _, tool in (game:GetService("ServerStorage") :: ServerStorage & { SnowTools: Instance }).SnowTools:GetChildren() do
	local id = tool:GetAttribute("SnowToolId")
	if id == "Shovel" or id == "Blower" or id == "Vacuum" then
		assert(tool:IsA("Tool") and not nozzles[id], tool:GetFullName())
		local nozzle = assert(child(tool, "Nozzle", "BasePart"), "Missing nozzle on " .. id)
		local emitter = child(nozzle, "SuctionDust", "ParticleEmitter")
		nozzles[id] = { tool = tool, nozzle = nozzle, sound = nozzle:FindFirstChild("SuctionLoop") }
		if emitter then
			assert(#emitter:GetChildren() == 0, "Unexpected contents of " .. emitter:GetFullName())
			table.insert(retire, emitter)
			table.insert(removed, emitter:GetFullName())
		end
	end
end
assert(nozzles.Shovel and nozzles.Blower and nozzles.Vacuum, "Missing snow tool template")

local scene = workspace :: Scene
local yard = scene.SnowYard
local block = scene.Blockout
local tools = scene.ToolShop
for _, item in workspace:GetDescendants() do
	assert(not item:HasTag("ShopPass"), "Unexpected active pass display at " .. item:GetFullName())
end
local enamel = Color3.fromRGB(20, 65, 66)
local brass = Color3.fromRGB(200, 156, 88)
local function finish(mesh: Instance, rgb: Color3)
	assert(mesh:IsA("MeshPart"), mesh:GetFullName())
	if mesh.Color:ToHex() ~= rgb:ToHex() then
		set(mesh, { Color = rgb })
	end
end
local function plaque(surface: MeshPart, prefix: string)
	finish(surface, enamel)
	finish(assert(surface.Parent):FindFirstChild(prefix .. "_PaintedSteel") :: MeshPart, brass)
end
for _, id in { "Shovel", "Blower", "Vacuum" } do
	local shelf = tools.Shelves["Shelf_" .. id]
	local anchor = shelf.PromptAnchor
	assert(anchor:IsA("BasePart") and anchor:GetAttribute("ShopToolId") == id, "Wrong anchor on " .. id)
	assert(shelf.ShedPricePlaque_ArtPrototype.Plaque_CreamEnamel:IsA("MeshPart"), "Wrong price plaque on " .. id)
	plaque(shelf.ShedPricePlaque_ArtPrototype.Plaque_CreamEnamel, "Plaque")
	prompt(anchor, "BuyPrompt", "Shop.Buy", "Tool." .. id)
	legacy(anchor, "PriceBillboard", "Tool." .. id, 4)
end
assert(yard.UpgradeShop.CounterPlaque.Counter_CreamEnamel:IsA("MeshPart"), "Wrong backpack plaque")
plaque(yard.UpgradeShop.CounterPlaque.Counter_CreamEnamel, "Counter")
prompt(yard.UpgradeShop, "UpgradePrompt", "Shop.UpgradeBackpack", "Shop.UpgradeShop")
legacy(yard.UpgradeShop, "ShopBillboard", "Shop.UpgradeShop", 7)
for n, zone in { "Driveway", "SideYard", "Backyard" } do
	local gate = block.Fences["Gate_" .. zone]
	assert(gate:IsA("BasePart") and gate:FindFirstChild("GateModel"), "Unexpected gate for " .. zone)
	legacy(gate, "BillboardGui", "World.Closed", 2)
	legacy(block.Zones["Zone" .. (n + 1) .. "_" .. zone], "BillboardGui", "World.Zone." .. zone, 2)
end
legacy(block.PorchHub.PorchGround, "BillboardGui", "World.Porch", 2)
legacy(block.Street.Road, "BillboardGui", "World.Street", 2)
legacy(block.Street.SpawnMarker, "BillboardGui", "World.Spawn", 2)
for n = 1, 4 do
	legacy(yard.Manholes["Manhole" .. n].Lid, "ManholeBillboard", "World.Manhole.Hint,World.Manhole.Title", 4)
end

local sign = tools.Structure.Sign.SurfaceGui
local title = sign.TextLabel
assert(
	sign:IsA("SurfaceGui")
		and title:IsA("TextLabel")
		and title:HasTag("Localized")
		and title:GetAttribute("LocaleKey") == "Shop.ToolsSign",
	"Unexpected tool shed sign"
)
set(sign, {
	Face = Enum.NormalId.Back,
	SizingMode = Enum.SurfaceGuiSizingMode.FixedSize,
	CanvasSize = Vector2.new(700, 140),
	LightInfluence = 0,
})
set(title, {
	Text = strings["Shop.ToolsSign"].en,
	FontFace = Ui.Font.heavy,
	TextScaled = true,
	TextColor3 = Ui.Color.text,
	BackgroundColor3 = Ui.Color.nightRaised,
	BackgroundTransparency = 0,
	TextStrokeTransparency = 1,
})
for _, stroke in title:GetChildren() do
	if stroke:IsA("UIStroke") then
		set(stroke, { Enabled = false })
	end
end

local zone = yard.Snowmelter.SellZone
assert(yard.Snowmelter:IsA("Model"), "Unexpected melter")
set(yard.Snowmelter, { ModelStreamingMode = Enum.ModelStreamingMode.Atomic })
local face = zone.IndustrialNameplate.Melter_Enamel
assert(
	face:IsA("MeshPart") and zone.IndustrialNameplate.ModelStreamingMode == Enum.ModelStreamingMode.Atomic,
	"Expected atomic melter plate"
)
legacy(zone, "MelterBillboard", "World.Melter.Hint,World.Melter.Title", 7)
-- Weathered red on the boiler keeps it distinct from the shed and garage.
for partName, hex in
	{
		Melter_RedPaint = "AC382B",
		Melter_Iron = "38383B",
		Melter_Fire = "AD501B",
		Melter_Copper = "B66C3D",
		Melter_Steel = "819397",
		Melter_Brass = "CBA35D",
		Melter_Needle = "A22622",
		Melter_Dial = "F4DFB2",
	}
do
	finish(assert(child(yard.Snowmelter, partName, "MeshPart")), Color3.fromHex(hex))
end
finish(face, enamel)
finish(assert(child(zone.IndustrialNameplate, "Melter_Steel", "MeshPart")), brass)
set(assert(child(yard.Snowmelter.HopperVent, "HopperSteam", "ParticleEmitter")), { Rate = 1 })
set(assert(child(yard.Snowmelter.SteamVent, "Steam", "ParticleEmitter")), { Rate = 5 })
local name = "MelterNameplatePrint"
local ink = child(face, name, "SurfaceGui") :: SurfaceGui?
local function verifyPrint(gui: SurfaceGui)
	assert(
		gui.Enabled and gui.Face == Enum.NormalId.Front and gui.CanvasSize == Vector2.new(654, 176),
		"Unexpected melter print"
	)
	for label, key in { Title = "World.Melter.Title", Instruction = "World.Melter.Hint" } :: { [string]: string } do
		local item = assert(child(gui, label, "TextLabel"), "Missing melter label " .. label)
		assert(item:HasTag("Localized") and item:GetAttribute("LocaleKey") == key, item:GetFullName())
	end
end
local addPrint = not ink
if ink then
	verifyPrint(ink)
else
	ink = Ui.new("SurfaceGui", {
		Name = name,
		Face = Enum.NormalId.Front,
		SizingMode = Enum.SurfaceGuiSizingMode.FixedSize,
		CanvasSize = Vector2.new(654, 176),
		AlwaysOnTop = false,
		LightInfluence = 0.25,
		Brightness = 1,
		MaxDistance = 40,
	})
end
local printGui = ink :: SurfaceGui
local function line(labelName: string, key: string, y: number, height: number, limit: number, font: Font, color: Color3)
	local item = child(printGui, labelName, "TextLabel")
	if not item then
		item = Ui.label({ Name = labelName, Parent = printGui }, { Ui.new("UITextSizeConstraint", {}) })
		item:SetAttribute("LocaleKey", key)
		item:AddTag("Localized")
	end
	set(item, {
		Position = UDim2.fromOffset(159, y),
		Size = UDim2.fromOffset(444, height),
		Text = (strings :: { [string]: { en: string } })[key].en,
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		FontFace = font,
		TextColor3 = color,
	})
	set(assert(item:FindFirstChildOfClass("UITextSizeConstraint")), { MaxTextSize = limit })
end
line("Title", "World.Melter.Title", 10, 87, 79, Ui.Font.heavy, Color3.fromRGB(255, 242, 207))
line("Instruction", "World.Melter.Hint", 94, 65, 54, Ui.Font.bold, Color3.fromRGB(255, 211, 132))
local addMark = not child(printGui, "Snowflake", "ImageLabel")
local report = {
	dryRun = dryRun,
	removed = removed,
	priceTags = #pricePrompts,
	propertyChanges = #edits,
	addMelterPrint = addPrint,
	addMark = addMark,
}
if dryRun or (#retire == 0 and #edits == 0 and #pricePrompts == 0 and not addMark and not addPrint) then
	return report
end
history:SetWaypoint("Before House signs")
if addMark then
	Ui.icon("Snow", {
		Name = "Snowflake",
		Size = UDim2.fromOffset(112, 112),
		Position = UDim2.fromOffset(51, 32),
		ImageColor3 = Color3.fromRGB(255, 211, 132),
		Parent = printGui,
	})
end
if not printGui.Parent then
	printGui.Parent = face
end
for _, edit in edits do
	edit[1][edit[2]] = edit[3]
	assert(
		edit[1][edit[2]] == edit[3] or (edit[2] == "Color" and edit[1].Color:ToHex() == edit[3]:ToHex()),
		"Failed to set " .. edit[2]
	)
end
for _, item in pricePrompts do
	item:AddTag("PricePrompt")
end
for _, old in retire do
	old:Destroy()
end
history:SetWaypoint("House signs")
verifyPrint(face[name] :: SurfaceGui)
for id, template in nozzles do
	local nozzle = template.nozzle
	assert(
		nozzle.Parent == template.tool and template.tool:GetAttribute("SnowToolId") == id,
		"Changed nozzle for " .. id
	)
	assert(not nozzle:FindFirstChild("SuctionDust") and nozzle:FindFirstChild("SuctionLoop") == template.sound, id)
end
return report
