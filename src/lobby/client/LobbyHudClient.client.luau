-- A strip of illustrated stamps, a combined career and crystal panel and a
-- departure ticket. The ticket hands its space to the party dock on boarding.
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")
local SoundService = game:GetService("SoundService")

local L = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Locale")).t
local ShopGui = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Shop"):WaitForChild("Gui"))
local Ui = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Ui"))
local Career = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Career"))
local CareerPanel = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CareerPanel"))
local DailyGui = require(ReplicatedStorage:WaitForChild("Lobby"):WaitForChild("DailyGui"))
local StatsGui = require(ReplicatedStorage:WaitForChild("Lobby"):WaitForChild("StatsGui"))
local LobbyRemotes = ReplicatedStorage:WaitForChild("Lobby"):WaitForChild("Remotes")
local QueueAction = LobbyRemotes:WaitForChild("QueueAction")
local QueueState = LobbyRemotes:WaitForChild("QueueState")

local player = Players.LocalPlayer
local new = Ui.new
local C = Ui.Color
Ui.preloadIcons()

local gui = new("ScreenGui", {
	Name = "LobbyHud",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = player:WaitForChild("PlayerGui"),
})
-- The active window already carries its own balance and controls. Keep
-- updates running, but never leave a second wallet underneath its header.
gui.Enabled = not Ui.hasOpenWindow()
Ui.windowChanged:Connect(function(open)
	gui.Enabled = not open
end)

-- Группа в углу экрана со своим масштабом (макет 1280x720)
local function group(name, anchor, position, size, maxScale)
	local frame = new("Frame", {
		Name = name,
		AnchorPoint = anchor,
		Position = position,
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundTransparency = 1,
		Parent = gui,
	})
	local scale = Ui.autoScale(frame, 0.75, maxScale or 1.2)
	return frame, scale
end

-- The illustrated parts sit inside standard buttons so selection, press feedback,
-- reduced motion and click sounds stay shared with the rest of the game.
local function signButton(parent, name, position, size, angle)
	local button = Ui.button({
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = position,
		Size = size,
		Color = "paper",
		Parent = parent,
	})
	button.BackgroundTransparency = 1
	button.Rotation = angle
	local border = button:FindFirstChildOfClass("UIStroke")
	if border then
		border.Enabled = false
	end
	return button
end

local function paperButton(parent, name, position, size, angle, artwork)
	local button = signButton(parent, name, position, size, angle)
	-- Lift only the illustrated paper. Moving the hit target here can cause
	-- mouse enter/leave feedback loops at the perforated edge.
	local shadow = Ui.art(artwork, {
		Name = "Shadow",
		Position = UDim2.fromOffset(0, 3),
		Size = UDim2.fromScale(1, 1),
		ImageTransparency = 0.82,
		Parent = button,
	})
	shadow.ImageColor3 = C.nightDeep
	local paper = Ui.art(artwork, {
		Name = if name == "Play" then "Ticket" else "Stamp",
		Size = UDim2.fromScale(1, 1),
		Parent = button,
	})
	local hovering, focused, raised = false, false, false
	local function lift()
		local up = (hovering or focused) and gui.Enabled and not Ui.Motion.reduced()
		if up == raised then
			return
		end
		raised = up
		Ui.Motion.tween(paper, 0.15, {
			Position = UDim2.fromOffset(0, if up then -5 else 0),
			Rotation = if up then -angle else 0,
		}, Enum.EasingStyle.Cubic)
		Ui.Motion.tween(shadow, 0.15, { ImageTransparency = if up then 0.63 else 0.82 })
	end
	button.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement then
			hovering = true
			lift()
		end
	end)
	button.MouseLeave:Connect(function()
		hovering = false
		lift()
	end)
	button.SelectionGained:Connect(function()
		focused = true
		lift()
	end)
	button.SelectionLost:Connect(function()
		focused = false
		lift()
	end)
	gui:GetPropertyChangedSignal("Enabled"):Connect(function()
		if not gui.Enabled then
			hovering, focused = false, false
			lift()
		end
	end)
	return button, paper, shadow
end

local STAMP, PITCH = 108, 116
local LENGTH = 3 * PITCH + STAMP
local cream = Color3.fromRGB(255, 247, 222)
local nav = new("Frame", {
	Name = "Navigation",
	BackgroundTransparency = 1,
	Parent = gui,
})
local navScale = new("UIScale", { Parent = nav })

-- A single strip of webbing behind the stamps. Only the ends and the
-- exposed seams need stitches. No controls or hit targets live on this strip.
local ribbon = new("Frame", {
	Name = "Ribbon",
	Position = UDim2.fromOffset(26, -21),
	Size = UDim2.fromOffset(56, LENGTH + 42),
	BackgroundColor3 = C.night,
	BorderSizePixel = 0,
	Parent = nav,
}, { Ui.corner(8) })
for _, y in { 11, LENGTH + 31 } do
	new("Frame", {
		Name = "Rivet",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0, y),
		Size = UDim2.fromOffset(9, 9),
		BorderSizePixel = 0,
		BackgroundColor3 = C.gold,
		Parent = ribbon,
	}, { Ui.corner("full"), Ui.border(1, C.goldDark) })
end
for _, x in { 5, 50 } do
	for _, y in { 5, 13, 21, 127, 135, 243, 251, 359, 367, 472, 480, 488 } do
		new("Frame", {
			Name = "Stitch",
			Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(1, 5),
			BorderSizePixel = 0,
			BackgroundColor3 = cream,
			BackgroundTransparency = 0.4,
			Parent = ribbon,
		})
	end
end

local stamps = {}
local function navButton(name, angle)
	local button, paper = paperButton(nav, name, UDim2.new(), UDim2.fromOffset(STAMP, STAMP), angle, "Stamp" .. name)
	-- The atlas leaves the 224 x 51 strip below the illustration unprinted.
	Ui.label({
		Name = "Label",
		Position = UDim2.fromScale(16 / 256, 187 / 256),
		Size = UDim2.fromScale(224 / 256, 51 / 256),
		Text = L("Lobby.Hud." .. name),
		TextScaled = true,
		FontFace = Ui.Font.bold,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = C.ink,
		Parent = paper,
	}, { new("UITextSizeConstraint", { MaxTextSize = 19, MinTextSize = 13 }) })
	table.insert(stamps, button)
	return button
end

-- Всплывающие сообщения по центру сверху (общая стопка Ui.toasts)
local toasts = Ui.toasts(gui, UDim2.new(0.5, 0, 0, 70))
local function showToast(str)
	toasts.show(str, "info")
end

local shopBtn = navButton("Shop", -4)
local inviteBtn = navButton("Invite", 3)
local dailyBtn = navButton("Daily", -2.5)
local upgradesBtn = navButton("Upgrades", 4)
shopBtn.Activated:Connect(ShopGui.toggle)
dailyBtn.Activated:Connect(DailyGui.toggle)
upgradesBtn.Activated:Connect(StatsGui.toggle)

local dailyDot = Ui.badge(dailyBtn)
dailyDot.Size = UDim2.fromOffset(21, 21)
dailyDot.BackgroundColor3 = C.red
dailyDot.Position = UDim2.new(1, -10, 0, 10)
Ui.spark(dailyDot, UDim2.fromScale(0.5, 0.5), 13, C.goldLight)
local function refreshDailyDot()
	dailyDot.Visible = player:GetAttribute("DailyReady") == true
end
player:GetAttributeChangedSignal("DailyReady"):Connect(refreshDailyDot)
refreshDailyDot()

-- Прилавок Upgrades: ProximityPrompt с тегом StatsPrompt (лежит в месте, не в Rojo) открывает окно постоянных улучшений
local function hookStatsPrompt(prompt: Instance)
	if prompt:IsA("ProximityPrompt") then
		prompt.Triggered:Connect(function(who)
			if who == player then
				StatsGui.open()
			end
		end)
	end
end
CollectionService:GetInstanceAddedSignal("StatsPrompt"):Connect(hookStatsPrompt)
for _, prompt in CollectionService:GetTagged("StatsPrompt") do
	hookStatsPrompt(prompt)
end

-- Награды в беседке: ProximityPrompt с тегом DailyPrompt (лежит в месте, не в Rojo) открывает окно наград
local DAILY_PROMPT_TAG = "DailyPrompt"
local function hookDailyPrompt(prompt: Instance)
	if prompt:IsA("ProximityPrompt") then
		prompt.Triggered:Connect(function(who)
			if who == player then
				DailyGui.open()
			end
		end)
	end
end
CollectionService:GetInstanceAddedSignal(DAILY_PROMPT_TAG):Connect(hookDailyPrompt)
for _, prompt in CollectionService:GetTagged(DAILY_PROMPT_TAG) do
	hookDailyPrompt(prompt)
end

-- The reward marker uses the same colour cue as the navigation strip.
local function hookDailyMarker(marker: Instance)
	if marker:IsA("BillboardGui") and not marker:FindFirstChild("Gift") then
		local markerFace = new("Frame", {
			Name = "Gift",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.8, 0.8),
			SizeConstraint = Enum.SizeConstraint.RelativeYY,
			BackgroundColor3 = C.red,
			Parent = marker,
		}, { Ui.corner(Ui.Radius.button) })
		local gift = Ui.icon("Gift", {
			Position = UDim2.fromScale(0.16, 0.16),
			Size = UDim2.fromScale(0.68, 0.68),
			Parent = markerFace,
		})
		local function update()
			local ready = player:GetAttribute("DailyReady") == true
			gift.ImageColor3 = cream
			markerFace.BackgroundColor3 = if ready then C.red else C.nightRaised
			markerFace.BackgroundTransparency = if ready then 0.04 else 0.28
		end
		local link = player:GetAttributeChangedSignal("DailyReady"):Connect(update)
		markerFace.Destroying:Once(function()
			link:Disconnect()
		end)
		update()
	end
end
CollectionService:GetInstanceAddedSignal("DailyMarker"):Connect(hookDailyMarker)
for _, marker in CollectionService:GetTagged("DailyMarker") do
	hookDailyMarker(marker)
end

-- Прилавок «Магазин» в мире: ProximityPrompt с тегом ShopPrompt (лежит в месте, не в Rojo) открывает то же окно
local SHOP_PROMPT_TAG = "ShopPrompt"
local function hookShopPrompt(prompt: Instance)
	if prompt:IsA("ProximityPrompt") then
		prompt.Triggered:Connect(function(who)
			if who == player then
				ShopGui.open()
			end
		end)
	end
end
CollectionService:GetInstanceAddedSignal(SHOP_PROMPT_TAG):Connect(hookShopPrompt)
for _, prompt in CollectionService:GetTagged(SHOP_PROMPT_TAG) do
	hookShopPrompt(prompt)
end

inviteBtn.Activated:Connect(function()
	local ok, can = pcall(SocialService.CanSendGameInviteAsync, SocialService, player)
	if ok and can then
		pcall(SocialService.PromptGameInvite, SocialService, player)
	else
		showToast(L("Lobby.Hud.InviteUnavailable"))
	end
end)

-- Справа сверху: Crystals (атрибут ставят LobbyCashServer, DailyServer, StatServer).
-- Cash в лобби не показываем: он живёт только внутри матча
local right = group("Right", Vector2.new(1, 0), UDim2.new(1, -16, 0, 12), Vector2.new(0, 62))
right.AutomaticSize = Enum.AutomaticSize.X
right.BackgroundColor3 = C.night
right.BackgroundTransparency = 0.03
Ui.corner(13).Parent = right
Ui.border(1, C.outline).Parent = right
new("Frame", {
	Name = "Divider",
	Position = UDim2.fromOffset(194, 13),
	Size = UDim2.fromOffset(1, 36),
	BackgroundColor3 = cream,
	BackgroundTransparency = 0.72,
	BorderSizePixel = 0,
	Parent = right,
})
local crystalPill = Ui.currencyPill("Gem", {
	Name = "Crystals",
	Position = UDim2.fromOffset(201, 4),
	Size = UDim2.fromOffset(0, 54),
	BackgroundTransparency = 1,
	Parent = right,
})
local edge = crystalPill.frame:FindFirstChildOfClass("UIStroke")
if edge then
	edge.Enabled = false
end
crystalPill.frame.Amount.TextColor3 = cream
local crystalsShown = false
local function refreshCrystals()
	local crystals = player:GetAttribute("Crystals")
	-- первое значение ставим сразу, дальше число досчитывается (награда, покупка)
	crystalPill.set(if typeof(crystals) == "number" then crystals else nil, crystalsShown)
	crystalsShown = typeof(crystals) == "number"
end
player:GetAttributeChangedSignal("Crystals"):Connect(refreshCrystals)
refreshCrystals()

do
	local careerButton = signButton(right, "Career", UDim2.fromOffset(97, 31), UDim2.fromOffset(194, 62), 0)
	Ui.icon("StarArt", {
		Position = UDim2.fromOffset(13, 14),
		Size = UDim2.fromOffset(34, 34),
		Parent = careerButton,
	})
	local caption = Ui.label({
		Name = "Label",
		Position = UDim2.fromOffset(57, 9),
		Size = UDim2.new(1, -71, 0, 26),
		Text = L("Career.Title"),
		TextScaled = true,
		TextColor3 = cream,
		Parent = careerButton,
	}, { new("UITextSizeConstraint", { MaxTextSize = 19, MinTextSize = 12 }) })
	local _, setXP = Ui.bar({
		Position = UDim2.fromOffset(57, 40),
		Size = UDim2.new(1, -71, 0, 6),
		BackgroundColor3 = C.inkSoft,
		Parent = careerButton,
	})
	local function updateLevel()
		local state = Career.read(player)
		if state then
			local view = Career.view(state, workspace:GetServerTimeNow())
			caption.Text = L("Career.Open", { n = view.level })
			setXP(view.into / view.needed, C.gold)
		end
	end
	Career.watch(player, updateLevel)
	updateLevel()
	local panel
	panel = Ui.window({
		Name = "CareerGui",
		Title = L("Career.Title"),
		Icon = "Star",
		Size = Vector2.new(880, 610),
		Compact = Vector2.new(880, 446),
		Narrow = Vector2.new(800, 424),
		Portrait = Vector2.new(432, 780),
		OnLayout = function(mode)
			local full = mode == "normal"
			Ui.headerHeight(panel.root, if full then 88 else 68)
			if mode == "portrait" then
				return
			end
			local header = panel.root.Header
			header.HeaderIcon.Position = UDim2.new(0, if full then 16 else 216, 0.5, 0)
			header.Title.Position = UDim2.fromOffset(if full then 88 else 282, 0)
			header.Title.Size = UDim2.new(0.62, if full then -88 else -282, 1, 0)
			header.Valley.Size = UDim2.fromScale(if full then 0.44 else 0.38, 1)
		end,
	})
	local refresh = CareerPanel.mount(panel.body)
	careerButton.Activated:Connect(function()
		refresh()
		panel.toggle()
	end)
end

-- Lay out against the device-safe area, including the live width of the
-- Roblox bar and the wallet. Keep the truck numbers clear on short screens.
local function fitNavigation()
	local viewport = gui.AbsoluteSize
	if viewport.X <= 0 or viewport.Y <= 0 then
		return
	end
	local touch = UserInputService.TouchEnabled
	local portrait = viewport.Y > viewport.X * 1.2
	local topBar = GuiService.TopbarInset
	local top = math.max(54, GuiService:GetGuiInset().Y, topBar.Max.Y)
	local left = math.max(216, topBar.Min.X + 10)
	local walletTop = if left + right.AbsoluteSize.X + 28 > viewport.X then top + 6 else 12
	right.AnchorPoint = Vector2.new(if portrait then 0.5 else 1, 0)
	right.Position = if portrait then UDim2.new(0.5, 0, 0, top + 6) else UDim2.new(1, -16, 0, walletTop)
	local scale = math.min(Ui.screenScale(0.75, 1.04), math.max(0.5, (viewport.X - 22) / LENGTH))
	local bottom = if touch then 166 else 36
	local verticalSpace = viewport.Y - top - bottom
	local horizontal = portrait or verticalSpace < (LENGTH + 52) * scale or viewport.X < 520
	local half = LENGTH * scale * 0.5
	local limit = viewport.X - right.AbsoluteSize.X - 30 - half
	local fits = limit >= left + half
	local gridTop = top + 10
	local gridPitch = STAMP + 12
	local gridSide = gridPitch + STAMP
	-- Leave the bottom 104 px to the thumbstick and a few extra pixels
	-- around the tilted paper. Keep enough room to read the four captions.
	local gridScale = math.min(math.max(scale, 0.8), (viewport.Y - gridTop - 104) / (gridSide + 8))
	local grid = horizontal
		and viewport.X > viewport.Y
		and not fits
		and gridScale >= 0.6
		and (walletTop == 12 or viewport.X - right.AbsoluteSize.X > gridSide * gridScale + 42)
	navScale.Scale = if grid then gridScale else scale
	ribbon.Visible = not horizontal
	if portrait then
		-- The depot numbers sit directly beneath the wallet in portrait.
		-- Keep them visible by grouping the stamps with the ticket instead.
		local reserve = if touch then 136 else 24
		local ticketHeight = 109 * Ui.screenScale(0.75, 1.04)
		nav.Size = UDim2.fromOffset(LENGTH, STAMP)
		nav.AnchorPoint = Vector2.new(0.5, 1)
		nav.Position = UDim2.new(0.5, 0, 1, -reserve - ticketHeight - 16)
		toasts.holder.Position = UDim2.new(0.5, 0, 0, top + right.AbsoluteSize.Y + 18)
	elseif grid then
		nav.Size = UDim2.fromOffset(gridSide, gridSide)
		nav.AnchorPoint = Vector2.zero
		nav.Position = UDim2.fromOffset(12, gridTop)
		toasts.holder.Position = UDim2.new(0.5, 0, 0, gridTop + STAMP * scale + 12)
	elseif horizontal then
		local x = if fits then math.clamp(viewport.X / 2, left + half, limit) else viewport.X / 2
		local y = if fits then 12 else math.max(top, walletTop + right.AbsoluteSize.Y) + 8
		nav.Size = UDim2.fromOffset(LENGTH, STAMP)
		nav.AnchorPoint = Vector2.new(0.5, 0)
		nav.Position = UDim2.fromOffset(math.round(x), y)
		toasts.holder.Position = UDim2.new(0.5, 0, 0, y + STAMP * scale + 12)
	else
		local verticalHalf = (LENGTH + 52) * scale * 0.5
		local center = math.clamp(viewport.Y / 2, top + verticalHalf, viewport.Y - bottom - verticalHalf)
		nav.Size = UDim2.fromOffset(STAMP, LENGTH)
		nav.AnchorPoint = Vector2.new(0, 0.5)
		nav.Position = UDim2.fromOffset(18, math.round(center))
		toasts.holder.Position = UDim2.new(0.5, 0, 0, math.max(90, top + 10))
	end
	for index, button in stamps do
		local shift = if index % 2 == 0 then 3 else -3
		local center = (index - 1) * PITCH + STAMP / 2
		button.Position = if grid
			then UDim2.fromOffset((index - 1) % 2 * gridPitch + STAMP / 2, (index - 1) // 2 * gridPitch + STAMP / 2)
			elseif horizontal then UDim2.new(0, center, 0.5, shift)
			else UDim2.new(0.5, shift, 0, center)
	end
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitNavigation)
GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(fitNavigation)
UserInputService:GetPropertyChangedSignal("TouchEnabled"):Connect(fitNavigation)
right:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitNavigation)
fitNavigation()

-- Справа внизу: музыка. Звук SoundService.LobbyMusic, выключение только у этого игрока.
-- Пока SoundId пустой, музыки и кнопки нет. Новый трек: вписать rbxassetid://<id> в SoundId этого звука в Studio.
local music = SoundService:FindFirstChild("LobbyMusic")
if music and music.SoundId ~= "" then
	local inset = if UserInputService.TouchEnabled then 134 else 20
	local bottom = group("BottomRight", Vector2.new(1, 1), UDim2.new(1, -inset, 1, -20), Vector2.new(60, 60))
	local musicBtn = Ui.button({
		Name = "Music",
		Color = "night",
		Icon = "Music",
		IconSize = 24,
		Size = UDim2.fromScale(1, 1),
		Parent = bottom,
	})
	local musicOn = true
	local function applyMusic()
		musicBtn.Icon.ImageColor3 = if musicOn then C.text else C.textSoft
		musicBtn.Icon.ImageTransparency = if musicOn then 0 else 0.42
		music.Volume = musicOn and (music:GetAttribute("BaseVolume") or 0.4) or 0
		if musicOn and not music.IsPlaying then
			music:Play()
		end
	end
	musicBtn.Activated:Connect(function()
		musicOn = not musicOn
		applyMusic()
	end)
	applyMusic()
end

-- Внизу по центру: «ИГРАТЬ» — сервер ставит на площадку набирающейся группы или сразу запускает свою игру.
local playGroup = group("Play", Vector2.new(0.5, 1), UDim2.new(0.5, 0, 1, -24), Vector2.new(310, 109), 1.04)
local function fitTicket()
	local viewport = gui.AbsoluteSize
	local raised = UserInputService.TouchEnabled and (viewport.X < 520 or viewport.Y > viewport.X * 1.2)
	playGroup.Position = UDim2.new(0.5, 0, 1, if raised then -136 else -24)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitTicket)
UserInputService:GetPropertyChangedSignal("TouchEnabled"):Connect(fitTicket)
fitTicket()
local playBtn, ticket, ticketShadow =
	paperButton(playGroup, "Play", UDim2.fromScale(0.5, 0.5), UDim2.fromScale(1, 1), -1.5, "Ticket")
Ui.label({
	Name = "Text",
	Position = UDim2.fromScale(130 / 640, 56 / 224),
	Size = UDim2.fromScale(380 / 640, 112 / 224),
	Text = L("Lobby.Hud.Play"),
	TextScaled = true,
	FontFace = Ui.Font.heavy,
	TextColor3 = C.ink,
	TextXAlignment = Enum.TextXAlignment.Center,
	Parent = ticket,
}, { new("UITextSizeConstraint", { MaxTextSize = 43, MinTextSize = 22 }) })

-- A short feed from the bottom of the dispenser on arrival and after leaving a party.
local function issueTicket()
	if Ui.Motion.reduced() then
		return
	end
	ticket.Position = UDim2.fromScale(0, 0.4)
	ticketShadow.Position = UDim2.new(0, 0, 0.4, 3)
	ticket.Rotation = 4
	ticketShadow.Rotation = 4
	Ui.Motion.tween(ticketShadow, 0.27, { Position = UDim2.fromOffset(0, 3), Rotation = 0 }, Enum.EasingStyle.Quart)
	Ui.Motion.tween(ticket, 0.27, { Position = UDim2.new(), Rotation = 0 }, Enum.EasingStyle.Quart)
end
issueTicket()
local myPadIndex = nil
local pendingPlay = nil
local playSequence = 0
QueueState.OnClientEvent:Connect(function(padIndex, state)
	if table.find(state.players, player.UserId) then
		-- Посадка подтверждена. Прыжок или «Выйти» до конца таймера не означают отказ.
		pendingPlay = nil
		myPadIndex = padIndex
	elseif myPadIndex == padIndex then
		myPadIndex = nil
		issueTicket()
	end
	playGroup.Visible = myPadIndex == nil
end)

playBtn.Activated:Connect(function()
	if myPadIndex then
		return
	end
	playSequence += 1
	pendingPlay = playSequence
	QueueAction:FireServer("quickPlay", playSequence)
end)

QueueAction.OnClientEvent:Connect(function(action, request)
	if action == "noFreePads" and request == pendingPlay and not myPadIndex then
		pendingPlay = nil
		showToast(L("Lobby.Hud.NoFreePads"))
	end
end)
