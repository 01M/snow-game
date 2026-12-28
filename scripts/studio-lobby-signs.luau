--!strict
-- Edit, Lobby. Prepare all artwork off the tree before retiring the old GUI.
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsEdit() and game.PlaceId == 91608833946402, "Lobby Edit only")
local history: any = game:GetService("ChangeHistoryService")
local storage = game:GetService("ReplicatedStorage")
local Ui = require(storage.Shared.Ui)
local Locale = require(storage.Shared.Locale)
local Maps = require(storage.Lobby.Maps)
local block = assert(workspace:FindFirstChild("Blockout"), "Missing Blockout")
type Bay = Instance & {
	Pad: BasePart,
	Sign: { BoardGui: SurfaceGui & { Board: Frame } },
	Truck: { ThawFleet: { Presswork: { FleetPlate: MeshPart } } },
}
local changes: { () -> () } = {}
local center = Enum.TextXAlignment.Center
local rgb = Color3.fromRGB

local function label(
	parent: Instance,
	name: string,
	text: string,
	x: number,
	y: number,
	w: number,
	h: number,
	size: number,
	color: Color3,
	align: Enum.TextXAlignment
): TextLabel
	return Ui.label({
		Name = name,
		Position = UDim2.fromScale(x, y),
		Size = UDim2.fromScale(w, h),
		Text = text,
		TextScaled = true,
		TextColor3 = color,
		TextXAlignment = align,
		Parent = parent,
	}, { Ui.new("UITextSizeConstraint", { MaxTextSize = size }) })
end

local function boardPrint(old: Frame, index: number): Frame
	local board = Ui.new("Frame", {
		Name = "Board",
		AnchorPoint = old.AnchorPoint,
		Position = old.Position,
		Size = old.Size,
		BorderSizePixel = 0,
		BackgroundColor3 = Ui.Color.nightRaised,
	}) :: Frame
	local corner = old:FindFirstChildWhichIsA("UICorner")
	if corner then
		corner:Clone().Parent = board
	end
	local key = "Lobby.Board.PickMap"
	local main = label(
		board,
		"Main",
		Locale.format("en", key),
		0.055,
		0.08,
		0.89,
		0.37,
		150,
		Ui.Color.text,
		Enum.TextXAlignment.Left
	)
	main.FontFace = Ui.Font.bold
	Ui.new("Frame", {
		Name = "ServiceLine",
		Position = UDim2.fromScale(0.055, 0.52),
		Size = UDim2.fromScale(0.89, 0.016),
		BackgroundColor3 = Ui.Color.textSoft,
		BackgroundTransparency = 0.65,
		BorderSizePixel = 0,
		Parent = board,
	})
	label(
		board,
		"QueueStatus",
		Locale.format("en", "Lobby.Pad.Create"),
		0.055,
		0.60,
		0.69,
		0.29,
		76,
		Ui.Color.textSoft,
		Enum.TextXAlignment.Left
	)
	local count = label(
		board,
		"QueueCount",
		"0/" .. Maps.MaxPlayers,
		0.77,
		0.60,
		0.175,
		0.29,
		80,
		Ui.Color.text,
		Enum.TextXAlignment.Right
	)
	count.FontFace = Ui.Font.numbers
	board:SetAttribute("QueueIndex", index)
	board:AddTag("QueueBoard")
	return board
end

local function printSurface(
	name: string,
	width: number,
	height: number,
	distance: number,
	influence: number
): SurfaceGui
	return Ui.new("SurfaceGui", {
		Name = name,
		Active = false,
		Face = Enum.NormalId.Front,
		SizingMode = Enum.SurfaceGuiSizingMode.FixedSize,
		CanvasSize = Vector2.new(width, height),
		LightInfluence = influence,
		MaxDistance = distance,
	}) :: SurfaceGui
end

local seen = {}
local queues = assert(block:FindFirstChild("QueuePads"), "Missing QueuePads"):GetChildren() :: { Bay }
assert(#queues == 5, "Check the depot layout")
for _, queue in queues do
	local pad = queue.Pad
	local index = pad:GetAttribute("QueueIndex")
	assert(
		typeof(index) == "number" and index % 1 == 0 and index >= 1 and index <= #queues and not seen[index],
		queue.Name
	)
	seen[index] = true
	local gui = queue.Sign.BoardGui
	local old = gui.Board
	local plate = queue.Truck.ThawFleet.Presswork.FleetPlate
	local legacy = pad:FindFirstChild("PadGui")
	assert(gui:IsA("SurfaceGui") and gui.Enabled and old:IsA("Frame") and plate:IsA("MeshPart"), queue.Name)
	local main = old:FindFirstChild("Main")
	assert(main and main:IsA("TextLabel"), queue.Name)
	local fleet = plate:FindFirstChild("Fleet")
	local number = string.format("%02d", index)
	if old:HasTag("QueueBoard") then
		local title = Locale.format("en", "Lobby.Board.PickMap")
		if main.Text ~= title then
			table.insert(changes, function()
				main.Text = title
			end)
		end
		assert(
			old:GetAttribute("QueueIndex") == index and not legacy and not old:FindFirstChild("Strip"),
			"Unexpected legacy board " .. number
		)
		assert(
			old:FindFirstChild("QueueCount")
				and old:FindFirstChild("QueueStatus")
				and old:FindFirstChild("ServiceLine")
				and fleet
				and fleet:IsA("SurfaceGui")
				and (fleet:FindFirstChild("Number") :: TextLabel).Text == number,
			"Missing fields or wrong fleet number " .. number
		)
	else
		assert(
			legacy and legacy:IsA("BillboardGui") and old:FindFirstChild("Strip") and not fleet,
			"Unknown board " .. number
		)
		local board = boardPrint(old, index)
		local glass = printSurface("Fleet", 190, 107, 120, 0.35)
		local mark = label(glass, "Number", number, 0.5, 0.485, 0.84, 0.82, 88, rgb(231, 234, 229), center)
		mark.AnchorPoint = Vector2.new(0.5, 0.5)
		mark.FontFace = Ui.Font.numbers
		table.insert(changes, function()
			gui.LightInfluence = 0.34
			old:Destroy()
			legacy:Destroy()
			board.Parent = gui
			glass.Parent = plate
		end)
	end
end

local icons = { ["Lobby.World.Shop"] = "Shop", ["Lobby.World.Upgrades"] = "Upgrade", ["Lobby.World.Records"] = "Star" }
local faces = {}
for _, face in game:GetService("CollectionService"):GetTagged("LobbySignFace") do
	if not face:IsDescendantOf(block) then
		continue
	end
	local key = face:GetAttribute("SignText")
	assert(face:IsA("MeshPart") and typeof(key) == "string" and icons[key] and not faces[key], face:GetFullName())
	faces[key] = true
	local anchor = assert(assert(face.Parent, "Detached sign").Parent, "Detached sign model")
	local legacy = anchor:FindFirstChild("BillboardGui")
	local existing = face:FindFirstChild("LobbyPrint")
	if existing then
		local title = assert(existing:FindFirstChild("Title"), key)
		assert(not legacy and title:HasTag("Localized") and title:GetAttribute("LocaleKey") == key, key)
	else
		assert(legacy and legacy:IsA("BillboardGui"), anchor.Name)
		local gui = printSurface("LobbyPrint", 640, math.round(640 * face.Size.Y / face.Size.X), 68, 0.24)
		local title = label(gui, "Title", Locale.format("en", key), 0.17, 0.10, 0.74, 0.80, 66, Ui.Color.ink, center)
		title:SetAttribute("LocaleKey", key)
		title:AddTag("Localized")
		Ui.icon(icons[key], {
			Name = "Symbol",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromScale(0.07, 0.5),
			Size = UDim2.fromOffset(54, 54),
			ImageColor3 = Ui.Color.ink,
			Parent = gui,
		})
		table.insert(changes, function()
			legacy:Destroy()
			gui.Parent = face
		end)
	end
end
for key in icons do
	assert(faces[key], key)
end
if #changes > 0 then
	history:SetWaypoint("Before depot prints")
	for _, change in changes do
		change()
	end
	history:SetWaypoint("Install depot prints")
end
return { changed = #changes, trucks = #queues, directories = 3 }
