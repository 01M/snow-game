-- MatchEndClient: итоги через Ui.window, последовательные результаты и живые решения игроков.
-- Только отображение: ReturnCountdown, PlayAgainVotes/Total и EndChoice приходят с сервера.
-- MatchAction "again" / "cancel" / "lobby" задаёт выбор, "retry" повторяет сохранение перед переходом.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local L = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Locale")).t
local Ui = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Ui"))
local ShopGui = require(ReplicatedStorage.Shared:WaitForChild("Shop"):WaitForChild("Gui"))
local MatchAction = ReplicatedStorage:WaitForChild("SnowGame"):WaitForChild("Remotes"):WaitForChild("MatchAction")
local CrewFeedback = require(ReplicatedStorage.SnowGame:WaitForChild("CrewFeedback"))
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local C = Ui.Color
local Career = require(ReplicatedStorage.Shared:WaitForChild("Career"))
local Crystals = require(ReplicatedStorage.Shared:WaitForChild("Crystals"))

local function shortOrder()
	return workspace:GetAttribute("HouseOrder") == "Departure"
end

local applyLayout, onOpen, onClose
local window = Ui.window({
	Name = "MatchEndGui",
	Title = L("MatchEnd.Title"),
	Icon = "StarArt",
	Size = Vector2.new(880, 640),
	Compact = Vector2.new(812, 424),
	Narrow = Vector2.new(746, 424),
	Portrait = Vector2.new(432, 748),
	DisplayOrder = 30,
	OnLayout = function(layout)
		applyLayout(layout)
	end,
	OnOpen = function()
		onOpen()
	end,
	OnClose = function()
		onClose()
	end,
})
local body = window.body
window.closeButton.Position = UDim2.new(1, -36, 0, 34)
local header = window.root:FindFirstChild("Header")
header.Title.TextColor3 = C.gold
header.HeaderIcon.Visible = false
Ui.new("UIGradient", {
	Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.78, 0),
		NumberSequenceKeypoint.new(1, 1),
	}),
	Parent = header.Valley,
})
local medal = Ui.art("WaxStar", {
	Name = "Medal",
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 14, 0.5, 0),
	Rotation = -7,
	Parent = header,
})
local timer = Ui.pill({
	Name = "Timer",
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -78, 0.5, 0),
	BackgroundColor3 = C.nightDeep,
	BackgroundTransparency = 0,
	Size = UDim2.fromOffset(108, 44),
	Parent = header,
})
local timerIcon = Ui.icon("ClockArt", {
	Position = UDim2.fromOffset(8, 4),
	Size = UDim2.fromOffset(36, 36),
	Parent = timer,
})
local timerText = Ui.label({
	Name = "Time",
	FontFace = Ui.Font.numbers,
	Position = UDim2.fromOffset(44, 0),
	Size = UDim2.new(1, -50, 1, 0),
	Text = "",
	TextSize = 22,
	TextXAlignment = Enum.TextXAlignment.Center,
	Parent = timer,
})
local resultsHeading = Ui.label({
	Name = "ResultsHeading",
	Text = L("MatchEnd.Results"),
	TextScaled = true,
	TextColor3 = C.ink,
	Parent = body,
}, { Ui.new("UITextSizeConstraint", { MaxTextSize = 24, MinTextSize = 14 }) })

local function refreshCareer()
	if workspace:GetAttribute("MatchState") ~= "finished" then
		return
	end
	local state = Career.read(player)
	local start = player:GetAttribute("CareerStartXP")
	if state and type(start) == "number" then
		local level, xp = Career.level(state)
		resultsHeading.Text = L("Career.Results", { level = level, n = Ui.number(math.max(0, xp - start)) })
	end
end
Career.watch(player, refreshCareer)
player:GetAttributeChangedSignal("CareerStartXP"):Connect(refreshCareer)
-- Командные результаты пишутся на обороте открытки, рядом с портретами команды.
local postcard = Ui.new("Frame", {
	Name = "Postcard",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -24, 0, 148),
	Size = UDim2.fromOffset(342, 174),
	BackgroundColor3 = C.card,
	Parent = body,
}, { Ui.corner(4), Ui.border(1, C.surfaceLine) })
Ui.paper(postcard)
local postcardTape = Ui.art("Tape", {
	Position = UDim2.fromOffset(-12, -6),
	Size = UDim2.fromOffset(78, 26),
	Rotation = -18,
	Parent = postcard,
})
local chalet = Ui.icon("ChaletArt", {
	Position = UDim2.fromOffset(20, 6),
	Size = UDim2.fromOffset(88, 88),
	Parent = postcard,
})
local postmark = Ui.art("Postmark", {
	Position = UDim2.new(1, -100, 0, 8),
	Size = UDim2.fromOffset(84, 84),
	Rotation = 9,
	Parent = postcard,
})
for i = 1, 2 do
	Ui.new("Frame", {
		Position = UDim2.fromOffset(18, 89 + 34 * i),
		Size = UDim2.new(1, -36, 0, 1),
		BorderSizePixel = 0,
		BackgroundColor3 = C.paperLine,
		Parent = postcard,
	})
end
local earnings = Ui.label({
	Name = "CashBreakdown",
	FontFace = Ui.Font.medium,
	AnchorPoint = Vector2.new(1, 0),
	Text = "",
	TextScaled = true,
	TextColor3 = C.blueDark,
	TextXAlignment = Enum.TextXAlignment.Right,
	Parent = body,
}, { Ui.new("UITextSizeConstraint", { MaxTextSize = 22, MinTextSize = 11 }) })

-- Одна строка из трёх итогов. Перегородки и заголовки видны и во время подсчёта.
local totals = Ui.new("Frame", { Name = "Totals", BackgroundTransparency = 1, Parent = body })
Ui.new("Frame", {
	Position = UDim2.fromScale(0, 1),
	Size = UDim2.new(1, 0, 0, 1),
	BackgroundColor3 = C.paperLine,
	BorderSizePixel = 0,
	Parent = totals,
})
local results = {}
for i, spec in ipairs({
	{ id = "Snow", icon = "Snow", attribute = "SnowCut", label = "MatchEnd.SnowLabel" },
	{ id = "Cash", icon = "Cash", attribute = "MatchCashEarned", label = "MatchEnd.CashLabel" },
	{ id = "Crystals", icon = "Gem", attribute = "MatchCrystals", label = "MatchEnd.CrystalsLabel" },
}) do
	local card = Ui.new("Frame", {
		Name = spec.id,
		Position = UDim2.fromScale((i - 1) / 3, 0),
		Size = UDim2.fromScale(1 / 3, 1),
		BackgroundTransparency = 1,
		Parent = totals,
	})
	if i > 1 then
		Ui.new("Frame", {
			Position = UDim2.fromOffset(0, 16),
			Size = UDim2.new(0, 1, 1, -32),
			BorderSizePixel = 0,
			BackgroundColor3 = C.surfaceLine,
			Parent = card,
		})
	end
	local art = Ui.icon(spec.icon .. "Art", {
		Name = "Art",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(60, 60),
		Position = UDim2.new(0, 44, 0.5, 0),
		ImageColor3 = C.white,
		Parent = card,
	})
	local caption = Ui.label({
		Name = "Caption",
		Position = UDim2.new(0, 82, 0.5, -33),
		Size = UDim2.new(1, -94, 0, 24),
		Text = L(spec.label),
		TextScaled = true,
		FontFace = Ui.Font.medium,
		TextColor3 = C.inkSoft,
		Parent = card,
	}, { Ui.new("UITextSizeConstraint", { MaxTextSize = 20, MinTextSize = 13 }) })
	local amount = Ui.label({
		Name = "Value",
		Position = UDim2.new(0, 82, 0.5, -10),
		Size = UDim2.new(1, -94, 0, 48),
		Text = "0",
		TextScaled = true,
		FontFace = Ui.Font.numbers,
		TextColor3 = if i == 3 then C.goldDark else C.ink,
		Parent = card,
	}, { Ui.new("UITextSizeConstraint", { MaxTextSize = 42, MinTextSize = 20 }) })
	local detail = Ui.label({
		Name = "Detail",
		Text = "",
		TextScaled = true,
		FontFace = Ui.Font.medium,
		TextColor3 = if i == 3 then C.greenDark else C.inkSoft,
		Parent = card,
	}, { Ui.new("UITextSizeConstraint", { MaxTextSize = 17, MinTextSize = 10 }) })
	local row = {
		detail = detail,
		attribute = spec.attribute,
		art = art,
		caption = caption,
		iconScale = Ui.new("UIScale", { Parent = art }),
		amount = amount,
		shown = 0,
	}
	function row.format(n)
		row.shown = n
		return (if i == 3 then "+" else "") .. Ui.number(n)
	end
	results[i] = row
end

local teamHeading = Ui.label({
	Name = "TeamHeading",
	Text = "",
	TextScaled = true,
	TextColor3 = C.ink,
	Parent = body,
}, { Ui.new("UITextSizeConstraint", { MaxTextSize = 24, MinTextSize = 14 }) })
local teamSnow = Ui.label({
	Name = "TeamSnow",
	FontFace = Ui.Font.medium,
	AnchorPoint = Vector2.new(1, 0),
	Text = "",
	TextScaled = true,
	TextColor3 = C.blueDark,
	TextXAlignment = Enum.TextXAlignment.Right,
	Parent = body,
}, { Ui.new("UITextSizeConstraint", { MaxTextSize = 22, MinTextSize = 14 }) })
-- В низком окне команда в один ряд, на остальных экранах до двух колонок.
local teamList = Ui.new("Frame", { Name = "Team", BackgroundTransparency = 1, Parent = body })
local teamGrid = Ui.new("UIGridLayout", {
	FillDirection = Enum.FillDirection.Horizontal,
	SortOrder = Enum.SortOrder.LayoutOrder,
	CellPadding = UDim2.fromOffset(10, 10),
	Parent = teamList,
})
local hint = Ui.label({
	Name = "DecisionHint",
	TextScaled = true,
	Text = "",
	TextSize = 18,
	FontFace = Ui.Font.medium,
	TextColor3 = C.inkSoft,
	TextXAlignment = Enum.TextXAlignment.Center,
	TextWrapped = true,
	Parent = body,
})
Ui.new("UITextSizeConstraint", { MinTextSize = 12, MaxTextSize = 19, Parent = hint })
local countdownBar, setCountdown = Ui.bar({ Name = "CountdownBar", BackgroundColor3 = C.paperLine, Parent = body })
local againButton = Ui.button({
	Name = "PlayAgain",
	Kind = "primary",
	Icon = "Play",
	IconSize = 28,
	Text = L("MatchEnd.PlayAgain"),
	TextSize = 24,
	Size = UDim2.fromOffset(400, 72),
	Parent = body,
})
local lobbyButton = Ui.button({
	Name = "ToLobby",
	Kind = "secondary",
	Icon = "Leave",
	IconSize = 28,
	Text = L("MatchEnd.LeaveToLobby"),
	TextSize = 24,
	Size = UDim2.fromOffset(400, 72),
	Parent = body,
})
local againText = againButton:FindFirstChild("Text") :: TextLabel
local lobbyText = lobbyButton:FindFirstChild("Text") :: TextLabel
window.setDefaultSelection(againButton)

-- Крестик и ButtonB сворачивают итоги; выбор и серверный таймер продолжаются. Всегда можно вернуться.
local reopenGui = Ui.new("ScreenGui", {
	Name = "MatchEndReopen",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 29,
	Enabled = false,
	Parent = playerGui,
})
local reopen = Ui.button({
	Name = "Results",
	Kind = "reward",
	Icon = "Star",
	IconSize = 28,
	Text = L("MatchEnd.Reopen"),
	TextSize = 22,
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -24),
	Size = UDim2.fromOffset(300, 60),
	Parent = reopenGui,
})
Ui.autoScale(reopen, 0.75, 1.2)
reopen.Modal = true
local reopenText = reopen:FindFirstChild("Text") :: TextLabel

local roster = {}
local compact, portrait = false, false
-- Та же нашивка, что в карьере. Порог определяет Career, звёзды различимы даже без цвета ободка.
local finishesColors = { C.woodLight, C.ice, C.gold }
local function finishPatch(parent)
	local ring = Ui.new("Frame", {
		Name = "FinishPatch",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, -3),
		Visible = false,
		Parent = parent,
	}, { Ui.corner("full"), Ui.border(1) })
	local face = Ui.new("Frame", {
		Position = UDim2.fromOffset(3, 3),
		Size = UDim2.new(1, -6, 1, -6),
		BackgroundColor3 = C.night,
		Parent = ring,
	}, { Ui.corner("full"), Ui.border(1) })
	local symbol = Ui.icon("MapArt", {
		Position = UDim2.fromScale(0.09, 0.06),
		Size = UDim2.fromScale(0.82, 0.82),
		Parent = face,
	})
	local stars = {}
	for i = 1, #finishesColors do
		stars[i] = Ui.icon("Star", {
			Name = "Tier" .. i,
			ImageColor3 = C.goldDark,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromScale(0.4, 0.4),
			Parent = ring,
		})
	end
	return function(p, large)
		local profile = workspace:GetAttribute("MatchState") == "finished" and Career.read(p)
		local tier = 0
		if profile then
			for _, badge in Career.view(profile, workspace:GetServerTimeNow()).badges do
				if badge.id == (if shortOrder() then "Departure" else "Finishes") then
					tier = badge.tier
					break
				end
			end
		end
		Ui.setIcon(symbol, if shortOrder() then "ClockArt" else "MapArt")
		ring.Visible = tier > 0
		if not ring.Visible then
			return 8
		end
		local size = if large then 64 elseif compact then 30 else 38
		ring.Position = UDim2.new(1, if large then -28 else -10, 0.5, if large then -6 else -12)
		ring.Size = UDim2.fromOffset(size, size)
		ring.BackgroundColor3 = finishesColors[tier]
		for i, star in stars do
			local offset = i - (tier + 1) / 2
			star.Visible = i <= tier
			star.Position = UDim2.fromScale(0.5 + offset * 0.36, 1 - math.abs(offset) * 0.1)
		end
		return size + (if large then 35 else 17)
	end
end

local function layoutPlayers()
	local list = Players:GetPlayers()
	table.sort(list, function(a, b)
		if (a == player) ~= (b == player) then
			return a == player
		end
		return a.UserId < b.UserId
	end)
	local count = math.max(1, #list)
	local horizontal = compact and not portrait
	local columns = if horizontal then count elseif count <= 2 then 1 else 2
	teamGrid.FillDirectionMaxCells = columns
	-- В одиночном матче карточка заполняет всю полосу, у четверых две строки.
	local large = not horizontal and count == 1
	local portraits = not compact or count <= 2
	local cardHeight = if large then 132 elseif compact then 60 else 68
	teamGrid.CellSize = if horizontal and count == 1
		then UDim2.fromOffset(420, cardHeight)
		else UDim2.new(1 / columns, -10 * (columns - 1) / columns, 0, cardHeight)
	teamGrid.HorizontalAlignment = if compact then Enum.HorizontalAlignment.Center else Enum.HorizontalAlignment.Left
	teamGrid.VerticalAlignment = Enum.VerticalAlignment.Center
	for i, p in ipairs(list) do
		local entry = roster[p]
		if entry then
			entry.card.LayoutOrder = i
			if portraits and not entry.requested and workspace:GetAttribute("MatchState") == "finished" then
				entry.requested = true
				task.spawn(function()
					local ok, url, ready = pcall(
						Players.GetUserThumbnailAsync,
						Players,
						p.UserId,
						Enum.ThumbnailType.HeadShot,
						Enum.ThumbnailSize.Size150x150
					)
					if ok and ready and roster[p] == entry then
						entry.avatar.Image = url
						layoutPlayers()
					end
				end)
			end
			entry.avatar.Visible = portraits and entry.avatar.Image ~= ""
			local size = if large then 110 elseif compact then 34 else 42
			local pad = if large then 14 else 5
			local offset = if large then 0 else -9
			entry.avatar.Position = UDim2.new(0, pad, 0.5, offset)
			entry.avatar.Size = UDim2.fromOffset(size, size)
			entry.tape.Visible = large
			entry.icon.BackgroundTransparency = if entry.avatar.Visible then 0 else 1
			local right = entry.patch(p, large)
			local iconSize = if large then 36 elseif entry.avatar.Visible then 22 else 28
			entry.icon.Size = UDim2.fromOffset(iconSize, iconSize)
			entry.icon.Position = if entry.avatar.Visible
				then UDim2.new(0, pad + size - iconSize + 2, 0.5, offset + (size - iconSize) / 2)
				else UDim2.new(0, 8, 0.5, offset)
			local left = if entry.avatar.Visible then pad + size + (if large then 20 else 9) else iconSize + 15
			entry.name.TextSize = if large then 28 else 18
			entry.name.Position = UDim2.new(0, left, 0.5, if large then -46 else -29)
			entry.status.Position = UDim2.new(0, left, 0.5, if large then -11 else -9)
			entry.name.Size = UDim2.new(1, -left - right, 0, if large then 34 else 20)
			entry.status.Size = UDim2.new(1, -left - right, 0, if large then 26 else 18)
			entry.statusLimit.MaxTextSize = if large then 23 else 17
			-- У четверых на телефоне отдаём нижнюю строку целиком под вклад.
			entry.work.TextXAlignment = if large then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
			entry.work.Position = if large then UDim2.new(0, left, 0.5, 17) else UDim2.new(0, 5, 1, -20)
			entry.work.Size = if large then UDim2.new(1, -left - right, 0, 26) else UDim2.new(1, -10, 0, 18)
		end
	end
end

-- Вертикальная открытка: суммы под рисунками, команды в две строки,
-- обе кнопки в зоне большого пальца. Все решения доступны без прокрутки.
local function layoutPortrait()
	Ui.headerHeight(window.root, 116)
	header.Valley.Size = UDim2.fromOffset(396, 116)
	header.Valley.Position = UDim2.fromScale(1, 0)
	medal.Position = UDim2.new(0, 12, 0.5, 0)
	medal.Size = UDim2.fromOffset(82, 82)
	header.Title.Position = UDim2.fromOffset(104, 5)
	header.Title.Size = UDim2.fromOffset(242, 52)
	timer.Position = UDim2.new(0.5, 54, 0, 80)
	resultsHeading.Position = UDim2.fromOffset(16, 7)
	resultsHeading.Size = UDim2.new(1, -32, 0, 30)
	totals.Position = UDim2.fromOffset(12, 40)
	totals.Size = UDim2.new(1, -24, 0, 132)
	for _, row in results do
		row.art.Size = UDim2.fromOffset(58, 58)
		row.art.Position = UDim2.new(0.5, 0, 0, 28)
		row.amount.Position = UDim2.fromOffset(4, 56)
		row.amount.Size = UDim2.new(1, -8, 0, 36)
		row.caption.Position = UDim2.fromOffset(4, 91)
		row.caption.Size = UDim2.new(1, -8, 0, 19)
		row.detail.Position = UDim2.fromOffset(4, 110)
		row.detail.Size = UDim2.new(1, -8, 0, 18)
	end
	for i, stat in { earnings, teamSnow } do
		stat.Parent = body
		stat.Position = UDim2.new(1, -16, 0, 178 + (i - 1) * 28)
		stat.Size = UDim2.new(1, -32, 0, 28)
		stat.TextXAlignment = Enum.TextXAlignment.Center
	end
	teamHeading.Position = UDim2.fromOffset(16, 240)
	teamHeading.Size = UDim2.new(1, -32, 0, 28)
	teamList.Position = UDim2.fromOffset(16, 274)
	teamList.Size = UDim2.new(1, -32, 0, 132)
	hint.Position = UDim2.fromOffset(16, 410)
	hint.Size = UDim2.new(1, -32, 0, 46)
	hint.TextSize = 18
	countdownBar.Position = UDim2.fromOffset(16, 460)
	countdownBar.Size = UDim2.new(1, -32, 0, 6)
	againButton.Position = UDim2.new(0, 16, 1, -154)
	lobbyButton.Position = UDim2.new(0, 16, 1, -80)
	againButton.Size = UDim2.new(1, -32, 0, 64)
	lobbyButton.Size = againButton.Size
	againText.TextSize = 23
	lobbyText.TextSize = 23
end

applyLayout = function(layout)
	compact = layout ~= "normal"
	portrait = layout == "portrait"
	local alignment = if portrait then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left
	resultsHeading.TextXAlignment = alignment
	teamHeading.TextXAlignment = alignment
	for _, row in results do
		row.amount.TextXAlignment = alignment
		row.caption.TextXAlignment = alignment
		row.detail.TextXAlignment = alignment
	end
	postcard.Visible = not compact
	resultsHeading.Parent = if compact then body else header
	resultsHeading.TextColor3 = if compact then C.ink else C.text
	if portrait then
		layoutPortrait()
		layoutPlayers()
		return
	end
	timer.Position = UDim2.new(1, -78, 0.5, 0)
	local margin = if compact then 16 else 24
	Ui.headerHeight(window.root, if compact then 68 else 136)
	-- У телефона системные кнопки слева поверх гор. Название и таймер правее них.
	header.Valley.Size = if compact then UDim2.fromOffset(236, 68) else UDim2.fromOffset(460, 136)
	header.Valley.Position = if compact then UDim2.fromOffset(236, 0) else UDim2.new(1, -82, 0, 0)
	medal.Position = UDim2.new(0, if compact then 188 else 14, 0.5, 0)
	medal.Size = if compact then UDim2.fromOffset(56, 56) else UDim2.fromOffset(108, 108)
	header.Title.Position = if compact then UDim2.fromOffset(254, 0) else UDim2.fromOffset(134, 30)
	header.Title.Size = if compact then UDim2.new(1, -450, 1, -2) else UDim2.fromOffset(302, 42)
	resultsHeading.Position = if compact then UDim2.fromOffset(margin, 5) else UDim2.fromOffset(134, 76)
	resultsHeading.Size = if compact then UDim2.new(0.45, -margin - 8, 0, 28) else UDim2.fromOffset(300, 28)
	for i, stat in { earnings, teamSnow } do
		stat.Parent = if compact then body else postcard
		stat.Position = if compact
			then UDim2.new(1, -margin, 0, if i == 1 then 5 else 124)
			else UDim2.new(1, -18, 0, 58 + 34 * i)
		stat.Size = if compact
			then UDim2.new(if i == 1 then 0.55 else 0.44, -margin - 8, 0, 28)
			else UDim2.new(1, -36, 0, 28)
		stat.TextXAlignment = if compact then Enum.TextXAlignment.Right else Enum.TextXAlignment.Left
	end
	totals.Position = UDim2.fromOffset(margin, if compact then 34 else 0)
	totals.Size = UDim2.new(1, -2 * margin, 0, if compact then 84 else 124)
	for _, row in results do
		local left = if compact then 78 else 103
		row.art.Size = if compact then UDim2.fromOffset(60, 60) else UDim2.fromOffset(88, 88)
		row.art.Position = UDim2.new(0, if compact then 40 else 50, 0.5, 0)
		local half = if compact then 18 else 22
		local line = if compact then 20 else 24
		row.caption.Position = UDim2.new(0, left, 0.5, -half - line)
		row.caption.Size = UDim2.new(1, -left - 8, 0, line)
		row.amount.Position = UDim2.new(0, left, 0.5, -half)
		row.amount.Size = UDim2.new(1, -left - 8, 0, half * 2)
		row.detail.Position = UDim2.new(0, left, 0.5, half)
		row.detail.Size = row.caption.Size
	end
	teamHeading.Position = UDim2.fromOffset(margin, if compact then 124 else 142)
	teamHeading.Size = if compact then UDim2.new(0.56, -margin - 8, 0, 28) else UDim2.fromOffset(456, 28)
	teamList.Position = UDim2.fromOffset(margin, if compact then 156 else 178)
	teamList.Size = if compact then UDim2.new(1, -2 * margin, 0, 60) else UDim2.fromOffset(458, 146)
	hint.Position = UDim2.fromOffset(margin, if compact then 224 else 338)
	hint.Size = UDim2.new(1, -2 * margin, 0, if compact then 26 else 30)
	hint.TextSize = if compact then 18 else 20
	countdownBar.Position = UDim2.new(0, margin, 1, if compact then -98 else -116)
	countdownBar.Size = UDim2.new(1, -2 * margin, 0, if compact then 4 else 6)
	local buttonH = if compact then 66 else 72
	againButton.Position = UDim2.new(0, margin, 1, -margin - buttonH)
	lobbyButton.Position = UDim2.new(0.5, 8, 1, -margin - buttonH)
	againButton.Size = UDim2.new(0.5, -margin - 8, 0, buttonH)
	lobbyButton.Size = againButton.Size
	againText.TextSize = if compact then 22 else 24
	lobbyText.TextSize = if compact then 22 else 24
	layoutPlayers()
end

local function valueFor(row)
	local amount = tonumber(player:GetAttribute(row.attribute)) or 0
	-- Продажи (включая люки и рюкзак на финише) и находки уже в MatchCashEarned.
	-- Задачи начисляются отдельно. Покупки Cash за Robux в заработок не входят.
	if row.attribute == "MatchCashEarned" then
		amount += player:GetAttribute("TaskCash") or 0
	end
	return math.max(0, math.floor(amount))
end

-- Последняя сдача, продажа остатка и награды могут прийти в разном порядке.
local function refreshBreakdown()
	if workspace:GetAttribute("MatchState") ~= "finished" then
		return
	end
	local total = (player:GetAttribute("SnowSold") or 0) + (player:GetAttribute("MatchEndSold") or 0)
	local finds = player:GetAttribute("FindCash") or 0
	local snow = math.max(0, (player:GetAttribute("MatchCashEarned") or 0) - finds)
	results[1].detail.Text = L("MatchEnd.Delivered", { n = Ui.number(total) })
	results[2].detail.Text = L("MatchEnd.Reset")
	results[3].detail.Text = L("MatchEnd.Keep")
	earnings.Text = L("MatchEnd.CashBreakdown", {
		snow = Ui.number(snow),
		finds = Ui.number(finds),
		tasks = Ui.number(player:GetAttribute("TaskCash") or 0),
	})
end
local animationToken = 0
local presented = false
local function settleResults()
	animationToken += 1
	for _, row in ipairs(results) do
		row.amount.Visible = true
		Ui.Motion.tween(row.iconScale, 0, { Scale = 1 })
		row.target = valueFor(row)
		Ui.Motion.countUp(row.amount, row.target, row.target, 0, row.format)
	end
end
local function presentResults()
	animationToken += 1
	local token = animationToken
	for _, row in ipairs(results) do
		row.amount.Visible = false
		row.amount.Text = row.format(0)
	end
	if Ui.Motion.reduced() then
		settleResults()
		return
	end
	for i, row in ipairs(results) do
		task.delay((i - 1) * 0.15, function()
			if token ~= animationToken or not window.isOpen() then
				return
			end
			row.amount.Visible = true
			Ui.Motion.pop(row.iconScale)
			row.target = valueFor(row)
			Ui.Motion.countUp(row.amount, 0, row.target, 0.45, row.format)
			if i == 3 and row.target > 0 then
				Ui.Sound.play("reward")
			end
		end)
	end
end
local function refreshResults()
	for _, row in ipairs(results) do
		local value = valueFor(row)
		if value ~= row.target then
			row.target = value
			if row.amount.Visible then
				Ui.Motion.countUp(row.amount, row.shown, value, if window.isOpen() then 0.4 else 0, row.format)
			end
		end
	end
end

local countdownMax = 0
local function canChoose()
	local t = workspace:GetAttribute("ReturnCountdown")
	return workspace:GetAttribute("MatchState") == "finished"
		and type(t) == "number"
		and t > 0
		and player:GetAttribute("EndChoice") ~= "lobby"
		and player:GetAttribute("MatchSaveStatus") == nil
end

-- Ближайшее постоянное улучшение по ценам лобби, с учётом уже накопленных кристаллов.
local function nextGoal()
	local order = workspace:GetAttribute("HouseOrder")
	local focus = player:GetAttribute("CareerFocus")
	local profile = Career.read(player)
	if focus and not Career.fitsOrder(focus, order) then
		return L("Career.ChangeOrder", { order = L(if order == "Full" then "Order.Departure" else "Order.Full") })
	end
	local personal = Career.personalGoal(player, order)
	if personal and (focus or order == "Departure" or (profile and Career.clueDue(profile))) then
		return L("Career.NextTrip", { goal = personal })
	end
	local balance = player:GetAttribute("Crystals")
	local best, cost
	for _, stat in Crystals.Stats do
		local level = Crystals.cleanLevel(stat, player:GetAttribute("Stat_" .. stat.Id))
		local price = Crystals.priceOf(stat, level)
		if price and (not cost or price < cost) then
			best, cost = stat.Id, price
		end
	end
	if personal and (not best or type(balance) ~= "number" or balance < cost) then
		return L("Career.NextTrip", { goal = personal })
	end
	if best and type(balance) == "number" then
		return L(if balance >= cost then "MatchEnd.BuyGoal" else "MatchEnd.SaveGoal", {
			name = L("Stat." .. best .. ".Name"),
			n = Ui.number(if balance >= cost then cost else cost - balance),
		})
	end
	return L(
		if order == "Full"
				and profile
				and profile.Finishes > 0
			then "MatchEnd.ShortcutHint"
			else "MatchEnd.DecisionHint"
	)
end

local function refreshDecisions()
	local t = workspace:GetAttribute("ReturnCountdown")
	local choosing = canChoose()
	local saving = player:GetAttribute("MatchSaveStatus")
	local failed = saving == "Failed"
	local again = player:GetAttribute("EndChoice") == "again"
	local final = workspace:GetAttribute("FinalReplayVotes")
	local votes, total = CrewFeedback.tally(
		workspace:GetAttribute("PlayAgainVotes") or 0,
		workspace:GetAttribute("PlayAgainTotal") or 0,
		workspace:GetAttribute("ReplayOfferedTotal"),
		final
	)
	local focus = player:GetAttribute("CareerFocus")
	local otherOrder = focus ~= nil and not Career.fitsOrder(focus, workspace:GetAttribute("HouseOrder"))
	local crewHint = CrewFeedback.hint(again, votes, total, otherOrder)
	teamHeading.Text = if total > 1
		then L(if final ~= nil then "MatchEnd.FinalVotes" else "MatchEnd.Team", { n = votes, m = total })
		else L("MatchEnd.TeamHeading")
	local cleared = workspace:GetAttribute("TeamSnow")
	local assisted = workspace:GetAttribute("TeamAssisted") or 0
	teamSnow.Text = if cleared ~= nil
		then L(if assisted > 0 then "MatchEnd.TeamWork" else "MatchEnd.TeamSnow", {
			n = Ui.number(cleared),
			help = Ui.number(assisted),
		})
		else ""
	for p, entry in pairs(roster) do
		local choice = p:GetAttribute("EndChoice")
		local save = p:GetAttribute("MatchSaveStatus")
		local status, icon = CrewFeedback.decision(choice, save)
		local replay = choice == "again" and (save == nil or save == "Saved")
		entry.card.BackgroundColor3 = if save == "Failed"
			then C.redLight
			elseif replay then C.greenLight
			elseif choice == "lobby" then C.paperShade
			else C.card
		Ui.setIcon(entry.icon, icon)
		-- Помощь с кучами может относиться к тому же снегу. Она не прибавляется к срезу.
		local cut = p:GetAttribute("SnowCut") or 0
		local helped = p:GetAttribute("MatchAssisted") or 0
		entry.status.Text = L(status)
		entry.work.Text = L(if helped > 0 then "MatchEnd.Mixed" else "MatchEnd.Cut", {
			n = Ui.number(cut),
			help = Ui.number(helped),
		})
		entry.status.TextColor3 = if save == "Failed" then C.redDark elseif replay then C.greenDark else C.inkSoft
		entry.icon.ImageColor3 = entry.status.TextColor3
	end
	Ui.setKind(
		againButton,
		if failed then "primary" elseif not choosing then "disabled" elseif again then "reward" else "primary"
	)
	Ui.setKind(lobbyButton, if choosing then "secondary" else "disabled")
	againText.Text = L(
		if failed
			then "MatchEnd.RetrySave"
			elseif again and choosing then "MatchEnd.Cancel"
			elseif shortOrder() then "Order.Again"
			else "MatchEnd.PlayAgain"
	)
	Ui.setIcon(againButton.Icon, if failed then "Clock" elseif again and choosing then "Check" else "Play")
	hint.Text = if failed
		then L(if again then "MatchEnd.RetryAgainHint" else "MatchEnd.RetryLobbyHint")
		elseif saving == "Saving" then L("MatchEnd.Saving")
		elseif choosing and crewHint then L(crewHint)
		elseif choosing and not again then nextGoal()
		elseif choosing then L("MatchEnd.ChoiceAgain")
		elseif again then L("MatchEnd.Teleporting")
		else L("MatchEnd.Returning")
	hint.TextColor3 = if again and not saving then C.greenDark else C.inkSoft
	local timed = choosing
	timerText.Text = if timed then L("MatchEnd.Time", { n = t }) else "…"
	Ui.setIcon(timerIcon, if timed then "ClockArt" elseif again then "Play" else "Leave")
	timerIcon.ImageColor3 = if timed then C.white else C.textSoft
	countdownBar.Visible = timed
	if timed then
		countdownMax = math.max(countdownMax, t)
		setCountdown(t / math.max(countdownMax, 1), if t <= 5 then C.gold else C.blue)
	end
	reopenText.Text = if timed and presented
		then L("MatchEnd.ReopenTime", { n = t })
		elseif not presented and shortOrder() then L("Order.Results")
		else L("MatchEnd.Reopen")
end

local function contributionChanged()
	if workspace:GetAttribute("MatchState") == "finished" then
		refreshDecisions()
	end
end

local function addPlayer(p)
	if roster[p] then
		return
	end
	local card = Ui.new(
		"Frame",
		{ Name = "Player_" .. p.UserId, BackgroundTransparency = 0.25, BackgroundColor3 = C.card, Parent = teamList },
		{ Ui.corner(6) }
	)
	local avatar = Ui.new("ImageLabel", {
		Name = "Avatar",
		AnchorPoint = Vector2.new(0, 0.5),
		Image = "",
		BackgroundColor3 = C.paper,
		Parent = card,
	}, { Ui.corner(3), Ui.border(2, C.card) })
	local tape = Ui.art("Tape", {
		Position = UDim2.new(0.5, -34, 0, -10),
		Size = UDim2.fromOffset(68, 22),
		Rotation = -5,
		Parent = avatar,
	})
	local icon =
		Ui.icon("Clock", { Name = "Choice", AnchorPoint = Vector2.new(0, 0.5), ImageColor3 = C.inkSoft, Parent = card })
	icon.BackgroundColor3 = C.card
	Ui.corner("full").Parent = icon
	local name = Ui.label({
		Name = "PlayerName",
		Text = if p == player then L("MatchEnd.You") else p.DisplayName,
		TextSize = 18,
		TextColor3 = if p == player then C.blueDark else C.ink,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = card,
	})
	local statusLimit = Ui.new("UITextSizeConstraint", { MaxTextSize = 18, MinTextSize = 12 })
	local status = Ui.label({
		Name = "Decision",
		Text = "",
		TextScaled = true,
		FontFace = Ui.Font.medium,
		TextColor3 = C.inkSoft,
		Parent = card,
	}, { statusLimit })
	local work = Ui.label({
		Name = "Contribution",
		Text = "",
		TextScaled = true,
		FontFace = Ui.Font.medium,
		TextColor3 = C.inkSoft,
		Parent = card,
	}, { Ui.new("UITextSizeConstraint", { MaxTextSize = 18, MinTextSize = 10 }) })
	roster[p] = {
		work = work,
		statusLimit = statusLimit,
		tape = tape,
		card = card,
		avatar = avatar,
		icon = icon,
		name = name,
		status = status,
		patch = finishPatch(card),
		careerConnection = p:GetAttributeChangedSignal("Career"):Connect(function()
			-- Снимок с последним финишем может прийти уже после открытия итогов.
			if window.isOpen() then
				refreshDecisions()
				layoutPlayers()
			end
		end),
		cutConnection = p:GetAttributeChangedSignal("SnowCut"):Connect(contributionChanged),
		helpConnection = p:GetAttributeChangedSignal("MatchAssisted"):Connect(contributionChanged),
		saveConnection = p:GetAttributeChangedSignal("MatchSaveStatus"):Connect(contributionChanged),
		connection = p:GetAttributeChangedSignal("EndChoice"):Connect(refreshDecisions),
	}
	layoutPlayers()
	refreshDecisions()
end
Players.PlayerAdded:Connect(addPlayer)
Players.PlayerRemoving:Connect(function(p)
	local entry = roster[p]
	if entry then
		entry.connection:Disconnect()
		entry.careerConnection:Disconnect()
		entry.cutConnection:Disconnect()
		entry.helpConnection:Disconnect()
		entry.saveConnection:Disconnect()
		entry.card:Destroy()
		roster[p] = nil
	end
	-- PlayerRemoving ещё включает уходящего в GetPlayers(); пересчитываем ширины после удаления.
	task.defer(function()
		layoutPlayers()
	end)
end)
for _, p in ipairs(Players:GetPlayers()) do
	addPlayer(p)
end

-- Задержка перед итогами и само окно используют один флаг.
-- GameHud учитывает его вместе с открытыми окнами, включая магазин.
local function setResultsOpen(open)
	local hud = playerGui:FindFirstChild("GameHud")
	if hud then
		hud:SetAttribute("ResultsOpen", open)
	end
end
local function showReopen()
	reopenGui.Enabled = true
	if UserInputService.GamepadEnabled then
		GuiService.SelectedObject = reopen
	end
end
onOpen = function()
	header.Title.Text = L(if shortOrder() then "Order.Title" else "MatchEnd.Title")
	refreshCareer()
	layoutPlayers()
	reopenGui.Enabled = false
	refreshBreakdown()
	setResultsOpen(true)
	if presented then
		settleResults()
	else
		presented = true
		if postcard.Visible then
			local zone = workspace.SnowYard:FindFirstChild("Backyard")
			local photo = require(ReplicatedStorage.SnowGame:WaitForChild("ShiftPhoto"))
			local ready = if shortOrder()
				then photo.departure(postcard)
				else zone and photo.rink(postcard, zone:GetAttribute("RinkShotAt") ~= nil)
			if ready then
				chalet.Visible = false
				postcardTape.ZIndex = 2
				postmark.ZIndex = 2
			end
			Ui.Motion.stamp(postmark)
		end
		presentResults()
	end
	refreshDecisions()
end
onClose = function()
	settleResults()
	setResultsOpen(false)
	if workspace:GetAttribute("MatchState") == "finished" then
		showReopen()
	end
end
reopen.Activated:Connect(function()
	if workspace:GetAttribute("MatchState") == "finished" then
		window.open()
	end
end)
againButton.Activated:Connect(function()
	if player:GetAttribute("MatchSaveStatus") == "Failed" then
		MatchAction:FireServer("retry")
	elseif canChoose() then
		MatchAction:FireServer(if player:GetAttribute("EndChoice") == "again" then "cancel" else "again")
	end
end)
lobbyButton.Activated:Connect(function()
	if canChoose() then
		MatchAction:FireServer("lobby")
	end
end)

-- Камера наблюдает за выездом со двора. Кнопка итогов пропускает сцену.
-- Не трогаем чужую камеру, VR и режим уменьшенного движения.
local function watchDeparture(untilTime)
	local camera = workspace.CurrentCamera
	local drive = workspace.SnowYard:FindFirstChild("Driveway")
	local start = drive and drive:GetAttribute("DepartureAt")
	local block = workspace:FindFirstChild("Blockout")
	local props = block and block:FindFirstChild("Props")
	local car = props and props:FindFirstChild("Car")
	if
		not camera
		or camera.CameraType ~= Enum.CameraType.Custom
		or not car
		or type(start) ~= "number"
		or game:GetService("VRService").VREnabled
		or Ui.Motion.reduced()
	then
		return
	end
	local path = require(ReplicatedStorage.SnowGame:WaitForChild("DrivePath"))
	local origin, focus, fov = camera.CFrame, camera.Focus, camera.FieldOfView
	local view = Vector3.new(21, 12, 16)
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = if camera.ViewportSize.X > camera.ViewportSize.Y then 47 else 64
	local render
	local function follow()
		local now = workspace:GetServerTimeNow()
		if
			presented
			or not car.Parent
			or now >= untilTime
			or workspace.CurrentCamera ~= camera
			or camera.CameraType ~= Enum.CameraType.Scriptable
			or Ui.Motion.reduced()
		then
			render:Disconnect()
			if camera.CameraType == Enum.CameraType.Scriptable and camera.Parent then
				camera.CFrame, camera.Focus, camera.FieldOfView = origin, focus, fov
				camera.CameraType = Enum.CameraType.Custom
			end
			return
		end
		local aim = path.pose(now - start + 0.16).Position + Vector3.new(0, 2.5, 0)
		camera.CFrame = CFrame.lookAt(view, aim)
		camera.Focus = CFrame.new(aim)
	end
	render = game:GetService("RunService").PreRender:Connect(follow)
	follow()
end

local wasFinished = false
local function onMatchState()
	local finished = workspace:GetAttribute("MatchState") == "finished"
	if finished and not wasFinished then
		-- Эти три атрибута реплицируются независимо. Не показываем недоступные кнопки в ожидании таймера.
		local resultsAt = workspace:GetAttribute("ResultsAt")
		local countdown = workspace:GetAttribute("ReturnCountdown")
		if type(resultsAt) ~= "number" or type(countdown) ~= "number" then
			return
		end
		wasFinished = true
		if presented then
			return
		end
		local remaining = resultsAt - workspace:GetServerTimeNow()
		if remaining <= 0 or countdown <= 0 or Ui.Motion.reduced() or player:GetAttribute("MatchSaveStatus") then
			window.open()
			return
		end
		ShopGui.close()
		setResultsOpen(true)
		showReopen()
		if shortOrder() then
			watchDeparture(resultsAt)
		end
		task.delay(remaining, function()
			-- Игрок мог сам открыть и снова закрыть итоги до конца волны.
			if wasFinished and not presented and workspace:GetAttribute("ResultsAt") == resultsAt then
				window.open()
			end
		end)
	elseif not finished and wasFinished then
		wasFinished = false
		presented = false
		countdownMax = 0
		window.close()
		setResultsOpen(false)
		reopenGui.Enabled = false
	end
end
for _, key in ipairs({ "MatchState", "ResultsAt", "ReturnCountdown" }) do
	workspace:GetAttributeChangedSignal(key):Connect(function()
		-- Даём журналу закрыться и вернуть HUD до того, как запомним его состояние.
		task.defer(onMatchState)
	end)
end
player:GetAttributeChangedSignal("MatchSaveStatus"):Connect(function()
	if workspace:GetAttribute("MatchState") == "finished" and player:GetAttribute("MatchSaveStatus") == "Failed" then
		window.open()
	end
	refreshDecisions()
end)
for _, key in ipairs({
	"ReturnCountdown",
	"PlayAgainVotes",
	"PlayAgainTotal",
	"ReplayOfferedTotal",
	"FinalReplayVotes",
	"TeamSnow",
	"TeamAssisted",
}) do
	workspace:GetAttributeChangedSignal(key):Connect(refreshDecisions)
end
for _, row in ipairs(results) do
	player:GetAttributeChangedSignal(row.attribute):Connect(refreshResults)
end
for _, key in { "SnowSold", "MatchEndSold", "MatchCashEarned", "FindCash", "TaskCash" } do
	player:GetAttributeChangedSignal(key):Connect(refreshBreakdown)
end
player:GetAttributeChangedSignal("TaskCash"):Connect(refreshResults)
player:GetAttributeChangedSignal("Crystals"):Connect(contributionChanged)
onMatchState()
