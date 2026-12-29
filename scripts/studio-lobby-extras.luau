--!strict
-- Lobby Edit. Prepare the records board and neutral reward marker.
-- Only attach new objects after both hierarchies have been checked and prepared.
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsEdit() and game.PlaceId == 91608833946402, "Lobby Edit only")
-- SetWaypoint is a Studio API omitted from runtime Luau definitions.
local history: any = game:GetService("ChangeHistoryService")
local shared = game:GetService("ReplicatedStorage").Shared
local Ui = require(shared.Ui)
local Locale = require(shared.Locale)
local ROWS = 8

local function path(root: Instance, names: string): Instance
	for _, name in string.split(names, ".") do
		local item = root:FindFirstChild(name)
		assert(item, "Missing " .. root:GetFullName() .. "." .. name)
		root = item
	end
	return root
end
local board = path(workspace, "Blockout.Records.Board")
local art = path(board, "LobbySignArt")
local face = path(art, "Record_Print")
local harbor = workspace:FindFirstChild("WinterHarbor")
if harbor and path(harbor, "Square"):FindFirstChild("CalendarPost") then
	assert(path(harbor, "Square.CalendarPost.Pennant"):HasTag("DailyMarker"))
	assert(path(face, "RecordsGui"):HasTag("RecordsBoard"))
	return "Records and calendar post already fitted"
end
local marker = if harbor
	then path(harbor, "Square.Lodge.DailySpot.DailyMarker")
	else path(workspace, "Blockout.World.Gazebo.Floor.DailySpot.DailyMarker")
assert(board:IsA("BasePart") and face:IsA("MeshPart") and marker:IsA("BillboardGui"), "Unexpected gazebo objects")
assert(art:IsA("Model") and art.ModelStreamingMode == Enum.ModelStreamingMode.Atomic, "Records need an atomic print")
local existingGui = face:FindFirstChild("RecordsGui")
local existingGift = marker:FindFirstChild("Gift")
assert(not existingGui or (existingGui:IsA("SurfaceGui") and existingGui:HasTag("RecordsBoard")), "Unknown RecordsGui")
assert(not existingGift or (existingGift:IsA("Frame") and existingGift:HasTag("DailyMarker")), "Unknown Gift")
assert(not board:FindFirstChild("RecordsGui"), "Unexpected duplicate on the old anchor")

local function label(
	parent: Instance,
	name: string,
	position: UDim2,
	size: UDim2,
	textSize: number,
	align: Enum.TextXAlignment,
	color: Color3
): TextLabel
	return Ui.label({
		Name = name,
		Position = position,
		Size = size,
		Text = "",
		TextSize = textSize,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextColor3 = color,
		TextXAlignment = align,
		Parent = parent,
	})
end

local function localized(text: TextLabel, key: string)
	text.Text = Locale.format("en", key)
	text:SetAttribute("LocaleKey", key)
	text:AddTag("Localized")
end

local function buildPrint(): SurfaceGui
	local gui: SurfaceGui = Ui.new("SurfaceGui", {
		Name = "RecordsGui",
		SizingMode = Enum.SurfaceGuiSizingMode.FixedSize,
		CanvasSize = Vector2.new(850, 466),
		LightInfluence = 0.18,
		MaxDistance = if harbor then 72 else 38,
		Face = Enum.NormalId.Front,
		Active = false,
	})
	local panel: Frame = Ui.new("Frame", {
		Name = "Print",
		Size = UDim2.fromScale(1, 1),
		BorderSizePixel = 0,
		BackgroundTransparency = 1,
		Parent = gui,
	})
	local start, step = 0.275, 0.082
	local left, center, right = Enum.TextXAlignment.Left, Enum.TextXAlignment.Center, Enum.TextXAlignment.Right
	local ink, muted = Ui.Color.ink, Ui.Color.inkSoft
	local title = label(panel, "Title", UDim2.fromScale(0.064, 0.025), UDim2.fromScale(0.87, 0.126), 42, left, ink)
	local player =
		label(panel, "PlayerColumn", UDim2.fromScale(0.165, 0.170), UDim2.fromScale(0.48, 0.071), 23, left, muted)
	local portions =
		label(panel, "SnowColumn", UDim2.fromScale(0.65, 0.170), UDim2.fromScale(0.28, 0.071), 23, right, muted)
	Ui.new("Frame", {
		Name = "Rule",
		Position = UDim2.fromScale(0.064, 0.255),
		Size = UDim2.fromScale(0.872, 0.004),
		BorderSizePixel = 0,
		BackgroundColor3 = Ui.Color.inkSoft,
		BackgroundTransparency = 0.47,
		Parent = panel,
	})

	for i = 1, ROWS do
		local row: Frame = Ui.new("Frame", {
			Name = "Row" .. i,
			Position = UDim2.fromScale(0.064, start + (i - 1) * step),
			Size = UDim2.fromScale(0.872, step),
			BorderSizePixel = 0,
			BackgroundColor3 = Ui.Color.night,
			BackgroundTransparency = if i % 2 == 1 then 0.945 else 1,
			Parent = panel,
		})
		local rank = label(row, "Rank", UDim2.fromScale(0.006, 0), UDim2.fromScale(0.08, 1), 27, center, muted)
		rank.FontFace = Ui.Font.numbers
		local name = label(row, "PlayerName", UDim2.fromScale(0.116, 0), UDim2.fromScale(0.56, 1), 30, left, ink)
		name.FontFace = Ui.Font.medium
		local snow = label(row, "Snow", UDim2.fromScale(0.70, 0), UDim2.fromScale(0.293, 1), 30, right, ink)
		snow.FontFace = Ui.Font.numbers
	end
	local empty = label(panel, "Empty", UDim2.fromScale(0.07, 0.46), UDim2.fromScale(0.86, 0.12), 30, center, muted)
	localized(title, "Lobby.Records.Title")
	localized(player, "Lobby.Records.Player")
	localized(portions, "Lobby.Records.Portions")
	localized(empty, "Lobby.Records.Empty")
	gui:AddTag("RecordsBoard")
	return gui
end

local function buildGift(): Frame
	local gift = Ui.new("Frame", {
		Name = "Gift",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.8, 0.8),
		SizeConstraint = Enum.SizeConstraint.RelativeYY,
		BackgroundColor3 = Ui.Color.nightRaised,
		BackgroundTransparency = 0.28,
	}, { Ui.corner(Ui.Radius.button) })
	Ui.icon("Gift", {
		Name = "Icon",
		Position = UDim2.fromScale(0.16, 0.16),
		Size = UDim2.fromScale(0.68, 0.68),
		ImageColor3 = Color3.fromRGB(255, 247, 222),
		Parent = gift,
	})
	gift:AddTag("DailyMarker")
	return gift
end

local gui = existingGui or buildPrint()
local gift = existingGift or buildGift()
local panel = gui:FindFirstChild("Print")
assert(panel and panel:IsA("Frame") and gift:FindFirstChildWhichIsA("ImageLabel"), "Missing panel or gift icon")
for _, name in { "Title", "PlayerColumn", "SnowColumn", "Empty" } do
	local text = panel:FindFirstChild(name)
	assert(text and text:IsA("TextLabel") and text:HasTag("Localized") and text:GetAttribute("LocaleKey"), name)
end
for i = 1, ROWS do
	local row = panel:FindFirstChild("Row" .. i)
	assert(row and row:IsA("Frame"), "Missing row " .. i)
	for _, name in { "Rank", "PlayerName", "Snow" } do
		local field = row:FindFirstChild(name)
		assert(field and field:IsA("TextLabel") and field.Text == "", "Expected blank " .. name)
	end
end

local changed = not existingGui or not existingGift or board:HasTag("RecordsBoard") or marker:HasTag("DailyMarker")
if changed then
	history:SetWaypoint("Before lobby records and reward marker")
	if not existingGui then
		gui.Parent = face
	end
	if not existingGift then
		gift.Parent = marker
	end
	board:RemoveTag("RecordsBoard")
	marker:RemoveTag("DailyMarker")
	history:SetWaypoint("Install lobby records and reward marker")
end

return { changed = changed, rows = ROWS, records = gui:GetFullName(), gift = gift:GetFullName() }
