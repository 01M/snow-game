-- Party and match settings: two coherent groups, followed by one departure row.
-- Presentation only: the existing QueueAction requests and server queue remain authoritative.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local player = Players.LocalPlayer
local Lobby = ReplicatedStorage:WaitForChild("Lobby")
local Maps = require(Lobby:WaitForChild("Maps"))
local QueueAction = Lobby:WaitForChild("Remotes"):WaitForChild("QueueAction")
local QueueFeed = require(Lobby:WaitForChild("QueueFeed"))
local FriendPicker = require(Lobby:WaitForChild("FriendPicker"))
local L = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Locale")).t
local Ui = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Ui"))
local C = Ui.Color
local myState, myPad = nil, nil
local inviteState, inviteBusy = "checking", false
local wantPicker, selectedGuest = false, nil
local joinToken = 0
local notice, noticeUntil = nil, 0
local window, applyLayout, refresh
local dockGui = Ui.new("ScreenGui", {
	Name = "LobbyQueueDock",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	DisplayOrder = 19,
	Enabled = false,
	Parent = player:WaitForChild("PlayerGui"),
})
local dockHolder = Ui.new("Frame", {
	Name = "Dock",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -28),
	Size = UDim2.fromOffset(380, 64),
	BackgroundTransparency = 1,
	Parent = dockGui,
})
Ui.autoScale(dockHolder, 0.75, 1.2)
local function fitDock()
	local viewport = dockGui.AbsoluteSize
	local raised = UserInputService.TouchEnabled and (viewport.X < 560 or viewport.Y > viewport.X * 1.2)
	dockHolder.Position = UDim2.new(0.5, 0, 1, if raised then -136 else -28)
end
dockGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitDock)
UserInputService:GetPropertyChangedSignal("TouchEnabled"):Connect(fitDock)
fitDock()
local dock = Ui.button({
	Name = "OpenParty",
	Color = "night",
	Icon = "MittensArt",
	IconSize = 42,
	Text = "",
	TextSize = 20,
	Size = UDim2.fromScale(1, 1),
	Parent = dockHolder,
})
local function updateDock()
	dockGui.Enabled = myState ~= nil and not Ui.hasOpenWindow()
end
Ui.windowChanged:Connect(updateDock)
window = Ui.window({
	Name = "LobbyMenu",
	Title = L("Lobby.Menu.Party", { count = 0, max = Maps.MaxPlayers }),
	Icon = "Invite",
	Size = Vector2.new(902, 566),
	Compact = Vector2.new(860, 432),
	Narrow = Vector2.new(788, 446),
	Portrait = Vector2.new(432, 780),
	OnLayout = function(mode)
		if applyLayout then
			applyLayout(mode)
		end
	end,
	OnOpen = function()
		if refresh then
			refresh()
		end
		updateDock()
	end,
	OnClose = function()
		-- A proximity prompt can replace the manifest with another window
		-- in this same frame. Never steal that window's controller focus.
		task.defer(function()
			updateDock()
			if dockGui.Enabled and UserInputService.GamepadEnabled then
				GuiService.SelectedObject = dock
			end
		end)
	end,
})
window.closeButton.Position = UDim2.new(1, -36, 0, 34)
local header = window.root.Header
local body = window.body
local main =
	Ui.new("Frame", { Name = "Manifest", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = body })
-- Keep departure time beside the action it affects. It no longer covers the
-- landscape or competes with the crew title and close control.
local timer = Ui.new("Frame", {
	Name = "Timer",
	BackgroundTransparency = 1,
	Size = UDim2.fromOffset(228, 40),
	Parent = main,
})
local timerIcon = Ui.icon("Clock", {
	Size = UDim2.fromOffset(21, 21),
	Position = UDim2.fromOffset(10, 9),
	ImageColor3 = C.goldDark,
	Parent = timer,
})
local timerText = Ui.label({
	Name = "Text",
	Position = UDim2.fromOffset(40, 0),
	Size = UDim2.new(1, -48, 1, 0),
	Text = "",
	TextSize = 18,
	TextColor3 = C.ink,
	Parent = timer,
})
local roster = Ui.new("Frame", { Name = "Roster", BackgroundTransparency = 1, Parent = main })
local partyHeading = Ui.label({ Text = "", TextColor3 = C.ink, Parent = roster })
local membersPane = Ui.new("Frame", { Name = "Members", BackgroundTransparency = 1, Parent = roster })
local slots = {}
local thumbnails = {}
local function thumbnail(slot, userId)
	if thumbnails[userId] then
		slot.portrait.Image = thumbnails[userId]
		slot.fallback.Visible = false
		return
	end
	task.spawn(function()
		local ok, content, ready = pcall(
			Players.GetUserThumbnailAsync,
			Players,
			userId,
			Enum.ThumbnailType.HeadShot,
			Enum.ThumbnailSize.Size100x100
		)
		if ok and ready then
			thumbnails[userId] = content
			if slot.userId == userId then
				slot.portrait.Image = content
				slot.fallback.Visible = false
			end
		end
	end)
end
for i = 1, Maps.MaxPlayers do
	local frame = Ui.card({ Name = "Slot" .. i, Parent = membersPane }, false, 4)
	local seat = Ui.label({
		Name = "Seat",
		Size = UDim2.new(0, 35, 1, 0),
		Text = string.format("%02d", i),
		FontFace = Ui.Font.numbers,
		TextSize = 19,
		TextColor3 = C.text,
		TextXAlignment = Enum.TextXAlignment.Center,
		BackgroundColor3 = C.nightRaised,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		Parent = frame,
	}, { Ui.corner(3) })
	for j = 1, 5 do
		Ui.new("Frame", {
			Name = "Punch",
			Position = UDim2.new(1, -5, j / 6, -2),
			Size = UDim2.fromOffset(1, 4),
			BackgroundColor3 = C.paper,
			BackgroundTransparency = 0.36,
			BorderSizePixel = 0,
			Parent = seat,
		})
	end
	local fallback = Ui.icon("Invite", {
		Name = "Fallback",
		ImageColor3 = C.inkSoft,
		Parent = frame,
	})
	local portrait = Ui.new("ImageLabel", {
		Name = "Avatar",
		Position = UDim2.fromOffset(8, 8),
		Size = UDim2.fromOffset(32, 32),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Image = "",
		Parent = frame,
	}, { Ui.corner("full") })
	local name = Ui.label({
		Name = "PlayerName",
		Position = UDim2.fromOffset(48, 2),
		Size = UDim2.new(1, -56, 0, 25),
		Text = "",
		TextSize = 20,
		TextColor3 = C.ink,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = frame,
	})
	local role = Ui.label({
		Name = "Role",
		Position = UDim2.fromOffset(48, 26),
		Size = UDim2.new(1, -56, 0, 20),
		Text = "",
		FontFace = Ui.Font.medium,
		TextSize = 16,
		TextColor3 = C.inkSoft,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = frame,
	})
	slots[i] =
		{ frame = frame, seat = seat, fallback = fallback, portrait = portrait, name = name, role = role, userId = nil }
end
local invite = Ui.button({
	Name = "Invite",
	Kind = "secondary",
	Icon = "MittensArt",
	IconSize = 43,
	Text = "",
	TextSize = 20,
	Size = UDim2.fromOffset(176, 60),
	Parent = roster,
})
local inviteHint = Ui.label({
	Name = "InviteHint",
	Text = "",
	FontFace = Ui.Font.medium,
	TextSize = 16,
	TextColor3 = C.inkSoft,
	TextWrapped = true,
	Parent = roster,
})
local match = Ui.new("Frame", { Name = "Match", BackgroundTransparency = 1, Parent = main })
local settingsHeading = Ui.label({ Text = "", TextColor3 = C.ink, Parent = match })
local settingsCard = Ui.card({ Name = "SettingsCard", Parent = match }, false, 5)
settingsCard.BackgroundColor3 = Color3.fromHex("FFEEC9")
local mapControl = Ui.new("TextButton", {
	Name = "Map",
	Text = "",
	AutoButtonColor = false,
	BackgroundTransparency = 1,
	Parent = settingsCard,
})
local panorama = Ui.art("Postcard", {
	Name = "Postcard",
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 0, 0.5, 0),
	Parent = mapControl,
})
panorama.ScaleType = Enum.ScaleType.Stretch
Ui.corner(4).Parent = panorama
Ui.border(1, C.woodLight).Parent = panorama
local mapIcon = Ui.icon("ChaletArt", {
	Name = "MapIcon",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromScale(1, 1),
	SizeConstraint = Enum.SizeConstraint.RelativeYY,
	Parent = panorama,
})
Ui.art("Tape", {
	Name = "Tape",
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -10, 0, 0),
	Size = UDim2.fromOffset(78, 26),
	Rotation = 8,
	Parent = settingsCard,
})
local mapLabel = Ui.label({
	Name = "MapLabel",
	Position = UDim2.new(0, 56, 0.5, -23),
	Size = UDim2.new(1, -98, 0, 20),
	FontFace = Ui.Font.medium,
	TextSize = 16,
	Text = "",
	TextColor3 = C.inkSoft,
	Parent = mapControl,
})
local mapName = Ui.label({
	Name = "MapName",
	Text = "",
	Position = UDim2.new(0, 56, 0.5, -3),
	Size = UDim2.new(1, -98, 0, 28),
	TextSize = 22,
	TextColor3 = C.ink,
	TextScaled = true,
	Parent = mapControl,
})
local titleLimit = Ui.new("UITextSizeConstraint", { MinTextSize = 14, MaxTextSize = 24, Parent = mapName })
local mapMark = Ui.icon("Check", {
	Name = "Mark",
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -12, 0.5, 0),
	Size = UDim2.fromOffset(24, 24),
	ImageColor3 = C.green,
	Parent = mapControl,
})
local function divider(parent)
	return Ui.new("Frame", { BackgroundColor3 = C.surfaceLine, BorderSizePixel = 0, Parent = parent })
end
local mapDivider = divider(settingsCard)
local capacityDivider = divider(settingsCard)
local capacity = Ui.new("Frame", { Name = "Capacity", BackgroundTransparency = 1, Parent = settingsCard })
local capacityLabel = Ui.label({
	Name = "Label",
	Text = "",
	Size = UDim2.new(1, -224, 1, 0),
	TextSize = 20,
	TextColor3 = C.ink,
	TextWrapped = true,
	Parent = capacity,
})
local stepper = Ui.new("Frame", {
	Name = "Stepper",
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.fromScale(1, 0.5),
	Size = UDim2.fromOffset(212, 60),
	BackgroundTransparency = 1,
	Parent = capacity,
})
local minus = Ui.button({
	Name = "Minus",
	Kind = "neutral",
	Text = "−",
	TextSize = 30,
	Size = UDim2.fromOffset(60, 60),
	Parent = stepper,
})
local countBox = Ui.new("Frame", { Name = "Count", BackgroundTransparency = 1, Parent = stepper })
local countText = Ui.label({
	Text = "",
	FontFace = Ui.Font.numbers,
	Size = UDim2.fromScale(1, 1),
	TextSize = 26,
	TextColor3 = C.ink,
	TextXAlignment = Enum.TextXAlignment.Center,
	Parent = countBox,
})
local plus = Ui.button({
	Name = "Plus",
	Kind = "neutral",
	Text = "+",
	TextSize = 30,
	Position = UDim2.fromOffset(144, 0),
	Size = UDim2.fromOffset(60, 60),
	Parent = stepper,
})
local access = Ui.new("Frame", { Name = "Access", BackgroundTransparency = 1, Parent = settingsCard })
local friends = Ui.button({
	Name = "Friends",
	Kind = "neutral",
	Icon = "Lock",
	IconSize = 28,
	Text = "",
	TextSize = 20,
	Size = UDim2.fromOffset(280, 60),
	Parent = access,
})
local privacy = Ui.label({
	Name = "PrivacyHint",
	Text = "",
	FontFace = Ui.Font.medium,
	TextSize = 18,
	TextColor3 = C.inkSoft,
	TextWrapped = true,
	Parent = access,
})
local leave = Ui.button({
	Name = "Leave",
	Kind = "neutral",
	Icon = "Leave",
	IconSize = 26,
	Text = "",
	TextSize = 20,
	Size = UDim2.fromOffset(128, 64),
	Parent = main,
})
local start = Ui.button({
	Name = "Start",
	Kind = "primary",
	Icon = "LanternArt",
	IconSize = 46,
	Text = "",
	TextSize = 24,
	AnchorPoint = Vector2.new(1, 0),
	Size = UDim2.fromOffset(520, 64),
	Parent = main,
})
local footnote = Ui.label({
	Name = "Footnote",
	Text = "",
	FontFace = Ui.Font.medium,
	TextSize = 16,
	TextColor3 = C.inkSoft,
	TextXAlignment = Enum.TextXAlignment.Center,
	Parent = main,
})
local actionDivider = Ui.new("Frame", { Name = "TearHere", BackgroundTransparency = 1, Parent = main })
for i = 0, 47 do
	Ui.new("Frame", {
		Name = "Perforation",
		Position = UDim2.fromScale(i / 48, 0),
		Size = UDim2.fromScale(0.55 / 48, 1),
		BorderSizePixel = 0,
		BackgroundColor3 = C.wood,
		BackgroundTransparency = 0.3,
		Parent = actionDivider,
	})
end
-- Each map owns its orders. A short job uses the same House place and queue.
local mapPicker = Ui.new(
	"Frame",
	{ Name = "MapPicker", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, Parent = body }
)
local back = Ui.button({
	Name = "Back",
	Kind = "neutral",
	Text = "",
	TextSize = 20,
	Position = UDim2.fromOffset(20, 12),
	Size = UDim2.fromOffset(176, 60),
	Parent = mapPicker,
})
local pickerTitle = Ui.label({
	Text = "",
	Position = UDim2.fromOffset(220, 12),
	Size = UDim2.new(1, -244, 0, 60),
	TextSize = 24,
	TextColor3 = C.ink,
	Parent = mapPicker,
})
local list = Ui.new("ScrollingFrame", {
	Name = "Maps",
	Position = UDim2.fromOffset(20, 84),
	Size = UDim2.new(1, -40, 1, -104),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	CanvasSize = UDim2.new(),
	ScrollingDirection = Enum.ScrollingDirection.Y,
	ScrollBarThickness = 4,
	Parent = mapPicker,
}, {
	Ui.new("UIPadding", {
		PaddingTop = UDim.new(0, 4),
		PaddingBottom = UDim.new(0, 8),
		PaddingLeft = UDim.new(0, 4),
		PaddingRight = UDim.new(0, 8),
	}),
	Ui.new("UIListLayout", { Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder }),
})
local friendList = list:Clone()
friendList.Name = "Friends"
friendList.Visible = false
friendList.Parent = mapPicker
local promptInvite
local showFriends
local function closeFriends()
	showFriends(false)
	mapPicker.Visible = false
	list.Visible = true
end
local function waiting()
	return myState and myState.waiting and myState.ownerUserId == player.UserId
end
local function cancelWait()
	selectedGuest = nil
	QueueAction:FireServer("stopWaiting")
end
showFriends = FriendPicker(friendList, function(id)
	if not waiting() or not friendList.Visible then
		return
	end
	closeFriends()
	if id then
		selectedGuest = id
		QueueAction:FireServer("selectFriend", id)
		refresh()
	else
		cancelWait()
		promptInvite()
	end
end)
local mapCards = {}
local function canEdit()
	return myState and myState.ownerUserId == player.UserId and myState.phase == "setup"
end
local rowIndex = 0
local function pickerRow(id)
	rowIndex += 1
	local card = Ui.card({ Name = id, LayoutOrder = rowIndex, Parent = list }, true)
	local name = Ui.label({
		Name = "Title",
		Text = "",
		TextColor3 = C.ink,
		Parent = card,
	})
	local hint = Ui.label({
		Name = "Hint",
		Text = "",
		FontFace = Ui.Font.medium,
		TextColor3 = C.inkSoft,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		Parent = card,
	})
	local check = Ui.icon("Check", {
		Name = "Selected",
		ImageColor3 = C.green,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0.5, 0),
		Size = UDim2.fromOffset(26, 26),
		Parent = card,
	})
	return { frame = card, name = name, hint = hint, check = check }
end
for _, map in Maps.List do
	local row = pickerRow(map.Id)
	mapCards[map.Id] = row
	row.orders = {}
	-- Та же зимняя открытка, что в настройках. Не загружаем старый кадр при первом открытии.
	row.art = panorama:Clone()
	row.art.Position = UDim2.new(0, 10, 0.5, 0)
	Ui.setIcon(row.art.MapIcon, map.Icon)
	row.art.Parent = row.frame
	row.frame.Activated:Connect(function()
		if canEdit() and map.Id ~= myState.mapId then
			QueueAction:FireServer("setMap", map.Id)
		end
	end)
	for _, order in map.Orders do
		local job = pickerRow(order)
		row.orders[order] = job
		job.art = Ui.icon(if order == "Departure" then "KeysArt" else "ToolShovel", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Parent = job.frame,
		})
		job.frame.Activated:Connect(function()
			if not canEdit() or myState.mapId ~= map.Id then
				return
			end
			if order ~= myState.order then
				QueueAction:FireServer("setOrder", order)
			end
			mapPicker.Visible = false
			main.Visible = true
			refresh()
			if UserInputService.GamepadEnabled then
				GuiService.SelectedObject = mapControl
			end
		end)
	end
end
local function setText(button, text)
	button:FindFirstChild("Text").Text = text
end
local function showNotice(key)
	notice, noticeUntil = key, os.clock() + 4
	refresh()
	task.delay(4, function()
		if noticeUntil <= os.clock() then
			notice = nil
			refresh()
		end
	end)
end
local function membersLayout(mode)
	local normal = mode == "normal"
	local compact = mode == "compact"
	local h = if normal then 48 elseif compact then 60 else 64
	local width = if normal then membersPane.Size.X.Offset else (membersPane.Size.X.Offset - 10) / 2
	for i, slot in slots do
		slot.frame.Size = UDim2.fromOffset(width, h)
		slot.frame.Position = if normal
			then UDim2.fromOffset(0, (i - 1) * (h + 6))
			else UDim2.fromOffset((i - 1) % 2 * (width + 10), math.floor((i - 1) / 2) * (h + 8))
		local avatarSize = if slot.userId then (if normal then 36 else 28) else 20
		slot.fallback.Size = UDim2.fromOffset(avatarSize, avatarSize)
		slot.portrait.Size = slot.fallback.Size
		slot.seat.Size = UDim2.new(0, if normal then 35 else 29, 1, 0)
		slot.seat.TextSize = if normal then 19 else 17
		local portraitX = if normal then 42 else 34
		slot.fallback.Position = UDim2.fromOffset(portraitX, (h - avatarSize) / 2)
		slot.portrait.Position = slot.fallback.Position
		local first = portraitX + avatarSize + (if normal then 6 else 3)
		slot.name.Position = UDim2.fromOffset(first, h / 2 - (if slot.userId then 22 else 12))
		slot.name.Size = UDim2.new(1, -first - 5, 0, 24)
		slot.name.TextSize = if normal then 18 else 17
		slot.role.Position = UDim2.fromOffset(first, h / 2 + 1)
		slot.role.Size = UDim2.new(1, -first - 5, 0, 20)
		slot.role.TextSize = 16
	end
end
refresh = function()
	local s = myState
	if not s then
		window.close()
		updateDock()
		return
	end
	local edit = canEdit()
	local teleporting = s.phase == "teleporting"
	if not edit and not friendList.Visible then
		mapPicker.Visible = false
	end
	main.Visible = not mapPicker.Visible
	partyHeading.Text = L("Lobby.Menu.PartyHeading")
	settingsHeading.Text = L("Lobby.Menu.MatchSettings")
	header.Title.Text = L("Lobby.Menu.Party", { count = #s.players, max = s.maxPlayers })
	-- После подтверждения отсчёт остаётся только на кнопке. На корешке — номер грузовика.
	Ui.setIcon(timerIcon, if s.phase == "setup" and not s.waiting then "Clock" else "Map")
	timerText.Text = if s.phase == "setup" and not s.waiting
		then L("Lobby.Menu.AutoStart", { n = s.timeLeft })
		else L("Lobby.Menu.Truck", { n = string.format("%02d", myPad) })
	for i, slot in slots do
		local id = s.players[i]
		local available = i <= s.maxPlayers
		if slot.userId ~= id then
			slot.userId = id
			slot.portrait.Image = ""
			slot.fallback.Visible = true
			if id then
				thumbnail(slot, id)
			end
		end
		local host = id ~= nil and id == s.ownerUserId
		slot.frame.BackgroundColor3 = if host
			then C.goldLight
			elseif available then Color3.fromHex("FFF4D9")
			else C.paperShade
		slot.seat.BackgroundColor3 = if host then C.redDark elseif available then C.nightRaised else C.inkSoft
		slot.frame.Border.Color = if host then C.goldDark else C.surfaceLine
		slot.role.TextColor3 = if host then C.goldDark else C.inkSoft
		local reserved = s.waiting and i == #s.players + 1
		Ui.setIcon(slot.fallback, if reserved then "Clock" elseif available then "Invite" else "Lock")
		local member = id and Players:GetPlayerByUserId(id)
		slot.name.Text = if id
			then (member and member.DisplayName or L("Lobby.Menu.Player"))
			elseif reserved then L("Lobby.Menu.Reserved")
			else L(if available then "Lobby.Menu.OpenSlot" else "Lobby.Menu.ClosedSlot")
		slot.name.TextColor3 = if id then C.ink else C.inkSoft
		slot.name.FontFace = if id then Ui.Font.bold else Ui.Font.medium
		slot.role.Visible = id ~= nil
		slot.role.Text = if not id
			then ""
			elseif id == s.ownerUserId then L(
				if id == player.UserId then "Lobby.Menu.HostYou" else "Lobby.Menu.HostFallback"
			)
			else L(if id == player.UserId then "Lobby.Menu.You" else "Lobby.Menu.Member")
		slot.portrait.Visible = id ~= nil
		slot.fallback.ImageTransparency = if id then 0 elseif available then 0.14 else 0.35
	end
	membersLayout(window.layout())
	local canWait = s.canWait and s.ownerUserId == player.UserId and inviteState == "ready"
	Ui.setKind(
		invite,
		if waiting() or (inviteState == "ready" and not inviteBusy and not teleporting) then "secondary" else "disabled"
	)
	setText(
		invite,
		L(
			if waiting()
				then "Lobby.Menu.StopWaiting"
				elseif inviteBusy or inviteState == "checking" then "Lobby.Menu.Checking"
				elseif inviteState == "unavailable" then "Lobby.Menu.InviteUnavailable"
				elseif canWait then "Lobby.Menu.WaitForFriend"
				else "Lobby.Menu.Invite"
		)
	)
	local hint = if waiting()
		then "Lobby.Menu.WaitHint"
		elseif canWait then "Lobby.Menu.ReserveHint"
		else "Lobby.Menu.InviteGameHint"
	inviteHint.Text = L(if notice and noticeUntil > os.clock() then notice else hint)
	inviteHint.TextColor3 = if notice == "Lobby.Menu.FriendAboard"
		then C.green
		elseif notice and noticeUntil > os.clock() then C.redDark
		else C.inkSoft
	local map = Maps.ById[s.mapId]
	local mapTitle = map and L("Map." .. map.Id) or ""
	mapName.Text = L("Order." .. s.order)
	mapLabel.Text = if edit
		then L("Lobby.Menu.ChangeOrder", { map = mapTitle })
		else L("Lobby.Menu.SelectedMap") .. " · " .. mapTitle
	mapLabel.TextColor3 = if edit then C.greenDark else C.inkSoft
	Ui.setIcon(mapIcon, if s.order == "Departure" then "KeysArt" elseif map then map.Icon else "Mountain")
	Ui.setIcon(mapMark, if edit then "ArrowRight" else "Check")
	mapControl.Selectable = edit
	capacityLabel.Text = L("Lobby.Menu.MaxPlayers")
	countText.Text = tostring(s.maxPlayers)
	Ui.setKind(
		minus,
		if edit and s.maxPlayers > #s.players + (if s.waiting then 1 else 0) then "neutral" else "disabled"
	)
	Ui.setKind(plus, if edit and s.maxPlayers < Maps.MaxPlayers then "neutral" else "disabled")
	Ui.setKind(friends, if not edit then "disabled" elseif s.friendsOnly then "secondary" else "neutral")
	Ui.setIcon(friends:FindFirstChild("Icon"), if s.friendsOnly then "Lock" else "Invite")
	setText(friends, L("Lobby.Menu.FriendsState", { state = L(if s.friendsOnly then "Common.On" else "Common.Off") }))
	privacy.Text = L(
		if s.phase == "starting" or teleporting
			then "Lobby.Menu.SettingsLocked"
			elseif not edit then "Lobby.Menu.HostControls"
			elseif s.friendsOnly then "Lobby.Menu.FriendsOnlyHint"
			else "Lobby.Menu.AnyoneHint"
	)
	Ui.setKind(leave, if teleporting then "disabled" else "neutral")
	setText(leave, L("Lobby.Menu.Leave"))
	if not teleporting then
		leave:FindFirstChild("Text").TextColor3 = C.redDark
		leave:FindFirstChild("Icon").ImageColor3 = C.redDark
	end
	Ui.setKind(start, if edit and not s.waiting then "primary" else "disabled")
	setText(
		start,
		L(
			if s.waiting
				then "Lobby.Menu.Waiting"
				elseif s.phase == "starting" then "Lobby.Menu.DepartsIn"
				elseif teleporting then "Lobby.Teleporting"
				elseif not edit then "Lobby.Menu.WaitingHost"
				else "Lobby.Menu.StartMatch",
			{ n = s.timeLeft }
		)
	)
	footnote.Text = L("Lobby.Menu.CloseHint")
	setText(back, L(if friendList.Visible then "Lobby.Menu.StopWaiting" else "Lobby.Menu.BackToParty"))
	local portrait = window.layout() == "portrait"
	pickerTitle.TextSize = if portrait then 16 else 22
	local countdown = L(if s.waiting then "Lobby.Menu.Waiting" else "Lobby.Menu.AutoStart", { n = s.timeLeft })
	pickerTitle.Text = if friendList.Visible
		then L("Lobby.Menu.PickFriend", { n = s.timeLeft })
		elseif portrait then countdown
		else L("Lobby.Menu.MapSelect") .. "   ·   " .. countdown
	for id, c in mapCards do
		local active = id == s.mapId
		c.name.Text = L("Map." .. id)
		c.hint.Text = L(if active then "Lobby.Menu.ChooseOrder" else "Lobby.Menu.ChooseMap")
		c.frame.BackgroundColor3 = if active then C.nightRaised else C.card
		c.name.TextColor3 = if active then C.text else C.ink
		c.hint.TextColor3 = if active then C.gold else C.inkSoft
		c.check.Visible = active
		c.check.ImageColor3 = C.gold
		c.frame.Selectable = edit and not active
		for order, job in c.orders do
			local selected = order == s.order
			job.name.Text = L("Order." .. order)
			job.hint.Text = L("Lobby.Order." .. order)
			job.check.Visible = selected
			job.frame.Visible = active
			job.frame.Selectable = edit and active
			Ui.setCardState(job.frame, if selected then "selected" else "normal")
		end
	end
	setText(dock, L("Lobby.Menu.Reopen", { order = mapName.Text, count = #s.players, max = s.maxPlayers }))
	window.setDefaultSelection(
		if mapPicker.Visible
			then back
			elseif waiting() then invite
			elseif edit then start
			elseif not teleporting then leave
			else window.closeButton
	)
	local chosen = GuiService.SelectedObject
	if
		chosen
		and chosen:IsDescendantOf(window.gui)
		and (
			chosen:GetAttribute("Disabled")
			or not chosen.Selectable
			or (mapPicker.Visible and chosen:IsDescendantOf(main))
			or (not mapPicker.Visible and chosen:IsDescendantOf(mapPicker))
		)
	then
		GuiService.SelectedObject = if mapPicker.Visible
			then back
			elseif not teleporting then leave
			else window.closeButton
	end
	updateDock()
end
applyLayout = function(mode)
	local normal = mode == "normal"
	local compact = mode == "compact"
	local portrait = mode == "portrait"
	local w = if portrait then 432 elseif normal then 902 elseif compact then 860 else 788
	local pad = if normal then 20 else 16
	local partyWidth = if portrait then w - 2 * pad elseif normal then 396 elseif compact then 380 else 344
	local gap = if normal then 20 else 16
	local settingsWidth = if portrait then partyWidth else w - 2 * pad - partyWidth - gap
	local top = if normal then 14 else 6
	Ui.headerHeight(window.root, if normal then 94 else 68)
	-- Keep the crew count to the right of the Roblox controls on phones.
	if not portrait then
		header.HeaderIcon.Position = UDim2.new(0, if normal then 16 else 216, 0.5, 0)
		header.Title.Position = UDim2.fromOffset(if normal then 88 else 282, 0)
		header.Title.Size = UDim2.new(0.63, if normal then -88 else -282, 1, 0)
		header.Valley.Size = UDim2.fromScale(if normal then 0.44 else 0.37, 1)
	end
	roster.Position = UDim2.fromOffset(pad, top)
	roster.Size = UDim2.fromOffset(partyWidth, if normal then 338 elseif compact then 248 else 256)
	partyHeading.Size = UDim2.fromOffset(partyWidth, 24)
	settingsHeading.Size = UDim2.fromOffset(settingsWidth, 24)
	partyHeading.TextSize = 18
	settingsHeading.TextSize = 18
	local heading = if normal then 34 else 26
	local seatsHeight = if normal then 210 elseif compact then 128 else 136
	local yInvite = heading + seatsHeight + 10
	membersPane.Position = UDim2.fromOffset(0, heading)
	membersPane.Size = UDim2.fromOffset(partyWidth, seatsHeight)
	invite.Position = UDim2.fromOffset(0, yInvite)
	invite.Size = UDim2.fromOffset(partyWidth, 56)
	inviteHint.Position = UDim2.fromOffset(0, yInvite + 59)
	inviteHint.Size = UDim2.fromOffset(partyWidth, 24)
	inviteHint.TextSize = 17
	-- The two halves of the manifest stack on a portrait phone.
	match.Position = if portrait then UDim2.fromOffset(pad, 276) else UDim2.fromOffset(pad + partyWidth + gap, top)
	match.Size = UDim2.fromOffset(settingsWidth, if portrait then 266 else roster.Size.Y.Offset)
	settingsCard.Position = UDim2.fromOffset(0, heading)
	settingsCard.Size = UDim2.fromOffset(settingsWidth, match.Size.Y.Offset - heading)
	local mapHeight = if portrait then 68 elseif normal then 114 elseif compact then 50 else 58
	mapControl.Position = UDim2.fromOffset(12, 8)
	mapControl.Size = UDim2.fromOffset(settingsWidth - 24, mapHeight)
	local photoWidth = if portrait then 108 elseif normal then 144 else 96
	panorama.Size = UDim2.fromOffset(photoWidth, mapHeight)
	mapLabel.Position = UDim2.new(0, photoWidth + 16, 0.5, -23)
	mapName.Position = UDim2.new(0, photoWidth + 16, 0.5, -3)
	mapName.Size = UDim2.new(1, -photoWidth - 54, 0, if normal then 36 else 28)
	mapLabel.Size = UDim2.new(1, -photoWidth - 54, 0, 20)
	mapLabel.TextSize = if normal then 17 else 16
	titleLimit.MaxTextSize = if normal then 24 else 20
	mapDivider.Position = UDim2.fromOffset(12, mapHeight + 14)
	mapDivider.Size = UDim2.fromOffset(settingsWidth - 24, 1)
	local yCapacity = mapHeight + (if normal then 24 else 20)
	local step = if normal then 48 else 56
	local stepWidth = step * 2 + 56
	capacity.Position = UDim2.fromOffset(12, yCapacity)
	capacity.Size = UDim2.fromOffset(settingsWidth - 24, step)
	stepper.Size = UDim2.fromOffset(stepWidth, step)
	minus.Size = UDim2.fromOffset(step, step)
	countBox.Position = UDim2.fromOffset(step, 0)
	countBox.Size = UDim2.fromOffset(56, step)
	plus.Position = UDim2.fromOffset(step + 56, 0)
	plus.Size = UDim2.fromOffset(step, step)
	capacityLabel.Size = UDim2.new(1, -stepWidth - 8, 1, 0)
	capacityLabel.TextSize = 20
	capacityDivider.Position = UDim2.fromOffset(12, yCapacity + step + (if normal then 12 else 6))
	capacityDivider.Size = UDim2.fromOffset(settingsWidth - 24, 1)
	access.Position = UDim2.fromOffset(12, yCapacity + step + (if normal then 22 else 12))
	access.Size = UDim2.fromOffset(settingsWidth - 24, if normal then 88 else 80)
	friends.Size = UDim2.new(1, 0, 0, if normal then 54 else 56)
	privacy.Position = UDim2.fromOffset(0, friends.Size.Y.Offset + (if normal then 6 else 2))
	privacy.Size = UDim2.new(1, 0, 0, if normal then 26 else 24)
	privacy.TextSize = if normal then 16 else 17
	local footerY = if portrait then 598 elseif normal then 378 elseif compact then 268 else 276
	actionDivider.Position = UDim2.fromOffset(pad, footerY - (if portrait then 44 elseif normal then 12 else 8))
	actionDivider.Size = UDim2.fromOffset(w - 2 * pad, 2)
	-- The detachable stub sits between the thumbstick and jump, even with
	-- the narrow two-by-two manifest and a full translated countdown.
	local inset = if normal or portrait then pad else 76
	local timerWidth = if normal then 260 else 222
	leave.Position = UDim2.fromOffset(inset, footerY)
	leave.Size = UDim2.fromOffset(128, 60)
	timer.Position = if portrait
		then UDim2.fromOffset((w - timerWidth) / 2, footerY - 42)
		else UDim2.fromOffset(inset + 138, footerY + 10)
	timer.Size = UDim2.fromOffset(timerWidth, 40)
	timerText.TextSize = if normal then 19 else 18
	start.Position = UDim2.new(1, -inset, 0, footerY)
	local actionWidth = if portrait
		then w - 2 * inset - 140
		else w - 2 * inset - timerWidth - (if normal then 154 else 148)
	start.Size = UDim2.fromOffset(actionWidth, 60)
	footnote.Position = UDim2.fromOffset(pad, footerY + 66)
	footnote.Size = UDim2.fromOffset(w - 2 * pad, if portrait then 42 else 24)
	footnote.TextWrapped = portrait
	footnote.TextSize = if normal then 16 else 17
	-- Two order rows and their map fit above the fold even in the 432px landscape layout.
	local mapH = if portrait then 100 elseif normal then 86 else 62
	local jobH = if portrait then 124 elseif normal then 108 else 78
	local imageW = if portrait then 114 elseif normal then 124 else 80
	for _, row in mapCards do
		row.frame.Size = UDim2.new(1, -8, 0, mapH)
		row.art.Size = UDim2.fromOffset(imageW, mapH - 16)
		row.name.Position = UDim2.new(0, imageW + 24, 0.5, -25)
		row.name.Size = UDim2.new(1, -imageW - 72, 0, 27)
		row.name.TextSize = 23
		row.hint.Position = UDim2.new(0, imageW + 24, 0.5, 2)
		row.hint.Size = UDim2.new(1, -imageW - 72, 0, 24)
		row.hint.TextSize = 17
		for _, job in row.orders do
			local x = if portrait then 78 else imageW + 24
			local icon = if normal then 80 elseif portrait then 56 else 58
			job.frame.Size = UDim2.new(1, -8, 0, jobH)
			job.art.Size = UDim2.fromOffset(icon, icon)
			job.art.Position = UDim2.new(0, x / 2, 0.5, 0)
			job.name.Position = UDim2.fromOffset(x, if portrait then 14 elseif normal then 21 else 9)
			job.name.Size = UDim2.new(1, -x - 44, 0, 27)
			job.name.TextSize = if normal then 24 else 20
			local hintY = job.name.Position.Y.Offset + (if normal or portrait then 30 else 27)
			job.hint.Position = UDim2.fromOffset(x, hintY)
			job.hint.Size = UDim2.new(1, -x - 40, 0, jobH - hintY - 3)
			job.hint.TextSize = if normal then 19 elseif portrait then 17 else 16
		end
	end
	membersLayout(mode)
end
applyLayout(window.layout())
mapControl.Activated:Connect(function()
	if canEdit() then
		mapPicker.Visible = true
		list.CanvasPosition = Vector2.zero
		main.Visible = false
		refresh()
		if UserInputService.GamepadEnabled then
			GuiService.SelectedObject = mapCards[myState.mapId].orders[myState.order].frame
		end
	end
end)
back.Activated:Connect(function()
	local picking = friendList.Visible
	if picking then
		closeFriends()
		cancelWait()
	end
	mapPicker.Visible = false
	main.Visible = true
	refresh()
	if UserInputService.GamepadEnabled then
		GuiService.SelectedObject = if picking then invite else mapControl
	end
end)
dock.Activated:Connect(function()
	if myState then
		window.open()
	end
end)
minus.Activated:Connect(function()
	if canEdit() and myState.maxPlayers > #myState.players + (if myState.waiting then 1 else 0) then
		QueueAction:FireServer("setMaxPlayers", myState.maxPlayers - 1)
	end
end)
plus.Activated:Connect(function()
	if canEdit() and myState.maxPlayers < Maps.MaxPlayers then
		QueueAction:FireServer("setMaxPlayers", myState.maxPlayers + 1)
	end
end)
friends.Activated:Connect(function()
	if canEdit() then
		QueueAction:FireServer("setFriendsOnly", not myState.friendsOnly)
	end
end)
promptInvite = function(userId, tag)
	inviteBusy = true
	local token = joinToken
	refresh()
	local ok, can = pcall(SocialService.CanSendGameInviteAsync, SocialService, player, userId)
	if token ~= joinToken then
		return
	end
	if userId and (not waiting() or selectedGuest ~= userId) then
		inviteBusy = false
		refresh()
		return
	end
	local prompted = false
	if ok and can and myState and myState.phase ~= "teleporting" and window.isOpen() then
		local options = Instance.new("ExperienceInviteOptions")
		if userId then
			options.InviteUser = userId
			options.LaunchData = tag
		end
		prompted = pcall(SocialService.PromptGameInvite, SocialService, player, options)
	end
	inviteBusy = false
	if not prompted then
		if userId then
			cancelWait()
			showNotice("Lobby.Menu.FriendUnavailable")
		else
			showNotice("Lobby.Menu.InviteUnavailable")
		end
	end
	refresh()
end
QueueAction.OnClientEvent:Connect(function(action, value, tag)
	if action == "inviteReady" and waiting() and selectedGuest == value and not inviteBusy then
		promptInvite(value, tag)
	elseif action == "holdNotice" and myState then
		wantPicker = false
		showNotice(value)
	end
end)
invite.Activated:Connect(function()
	if not myState or myState.phase == "teleporting" then
		return
	end
	if waiting() then
		cancelWait()
	elseif inviteBusy or inviteState ~= "ready" then
		return
	elseif myState.canWait and myState.ownerUserId == player.UserId then
		wantPicker = true
		QueueAction:FireServer("waitForFriend")
	else
		promptInvite()
	end
end)
start.Activated:Connect(function()
	if canEdit() and not myState.waiting then
		QueueAction:FireServer("confirm")
	end
end)
leave.Activated:Connect(function()
	if myState and myState.phase ~= "teleporting" then
		QueueAction:FireServer("leave")
	end
end)
QueueFeed.observe(function(padIndex, state)
	local previous = myState
	local entered = false
	if table.find(state.players, player.UserId) then
		entered = myPad ~= padIndex
		myPad, myState = padIndex, state
	elseif myPad == padIndex then
		myPad, myState = nil, nil
		joinToken += 1
	else
		return
	end
	if entered or not waiting() then
		selectedGuest = nil
		if friendList.Visible then
			closeFriends()
		end
		if entered or not myState then
			wantPicker = false
		end
	elseif wantPicker then
		wantPicker = false
		list.Visible = false
		mapPicker.Visible = true
		showFriends(true)
	end
	if entered then
		notice, noticeUntil = nil, 0
		joinToken += 1
		local token = joinToken
		inviteState, inviteBusy = "checking", false
		mapPicker.Visible = false
		applyLayout(window.layout())
		task.spawn(function()
			local ok, can = pcall(SocialService.CanSendGameInviteAsync, SocialService, player)
			if token == joinToken then
				inviteState = if ok and can then "ready" else "unavailable"
				refresh()
			end
		end)
	end
	refresh()
	if entered then
		window.open()
	end
	-- Slide the perforated stub into place once, when a passenger boards.
	-- Repeated countdown updates and reshuffling existing players do nothing.
	if myPad == padIndex and window.isOpen() and main.Visible and not Ui.Motion.reduced() then
		for i, id in state.players do
			if entered or not previous or not table.find(previous.players, id) then
				local stub = slots[i].seat
				stub.Position = UDim2.fromOffset(-8, 0)
				stub.Rotation = -5
				Ui.Motion.tween(stub, 0.24, { Position = UDim2.new(), Rotation = 0 }, Enum.EasingStyle.Back)
			end
		end
	end
end)
-- Jump remains the existing leave request, including while the window is dismissed.
local function onCharacter(character)
	local humanoid = character:WaitForChild("Humanoid")
	humanoid.StateChanged:Connect(function(_, new)
		if new == Enum.HumanoidStateType.Jumping and myState and myState.phase ~= "teleporting" then
			QueueAction:FireServer("leave")
		end
	end)
end
if player.Character then
	onCharacter(player.Character)
end
player.CharacterAdded:Connect(onCharacter)

Players.PlayerAdded:Connect(function()
	if myState then
		refresh()
	end
end)
