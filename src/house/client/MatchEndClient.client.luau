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
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local C = Ui.Color
local Career = require(ReplicatedStorage.Shared:WaitForChild("Career"))

local applyLayout, onOpen, onClose
local window = Ui.window({
	Name = "MatchEndGui",
	Title = L("MatchEnd.Title"),
	Icon = "StarArt",
	Size = Vector2.new(880, 640),
	Compact = Vector2.new(880, 440),
	Narrow = Vector2.new(780, 440),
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
	Size = UDim2.fromOffset(96, 36),
	Parent = header,
})
local timerIcon = Ui.icon("Clock", {
	ImageColor3 = C.textSoft,
	Position = UDim2.fromOffset(8, 6),
	Size = UDim2.fromOffset(24, 24),
	Parent = timer,
})
local timerText = Ui.label({
	Name = "Time",
	FontFace = Ui.Font.numbers,
	Position = UDim2.fromOffset(36, 0),
	Size = UDim2.new(1, -42, 1, 0),
	Text = "",
	TextSize = 20,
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
Ui.art("Tape", {
	Position = UDim2.fromOffset(-12, -6),
	Size = UDim2.fromOffset(78, 26),
	Rotation = -18,
	Parent = postcard,
})
Ui.icon("ChaletArt", {
	Position = UDim2.fromOffset(20, 6),
	Size = UDim2.fromOffset(88, 88),
	Parent = postcard,
})
Ui.art("Postmark", {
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
local delivered = Ui.label({
	Name = "Delivered",
	FontFace = Ui.Font.medium,
	AnchorPoint = Vector2.new(1, 0),
	Text = "",
	TextScaled = true,
	TextColor3 = C.blueDark,
	TextXAlignment = Enum.TextXAlignment.Right,
	Parent = body,
}, { Ui.new("UITextSizeConstraint", { MaxTextSize = 22, MinTextSize = 14 }) })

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
	local art = Ui.icon(if spec.icon == "Snow" then "MittensArt" else spec.icon .. "Art", {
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
	results[i] = {
		attribute = spec.attribute,
		art = art,
		caption = caption,
		iconScale = Ui.new("UIScale", { Parent = art }),
		amount = amount,
		format = function(n)
			return (if i == 3 then "+" else "") .. Ui.number(n)
		end,
	}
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
-- На полной странице две колонки, в низкой раскладке вся команда в один ряд.
local teamList = Ui.new("Frame", { Name = "Team", BackgroundTransparency = 1, Parent = body })
local teamGrid = Ui.new("UIGridLayout", {
	FillDirection = Enum.FillDirection.Horizontal,
	SortOrder = Enum.SortOrder.LayoutOrder,
	CellPadding = UDim2.fromOffset(10, 10),
	Parent = teamList,
})
local hint = Ui.label({
	Name = "DecisionHint",
	Text = "",
	TextSize = 18,
	FontFace = Ui.Font.medium,
	TextColor3 = C.inkSoft,
	TextXAlignment = Enum.TextXAlignment.Center,
	TextWrapped = true,
	Parent = body,
})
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
local compact = false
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
	Ui.icon("Map", {
		Position = UDim2.fromScale(0.14, 0.10),
		Size = UDim2.fromScale(0.72, 0.72),
		ImageColor3 = C.text,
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
	return function(p)
		local profile = workspace:GetAttribute("MatchState") == "finished" and Career.read(p)
		local tier = 0
		if profile then
			for _, badge in Career.view(profile, workspace:GetServerTimeNow()).badges do
				if badge.id == "Finishes" then
					tier = badge.tier
					break
				end
			end
		end
		ring.Visible = tier > 0
		if not ring.Visible then
			return 8
		end
		local size = if compact then 30 else 38
		ring.Size = UDim2.fromOffset(size, size)
		ring.BackgroundColor3 = finishesColors[tier]
		for i, star in stars do
			local offset = i - (tier + 1) / 2
			star.Visible = i <= tier
			star.Position = UDim2.fromScale(0.5 + offset * 0.36, 1 - math.abs(offset) * 0.1)
		end
		return size + 17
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
	local columns = if compact then count elseif count <= 2 then 1 else 2
	teamGrid.FillDirectionMaxCells = columns
	teamGrid.CellSize = UDim2.new(1 / columns, -10 * (columns - 1) / columns, 0, if compact then 52 else 68)
	teamGrid.HorizontalAlignment = if compact then Enum.HorizontalAlignment.Center else Enum.HorizontalAlignment.Left
	teamGrid.VerticalAlignment = Enum.VerticalAlignment.Center
	for i, p in ipairs(list) do
		local entry = roster[p]
		if entry then
			entry.card.LayoutOrder = i
			if not compact and not entry.requested and workspace:GetAttribute("MatchState") == "finished" then
				entry.requested = true
				task.spawn(function()
					local ok, url, ready = pcall(
						Players.GetUserThumbnailAsync,
						Players,
						p.UserId,
						Enum.ThumbnailType.HeadShot,
						Enum.ThumbnailSize.Size100x100
					)
					if ok and ready and roster[p] == entry then
						entry.avatar.Image = url
						layoutPlayers()
					end
				end)
			end
			entry.avatar.Visible = not compact and entry.avatar.Image ~= ""
			entry.icon.BackgroundTransparency = if entry.avatar.Visible then 0 else 1
			local right = entry.patch(p)
			local iconSize = if compact then 28 elseif entry.avatar.Visible then 20 else 32
			entry.icon.Size = UDim2.fromOffset(iconSize, iconSize)
			entry.icon.Position = if entry.avatar.Visible then UDim2.new(0, 42, 0.5, 18) else UDim2.new(0, 8, 0.5, 0)
			local left = if entry.avatar.Visible then 68 else iconSize + 15
			entry.name.Position = UDim2.fromOffset(left, if compact then 3 else 11)
			entry.status.Position = UDim2.fromOffset(left, if compact then 26 else 38)
			entry.name.Size = UDim2.new(1, -left - right, 0, 24)
			entry.status.Size = UDim2.new(1, -left - right, 0, 22)
		end
	end
end

applyLayout = function(layout)
	compact = layout ~= "normal"
	local margin = if compact then 20 else 24
	Ui.headerHeight(window.root, if compact then 68 else 136)
	header.Valley.Size = if compact then UDim2.fromOffset(280, 68) else UDim2.fromOffset(460, 136)
	header.Valley.Position = UDim2.new(1, if compact then -181 else -82, 0, 0)
	medal.Size = if compact then UDim2.fromOffset(54, 54) else UDim2.fromOffset(108, 108)
	header.Title.Position = if compact then UDim2.fromOffset(78, 0) else UDim2.fromOffset(134, 30)
	header.Title.Size = if compact then UDim2.new(0.5, -82, 1, -4) else UDim2.fromOffset(302, 42)
	postcard.Visible = not compact
	resultsHeading.Parent = if compact then body else header
	resultsHeading.TextColor3 = if compact then C.ink else C.text
	resultsHeading.Position = if compact then UDim2.fromOffset(margin, 10) else UDim2.fromOffset(134, 76)
	resultsHeading.Size = if compact then UDim2.new(0.45, -margin - 8, 0, 28) else UDim2.fromOffset(300, 28)
	for i, stat in { delivered, teamSnow } do
		stat.Parent = if compact then body else postcard
		stat.Position = if compact
			then UDim2.new(1, -margin, 0, if i == 1 then 10 else 152)
			else UDim2.new(1, -18, 0, 58 + 34 * i)
		stat.Size = if compact
			then UDim2.new(if i == 1 then 0.55 else 0.44, -margin - 8, 0, 28)
			else UDim2.new(1, -36, 0, 28)
		stat.TextXAlignment = if compact then Enum.TextXAlignment.Right else Enum.TextXAlignment.Left
	end
	totals.Position = UDim2.fromOffset(margin, if compact then 42 else 0)
	totals.Size = UDim2.new(1, -2 * margin, 0, if compact then 96 else 124)
	for _, row in results do
		local left = if compact then 78 else 103
		row.art.Size = if compact then UDim2.fromOffset(60, 60) else UDim2.fromOffset(88, 88)
		row.art.Position = UDim2.new(0, if compact then 40 else 50, 0.5, 0)
		row.caption.Position = UDim2.new(0, left, 0.5, -35)
		row.caption.Size = UDim2.new(1, -left - 8, 0, 26)
		row.amount.Position = UDim2.new(0, left, 0.5, -9)
		row.amount.Size = UDim2.new(1, -left - 8, 0, 48)
	end
	teamHeading.Position = UDim2.fromOffset(margin, if compact then 152 else 142)
	teamHeading.Size = if compact then UDim2.new(0.56, -margin - 8, 0, 28) else UDim2.fromOffset(456, 28)
	teamList.Position = UDim2.fromOffset(margin, if compact then 180 else 178)
	teamList.Size = if compact then UDim2.new(1, -2 * margin, 0, 60) else UDim2.fromOffset(458, 146)
	hint.Position = UDim2.fromOffset(margin, if compact then 246 else 338)
	hint.Size = UDim2.new(1, -2 * margin, 0, if compact then 24 else 30)
	hint.TextSize = if compact then 16 else 18
	countdownBar.Position = UDim2.new(0, margin, 1, if compact then -98 else -116)
	countdownBar.Size = UDim2.new(1, -2 * margin, 0, if compact then 4 else 6)
	local buttonH = if compact then 60 else 72
	againButton.Position = UDim2.new(0, margin, 1, -margin - buttonH)
	lobbyButton.Position = UDim2.new(0.5, 8, 1, -margin - buttonH)
	againButton.Size = UDim2.new(0.5, -margin - 8, 0, buttonH)
	lobbyButton.Size = againButton.Size
	againText.TextSize = if compact then 22 else 24
	lobbyText.TextSize = if compact then 22 else 24
	layoutPlayers()
end

local function valueFor(row)
	return math.max(0, math.floor(tonumber(player:GetAttribute(row.attribute)) or 0))
end
-- MatchState, последняя сдача снега и продажа остатка могут прийти клиенту в разном порядке.
local function refreshDelivered()
	local total = (player:GetAttribute("SnowSold") or 0) + (player:GetAttribute("MatchEndSold") or 0)
	local helped = player:GetAttribute("MatchAssisted") or 0
	delivered.Text = L(if helped > 0 then "MatchEnd.DeliveredWithHelp" else "MatchEnd.Delivered", {
		n = Ui.number(total),
		help = Ui.number(helped),
	})
end
local function shownValue(row)
	return tonumber((string.gsub(row.amount.Text, "[^%d]", ""))) or 0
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
				Ui.Motion.countUp(row.amount, shownValue(row), value, if window.isOpen() then 0.4 else 0, row.format)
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
local function refreshDecisions()
	local t = workspace:GetAttribute("ReturnCountdown")
	local choosing = canChoose()
	local saving = player:GetAttribute("MatchSaveStatus")
	local failed = saving == "Failed"
	local again = player:GetAttribute("EndChoice") == "again"
	local votes = workspace:GetAttribute("PlayAgainVotes") or 0
	local total = workspace:GetAttribute("PlayAgainTotal") or 0
	teamHeading.Text = if total > 0 then L("MatchEnd.Team", { n = votes, m = total }) else L("MatchEnd.TeamHeading")
	local cleared = workspace:GetAttribute("TeamSnow")
	teamSnow.Text = if cleared ~= nil then L("MatchEnd.TeamSnow", { n = Ui.number(cleared) }) else ""
	for p, entry in pairs(roster) do
		local choice = p:GetAttribute("EndChoice")
		entry.card.BackgroundColor3 = if choice == "again"
			then C.greenLight
			elseif choice == "lobby" then C.paperShade
			else C.card
		Ui.setIcon(entry.icon, if choice == "again" then "Check" elseif choice == "lobby" then "Leave" else "Clock")
		entry.status.Text = L(
			if choice == "again"
				then "MatchEnd.ChoiceAgain"
				elseif choice == "lobby" then "MatchEnd.ChoiceLobby"
				else "MatchEnd.ChoicePending"
		)
		entry.status.TextColor3 = if choice == "again" then C.greenDark else C.inkSoft
		entry.icon.ImageColor3 = entry.status.TextColor3
	end
	Ui.setKind(
		againButton,
		if failed then "primary" elseif not choosing then "disabled" elseif again then "reward" else "primary"
	)
	Ui.setKind(lobbyButton, if choosing then "secondary" else "disabled")
	againText.Text = L(
		if failed then "MatchEnd.RetrySave" elseif again and choosing then "MatchEnd.Cancel" else "MatchEnd.PlayAgain"
	)
	Ui.setIcon(againButton.Icon, if failed then "Clock" elseif again and choosing then "Check" else "Play")
	hint.Text = if failed
		then L("MatchEnd.SaveFailed")
		elseif saving == "Saving" then L("MatchEnd.Saving")
		elseif choosing then L(if again then "MatchEnd.JoinedHint" else "MatchEnd.DecisionHint")
		elseif again then L("MatchEnd.Teleporting")
		else L("MatchEnd.Returning")
	hint.TextColor3 = if again and not saving then C.greenDark else C.inkSoft
	local timed = choosing
	timerText.Text = if timed then L("MatchEnd.Time", { n = t }) else "…"
	Ui.setIcon(timerIcon, if timed then "Clock" elseif again then "Play" else "Leave")
	countdownBar.Visible = timed
	if timed then
		countdownMax = math.max(countdownMax, t)
		setCountdown(t / math.max(countdownMax, 1), if t <= 5 then C.gold else C.blue)
	end
	reopenText.Text = if timed and presented then L("MatchEnd.ReopenTime", { n = t }) else L("MatchEnd.Reopen")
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
		Position = UDim2.fromOffset(6, 7),
		Size = UDim2.fromOffset(54, 54),
		Image = "",
		BackgroundTransparency = 1,
		Parent = card,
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
	local status = Ui.label({
		Name = "Decision",
		Text = "",
		TextScaled = true,
		FontFace = Ui.Font.medium,
		TextColor3 = C.inkSoft,
		Parent = card,
	}, { Ui.new("UITextSizeConstraint", { MaxTextSize = 16, MinTextSize = 12 }) })
	roster[p] = {
		card = card,
		avatar = avatar,
		icon = icon,
		name = name,
		status = status,
		patch = finishPatch(card),
		careerConnection = p:GetAttributeChangedSignal("Career"):Connect(function()
			-- Снимок с последним финишем может прийти уже после открытия итогов.
			if window.isOpen() then
				layoutPlayers()
			end
		end),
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

local hiddenHud = {}
local function hideHud()
	for _, name in ipairs({ "GameHud", "ToolTouchGui" }) do
		local gui = playerGui:FindFirstChild(name)
		if gui and gui:IsA("ScreenGui") and hiddenHud[gui] == nil then
			hiddenHud[gui] = gui.Enabled
			gui.Enabled = false
		end
	end
end
local function restoreHud()
	for gui, enabled in pairs(hiddenHud) do
		if gui.Parent then
			gui.Enabled = enabled
		end
	end
	table.clear(hiddenHud)
end
local function showReopen()
	reopenGui.Enabled = true
	if UserInputService.GamepadEnabled then
		GuiService.SelectedObject = reopen
	end
end
onOpen = function()
	refreshCareer()
	layoutPlayers()
	reopenGui.Enabled = false
	refreshDelivered()
	hideHud()
	if presented then
		settleResults()
	else
		presented = true
		presentResults()
	end
	refreshDecisions()
end
onClose = function()
	settleResults()
	restoreHud()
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
		hideHud()
		showReopen()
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
		restoreHud()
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
for _, key in ipairs({ "ReturnCountdown", "PlayAgainVotes", "PlayAgainTotal", "TeamSnow" }) do
	workspace:GetAttributeChangedSignal(key):Connect(refreshDecisions)
end
for _, row in ipairs(results) do
	player:GetAttributeChangedSignal(row.attribute):Connect(refreshResults)
end
player:GetAttributeChangedSignal("SnowSold"):Connect(refreshDelivered)
player:GetAttributeChangedSignal("MatchEndSold"):Connect(refreshDelivered)
player:GetAttributeChangedSignal("MatchAssisted"):Connect(refreshDelivered)
onMatchState()
