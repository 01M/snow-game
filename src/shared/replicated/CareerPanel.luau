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
		Ui.border(1, C.redDark),
		Ui.new("UIGradient", { Color = ColorSequence.new(C.red, C.redDark), Rotation = 55 }),
	})
	Ui.art("WaxStar", {
		Name = "RankPin",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.195, 0.40),
		Size = UDim2.fromScale(0.34, 0.68),
		Rotation = -8,
		Parent = rank,
	})
	Ui.spark(rank, UDim2.fromScale(0.09, 0.18), 15, C.goldLight)
	Ui.spark(rank, UDim2.fromScale(0.32, 0.56), 12, C.gold)
	local level = text(rank, "Level", UDim2.fromScale(0.39, 0.10), UDim2.new(0.61, -8, 0.32, 0), C.text, 31)
	local xp = text(rank, "XP", UDim2.fromScale(0.39, 0.43), UDim2.new(0.61, -8, 0.23, 0), C.goldLight, 20)
	xp.FontFace = Ui.Font.numbers
	local _, setXP = Ui.bar({
		Name = "Experience",
		Position = UDim2.new(0, 16, 0.76, 0),
		Size = UDim2.new(1, -32, 0.07, 2),
		BackgroundColor3 = C.woodDark,
		Parent = rank,
	})

	local taskCard: Frame = Ui.new("Frame", {
		BackgroundTransparency = 1,
		Name = "Today",
		Position = UDim2.new(0.35, 7, 0, 0),
		Size = UDim2.new(0.65, -7, 0.3, 14),
		Parent = parent,
	})
	local heading = text(taskCard, "Heading", UDim2.new(0, 16, 0.01, 0), UDim2.new(0.59, -22, 0.22, 0), C.greenDark, 22)
	heading.Text = L("Career.Daily")
	local reward = text(taskCard, "Reward", UDim2.new(0.62, 0, 0, 0), UDim2.new(0.38, 0, 0.23, 0), C.ink, 18)
	reward.TextXAlignment = Enum.TextXAlignment.Center
	reward.BackgroundTransparency = 0
	Ui.corner(Ui.Radius.tag).Parent = reward
	local action = text(taskCard, "Goal", UDim2.new(0, 16, 0.26, 0), UDim2.new(1, -32, 0.20, 0), C.ink, 22)
	local alternative = text(taskCard, "Alternative", UDim2.new(0, 16, 0.46, 0), UDim2.new(1, -32, 0.17, 0), C.ink, 18)
	alternative.FontFace = Ui.Font.medium
	local _, setDaily = Ui.bar({
		Name = "Progress",
		Position = UDim2.new(0, 16, 0.66, 0),
		Size = UDim2.new(1, -16, 0.04, 2),
		BackgroundColor3 = C.paperLine,
		Parent = taskCard,
	})
	Ui.icon("Clock", {
		Position = UDim2.new(0, 15, 0.855, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		Size = UDim2.fromOffset(21, 21),
		Parent = taskCard,
	})
	local nextGoal = text(taskCard, "Tomorrow", UDim2.new(0, 42, 0.76, 0), UDim2.new(1, -56, 0.19, 0), C.blueDark, 18)
	nextGoal.FontFace = Ui.Font.medium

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
		setDaily(v.today.share, if done then C.green else C.blue)
	end
end

-- Ленты отличаются и сюжетом, и цветом. Металл планки и число звёзд показывают ступень.
local medals = { C.woodLight, C.ice, C.gold }
local emblems: { [string]: string } = {
	Cut = "ToolShovelArt",
	Sold = "CashArt",
	Finishes = "ChaletArt",
	Finds = "MittensArt",
	Tasks = "JournalArt",
	Level = "VipArt",
}
local ribbons = { C.blue, C.red, C.green, C.red, C.green, C.blue }

local function badge(parent: Frame, index: number): (Career.Badge) -> ()
	local col, row = (index - 1) % 3, (index - 1) // 3
	local slot: Frame = Ui.new("Frame", {
		Name = "Badge" .. index,
		Position = UDim2.fromScale(col / 3, row / 2),
		Size = UDim2.fromScale(1 / 3, 0.5),
		BackgroundTransparency = 1,
		Parent = parent,
	})

	-- Вымпел меняется вместе с высотой витрины. Нижние звёзды остаются одного размера.
	local ribbon: Frame = Ui.new("Frame", {
		Name = "Ribbon",
		Position = UDim2.fromScale(0.055, 0.105),
		Size = UDim2.fromScale(0.285, 0.79),
		BackgroundColor3 = ribbons[index],
		Parent = slot,
	}, {
		Ui.corner(5),
		Ui.new("UIGradient", {
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, C.textSoft),
				ColorSequenceKeypoint.new(0.12, C.white),
				ColorSequenceKeypoint.new(0.78, C.white),
				ColorSequenceKeypoint.new(1, C.textSoft),
			}),
		}),
	})
	for _, x in { 0.07, 0.93 } do
		Ui.new("Frame", {
			Position = UDim2.new(x, -1, 0, 1),
			Size = UDim2.new(0, 2, 1, -4),
			BackgroundColor3 = C.goldLight,
			BackgroundTransparency = 0.45,
			BorderSizePixel = 0,
			Parent = ribbon,
		})
	end
	local pin: Frame = Ui.new("Frame", {
		Name = "Pin",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.new(1, 8, 0, 5),
		BackgroundColor3 = C.paperLine,
		Parent = ribbon,
	}, { Ui.corner(3), Ui.border(1, C.nightDeep) })

	local icon = Ui.icon("StarArt", {
		Name = "Emblem",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, -8),
		Size = UDim2.new(0.94, 0, 1, -21),
		Parent = ribbon,
	})
	local stars: { ImageLabel } = {}
	for i = 1, 3 do
		stars[i] = Ui.icon("Star", {
			Name = "Tier" .. i,
			ImageColor3 = C.goldLight,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, (i - 2) * 18, 1, -12),
			Size = UDim2.fromOffset(17, 17),
			Parent = ribbon,
		})
	end
	local title = text(slot, "Title", UDim2.fromScale(0.39, 0.10), UDim2.new(0.61, -10, 0.31, 0), C.text, 21)
	local value = text(slot, "Count", UDim2.fromScale(0.39, 0.43), UDim2.new(0.61, -10, 0.245, 0), C.textSoft, 19)
	value.FontFace = Ui.Font.numbers
	local _, setProgress = Ui.bar({
		Name = "Progress",
		Position = UDim2.fromScale(0.39, 0.76),
		Size = UDim2.new(0.61, -19, 0.032, 3),
		BackgroundColor3 = C.inkSoft,
		Parent = slot,
	})
	return function(item: Career.Badge)
		local complete = item.tier == #stars
		local metal = medals[item.tier]
		Ui.setIcon(icon, emblems[item.id] or item.icon)
		pin.BackgroundColor3 = metal or C.paperLine
		ribbon.BackgroundTransparency = if metal then 0 else 0.25
		for i, star in stars do
			star.ImageTransparency = if i <= item.tier then 0 else 0.61
			star.ImageColor3 = if i <= item.tier then C.goldLight else C.textSoft
		end
		title.Text = L("Career.Badge." .. item.id)
		value.Text = if complete then L("Career.Max") else Ui.number(item.value) .. " / " .. Ui.number(item.goal)
		value.TextColor3 = if complete then C.gold else C.textSoft
		setProgress(item.share, metal or C.ice)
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
		Position = UDim2.new(0, 0, 0.30, 56),
		Size = UDim2.new(1, 0, 0.70, -56),
		BackgroundColor3 = C.white,
		Parent = sheet,
	}, {
		Ui.corner(Ui.Radius.card),
		Ui.border(1, C.nightDeep),
		Ui.new("UIGradient", { Color = ColorSequence.new(C.nightRaised, C.night), Rotation = 60 }),
	})
	Ui.new("Frame", {
		Position = UDim2.new(0, 14, 0.5, 0),
		Size = UDim2.new(1, -28, 0, 1),
		BackgroundColor3 = C.inkSoft,
		BorderSizePixel = 0,
		Parent = grid,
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
