--!strict
-- Общий лист карьеры для журнала и лобби. Обе строки нашивок помещаются и в низкой раскладке.
local Players = game:GetService("Players")
local Career = require(script.Parent:WaitForChild("Career"))
local Daily = require(script.Parent:WaitForChild("Daily"))
local Ui = require(script.Parent:WaitForChild("Ui"))
local L = require(script.Parent:WaitForChild("Locale")).t
local C = Ui.Color
local CareerPanel = {}

local function text(parent: GuiObject, name: string, pos: UDim2, size: UDim2, color: Color3, cap: number): TextLabel
	return Ui.label({
		Name = name,
		Position = pos,
		Size = size,
		Text = "",
		TextColor3 = color,
		TextScaled = true,
		Parent = parent,
	}, { Ui.new("UITextSizeConstraint", { MinTextSize = Ui.TextSize.caption, MaxTextSize = cap }) })
end

local function amount(current: number, total: number): string
	return Ui.number(current) .. "/" .. Ui.number(total)
end

local function fallback(m: Career.Mission): string
	return L("Career.Goal." .. m.kind, { cut = amount(m.cut, m.cutGoal), sold = amount(m.sold, m.soldGoal) })
end

-- Уровень и задача на сегодня. Одинаковые пропорции на листе журнала и в более широком окне лобби.
local function summary(parent: Frame): (Career.View) -> ()
	local rank = Ui.new("Frame", {
		Name = "Rank",
		Size = UDim2.new(0.35, -7, 0.3, 14),
		BackgroundColor3 = C.white,
		Parent = parent,
	}, {
		Ui.corner(Ui.Radius.card),
		Ui.border(),
		Ui.new("UIGradient", { Color = ColorSequence.new(C.nightRaised, C.night), Rotation = 60 }),
	})
	Ui.icon("StarArt", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.16, 0.39),
		Size = UDim2.fromScale(0.23, 0.54),
		Parent = rank,
	})
	local level = text(rank, "Level", UDim2.fromScale(0.30, 0.08), UDim2.new(0.70, -10, 0.34, 0), C.gold, 32)
	local xp = text(rank, "XP", UDim2.fromScale(0.30, 0.44), UDim2.new(0.70, -10, 0.23, 0), C.white, 19)
	local _, setXP = Ui.bar({
		Name = "Experience",
		Position = UDim2.new(0, 16, 0.76, 0),
		Size = UDim2.new(1, -32, 0.09, 3),
		Parent = rank,
	})

	local taskCard = Ui.card({
		Name = "Today",
		Position = UDim2.new(0.35, 7, 0, 0),
		Size = UDim2.new(0.65, -7, 0.3, 14),
		Parent = parent,
	})
	local heading = text(taskCard, "Heading", UDim2.new(0, 16, 0.04, 0), UDim2.new(0.59, -22, 0.20, 0), C.blueDark, 22)
	heading.Text = L("Career.Daily")
	local reward = text(taskCard, "Reward", UDim2.new(0.59, 0, 0.04, 0), UDim2.new(0.41, -14, 0.21, 0), C.ink, 17)
	reward.TextXAlignment = Enum.TextXAlignment.Center
	reward.BackgroundTransparency = 0
	Ui.corner(Ui.Radius.tag).Parent = reward
	local action = text(taskCard, "Goal", UDim2.new(0, 16, 0.26, 0), UDim2.new(1, -32, 0.20, 0), C.ink, 22)
	local alternative = text(taskCard, "Alternative", UDim2.new(0, 16, 0.46, 0), UDim2.new(1, -32, 0.17, 0), C.ink, 18)
	alternative.FontFace = Ui.Font.bold
	local _, setDaily = Ui.bar({
		Name = "Progress",
		Position = UDim2.new(0, 16, 0.66, 0),
		Size = UDim2.new(1, -32, 0.05, 2),
		Parent = taskCard,
	})
	Ui.icon("Clock", {
		Position = UDim2.new(0, 15, 0.855, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		Size = UDim2.fromOffset(21, 21),
		Parent = taskCard,
	})
	local nextGoal = text(taskCard, "Tomorrow", UDim2.new(0, 42, 0.76, 0), UDim2.new(1, -56, 0.19, 0), C.blueDark, 18)
	nextGoal.FontFace = Ui.Font.bold

	return function(v: Career.View)
		level.Text = L("Career.Level", { n = v.level })
		xp.Text = L("Career.XP", { n = Ui.number(v.into), total = Ui.number(v.needed) })
		setXP(v.into / v.needed, C.gold)
		local today, tomorrow = v.today, v.tomorrow
		local done = today.done
		reward.Text = L(if done then "Career.Done" else "Career.Reward", { n = Career.TaskXP })
		reward.BackgroundColor3 = if done then C.greenLight else C.gold
		-- После награды оставляем только выполненный вариант.
		local basic = fallback(today)
		action.Position = UDim2.new(0, 16, if done then 0.35 else 0.26, 0)
		action.Text = if done and today.alt < today.altGoal
			then basic
			else L("Career.Goal." .. today.altKind, { n = amount(today.alt, today.altGoal) })
		alternative.Visible = not done
		alternative.Text = if done then "" else L("Career.Or", { goal = basic })
		nextGoal.Text =
			L("Career.Tomorrow", { goal = L("Career.Goal." .. tomorrow.altKind, { n = Ui.number(tomorrow.altGoal) }) })
		Ui.setCardState(taskCard, if done then "done" else "normal")
		setDaily(v.today.share, if done then C.green else C.ice)
	end
end

-- Ободок и звёзды показывают заработанную ступень, число и шкала — путь к следующей.
local medals = { C.woodLight, C.ice, C.gold }
local function badge(parent: Frame, index: number): (Career.Badge) -> ()
	local col, row = (index - 1) % 3, (index - 1) // 3
	local card = Ui.card({
		Name = "Badge" .. index,
		Position = UDim2.new(col / 3, 4 * col, row / 2, row * 6),
		Size = UDim2.new(1 / 3, -8, 0.5, -6),
		Parent = parent,
	})
	local ring = Ui.new("Frame", {
		Name = "Medal",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.17, 0.4),
		Size = UDim2.fromScale(0.25, 0.54),
		Parent = card,
	}, { Ui.corner("full"), Ui.border(2), Ui.new("UIAspectRatioConstraint", { AspectRatio = 1 }) })
	local patch = Ui.new("Frame", {
		Name = "Patch",
		Position = UDim2.fromOffset(4, 4),
		Size = UDim2.new(1, -8, 1, -8),
		BackgroundColor3 = C.white,
		Parent = ring,
	}, { Ui.corner("full"), Ui.border(1) })
	local icon = Ui.icon("Snow", { Size = UDim2.fromScale(1, 1), Parent = patch })
	local stars: { ImageLabel } = {}
	for i = 1, 3 do
		stars[i] = Ui.icon("Star", {
			Name = "Tier" .. i,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.17, (i - 2) * 18, 0.82, 0),
			Size = UDim2.fromOffset(18, 18),
			Parent = card,
		})
	end
	local title = text(card, "Title", UDim2.fromScale(0.34, 0.1), UDim2.new(0.66, -10, 0.29, 0), C.ink, 21)
	local value = text(card, "Count", UDim2.fromScale(0.34, 0.43), UDim2.new(0.66, -10, 0.235, 0), C.blueDark, 18)
	local _, setProgress = Ui.bar({
		Name = "Progress",
		Position = UDim2.fromScale(0.34, 0.76),
		Size = UDim2.new(0.66, -14, 0.045, 4),
		Parent = card,
	})
	return function(item: Career.Badge)
		local complete = item.tier == #stars
		local earned = item.tier > 0
		Ui.setCardState(card, if complete then "done" else "normal")
		Ui.setIcon(icon, item.icon)
		icon.ImageTransparency = if earned then 0 else 0.45
		ring.BackgroundColor3 = medals[item.tier] or C.surfaceLine
		patch.BackgroundColor3 = if complete then C.goldLight elseif earned then C.white else C.surface
		for i, star in stars do
			star.ImageTransparency = if i <= item.tier then 0 else 0.69
			star.ImageColor3 = if i <= item.tier then C.goldDark else C.grayDark
		end
		title.Text = L("Career.Badge." .. item.id)
		value.Text = if complete then L("Career.Max") else Ui.number(item.value) .. " / " .. Ui.number(item.goal)
		setProgress(item.share, if complete then C.green elseif earned then C.gold else C.ice)
	end
end

function CareerPanel.mount(parent: Frame): () -> ()
	local player = Players.LocalPlayer
	local loading = text(parent, "Loading", UDim2.fromScale(0, 0.45), UDim2.fromScale(1, 0.1), C.ink, 22)
	loading.Text = L("Career.Loading")
	loading.TextXAlignment = Enum.TextXAlignment.Center
	local sheet: Frame = Ui.new("Frame", {
		Name = "CareerSheet",
		Position = UDim2.fromOffset(16, 16),
		Size = UDim2.new(1, -32, 1, -32),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = parent,
	})
	local updateSummary = summary(sheet)
	local heading = text(sheet, "Badges", UDim2.new(0, 0, 0.30, 21), UDim2.new(1, 0, 0, 28), C.ink, 23)
	local grid: Frame = Ui.new("Frame", {
		Name = "Medals",
		Position = UDim2.new(0, 0, 0.30, 58),
		Size = UDim2.new(1, 0, 0.70, -58),
		BackgroundTransparency = 1,
		Parent = sheet,
	})
	local rows: { (Career.Badge) -> () } = {}
	for i = 1, 6 do
		rows[i] = badge(grid, i)
	end

	local gui = parent:FindFirstAncestorOfClass("ScreenGui") :: ScreenGui?
	local function visible(): boolean
		return parent.Visible and (not gui or gui.Enabled)
	end
	local function refresh()
		local state = Career.read(player)
		loading.Visible = state == nil
		sheet.Visible = state ~= nil
		if not state then
			return
		end
		local view = Career.view(state, workspace:GetServerTimeNow())
		updateSummary(view)
		heading.Text = L("Career.Badges", { n = view.earned, total = #view.badges * 3 })
		for i, b in view.badges do
			rows[i](b)
		end
	end
	-- Одно пробуждение в полночь UTC. Скрытые окна читают свежий снимок при открытии.
	local function rollover()
		if not parent.Parent then
			return
		end
		if visible() then
			refresh()
		end
		task.delay(Daily.secondsToMidnight(workspace:GetServerTimeNow()) + 0.1, rollover)
	end
	Career.watch(player, function()
		if visible() then
			refresh()
		end
	end)
	task.delay(Daily.secondsToMidnight(workspace:GetServerTimeNow()) + 0.1, rollover)
	refresh()
	return refresh
end

return CareerPanel
