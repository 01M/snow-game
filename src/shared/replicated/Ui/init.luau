--!strict
-- Shared alpine interface for the yard and depot.
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Ui = {}

Ui.Color = {
	outline = Color3.fromHex("162F37"),
	night = Color3.fromHex("16373F"),
	nightRaised = Color3.fromHex("20454C"),
	nightDeep = Color3.fromHex("0F2934"),
	surface = Color3.fromHex("F3EDDC"),
	card = Color3.fromHex("FFFCF2"),
	surfaceLine = Color3.fromHex("CEC5AE"),
	paper = Color3.fromHex("F3EDDC"),
	paperShade = Color3.fromHex("DED5C0"),
	paperLine = Color3.fromHex("C9BFA7"),
	ink = Color3.fromHex("193841"),
	inkSoft = Color3.fromHex("50656A"),
	text = Color3.fromHex("FFFCF0"),
	textSoft = Color3.fromHex("C2DADA"),
	gold = Color3.fromHex("FFBD50"),
	goldDark = Color3.fromHex("90540F"),
	goldLight = Color3.fromHex("FFE5A5"),
	amber = Color3.fromHex("FFBD50"),
	amberDark = Color3.fromHex("A05817"),
	green = Color3.fromHex("23765F"),
	greenDark = Color3.fromHex("165241"),
	greenLight = Color3.fromHex("D0E8D8"),
	red = Color3.fromHex("C44036"),
	redDark = Color3.fromHex("822C27"),
	redLight = Color3.fromHex("FFB8A0"),
	blue = Color3.fromHex("2A6487"),
	blueDark = Color3.fromHex("1B4661"),
	blueLight = Color3.fromHex("95D5F5"),
	ice = Color3.fromHex("95D5F5"),
	iceDark = Color3.fromHex("27668C"),
	gray = Color3.fromHex("D1D7D1"),
	grayDark = Color3.fromHex("52656A"),
	wood = Color3.fromHex("B67547"),
	woodDark = Color3.fromHex("75432C"),
	woodLight = Color3.fromHex("E8BD85"),
	white = Color3.fromHex("FFFFFF"),
}

Ui.Radius = { window = 16, card = 10, button = 10, tag = 6 }
Ui.Stroke = { window = 2, card = 1, button = 1, chip = 1, text = 1 }
Ui.TextSize = { title = 32, heading = 24, body = 20, caption = 16 }

Ui.Font = {
	heavy = Font.fromEnum(Enum.Font.BuilderSansExtraBold),
	bold = Font.fromEnum(Enum.Font.BuilderSansBold),
	medium = Font.fromEnum(Enum.Font.BuilderSansMedium),
	numbers = Font.fromEnum(Enum.Font.BuilderSansBold),
}

Ui.ATLAS = "rbxassetid://122998183955792"
Ui.CELL = 128
-- Cell numbers match assets/ui/dispatch.svg. Robux uses its original standalone artwork.
Ui.Icons = {
	Cash = 0,
	Backpack = 1,
	Snow = 2,
	Shop = 3,
	Journal = 4,
	Shovel = 5,
	Boost = 6,
	Vip = 7,
	Clock = 8,
	Invite = 9,
	Music = 10,
	Close = 11,
	Check = 12,
	Lock = 13,
	Hand = 14,
	AutoSell = 15,
	CashS = 16,
	CashM = 17,
	CashL = 18,
	Blizzard = 19,
	Star = 20,
	Robux = 21,
	Play = 22,
	Plus = 23,
	SnowPile = 24,
	Tasks = 25,
	Tips = 26,
	Upgrade = 27,
	Melter = 28,
	Question = 29,
	Range = 30,
	Width = 31,
	-- находки (Finds)
	Mitten = 32,
	Keys = 33,
	Teddy = 34,
	Scarf = 35,
	Hat = 36,
	Glasses = 37,
	AlarmClock = 38,
	Trumpet = 39,
	Snowman = 40,
	Gear = 41,
	Map = 42,
	Gem = 43, -- валюта Crystals
	Gift = 44, -- ежедневная награда
	Boots = 45, -- стат Snow Boots
	DeepPockets = 46,
	StrongArms = 47,
	TipJar = 48,
	CrystalSense = 49,
	Leave = 50,
	ToolSnowPusher = 51,
	ToolSnowblower = 52,
	Daily = 53,
	ArrowRight = 54,
	ArrowLeft = 55,
	Players = 56,
	Mountain = 57,
	Flag = 58,
	Minus = 59,
	Pause = 60,
	Wrench = 61,
	ChevronDown = 62,
	Home = 63,
	SnowBoots = 45,
	ToolHand = 14,
	ToolShovel = 5,
}

-- Full colour artwork for inventory, keepsakes and selected large illustrations.
Ui.Images = {
	-- first set
	Gem = 133085172126638, -- crystal
	Cash = 89224857977728, -- cash
	Gift = 139885889368215, -- daily
	Backpack = 73639742592665, -- backpack
	DeepPockets = 100805625057757, -- deep_pockets
	SnowBoots = 112649169607706, -- snow_boots
	StrongArms = 70728310571525, -- strong_arms
	TipJar = 134781808339154, -- tip_jar
	CrystalSense = 97715242593931, -- crystal_sense
	-- batch A
	Shop = 128856039730417, -- shop
	Invite = 120219122516478, -- invite
	Upgrade = 107819005320627, -- upgrade
	Play = 97270969432897, -- play
	Music = 137571123021384, -- music
	Snow = 124619842699078, -- snow
	Clock = 125899334483523, -- clock
	Journal = 136273357432131, -- journal
	-- tools: the same pictures are the Tool.TextureId of ServerStorage.SnowTools (set in the place)
	ToolHand = 133350080758733, -- tool_hand
	ToolShovel = 93930405189267, -- tool_shovel
	ToolSnowPusher = 109010347686270, -- tool_snow_pusher
	ToolSnowblower = 78468385581161, -- tool_snowblower
	-- batch B
	Close = 92528026371752, -- close
	Check = 102665838410405, -- check
	Lock = 134352986867647, -- lock
	Star = 90156336012630, -- star
	Question = 95690663402675, -- question
	Robux = 99547705389475, -- robux
	Gear = 123936024696812, -- gear
	Map = 86931973463384, -- map
	Tasks = 106248842224458, -- tasks
	Tips = 97611403467419, -- tips
	Leave = 114141762248645, -- leave
	-- batch C
	Melter = 102860499795535, -- melter
	Hand = 123482546549324, -- fx_hand
	Boost = 127060219315314, -- fx_boost
	Range = 83224713363587, -- fx_range
	Width = 108544705029189, -- fx_width
	AutoSell = 95680279618339, -- autosell
	Vip = 74223169432799, -- vip
	CashS = 98735016004724, -- cash_s
	CashM = 104227861145323, -- cash_m
	CashL = 84685803721342, -- cash_l
	Blizzard = 119403939666803, -- blizzard
} :: { [string]: number }
local BUTTON_COLORS = {
	green = { Ui.Color.green, Ui.Color.greenDark, Ui.Color.text },
	amber = { Ui.Color.amber, Ui.Color.amberDark, Ui.Color.ink },
	red = { Ui.Color.red, Ui.Color.redDark, Ui.Color.text },
	blue = { Ui.Color.blue, Ui.Color.blueDark, Ui.Color.text },
	paper = { Ui.Color.card, Ui.Color.surfaceLine, Ui.Color.ink },
	gray = { Ui.Color.gray, Ui.Color.grayDark, Ui.Color.inkSoft },
	night = { Ui.Color.nightRaised, Ui.Color.nightDeep, Ui.Color.text },
}
export type ButtonColor = "green" | "amber" | "red" | "blue" | "paper" | "gray" | "night"
-- Button kinds by meaning; "disabled" does not press and answers with the error sound
export type ButtonKind = "primary" | "secondary" | "danger" | "reward" | "neutral" | "disabled"
local KIND_COLORS: { [string]: ButtonColor } = {
	primary = "red",
	secondary = "blue",
	danger = "red",
	reward = "amber",
	neutral = "paper",
	disabled = "gray",
}

-- ============================================================
-- Motion: standard animations. With the Roblox "Reduce Motion" setting on, they finish at once
-- ============================================================
local Motion = {}
Ui.Motion = Motion

function Motion.reduced(): boolean
	local ok, value = pcall(function()
		return GuiService.ReducedMotionEnabled
	end)
	return ok and value == true
end

function Motion.tween(
	inst: Instance,
	time: number,
	goal: { [string]: any },
	style: Enum.EasingStyle?,
	direction: Enum.EasingDirection?
): Tween
	local info = TweenInfo.new(
		if Motion.reduced() then 0 else time,
		style or Enum.EasingStyle.Quad,
		direction or Enum.EasingDirection.Out
	)
	local tween = TweenService:Create(inst, info, goal)
	tween:Play()
	return tween
end

-- Press: down to 0.94 in 0.06 s; release back to `rest` in 0.12 s with a small overshoot
function Motion.press(scale: UIScale, down: boolean, rest: number?)
	if down then
		Motion.tween(scale, 0.06, { Scale = 0.94 })
	else
		Motion.tween(scale, 0.12, { Scale = rest or 1 }, Enum.EasingStyle.Back)
	end
end

-- Reward pop: from 0.6 of the size up past it and back, 0.3 s
function Motion.pop(scale: UIScale, target: number?)
	local to = target or 1
	scale.Scale = if Motion.reduced() then to else to * 0.6
	Motion.tween(scale, 0.3, { Scale = to }, Enum.EasingStyle.Back)
end

-- Window open: let the cover settle without an elastic bounce
function Motion.open(scale: UIScale, target: number?)
	local to = target or 1
	scale.Scale = if Motion.reduced() then to else to * 0.955
	Motion.tween(scale, 0.225, { Scale = to }, Enum.EasingStyle.Quart)
end

-- Window close: down to 0.95 in 0.12 s, then `done` (hide the window there); the scale is put back
function Motion.close(scale: UIScale, target: number?, done: () -> ())
	local to = target or 1
	local tween = Motion.tween(scale, 0.12, { Scale = to * 0.95 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	tween.Completed:Once(function()
		done()
		scale.Scale = to
	end)
end

-- Number in a label counts from one value to another (0.4 s); a newer count on the same label wins
function Motion.countUp(label: TextLabel, from: number, to: number, duration: number?, format: ((number) -> string)?)
	local text = format or function(n: number): string
		return tostring(math.floor(n + 0.5))
	end
	local token = ((label:GetAttribute("CountToken") :: number?) or 0) + 1
	label:SetAttribute("CountToken", token)
	local total = duration or 0.4
	if Motion.reduced() or total <= 0 then
		label.Text = text(to)
		return
	end
	task.spawn(function()
		local started = os.clock()
		while label.Parent and label:GetAttribute("CountToken") == token do
			local share = math.min((os.clock() - started) / total, 1)
			label.Text = text(from + (to - from) * share)
			if share >= 1 then
				break
			end
			RunService.Heartbeat:Wait()
		end
	end)
end

-- ============================================================
-- Local UI and world cues share one output and a bounded set of voices.
local Sound = require(script:WaitForChild("Soundscape"))
Ui.Sound = Sound

-- ============================================================
-- Базовые помощники
-- ============================================================
function Ui.new(class: string, props: { [string]: any }, children: { any }?): any
	local inst: any = Instance.new(class)
	for k, v in props do
		if k ~= "Parent" then
			inst[k] = v
		end
	end
	if children then
		for _, child in children do
			child.Parent = inst
		end
	end
	inst.Parent = props.Parent
	return inst
end

function Ui.corner(radius: number | "full"): Instance
	return Ui.new("UICorner", { CornerRadius = if radius == "full" then UDim.new(1, 0) else UDim.new(0, radius) })
end

-- Тёмный контур рамки
function Ui.border(thickness: number?, color: Color3?): Instance
	return Ui.new("UIStroke", {
		Color = color or Ui.Color.outline,
		Thickness = thickness or 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		LineJoinMode = Enum.LineJoinMode.Round,
	})
end

function Ui.label(props: { [string]: any }, children: { any }?): TextLabel
	props.BackgroundTransparency = props.BackgroundTransparency or 1
	props.FontFace = props.FontFace or Ui.Font.heavy
	props.TextColor3 = props.TextColor3 or Ui.Color.text
	props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
	return Ui.new("TextLabel", props, children)
end

-- Colour illustrations use an Art suffix. Keep marks readable when a price changes
-- from full-colour Robux to a one-colour lock, or a hidden find is revealed.
local function inkFor(parent: Instance?): Color3
	while parent and parent:IsA("GuiObject") do
		if parent.BackgroundTransparency < 0.8 then
			local c = parent.BackgroundColor3
			return if c.R * 0.3 + c.G * 0.6 + c.B * 0.1 > 0.6 then Ui.Color.ink else Ui.Color.text
		end
		parent = parent.Parent
	end
	return Ui.Color.ink
end

-- Artwork only. All lettering, prices and counters remain localised in Luau.
-- Sheet sources and sampling gutters: assets/ui/postcard.cjs and interiors.cjs.
local SOUVENIRS = "rbxassetid://98069917629561"
local STATIONERY = "rbxassetid://92487164193188"
local POSTCARD = "rbxassetid://91813477787016"
local prints: { [string]: { number } } = {
	StampShop = { 0, 0 },
	StampUpgrades = { 256, 0 },
	StampDaily = { 512, 0 },
	StampInvite = { 768, 0 },
	BackpackArt = { 0, 256 },
	JournalArt = { 256, 256 },
	ShopArt = { 512, 256 },
	CashArt = { 768, 256 },
	Ticket = { 0, 512, 640, 224 },
	GemArt = { 640, 512, 192, 224 },
	StarArt = { 832, 512, 192, 224 },
	Valley = { 8, 776, 1008, 240 },
}

local plates: { [string]: { number } } = {
	ChaletRoof = { 0, 0, 1024, 156 },
	Walnut = { 2, 162, 508, 188 },
	Postcard = { 515, 162, 378, 187 },
	Postmark = { 0, 352 },
	Seal = { 256, 352 },
	WaxStar = { 512, 352 },
	Holly = { 768, 352, 256, 156 },
	Tape = { 768, 512, 256, 80 },
	Dusk = { 4, 611, 744, 202 },
	Fibres = { 770, 610, 252, 252 },
	Etching = { 0, 824, 464, 176 },
	Flourish = { 480, 824, 248, 64 },
	BrassCorner = { 768, 872, 128, 128 },
	Seam = { 480, 900, 248, 94 },
}
local sheets: { [string]: string } = {}
for key, rect in plates do
	prints[key] = rect
	sheets[key] = STATIONERY
end
for i, name in
	{
		"DeepPocketsArt",
		"SnowBootsArt",
		"StrongArmsArt",
		"TipJarArt",
		"CrystalSenseArt",
		"GiftArt",
		"VipArt",
		"AutoSellArt",
		"BoostArt",
		"BlizzardArt",
		"CashSArt",
		"CashMArt",
		"CashLArt",
		"ChaletArt",
		"MittensArt",
		"LanternArt",
	}
do
	prints[name] = { ((i - 1) % 4) * 256, ((i - 1) // 4) * 256 }
	sheets[name] = SOUVENIRS
end

-- tools.cjs uses separate square textures for native Backpack slots. Keepsakes use
-- a single 4-column sheet, including the tiny in-world find labels.
local keepsakes = "rbxassetid://88437711596508"
for i, name in
	{
		"Mitten",
		"Keys",
		"Teddy",
		"Scarf",
		"Hat",
		"Glasses",
		"AlarmClock",
		"Trumpet",
		"Snowman",
		"Melter",
		"Snow",
		"Invite",
		"Clock",
		"Map",
		"Upgrade",
		"Grip",
		"Speed",
		"Aim",
		"Width",
		"Gear",
	}
do
	local rect = { ((i - 1) % 4) * 204 + 2, ((i - 1) // 4) * 204 + 2, 200, 200 }
	prints[name .. "Art"] = rect
	sheets[name .. "Art"] = keepsakes
	if i <= 9 then
		prints[name] = rect
		sheets[name] = keepsakes
	end
end

local function setPrint(image: ImageLabel, name: string)
	local rect = prints[name]
	image.Image = sheets[name] or POSTCARD
	image.ImageColor3 = Ui.Color.white
	image.ImageRectOffset = Vector2.new(rect[1], rect[2])
	image.ImageRectSize = Vector2.new(rect[3] or 256, rect[4] or 256)
end

function Ui.art(name: string, props: { [string]: any }): ImageLabel
	props.BackgroundTransparency = 1
	props.ScaleType = props.ScaleType or Enum.ScaleType.Fit
	local image: ImageLabel = Ui.new("ImageLabel", props)
	setPrint(image, name)
	return image
end

-- Insert under the lettering of a sheet, never into a layout of rows.
function Ui.paper(parent: GuiObject)
	Ui.art("Fibres", {
		Name = "Paper",
		Size = UDim2.fromScale(1, 1),
		ScaleType = Enum.ScaleType.Tile,
		TileSize = UDim2.fromOffset(158, 158),
		ImageTransparency = 0.74,
		Parent = parent,
	})
end

function Ui.setIcon(image: any, name: string)
	if prints[name] then
		setPrint(image, name)
		return
	end
	local icons: { [string]: number } = Ui.Icons
	local index = icons[name]
	local art = string.match(name, "^(.+)Art$")
	if art or name == "Robux" or string.sub(name, 1, 4) == "Tool" then
		local id = Ui.Images[art or name]
		if id then
			image.Image = "rbxassetid://" .. id
			image.ImageColor3 = Ui.Color.white
			image.ImageRectOffset = Vector2.zero
			image.ImageRectSize = Vector2.zero
			return
		end
	end
	if index == nil then
		warn("[Ui] нет иконки " .. name)
		index = Ui.Icons.Question
	end
	if image.Image ~= Ui.ATLAS then
		image.ImageColor3 = inkFor(image.Parent)
	end
	image.Image = Ui.ATLAS
	image.ImageRectOffset = Vector2.new((index % 8) * Ui.CELL, (index // 8) * Ui.CELL)
	image.ImageRectSize = Vector2.new(Ui.CELL, Ui.CELL)
end

function Ui.icon(name: string, props: { [string]: any }?): ImageLabel
	local p: { [string]: any } = props or {}
	p.BackgroundTransparency = 1
	p.ScaleType = Enum.ScaleType.Fit
	local image = Ui.new("ImageLabel", p)
	Ui.setIcon(image, name)
	if p.ImageColor3 then
		image.ImageColor3 = p.ImageColor3
	end
	return image
end

-- A four-point highlight, sized in design pixels and clear of the input layer.
function Ui.spark(parent: GuiObject, position: UDim2, size: number, color: Color3)
	for _, fraction in { Vector2.new(0.16, 1), Vector2.new(0.78, 0.16), Vector2.new(0.4, 0.4) } do
		Ui.new("Frame", {
			Name = "Glint",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = position,
			Rotation = if fraction.X == fraction.Y then 45 else 0,
			Size = UDim2.fromOffset(math.max(1, size * fraction.X), math.max(1, size * fraction.Y)),
			BackgroundColor3 = color,
			BorderSizePixel = 0,
			Parent = parent,
		})
	end
end

-- Fold the back of a sheet into the binding. Its width is relative to the
-- page, so a live rotation never changes positions of the real controls.
function Motion.turnPage(parent: Frame, forward: boolean, top: number?, bottom: number?)
	local previous = parent:FindFirstChild("TurningLeaf")
	if previous then
		previous:Destroy()
	end
	if Motion.reduced() then
		return
	end
	local side = if forward then 0 else 1
	local leaf = Ui.new("Frame", {
		Name = "TurningLeaf",
		ZIndex = 10,
		BackgroundColor3 = Ui.Color.paper,
		AnchorPoint = Vector2.new(side, 0),
		Position = UDim2.new(side, 0, 0, top or 0),
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Size = UDim2.new(0.36, 0, 1, -(top or 0) - (bottom or 0)),
		Parent = parent,
	})
	Ui.paper(leaf)
	Ui.new("UIGradient", {
		Rotation = if forward then 0 else 180,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromHex("CEBC9C")),
			ColorSequenceKeypoint.new(0.78, Ui.Color.white),
			ColorSequenceKeypoint.new(1, Color3.fromHex("D9C7A9")),
		}),
		Parent = leaf,
	})
	local shadow = Ui.new("Frame", {
		Name = "Edge",
		AnchorPoint = Vector2.new(1 - side, 0),
		Position = UDim2.fromScale(1 - side, 0),
		Size = UDim2.new(0, 6, 1, 0),
		BackgroundColor3 = Ui.Color.woodDark,
		BackgroundTransparency = 0.8,
		BorderSizePixel = 0,
		Parent = leaf,
	})
	Motion.tween(shadow, 0.18, { BackgroundTransparency = 1 })
	local tween = Motion.tween(leaf, 0.205, { Size = UDim2.new(0, 0, 1, leaf.Size.Y.Offset) }, Enum.EasingStyle.Cubic)
	tween.Completed:Once(function()
		leaf:Destroy()
	end)
end

-- A registered impression, not a scale on the button's hit area.
function Motion.stamp(image: ImageLabel)
	if Motion.reduced() then
		return
	end
	local scale = image:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	scale.Parent = image
	scale.Scale = 1.46
	image.ImageTransparency = 0.52
	Motion.tween(image, 0.09, { ImageTransparency = 0 })
	Motion.tween(scale, 0.16, { Scale = 1 }, Enum.EasingStyle.Back)
end

function Ui.paint(button: GuiObject, color: ButtonColor)
	local c = BUTTON_COLORS[color]
	button.BackgroundColor3 = c[1]
	local text = button:FindFirstChild("Text") :: TextLabel?
	if text then
		text.TextColor3 = c[3]
	end
	local icon = button:FindFirstChild("Icon") :: ImageLabel?
	if icon and icon.Image == Ui.ATLAS then
		icon.ImageColor3 = c[3]
	end
	local edge = button:FindFirstChildOfClass("UIStroke")
	if edge then
		edge.Color = c[2]
	end
end

-- Сменить вид кнопки по смыслу (например, «Купить» → недоступно): цвет и состояние disabled
function Ui.setKind(button: GuiObject, kind: ButtonKind)
	Ui.paint(button, KIND_COLORS[kind])
	button:SetAttribute("Disabled", if kind == "disabled" then true else nil)
end

export type ButtonProps = {
	Name: string?,
	Kind: ButtonKind?,
	Color: ButtonColor?,
	Text: string?,
	TextSize: number?,
	Icon: string?,
	IconSize: number?,
	Radius: number?,
	Size: UDim2,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	LayoutOrder: number?,
	Parent: Instance?,
}

-- Visible labels and glyphs share a single foreground colour.
function Ui.button(p: ButtonProps): TextButton
	local color: ButtonColor = p.Color or (if p.Kind then KIND_COLORS[p.Kind] else "red")
	local c = BUTTON_COLORS[color]
	local button = Ui.new("TextButton", {
		Name = p.Name or "Button",
		Size = p.Size,
		Position = p.Position or UDim2.new(),
		AnchorPoint = p.AnchorPoint or Vector2.zero,
		LayoutOrder = p.LayoutOrder or 0,
		BackgroundColor3 = c[1],
		AutoButtonColor = false,
		Text = "",
		Parent = p.Parent,
	}, { Ui.corner(p.Radius or Ui.Radius.button), Ui.border(Ui.Stroke.button, c[2]) })
	local scale = Ui.new("UIScale", { Parent = button })

	local iconSize = p.IconSize or 0
	if p.Icon then
		local onlyIcon = p.Text == nil
		Ui.icon(p.Icon, {
			Name = "Icon",
			AnchorPoint = Vector2.new(if onlyIcon then 0.5 else 0, 0.5),
			Position = if onlyIcon then UDim2.new(0.5, 0, 0.5, 0) else UDim2.new(0, 12, 0.5, 0),
			Size = if iconSize > 0 then UDim2.fromOffset(iconSize, iconSize) else UDim2.fromScale(0.7, 0.7),
			SizeConstraint = if iconSize > 0 then Enum.SizeConstraint.RelativeXY else Enum.SizeConstraint.RelativeYY,
			Parent = button,
		})
	end
	if p.Text then
		local left = if p.Icon then (if iconSize > 0 then iconSize + 14 else 0) else 10
		local text = Ui.label({
			Name = "Text",
			Position = UDim2.new(0, left, 0, 0),
			Size = UDim2.new(1, -left - 10, 1, 0),
			Text = p.Text,
			TextSize = p.TextSize or 22,
			TextColor3 = c[3],
			TextXAlignment = Enum.TextXAlignment.Center,
			TextWrapped = true,
			Parent = button,
		})
		-- Иконка без заданного размера: квадрат по высоте, текст справа от неё
		if p.Icon and iconSize == 0 then
			text.Position = UDim2.new()
			text.Size = UDim2.new(1, -10, 1, 0)
			Ui.new("UIPadding", { PaddingLeft = UDim.new(0.7, 0), Parent = text })
		end
	end

	if p.Kind == "disabled" then
		button:SetAttribute("Disabled", true)
	end

	local hover = false
	local function rest(): number
		return if hover and not button:GetAttribute("Disabled") then 1.03 else 1
	end
	button.MouseButton1Down:Connect(function()
		if not button:GetAttribute("Disabled") then
			Motion.press(scale, true)
		end
	end)
	local function release()
		Motion.press(scale, false, rest())
	end
	button.MouseButton1Up:Connect(release)
	button.MouseLeave:Connect(release)
	-- hover only for a real mouse pointer (touch sends no MouseMovement)
	button.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement then
			hover = true
			Motion.tween(scale, 0.1, { Scale = rest() })
		end
	end)
	button.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement then
			hover = false
			Motion.tween(scale, 0.1, { Scale = 1 })
		end
	end)
	button.Activated:Connect(function()
		-- A handler can disable its own button as soon as the RPC starts.
		-- Only the response can tell us whether the action failed.
		if not button:GetAttribute("Disabled") and not button:GetAttribute("Quiet") then
			-- The action itself may open a window or turn a page on this signal.
			task.defer(Sound.play, "click")
		end
	end)
	return button
end

function Ui.pill(props: { [string]: any }, children: { any }?): Frame
	props.BackgroundColor3 = props.BackgroundColor3 or Ui.Color.nightRaised
	props.BackgroundTransparency = props.BackgroundTransparency or 0.1
	local frame = Ui.new("Frame", props, children)
	Ui.corner(Ui.Radius.button).Parent = frame
	Ui.border(1).Parent = frame
	return frame
end

-- Красная метка в углу кнопки: точка или «!» (награда ждёт, хватает денег). Создаётся скрытой
function Ui.badge(parent: GuiObject, text: string?): TextLabel
	return Ui.label({
		Name = "Badge",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -6, 0, 6),
		Size = UDim2.fromOffset(28, 28),
		BackgroundTransparency = 0,
		BackgroundColor3 = Ui.Color.red,
		Text = text or "",
		TextSize = 18,
		TextColor3 = Ui.Color.white,
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
		ZIndex = parent.ZIndex + 3,
		Parent = parent,
	}, { Ui.corner("full"), Ui.border(Ui.Stroke.chip) })
end

-- Полоса прогресса: возвращает рамку и функцию set(доля, цвет?)
function Ui.bar(props: { [string]: any }): (Frame, (number, Color3?) -> ())
	props.BackgroundColor3 = props.BackgroundColor3 or Ui.Color.nightDeep
	local frame = Ui.new("Frame", props, { Ui.corner(3) })
	local fill = Ui.new("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Ui.Color.white,
		Parent = frame,
	}, { Ui.corner(3) })
	local function set(share: number, color: Color3?)
		share = math.clamp(share, 0, 1)
		fill.Visible = share > 0
		fill.Size = UDim2.fromScale(share, 1)
		fill.BackgroundColor3 = color or Ui.Color.gold
	end
	return frame, set
end

-- Масштаб под экран: макеты рисовались под 1280x720, телефон в альбомной ~844x390
function Ui.screenScale(minScale: number?, maxScale: number?): number
	local camera = workspace.CurrentCamera
	local vp = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	return math.clamp(math.min(vp.X / 1280, vp.Y / 720), minScale or 0.6, maxScale or 1.2)
end

-- UIScale, который сам следит за размером экрана
function Ui.autoScale(parent: Instance, minScale: number?, maxScale: number?): UIScale
	local scale = Ui.new("UIScale", { Parent = parent })
	local function update()
		scale.Scale = Ui.screenScale(minScale, maxScale)
	end
	update()
	local camera = workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(update)
	end
	return scale
end

-- Число с пробелами по тысячам: 12726 → «12 726»
function Ui.number(n: number): string
	local s = tostring(math.floor(n))
	local sign = ""
	if string.sub(s, 1, 1) == "-" then
		sign = "-"
		s = string.sub(s, 2)
	end
	local out = string.reverse((string.gsub(string.reverse(s), "(%d%d%d)", "%1 ")))
	return sign .. (string.gsub(out, "^ ", ""))
end

-- ============================================================
-- Currency pill: icon + number (thousands with spaces) + optional tag (multiplier). One part for Cash and Crystals
-- ============================================================
export type CurrencyPill = {
	frame: Frame,
	-- nil shows "..." (not loaded yet); animate counts up from the shown value
	set: (value: number?, animate: boolean?) -> (),
	setTag: (text: string?) -> (),
}

function Ui.currencyPill(icon: string, props: { [string]: any }): CurrencyPill
	local size: UDim2 = props.Size or UDim2.fromOffset(0, 60)
	local height = size.Y.Offset
	props.Size = size
	props.AutomaticSize = Enum.AutomaticSize.X
	local frame = Ui.pill(props)
	Ui.new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = frame,
	})
	Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 7), PaddingRight = UDim.new(0, 16), Parent = frame })
	local iconSize = math.floor(height * 0.59)
	Ui.icon(
		if Ui.Images[icon] then icon .. "Art" else icon,
		{ Name = "Icon", Size = UDim2.fromOffset(iconSize, iconSize), LayoutOrder = 1, Parent = frame }
	)
	local amount = Ui.label({
		Name = "Amount",
		FontFace = Ui.Font.numbers,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromOffset(0, height),
		AutomaticSize = Enum.AutomaticSize.X,
		Text = "...",
		TextSize = math.floor(height * 0.5),
		LayoutOrder = 2,
		Parent = frame,
	}, { Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 2), PaddingRight = UDim.new(0, 2) }) })
	local tag = Ui.label({
		Name = "Tag",
		Size = UDim2.fromOffset(0, math.floor(height * 0.44)),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 0,
		BackgroundColor3 = Ui.Color.amber,
		Text = "",
		TextSize = math.floor(height * 0.25),
		TextColor3 = Ui.Color.ink,
		LayoutOrder = 3,
		Visible = false,
		Parent = frame,
	}, {
		Ui.corner(8),
		Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 7), PaddingRight = UDim.new(0, 7) }),
	})

	local shown: number? = nil
	local function set(value: number?, animate: boolean?)
		if value == nil then
			amount:SetAttribute("CountToken", ((amount:GetAttribute("CountToken") :: number?) or 0) + 1)
			amount.Text = "..."
		elseif animate and shown ~= nil and value ~= shown then
			Motion.countUp(amount, shown, value, nil, Ui.number)
		else
			Motion.countUp(amount, value, value, 0, Ui.number)
		end
		shown = value
	end
	local function setTag(text: string?)
		tag.Visible = text ~= nil and text ~= ""
		tag.Text = text or ""
	end
	return { frame = frame, set = set, setTag = setTag }
end

-- ============================================================
-- Toasts: one stack per screen. Cash "+N" is a single toast with a running sum (never queued);
-- other toasts queue, at most TOAST_VISIBLE on screen. Callers pass ready (localized) text
-- ============================================================
export type ToastKind = "info" | "reward" | "error"
export type Toasts = {
	holder: Frame,
	-- big = a larger toast for a find or a reward
	show: (text: string, kind: ToastKind?, icon: string?, big: boolean?, cue: string?) -> (),
	cash: (amount: number) -> (),
	setCompact: (active: boolean) -> (),
	setRestingPosition: (value: UDim2) -> (),
}

local TOAST_TIME = 2.2
local TOAST_VISIBLE = 2
local TOAST_QUEUE_MAX = 4 -- older waiting toasts are dropped: late news is worse than no news
local TOAST_STYLE: { [string]: { Color3 } } = {
	info = { Ui.Color.nightRaised, Ui.Color.text },
	reward = { Ui.Color.amber, Ui.Color.ink },
	error = { Ui.Color.red, Ui.Color.white },
}

function Ui.toasts(parent: ScreenGui, position: UDim2?): Toasts
	local holder: Frame = Ui.new("Frame", {
		Name = "Toasts",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = position or UDim2.new(0.5, 0, 0, 70),
		Size = UDim2.fromOffset(700, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Parent = parent,
	})
	Ui.new("UIListLayout", {
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Padding = UDim.new(0, 8),
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = holder,
	})
	local holderScale = Ui.autoScale(holder, 0.75, 1.2)
	-- Leave room for the icon and both margins, even during a rotation.
	-- Only long messages wrap. A short cash sum stays on a small ticket.
	local function fitMessage(label: TextLabel)
		local limit = math.max(140, math.floor((parent.AbsoluteSize.X - 24) / holderScale.Scale) - 84)
		local extent =
			TextService:GetTextSize(label.Text, label.TextSize, Enum.Font.BuilderSansExtraBold, Vector2.new(4096, 256))
		local width = math.ceil(extent.X) + 6
		label.TextScaled = width > limit
		label.Size = UDim2.fromOffset(math.min(width, limit), label.Size.Y.Offset)
	end
	local function fitMessages()
		for _, child in holder:GetChildren() do
			local message = child:FindFirstChild("Text")
			if message and message:IsA("TextLabel") then
				fitMessage(message)
			end
		end
	end
	parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitMessages)
	holderScale:GetPropertyChangedSignal("Scale"):Connect(fitMessages)

	local function make(
		text: string,
		kind: ToastKind,
		icon: string?,
		order: number,
		big: boolean?
	): (Frame, TextLabel, UIScale)
		local style = TOAST_STYLE[kind]
		local height = if big then 66 else 50
		local iconSize = if big then 40 else 28
		local frame = Ui.pill({
			Name = "Toast",
			LayoutOrder = order,
			Size = UDim2.fromOffset(0, height),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundColor3 = style[1],
			BackgroundTransparency = if kind == "info" then 0.1 else 0,
			Parent = holder,
		})
		Ui.new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 6),
			SortOrder = Enum.SortOrder.LayoutOrder,
			Parent = frame,
		})
		Ui.new("UIPadding", {
			PaddingLeft = UDim.new(0, if icon then 14 else 20),
			PaddingRight = UDim.new(0, 20),
			Parent = frame,
		})
		if icon then
			Ui.icon(icon, {
				Name = "Icon",
				Size = UDim2.fromOffset(iconSize, iconSize),
				LayoutOrder = 1,
				Parent = frame,
			})
		end
		local label = Ui.label({
			Name = "Text",
			Size = UDim2.fromOffset(0, height),
			TextWrapped = true,
			Text = text,
			TextSize = if big then 28 else 24,
			TextColor3 = style[2],
			LayoutOrder = 2,
			Parent = frame,
		})
		Ui.new("UITextSizeConstraint", { MaxTextSize = label.TextSize, Parent = label })
		fitMessage(label)
		local scale: UIScale = Ui.new("UIScale", { Parent = frame })
		Motion.pop(scale)
		return frame, label, scale
	end

	type Waiting = { text: string, kind: ToastKind, icon: string?, big: boolean?, cue: string? }
	local queue: { Waiting } = {}
	local visible = 0
	local limit = TOAST_VISIBLE
	local order = 0

	local function pump()
		while visible < limit and #queue > 0 do
			local item = table.remove(queue, 1) :: Waiting
			visible += 1
			order += 1
			local frame = make(item.text, item.kind, item.icon, order, item.big)
			if item.kind ~= "info" then
				Sound.play(item.cue or item.kind)
			end
			task.delay(TOAST_TIME, function()
				frame:Destroy()
				visible -= 1
				pump()
			end)
		end
	end

	local function show(text: string, kind: ToastKind?, icon: string?, big: boolean?, cue: string?)
		local item: Waiting = { text = text, kind = kind or "info", icon = icon, big = big, cue = cue }
		table.insert(queue, item)
		while #queue > TOAST_QUEUE_MAX do
			table.remove(queue, 1)
		end
		pump()
	end

	-- Cash: always above the other toasts; a new amount adds to the sum on screen and restarts its time
	local cashFrame: Frame? = nil
	local cashLabel: TextLabel? = nil
	local cashScale: UIScale? = nil
	local cashSum = 0
	local cashToken = 0
	local function cash(amount: number)
		if amount <= 0 then
			return
		end
		cashToken += 1
		local my = cashToken
		if cashFrame and cashFrame.Parent and cashLabel and cashScale then
			cashSum += amount
			cashLabel.Text = "+" .. Ui.number(cashSum)
			fitMessage(cashLabel)
			Motion.pop(cashScale)
		else
			cashSum = amount
			cashFrame, cashLabel, cashScale = make("+" .. Ui.number(cashSum), "reward", "Cash", -1)
		end
		task.delay(TOAST_TIME, function()
			if my == cashToken and cashFrame then
				cashFrame:Destroy()
				cashFrame = nil
			end
		end)
	end

	-- Keep a purchase response visible above the open journal without covering its page.
	local restingPosition = holder.Position
	local compact = false
	local function positionStack()
		local vp = parent.AbsoluteSize
		local top = if vp.Y > vp.X * 1.2 then GuiService:GetGuiInset().Y else 0
		holder.Position = if compact then UDim2.new(0.5, 0, 0, top + 6) else restingPosition
	end
	local function setRestingPosition(value: UDim2)
		restingPosition = value
		positionStack()
	end
	local function setCompact(active: boolean)
		compact = active
		positionStack()
		limit = if active then 1 else TOAST_VISIBLE
		pump()
	end
	return {
		holder = holder,
		show = show,
		cash = cash,
		setCompact = setCompact,
		setRestingPosition = setRestingPosition,
	}
end

-- ============================================================
-- Tabs: a row or a column of tab buttons. The selected tab differs by shape and colour:
-- gold and longer (column, it grows to the left: the frame is right-aligned) or taller (row, narrow).
-- The label is navy without an outline in both states. Modes: "column" (side bookmarks), "row", "narrow" (narrow)
-- ============================================================
export type TabItem = { Id: string, Text: string, Icon: string? }
export type TabMode = "column" | "row" | "narrow" | "portrait"
export type Tabs = {
	frame: Frame,
	buttons: { [string]: TextButton },
	select: (id: string) -> (),
	selected: () -> string?,
	setMode: (mode: TabMode) -> (),
}

type TabSize = { w: number, h: number, wSel: number, hSel: number, gap: number }
local TAB_SIZE: { [TabMode]: TabSize } = {
	column = { w = 246, h = 64, wSel = 274, hSel = 64, gap = 12 },
	row = { w = 214, h = 60, wSel = 214, hSel = 64, gap = 10 },
	portrait = { w = 64, h = 58, wSel = 64, hSel = 62, gap = 7 },
	narrow = { w = 140, h = 62, wSel = 140, hSel = 64, gap = 7 },
}

function Ui.tabs(parent: Instance, items: { TabItem }, onSelect: ((id: string) -> ())?): Tabs
	local frame: Frame = Ui.new("Frame", { Name = "Tabs", BackgroundTransparency = 1, Parent = parent })
	local list: UIListLayout = Ui.new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Parent = frame })
	local buttons: { [string]: TextButton } = {}
	local mode: TabMode = "column"
	local selectedId: string? = nil

	local function apply()
		local size = TAB_SIZE[mode]
		local column = mode == "column"
		local portrait = mode == "portrait"
		list.FillDirection = if column then Enum.FillDirection.Vertical else Enum.FillDirection.Horizontal
		list.VerticalAlignment = if column then Enum.VerticalAlignment.Top else Enum.VerticalAlignment.Bottom
		list.HorizontalAlignment = if column then Enum.HorizontalAlignment.Right else Enum.HorizontalAlignment.Left
		list.Padding = UDim.new(0, size.gap)
		local n = #items
		frame.Size = if column
			then UDim2.fromOffset(size.wSel, n * size.h + (n - 1) * size.gap)
			else UDim2.fromOffset(n * size.w + (n - 1) * size.gap, size.hSel)
		for id, button in buttons do
			local sel = id == selectedId
			button.Size = UDim2.fromOffset(if sel then size.wSel else size.w, if sel then size.hSel else size.h)
			Ui.paint(button, if sel then "amber" else "paper")
			local seam = button:FindFirstChild("Stitch") :: ImageLabel
			seam.ImageTransparency = if sel then 0.1 else 0.58
			local icon = button:FindFirstChild("Icon") :: ImageLabel?
			local label = button:FindFirstChild("Label") :: TextLabel?
			if icon then
				local side = if portrait then 43 elseif column then 48 elseif mode == "narrow" then 26 else 38
				icon.Size = UDim2.fromOffset(side, side)
				icon.AnchorPoint = Vector2.new(if portrait then 0.5 else 0, 0.5)
				icon.Position = if portrait
					then UDim2.fromScale(0.5, 0.5)
					else UDim2.new(0, if column then 15 elseif mode == "narrow" then 7 else 13, 0.5, 0)
			end
			if label then
				label.Visible = not portrait or not icon
				local narrow = mode == "narrow"
				local pad = if not icon then 14 elseif column then 71 elseif narrow then 36 else 58
				label.Position = UDim2.fromOffset(pad, 0)
				label.Size = UDim2.new(1, -pad - (if narrow then 6 else 13), 1, 0)
				-- Auto-fit can wrap the last letter of a single Russian word to a second line.
				label.TextScaled = not narrow
				if narrow then
					label.TextWrapped = false
					label.TextSize = Ui.TextSize.caption
				end
			end
		end
	end

	local function selectTab(id: string)
		local moving = selectedId ~= id and selectedId ~= nil
		selectedId = id
		apply()
		if moving then
			local button = buttons[id]
			local icon = button and button:FindFirstChild("Icon")
			if icon and icon:IsA("ImageLabel") and not Motion.reduced() then
				icon.Rotation = -10
				Motion.tween(icon, 0.24, { Rotation = 0 }, Enum.EasingStyle.Back)
			end
		end
	end

	for i, item in items do
		local button = Ui.button({
			Name = item.Id .. "Tab",
			Kind = "neutral",
			Radius = Ui.Radius.card,
			Size = UDim2.fromOffset(TAB_SIZE.column.w, TAB_SIZE.column.h),
			LayoutOrder = i,
			Parent = frame,
		})
		Ui.art(
			"Seam",
			{ Name = "Stitch", Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Stretch, Parent = button }
		)
		if item.Icon then
			Ui.icon(item.Icon, { Name = "Icon", Size = UDim2.fromOffset(28, 28), Parent = button })
		end
		Ui.label({
			Name = "Label",
			Text = item.Text,
			TextScaled = true,
			TextColor3 = Ui.Color.ink,
			Parent = button,
		}, { Ui.new("UITextSizeConstraint", { MaxTextSize = 22, MinTextSize = Ui.TextSize.caption }) })
		buttons[item.Id] = button
		button:SetAttribute("Quiet", true)
		button.Activated:Connect(function()
			if selectedId ~= item.Id then
				Sound.play("page")
			end
			selectTab(item.Id)
			if onSelect then
				onSelect(item.Id)
			end
		end)
	end
	apply()

	return {
		frame = frame,
		buttons = buttons,
		select = selectTab,
		selected = function(): string?
			return selectedId
		end,
		setMode = function(newMode: TabMode)
			mode = newMode
			apply()
		end,
	}
end

-- ============================================================
-- Card: a rounded card with a border and four states
-- ============================================================
export type CardState = "normal" | "selected" | "locked" | "done"

function Ui.setCardState(card: GuiObject, state: CardState)
	local stroke = card:FindFirstChild("Border") :: UIStroke?
	card.BackgroundColor3 = if state == "selected"
		then Ui.Color.greenLight
		elseif state == "locked" then Ui.Color.surface
		else Ui.Color.card
	if stroke then
		stroke.Color = if state == "selected" or state == "done" then Ui.Color.greenDark else Ui.Color.surfaceLine
	end
end

-- clickable = true makes it a button (Activated)
function Ui.card(props: { [string]: any }, clickable: boolean?, radius: number?): GuiObject
	if clickable then
		props.Text = ""
		props.AutoButtonColor = false
	end
	local card: GuiObject = Ui.new(if clickable then "TextButton" else "Frame", props)
	Ui.corner(radius or Ui.Radius.card).Parent = card
	local stroke = Ui.border(Ui.Stroke.card, Ui.Color.surfaceLine)
	stroke.Name = "Border"
	stroke.Parent = card
	Ui.setCardState(card, "normal")
	return card
end

-- ============================================================
-- Price button: a buy button with states. buy — green with the currency icon; need — grey (not enough);
-- owned — white with a check; max — gold with a star; locked — grey with a lock. The caller gives the text.
-- ============================================================
export type PriceState = "buy" | "need" | "owned" | "max" | "locked"
export type PriceButton = { button: TextButton, set: (state: PriceState, text: string) -> () }

local PRICE_KIND: { [string]: ButtonKind } = {
	buy = "primary",
	need = "disabled",
	owned = "neutral",
	max = "reward",
	locked = "disabled",
}

function Ui.priceButton(currencyIcon: string, props: ButtonProps): PriceButton
	props.Icon = currencyIcon
	props.IconSize = props.IconSize or 30
	props.Text = props.Text or ""
	local button = Ui.button(props)
	local icon = button:FindFirstChild("Icon") :: ImageLabel
	local label = button:FindFirstChild("Text") :: TextLabel
	local function set(state: PriceState, text: string)
		Ui.setIcon(
			icon,
			if state == "owned"
				then "Check"
				elseif state == "max" then "Star"
				elseif state == "locked" then "Lock"
				else currencyIcon
		)
		label.Text = text
		Ui.setKind(button, PRICE_KIND[state])
	end
	return { button = button, set = set }
end

-- Keep every icon picture loaded, so that the first toast or card does not show an empty icon (a first use
-- took about 0.4 s to load). The pictures sit as 2-pixel, almost transparent labels in the screen corner in
-- their own ScreenGui: the engine loads and keeps only pictures that are drawn (off screen or fully
-- transparent ones stay unloaded, and ContentProvider:PreloadAsync alone did not help). Measured 2026-11-12:
-- with the cache a new icon is loaded in one frame.
local iconCache: ScreenGui? = nil
function Ui.preloadIcons()
	if iconCache or not RunService:IsClient() then
		return
	end
	local gui: ScreenGui = Ui.new("ScreenGui", {
		Name = "UiIconCache",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = -100,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})
	iconCache = gui
	Sound.start()
	Ui.icon("Snow", { Size = UDim2.fromOffset(2, 2), ImageTransparency = 0.98, Parent = gui })
	for _, name in { "Ticket", "GiftArt", "Seal", "SnowArt" } do
		Ui.art(name, { Size = UDim2.fromOffset(2, 2), ImageTransparency = 0.98, Parent = gui })
	end
	for name, id in Ui.Images do
		if id ~= 0 and not prints[name .. "Art"] then
			Ui.new("ImageLabel", {
				Name = name,
				Size = UDim2.fromOffset(2, 2),
				BackgroundTransparency = 1,
				Image = "rbxassetid://" .. id,
				ImageTransparency = 0.98,
				Parent = gui,
			})
		end
	end
end

-- ============================================================
-- Window: one way to show a window in both places.
--   * dim behind it (blocks clicks to the HUD) and a Modal button that frees the mouse in first person;
--   * scale rule: fit always wins; of the layouts given (normal, compact, narrow) the first whose fit is at
--     least 0.75 is used, else the last one at its fit; the scale never exceeds 1.2. OnLayout tells the caller
--     which layout is on, so it can reflow (fewer columns, tabs on top) instead of shrinking;
--   * open and close animation; only one Ui.window is open at a time;
--   * gamepad: on open the default selection (or the close button) is selected, ButtonB closes.
-- Plain = true: no panel and header, the caller draws its own frame inside root (the journal clipboard).
-- In Studio the workspace attribute DebugWindowLayout = "compact" or "narrow" forces a phone layout on a big screen.
-- ============================================================
export type WindowLayout = "normal" | "compact" | "narrow" | "portrait"
export type WindowProps = {
	Name: string,
	Size: Vector2,
	Compact: Vector2?,
	Narrow: Vector2?,
	Portrait: Vector2?,
	Title: string?,
	Icon: string?,
	Plain: boolean?,
	DisplayOrder: number?,
	OnLayout: ((layout: WindowLayout) -> ())?,
	OnOpen: (() -> ())?,
	OnClose: (() -> ())?,
}
export type Window = {
	gui: ScreenGui,
	root: Frame,
	body: Frame,
	closeButton: TextButton,
	layout: () -> WindowLayout,
	open: () -> (),
	close: () -> (),
	toggle: () -> (),
	isOpen: () -> boolean,
	setDefaultSelection: (object: GuiObject?) -> (),
}

local WINDOW_SCALE_FLOOR = 0.75
local WINDOW_SCALE_MAX = 1.2
local WINDOW_MARGIN = 24
local WINDOW_DIM = 0.4
local openWindow: Window? = nil
local windowChanged = Instance.new("BindableEvent")
Ui.windowChanged = windowChanged.Event
Ui.windowChanged:Connect(Sound.setModal)
function Ui.hasOpenWindow(): boolean
	return openWindow ~= nil
end

-- The advent cabinet projects slightly above the backboard. Reserve that space
-- when fitting the window and keep the title attached to the sign at any width.
function Ui.headerHeight(root: Frame, height: number)
	local header = root:FindFirstChild("Header") :: Frame
	if not header or not root:FindFirstChild("Body") then
		return
	end
	local body = root:FindFirstChild("Body") :: Frame
	local close = root:FindFirstChild("Close") :: TextButton
	header.Size = UDim2.new(1, 0, 0, height)
	body.Position = UDim2.fromOffset(0, height)
	body.Size = UDim2.new(1, 0, 1, -height)
	close.Position = UDim2.new(1, -36, 0, height / 2)
	local portrait = root.Size.X.Offset <= 500 and root.Size.X.Offset < root.Size.Y.Offset
	local icon = header:FindFirstChild("HeaderIcon") :: ImageLabel?
	if icon then
		local side = math.min(if portrait then 44 else 62, height - 14)
		icon.AnchorPoint = Vector2.new(0, 0.5)
		icon.Position = UDim2.new(0, if portrait then 12 else 16, 0.5, 0)
		icon.Size = UDim2.fromOffset(side, side)
	end
	local roof = header:FindFirstChild("Roof") :: ImageLabel?
	if roof then
		local h = height + (if portrait then 14 else 42)
		local title = header:FindFirstChild("Title") :: TextLabel
		roof.Size = UDim2.new(1, if portrait then 24 else 34, 0, h)
		title.Size = UDim2.new(0.52, 0, 0, math.round(h * 0.35))
		title.Position = UDim2.new(0.5, 0, 1, -math.round(h * 0.32))
		close.Position = UDim2.new(1, -36, 0, height - math.round(h * 0.32))
	else
		local title = header:FindFirstChild("Title") :: TextLabel
		local valley = header:FindFirstChild("Valley") :: ImageLabel
		local left = if not icon then 22 elseif portrait then 68 else 88
		title.Position = UDim2.fromOffset(left, 0)
		title.Size = if portrait then UDim2.new(1, -left - 78, 1, 0) else UDim2.new(0.56, -left, 1, 0)
		if portrait then
			valley.Size = UDim2.fromScale(0.44, 1)
		end
		valley.ImageTransparency = if portrait then 0.62 else 0
	end
end

local function bookCorners(parent: Frame)
	for i, corner in { Vector2.zero, Vector2.xAxis, Vector2.one, Vector2.yAxis } do
		Ui.art("BrassCorner", {
			Name = "BindingCorner",
			AnchorPoint = corner,
			Position = UDim2.fromScale(corner.X, corner.Y),
			Size = UDim2.fromOffset(42, 42),
			Rotation = (i - 1) * 90,
			ZIndex = 3,
			Parent = parent,
		})
	end
end

function Ui.window(p: WindowProps): Window
	local gui: ScreenGui = Ui.new("ScreenGui", {
		Name = p.Name,
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = p.DisplayOrder or 20,
		Enabled = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = Players.LocalPlayer:WaitForChild("PlayerGui"),
	})
	Ui.new("TextButton", {
		Name = "MouseUnlock",
		Size = UDim2.fromOffset(0, 0),
		BackgroundTransparency = 1,
		Text = "",
		Modal = true,
		Parent = gui,
	})
	local dim: Frame = Ui.new("Frame", {
		Name = "Dim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Ui.Color.outline,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Active = true,
		Parent = gui,
	})
	local root: Frame = Ui.new("Frame", {
		Name = "Root",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(p.Size.X, p.Size.Y),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	local scale: UIScale = Ui.new("UIScale", { Parent = root })
	local body = root
	local cabinet = p.Name == "DailyGui"
	local catalogue = p.Name == "ShopGui"
	if not p.Plain then
		root.BackgroundTransparency = 0
		root.BackgroundColor3 = if cabinet
			then Ui.Color.woodDark
			elseif catalogue then Color3.fromHex("F9ECCD")
			else Ui.Color.surface
		Ui.corner(Ui.Radius.window).Parent = root
		if cabinet then
			Ui.border(5, Color3.fromHex("49291E")).Parent = root
			local walnut = Ui.art("Walnut", {
				Name = "Walnut",
				Size = UDim2.fromScale(1, 1),
				ScaleType = Enum.ScaleType.Tile,
				TileSize = UDim2.fromOffset(446, 166),
				Parent = root,
			})
			Ui.corner(Ui.Radius.window).Parent = walnut
			local edging = Ui.new("Frame", {
				Size = UDim2.new(1, -12, 1, -12),
				Position = UDim2.fromOffset(6, 6),
				BackgroundTransparency = 1,
				Parent = root,
			})
			Ui.corner(10).Parent = edging
			Ui.border(2, Ui.Color.woodLight).Parent = edging
		else
			Ui.border(if catalogue then 7 else 3, if catalogue then Color3.fromHex("843D2B") else Ui.Color.outline).Parent =
				root
			Ui.paper(root)
			if catalogue then
				bookCorners(root)
			end
		end
		local illustrated = not catalogue and not cabinet
		local header = Ui.new("Frame", {
			Name = "Header",
			BackgroundTransparency = if illustrated then 0 else 1,
			Size = UDim2.new(1, 0, 0, 68),
			BackgroundColor3 = Ui.Color.night,
			Parent = root,
		}, { Ui.corner(Ui.Radius.window) })
		-- the header's lower corners are square
		Ui.new("Frame", {
			Visible = illustrated,
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.fromScale(0, 1),
			Size = UDim2.new(1, 0, 0, 22),
			BackgroundColor3 = Ui.Color.night,
			BorderSizePixel = 0,
			Parent = header,
		})
		local landscape = Ui.art("Dusk", {
			Name = "Valley",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.fromScale(0.44, 1),
			ScaleType = Enum.ScaleType.Stretch,
			Visible = illustrated,
			Parent = header,
		})
		Ui.corner(Ui.Radius.window).Parent = landscape
		if cabinet then
			Ui.art("ChaletRoof", {
				Name = "Roof",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.fromScale(0.5, 1),
				ScaleType = Enum.ScaleType.Stretch,
				Parent = header,
			})
		end
		if p.Icon then
			local motifs: { [string]: string } = { Upgrade = "DeepPocketsArt", Invite = "MittensArt", Star = "WaxStar" }
			Ui.icon(motifs[p.Icon] or p.Icon, { Name = "HeaderIcon", Visible = illustrated, Parent = header })
		end
		Ui.label({
			Name = "Title",
			AnchorPoint = if cabinet then Vector2.new(0.5, 0.5) else Vector2.zero,
			TextXAlignment = if cabinet then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left,
			TextColor3 = if cabinet then Ui.Color.goldLight else Ui.Color.text,
			Position = UDim2.fromOffset(if p.Icon then 88 else 22, 0),
			Size = UDim2.new(0.56, -88, 1, 0),
			Text = p.Title or "",
			TextScaled = true,
			Parent = header,
		}, { Ui.new("UITextSizeConstraint", { MaxTextSize = Ui.TextSize.title, MinTextSize = Ui.TextSize.caption }) })

		body = Ui.new("Frame", {
			Name = "Body",
			Position = UDim2.fromOffset(0, 68),
			Size = UDim2.new(1, 0, 1, -68),
			BackgroundTransparency = 1,
			Parent = root,
		})
	end
	local closeButton = Ui.button({
		Name = "Close",
		Color = "red",
		Icon = "Close",
		IconSize = 24,
		Radius = 24,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -36, 0, 34),
		Size = UDim2.fromOffset(48, 48),
		Parent = root,
	})
	closeButton.ZIndex = 6
	Ui.new("Frame", {
		Name = "Rim",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(4, 4),
		Size = UDim2.new(1, -8, 1, -8),
		Parent = closeButton,
	}, { Ui.corner("full"), Ui.border(1, Ui.Color.woodLight) })
	Ui.headerHeight(root, 68)

	type Layout = { name: WindowLayout, size: Vector2 }
	local layouts: { Layout } = { { name = "normal", size = p.Size } }
	if p.Compact then
		local compact: Layout = { name = "compact", size = p.Compact }
		table.insert(layouts, compact)
	end
	if p.Narrow then
		local narrow: Layout = { name = "narrow", size = p.Narrow }
		table.insert(layouts, narrow)
	end
	local current: WindowLayout? = nil
	local target = 1
	local animToken = 0
	local defaultSelection: GuiObject? = nil
	local closeAction = "UiWindowClose_" .. p.Name
	local window: Window

	-- pick the layout and the scale for the viewport (scale rule)
	local function fit()
		local camera = workspace.CurrentCamera
		local vp = if camera then camera.ViewportSize else Vector2.new(1280, 720)
		local chosen = layouts[#layouts]
		local chosenFit = 1
		local topOffset = 0
		-- In the short journal the first bookmark occupies the upper-left corner.
		-- Keep the dimmer full screen, but fit every tab below Roblox's controls.
		local topBar = if p.Plain then GuiService:GetGuiInset().Y else 0
		-- Studio only: the workspace attribute DebugWindowLayout ("compact" or "narrow") forces that layout
		local forced = if RunService:IsStudio() then workspace:GetAttribute("DebugWindowLayout") else nil
		local upright = p.Portrait
		if upright and (forced == "portrait" or (not forced and vp.Y > vp.X * 1.2)) then
			local inset = GuiService:GetGuiInset().Y
			chosen = { name = "portrait", size = upright }
			chosenFit = math.min(
				(vp.X - 16) / (upright.X + (if cabinet then 24 else 0)),
				(vp.Y - inset - 16) / (upright.Y + (if cabinet then 14 else 0))
			)
			topOffset = inset / 2
		else
			for i, layout in layouts do
				local inset = if layout.name == "normal" then 0 else topBar
				local verticalMargin = if inset > 0 then 10 else WINDOW_MARGIN
				local share = math.min(
					(vp.X - WINDOW_MARGIN) / (layout.size.X + (if cabinet then 34 else 0)),
					(vp.Y - inset - verticalMargin) / (layout.size.Y + (if cabinet then 42 else 0))
				)
				if forced == layout.name or (forced == nil and share >= WINDOW_SCALE_FLOOR) or i == #layouts then
					chosen = layout
					chosenFit = share
					topOffset = inset / 2
					break
				end
			end
		end
		target = math.clamp(chosenFit, 0.1, WINDOW_SCALE_MAX)
		scale.Scale = target
		if cabinet then
			topOffset += (if chosen.name == "portrait" then 7 else 21) * target
		end
		root.Position = UDim2.new(0.5, 0, 0.5, topOffset)
		if chosen.name ~= current then
			current = chosen.name
			root.Size = UDim2.fromOffset(chosen.size.X, chosen.size.Y)
			if not p.Plain and p.Portrait and not catalogue then
				Ui.headerHeight(root, 68)
			end
			if p.OnLayout then
				p.OnLayout(chosen.name)
			end
		end
		if UserInputService.TouchEnabled then
			local side = math.clamp(math.ceil(44 / math.max(0.1, target)), 48, 62)
			closeButton.Size = UDim2.fromOffset(side, side)
			local rounding = closeButton:FindFirstChildOfClass("UICorner")
			if rounding then
				rounding.CornerRadius = UDim.new(0.5, 0)
			end
		end
	end

	local function close()
		if not gui.Enabled or openWindow ~= window then
			return
		end
		openWindow = nil
		-- A tab can replace another modal in the same frame. Keep the HUD hidden through the swap.
		task.defer(function()
			if not openWindow then
				windowChanged:Fire(false)
				Sound.play("close")
			end
		end)
		animToken += 1
		local token = animToken
		ContextActionService:UnbindAction(closeAction)
		local selected = GuiService.SelectedObject
		if selected and selected:IsDescendantOf(gui) then
			GuiService.SelectedObject = nil
		end
		if p.OnClose then
			p.OnClose()
		end
		Motion.tween(dim, 0.12, { BackgroundTransparency = 1 })
		local tween =
			Motion.tween(scale, 0.12, { Scale = target * 0.95 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		tween.Completed:Once(function()
			if token == animToken then
				gui.Enabled = false
				scale.Scale = target
			end
		end)
	end

	local function open()
		if openWindow == window then
			return
		end
		local switching = openWindow ~= nil
		if openWindow then
			openWindow.close()
		end
		openWindow = window
		if not switching then
			windowChanged:Fire(true)
		end
		animToken += 1
		fit()
		gui.Enabled = true
		dim.BackgroundTransparency = 1
		Motion.tween(dim, 0.18, { BackgroundTransparency = WINDOW_DIM })
		Motion.open(scale, target)
		Sound.play("open")
		local header = root:FindFirstChild("Header")
		local emblem = header and header:FindFirstChild("HeaderIcon")
		if emblem and emblem:IsA("ImageLabel") and emblem.Visible and not Motion.reduced() then
			emblem.Rotation = -12
			Motion.tween(emblem, 0.32, { Rotation = 0 }, Enum.EasingStyle.Back)
		end
		if p.OnOpen then
			p.OnOpen()
		end
		-- a selection is set only for a gamepad (without one Roblox warns that the selection is not allowed)
		if UserInputService.GamepadEnabled then
			GuiService.SelectedObject = defaultSelection or closeButton
		end
		ContextActionService:BindActionAtPriority(closeAction, function(_, state)
			if state == Enum.UserInputState.Begin then
				close()
			end
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.ButtonB)
	end

	window = {
		gui = gui,
		root = root,
		body = body,
		closeButton = closeButton,
		layout = function(): WindowLayout
			return current or "normal"
		end,
		open = open,
		close = close,
		toggle = function()
			if openWindow == window then
				close()
			else
				open()
			end
		end,
		isOpen = function(): boolean
			return openWindow == window
		end,
		setDefaultSelection = function(object: GuiObject?)
			defaultSelection = object
		end,
	}
	closeButton.Activated:Connect(close)
	if p.Plain or p.Portrait then
		GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(function()
			if gui.Enabled then
				fit()
			end
		end)
	end
	local camera = workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			if gui.Enabled then
				fit()
			end
		end)
	end
	return window
end

return Ui
