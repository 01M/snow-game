--!strict
-- DailyGui: presentation only. DailyServer owns days, claims, rewards and saved data.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Daily = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Daily"))
local L = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Locale")).t
local Ui = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Ui"))
local ClaimDaily = script.Parent:WaitForChild("Remotes"):WaitForChild("ClaimDaily") :: RemoteFunction
local player = Players.LocalPlayer
local C = Ui.Color
local DailyGui = {}
type Card = {
	frame: TextButton,
	door: Frame,
	title: TextLabel,
	amount: TextLabel,
	icon: ImageLabel,
	star: ImageLabel,
	mark: ImageLabel,
	state: Frame,
	stamp: UIStroke,
	postmark: ImageLabel,
	stateScale: UIScale,
	markScale: UIScale,
	status: TextLabel,
	ring: UIStroke,
	glow: Frame,
	pop: UIScale,
}
-- Illustrated days are decorations. The blue crystal next to the amount
-- always shows the actual currency, including at a seven-day milestone.
local pictures =
	{ "ChaletArt", "MittensArt", "LanternArt", "SnowBootsArt", "ShopArt", "BackpackArt", "CrystalSenseArt", "GiftArt" }
local ivory, parchment = Color3.fromHex("FFF0C9"), Color3.fromHex("F1D9A5")
local window: Ui.Window? = nil
local cards: { Card } = {}
local claimButton: TextButton? = nil
local statusLabel: TextLabel? = nil
local timerLabel: TextLabel? = nil
local statusIcon: ImageLabel? = nil
local claiming = false
local notice: { text: string, color: Color3, icon: string, expires: number }? = nil
local celebratingDay: number? = nil
local celebrationToken = 0
local folded = false
local function today(): number
	local day = player:GetAttribute("DailyDay")
	return if typeof(day) == "number" then day else 1
end
local function ready(): boolean
	return player:GetAttribute("DailyReady") == true
end
local function loaded(): boolean
	return typeof(player:GetAttribute("DailyReady")) == "boolean"
end
local function formatTime(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	return string.format("%02d:%02d:%02d", seconds // 3600, (seconds // 60) % 60, seconds % 60)
end
local function updateStatus()
	local timer = timerLabel
	local icon = statusIcon
	if not statusLabel or not timer or not icon then
		return
	end
	if notice and notice.expires <= os.clock() then
		notice = nil
	end
	statusLabel.Text = if notice
		then notice.text
		elseif claiming then L("Daily.Claiming")
		elseif not loaded() then L("Daily.Loading")
		elseif ready() then L("Daily.Ready")
		else L("Daily.Already")
	statusLabel.TextColor3 = if notice then notice.color else C.text
	Ui.setIcon(icon, if notice then notice.icon elseif ready() then "Gift" else "Clock")
	icon.ImageColor3 = if notice then notice.color elseif ready() then C.gold else ivory
	timer.Text = if not loaded()
		then ""
		elseif ready() then L("Daily.ResetHint")
		else L("Daily.NextIn", { time = formatTime(Daily.secondsToMidnight(workspace:GetServerTimeNow())) })
end
local function refresh()
	local currentWindow = window
	local button = claimButton
	if not currentWindow or not button then
		return
	end
	local n = today()
	local claimed = Daily.decodeClaimed(player:GetAttribute("DailyClaimed"))
	local start = Daily.windowStart(n)
	for i, card in cards do
		local day = start + i - 1
		local milestone = Daily.isMilestone(day)
		local isClaimed = Daily.isClaimed(claimed, day)
		local missed = day < n and not isClaimed
		local isToday = day == n
		local open = isClaimed or celebratingDay == day
		local active = isToday and ready() and not open
		local ink = if active then C.text elseif missed then C.inkSoft else C.ink
		card.frame.Selectable = active and not claiming
		if GuiService.SelectedObject == card.frame and not card.frame.Selectable then
			GuiService.SelectedObject = currentWindow.closeButton
		end
		-- Replication can precede the response. Keep the printed door in
		-- place until the claim resolves so it cannot appear to open twice.
		if claiming and isToday then
			continue
		end
		card.ring.Color = if active then C.gold elseif milestone then C.goldDark else C.wood
		card.ring.Thickness = if active then 3 else 1
		card.glow.Visible = active
		if celebratingDay ~= day then
			card.door.Size = UDim2.fromScale(if open then 0.055 else 1, 1)
			card.amount.Text = "+" .. Ui.number(Daily.rewardFor(day))
		end
		card.door.BackgroundColor3 = if active or open
			then C.red
			elseif missed then C.paperShade
			elseif milestone then parchment
			else ivory
		card.title.Text = L("Daily.Day", { n = day })
		card.title.TextColor3 = ink
		card.amount.TextColor3 = ink
		card.icon.ImageTransparency = if missed then 0.46 elseif open then 0.14 else 0
		card.star.Visible = milestone and not open
		card.star.ImageTransparency = if missed then 0.38 else 0
		local impressing = celebratingDay == day and not folded
		card.postmark.Visible = open and not impressing
		card.state.Visible = not impressing
		card.status.Text = L(
			if open
				then "Daily.DayClaimed"
				elseif missed then "Daily.Missed"
				elseif isToday then "Daily.Today"
				else "Daily.Upcoming"
		)
		card.status.TextColor3 = if active
			then C.text
			elseif open then C.greenDark
			elseif missed then C.redDark
			else C.inkSoft
		card.status.FontFace = if active or open or missed then Ui.Font.heavy else Ui.Font.medium
		card.state.Rotation = if open then -4 else 0
		card.stamp.Enabled = open
		Ui.setIcon(card.mark, if open then "Check" elseif missed then "Close" elseif isToday then "Clock" else "Lock")
		card.mark.ImageColor3 = card.status.TextColor3
	end
	local text = button:FindFirstChild("Text") :: TextLabel
	text.Text = if claiming
		then L("Daily.Claiming")
		elseif not loaded() then L("Daily.Loading")
		elseif ready() then L("Daily.Claim", { n = Daily.rewardFor(n) })
		else L("Daily.Claimed")
	Ui.setKind(button, if ready() and not claiming then "primary" else "disabled")
	Ui.setIcon(
		button:FindFirstChild("Icon") :: ImageLabel,
		if claiming then "Clock" elseif ready() then "GemArt" else "Check"
	)
	currentWindow.setDefaultSelection(if ready() and not claiming then button else currentWindow.closeButton)
	if GuiService.SelectedObject == button and (claiming or not ready()) then
		GuiService.SelectedObject = currentWindow.closeButton
	end
	updateStatus()
end
local function showNotice(key: string, color: Color3, icon: string, args: { [string]: any }?)
	notice = { text = L(key, args), color = color, icon = icon, expires = os.clock() + 4 }
	updateStatus()
end
local function claim()
	if claiming or not ready() then
		return
	end
	claiming = true
	local token = celebrationToken
	notice = nil
	refresh()
	local ok, result = pcall(function()
		return ClaimDaily:InvokeServer()
	end)
	claiming = false
	local status = if ok and typeof(result) == "table" then result.status else "Unavailable"
	refresh()
	if status == "Ok" then
		showNotice("Daily.Got", C.goldLight, "Check", { n = result.reward })
		local currentWindow = window
		if currentWindow and currentWindow.isOpen() and token == celebrationToken then
			-- Celebrate only the confirmed response. Balance reads the server's Crystals attribute separately.
			local card = cards[result.day - Daily.windowStart(today()) + 1]
			if card and not Ui.Motion.reduced() then
				celebratingDay = result.day
				folded = false
				refresh()
				card.door.BackgroundColor3 = parchment
				card.door.Size = UDim2.fromScale(1, 1)
				Ui.Motion.tween(card.door, 0.3, { Size = UDim2.fromScale(0.055, 1), BackgroundColor3 = C.red })
				Ui.Motion.pop(card.pop)
				Ui.Motion.countUp(card.amount, 0, result.reward, nil, function(n)
					return "+" .. Ui.number(math.floor(n + 0.5))
				end)
				-- The ink hits after the cover folds away. Only these two
				-- printed details move, so the hit target and amount stay put.
				task.delay(0.21, function()
					if token ~= celebrationToken or celebratingDay ~= result.day then
						return
					end
					folded = true
					refresh()
					if not Ui.Motion.reduced() then
						card.markScale.Scale = 1.3
						card.stateScale.Scale = 1.12
						card.postmark.ImageTransparency = 0
						Ui.Motion.tween(card.markScale, 0.12, { Scale = 1 }, Enum.EasingStyle.Back)
						Ui.Motion.tween(card.stateScale, 0.12, { Scale = 1 }, Enum.EasingStyle.Back)
						Ui.Motion.tween(card.postmark, 0.32, { ImageTransparency = 0.25 })
					end
					Ui.Sound.play("stamp")
				end)
				task.delay(0.5, function()
					if token == celebrationToken then
						celebratingDay = nil
						refresh()
					end
				end)
			else
				Ui.Sound.play("stamp")
			end
		end
	elseif status == "Already" or status == "NotYet" then
		showNotice("Daily.Already", C.text, "Clock")
	elseif status == "Busy" then
		showNotice("Daily.Busy", C.text, "Clock")
		Ui.Sound.play("error")
	else
		showNotice("Daily.Unavailable", C.redLight, "Close")
		Ui.Sound.play("error")
	end
end
local function makeCard(parent: Instance, index: number): Card
	local slot = Ui.new("Frame", {
		Name = "Day" .. index,
		LayoutOrder = index,
		BackgroundTransparency = 1,
		Parent = parent,
	})
	local glow: Frame = Ui.new("Frame", {
		Name = "Light",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Parent = slot,
	}, { Ui.corner(5) })
	local halo = Ui.border(6, C.gold) :: UIStroke
	halo.Transparency = 0.58
	halo.Parent = glow
	local frame: TextButton = Ui.new("TextButton", {
		Name = "Card",
		Size = UDim2.fromScale(1, 1),
		AutoButtonColor = false,
		Text = "",
		BorderSizePixel = 0,
		BackgroundColor3 = C.surface,
		Parent = slot,
	}, { Ui.corner(5) })
	Ui.paper(frame)
	local ring = Ui.border(1, C.wood) :: UIStroke
	ring.Parent = frame
	-- Only the folded cover moves. The day, prize and amount remain legible
	-- during the reveal and the whole tile remains a stable touch target.
	local door: Frame = Ui.new("Frame", {
		Name = "Fold",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = ivory,
		BorderSizePixel = 0,
		Parent = frame,
	}, { Ui.corner(5) })
	Ui.paper(door)
	Ui.new("Frame", {
		Name = "Crease",
		Position = UDim2.fromOffset(7, 2),
		Size = UDim2.new(0, 1, 1, -4),
		BorderSizePixel = 0,
		BackgroundColor3 = C.goldDark,
		BackgroundTransparency = 0.47,
		Parent = frame,
	})
	local postmark = Ui.art("Postmark", {
		Name = "Postmark",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -4, 0, 2),
		Size = UDim2.fromOffset(40, 40),
		ImageTransparency = 0.25,
		Rotation = 11,
		Parent = frame,
	})
	local title = Ui.label({
		Name = "Day",
		Position = UDim2.fromOffset(15, 5),
		Size = UDim2.new(1, -62, 0, 24),
		Text = "",
		TextScaled = true,
		Parent = frame,
	}, { Ui.new("UITextSizeConstraint", { MaxTextSize = 19 }) })
	local star = Ui.art("WaxStar", {
		Name = "Bonus",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -6, 0, -3),
		Size = UDim2.fromOffset(39, 39),
		Rotation = 6,
		Parent = frame,
	})
	local icon = Ui.icon(pictures[index] or "GiftArt", {
		Name = "Illustration",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.28, 0.5),
		Size = UDim2.new(0.43, 0, 1, -58),
		Rotation = if index % 2 == 0 then 4 else -5,
		Parent = frame,
	})
	local reward = Ui.new("Frame", {
		Name = "Reward",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.73, 0.51),
		Size = UDim2.fromScale(0.47, 0.28),
		BackgroundTransparency = 1,
		Parent = frame,
	})
	local pop = Ui.new("UIScale", { Parent = reward })
	Ui.art("GemArt", {
		Name = "Currency",
		Position = UDim2.fromScale(0, 0.08),
		Size = UDim2.fromScale(0.33, 0.84),
		Parent = reward,
	})
	local amount = Ui.label({
		Name = "Amount",
		Position = UDim2.fromScale(0.33, 0),
		Size = UDim2.fromScale(0.67, 1),
		FontFace = Ui.Font.numbers,
		Text = "",
		TextScaled = true,
		Parent = reward,
	}, { Ui.new("UITextSizeConstraint", { MaxTextSize = 26 }) })
	local state: Frame = Ui.new("Frame", {
		Name = "State",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.53, 0, 1, -8),
		Size = UDim2.fromOffset(0, 21),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		Parent = frame,
	}, {
		Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }),
		Ui.new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 4),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	local stamp = Ui.border(1.5, C.greenDark) :: UIStroke
	stamp.Parent = state
	local mark = Ui.icon("Clock", { Name = "Mark", Size = UDim2.fromOffset(16, 16), LayoutOrder = 1, Parent = state })
	local status = Ui.label({
		Name = "Status",
		Size = UDim2.fromOffset(0, 21),
		AutomaticSize = Enum.AutomaticSize.X,
		Text = "",
		TextSize = 16,
		LayoutOrder = 2,
		Parent = state,
	})
	frame.Activated:Connect(function()
		if frame.Selectable then
			claim()
		end
	end)
	return {
		frame = frame,
		door = door,
		postmark = postmark,
		markScale = Ui.new("UIScale", { Parent = postmark }),
		stateScale = Ui.new("UIScale", { Parent = state }),
		title = title,
		amount = amount,
		icon = icon,
		star = star,
		mark = mark,
		state = state,
		stamp = stamp,
		status = status,
		ring = ring,
		glow = glow,
		pop = pop,
	}
end
local function build()
	local applyLayout: ((Ui.WindowLayout) -> ())? = nil
	local currentWindow = Ui.window({
		Name = "DailyGui",
		Title = L("Daily.Title"),
		Icon = "Gift",
		Size = Vector2.new(856, 578),
		Compact = Vector2.new(800, 480),
		Narrow = Vector2.new(768, 460),
		Portrait = Vector2.new(432, 780),
		OnLayout = function(layout)
			if applyLayout then
				applyLayout(layout)
			end
		end,
		OnOpen = refresh,
		OnClose = function()
			celebrationToken += 1
			celebratingDay = nil
		end,
	})
	window = currentWindow
	local body = currentWindow.body
	local hint = Ui.label({
		Name = "Hint",
		Position = UDim2.fromOffset(24, 6),
		Size = UDim2.new(1, -220, 0, 44),
		Text = L("Daily.Hint"),
		FontFace = Ui.Font.medium,
		TextSize = 16,
		TextColor3 = ivory,
		TextWrapped = true,
		Parent = body,
	})
	local balance = Ui.currencyPill("Gem", {
		Name = "Balance",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -20, 0, 8),
		Size = UDim2.fromOffset(0, 40),
		Parent = body,
	})
	local function updateBalance()
		local value = player:GetAttribute("Crystals")
		balance.set(if typeof(value) == "number" then value else nil, currentWindow.isOpen())
	end
	player:GetAttributeChangedSignal("Crystals"):Connect(updateBalance)
	updateBalance()
	local function fitHint()
		local portrait = currentWindow.layout() == "portrait"
		local scale = currentWindow.root:FindFirstChildOfClass("UIScale") :: UIScale
		local balanceWidth = balance.frame.AbsoluteSize.X / scale.Scale
		hint.Size = UDim2.new(1, -(if portrait then 52 else 60) - balanceWidth, 0, if portrait then 64 else 44)
		hint.TextScaled = portrait
		balance.frame.Position = UDim2.new(1, -20, 0, if portrait then 18 else 8)
	end
	Ui.new("UITextSizeConstraint", { MinTextSize = 13, MaxTextSize = 18, Parent = hint })
	balance.frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitHint)
	local grid = Ui.new("Frame", { Name = "Days", BackgroundTransparency = 1, Parent = body })
	local layout = Ui.new("UIGridLayout", {
		CellSize = UDim2.fromOffset(169, 134),
		CellPadding = UDim2.fromOffset(10, 10),
		FillDirectionMaxCells = 4,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = grid,
	})
	for i = 1, Daily.Config.Window do
		table.insert(cards, makeCard(grid, i))
	end
	local footer = Ui.new("Frame", { Name = "Footer", BackgroundTransparency = 1, Parent = body })
	statusIcon = Ui.icon("Gift", {
		Name = "Icon",
		Position = UDim2.fromOffset(0, 2),
		Size = UDim2.fromOffset(24, 24),
		Parent = footer,
	})
	statusLabel = Ui.label({
		Name = "Status",
		Position = UDim2.fromOffset(30, 0),
		Size = UDim2.new(1, -336, 0, 28),
		Text = "",
		TextScaled = true,
		TextColor3 = C.text,
		Parent = footer,
	}, { Ui.new("UITextSizeConstraint", { MinTextSize = 14, MaxTextSize = 19 }) })
	timerLabel = Ui.label({
		Name = "Timer",
		FontFace = Ui.Font.medium,
		Position = UDim2.fromOffset(30, 31),
		Size = UDim2.new(1, -336, 0, 24),
		Text = "",
		TextScaled = true,
		TextColor3 = ivory,
		Parent = footer,
	}, { Ui.new("UITextSizeConstraint", { MinTextSize = 14, MaxTextSize = 18 }) })
	local button = Ui.button({
		Name = "Claim",
		Kind = "primary",
		Icon = "GemArt",
		IconSize = 41,
		Text = "",
		TextSize = 24,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromOffset(292, 64),
		Parent = footer,
	})
	claimButton = button
	button.Activated:Connect(claim)
	local function fitLayout(mode: Ui.WindowLayout)
		local normal = mode == "normal"
		local portrait = mode == "portrait"
		Ui.headerHeight(currentWindow.root, if normal then 94 else 68)
		fitHint()
		hint.TextSize = if normal then 16 else 18
		local height = if portrait then 114 elseif normal then 154 elseif mode == "compact" then 130 else 120
		local rows = if portrait then 4 else 2
		grid.Position = UDim2.fromOffset(24, if portrait then 76 elseif normal then 68 else 54)
		grid.Size = UDim2.new(1, -48, 0, height * rows + 10 * (rows - 1))
		layout.FillDirectionMaxCells = if portrait then 2 else 4
		layout.CellSize = if portrait then UDim2.new(0.5, -6, 0, height) else UDim2.new(0.25, -9, 0, height)
		for _, card in cards do
			card.status.TextSize = if normal then 16 else 18
			card.mark.Size = if normal then UDim2.fromOffset(16, 16) else UDim2.fromOffset(19, 19)
		end
		-- On the tall board the prize and the reset countdown have a full
		-- row each above the claim action, including longer failure notices.
		local inset = if normal or portrait then 24 else 48
		footer.Position = UDim2.new(0, inset, 1, if portrait then -140 elseif normal then -82 else -78)
		footer.Size = UDim2.new(1, -2 * inset, 0, if portrait then 124 else 64)
		local status = statusLabel :: TextLabel
		local timer = timerLabel :: TextLabel
		status.Size = UDim2.new(1, if portrait then -30 else -336, 0, 28)
		timer.Size = UDim2.new(1, if portrait then -30 else -336, 0, 24)
		timer.Position = UDim2.fromOffset(30, if portrait then 26 else 31)
		button.Position = if portrait then UDim2.new(0.5, 146, 0, 60) else UDim2.fromScale(1, 0)
		button.Size = UDim2.fromOffset(292, 64)
	end
	applyLayout = fitLayout
	fitLayout(currentWindow.layout())
	for _, name in { "DailyDay", "DailyClaimed", "DailyReady" } do
		player:GetAttributeChangedSignal(name):Connect(refresh)
	end
	local tickTime = 0
	RunService.Heartbeat:Connect(function(dt)
		if not currentWindow.isOpen() then
			return
		end
		tickTime += dt
		if tickTime >= 1 then
			tickTime = 0
			updateStatus()
		end
	end)
	refresh()
end
function DailyGui.open()
	if not window then
		build()
	end
	local currentWindow = window :: Ui.Window
	currentWindow.open()
end
function DailyGui.close()
	if window then
		window.close()
	end
end
function DailyGui.toggle()
	if not window then
		build()
	end
	local currentWindow = window :: Ui.Window
	currentWindow.toggle()
end
return DailyGui
