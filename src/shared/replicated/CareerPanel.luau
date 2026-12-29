--!strict
-- Общий лист карьеры для журнала и лобби. Нашивки задают личный ориентир до выхода из игры.
local Players = game:GetService("Players")
local Career = require(script.Parent:WaitForChild("Career"))
local Daily = require(script.Parent:WaitForChild("Daily"))
local Ui = require(script.Parent:WaitForChild("Ui"))
local Locale = require(script.Parent:WaitForChild("Locale"))
local L = Locale.t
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

-- При высоте страницы 310 шапке нужны четыре читаемые строки, а вымпелам — два ряда.
-- Оставляем шапке фиксированный запас, дополнительное место делим между ней и витриной.
local summaryHeight = UDim.new(0.25, 40)
local captionHeight = UDim.new(0.03, 20)
local gridTop = summaryHeight + captionHeight + UDim.new(0, 8)
local portraitRank = UDim.new(0.155, 0)
local portraitTask = UDim.new(0.23, 0)
local portraitSummary = portraitRank + portraitTask + UDim.new(0, 10)
local portraitGridTop = portraitSummary + UDim.new(0, 38)
type PortraitPlacement = (GuiObject, UDim2, UDim2) -> ()

local function summary(parent: Frame, portrait: PortraitPlacement): (Career.View) -> ()
	local rank = Ui.new("Frame", {
		Name = "Rank",
		Size = UDim2.new(UDim.new(0.375, -8), summaryHeight),
		BackgroundColor3 = C.white,
		Parent = parent,
	}, {
		Ui.corner(Ui.Radius.card),
		Ui.border(1, C.redDark),
		Ui.new("UIGradient", { Color = ColorSequence.new(C.red, C.redDark), Rotation = 55 }),
	})
	local pin = Ui.art("WaxStar", {
		Name = "RankPin",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.16, 0.40),
		Size = UDim2.fromScale(0.27, 0.64),
		Rotation = -6,
		Parent = rank,
	})
	-- У повёрнутого знака вблизи краёв проступают соседние рисунки атласа.
	pin.ImageRectOffset += Vector2.new(4, 4)
	pin.ImageRectSize -= Vector2.new(8, 8)
	local level = text(rank, "Level", UDim2.fromScale(0.335, 0.10), UDim2.new(0.665, -10, 0.32, 0), C.text, 31)
	local xp = text(rank, "XP", UDim2.fromScale(0.335, 0.43), UDim2.new(0.665, -10, 0.23, 0), C.goldLight, 22)
	xp.FontFace = Ui.Font.numbers
	local _, setXP = Ui.bar({
		Name = "Experience",
		Position = UDim2.new(0, 14, 0.79, 0),
		Size = UDim2.new(1, -28, 0.045, 4),
		BackgroundColor3 = C.nightDeep,
		Parent = rank,
	})

	local taskCard: Frame = Ui.new("Frame", {
		BackgroundTransparency = 1,
		Name = "Today",
		Position = UDim2.new(0.375, 14, 0, 0),
		Size = UDim2.new(UDim.new(0.625, -14), summaryHeight),
		Parent = parent,
	})
	local heading = text(taskCard, "Heading", UDim2.fromScale(0, 0), UDim2.new(0.65, -8, 0.18, 6), C.greenDark, 22)
	heading.Text = L("Career.Daily")
	local reward = text(taskCard, "Reward", UDim2.fromScale(0.65, 0), UDim2.new(0.35, 0, 0.18, 6), C.ink, 18)
	reward.TextXAlignment = Enum.TextXAlignment.Center
	reward.BackgroundTransparency = 0
	Ui.corner(Ui.Radius.tag).Parent = reward
	local action = text(taskCard, "Goal", UDim2.fromScale(0, 0.25), UDim2.fromScale(1, 0.21), C.ink, 24)
	local alternative = text(taskCard, "Alternative", UDim2.fromScale(0, 0.46), UDim2.fromScale(1, 0.19), C.ink, 20)
	alternative.FontFace = Ui.Font.medium
	local _, setDaily = Ui.bar({
		Name = "Progress",
		Position = UDim2.fromScale(0, 0.69),
		Size = UDim2.new(1, 0, 0.025, 4),
		BackgroundColor3 = C.paperLine,
		Parent = taskCard,
	})
	Ui.icon("ClockArt", {
		Position = UDim2.fromScale(0, 0.895),
		AnchorPoint = Vector2.new(0, 0.5),
		Size = UDim2.fromOffset(24, 24),
		Parent = taskCard,
	})
	local nextGoal = text(taskCard, "Tomorrow", UDim2.new(0, 30, 0.79, 0), UDim2.new(1, -30, 0.21, 0), C.blueDark, 19)
	nextGoal.FontFace = Ui.Font.medium

	-- На узком листе уровень и задание занимают всю ширину по очереди.
	portrait(rank, UDim2.fromOffset(0, 0), UDim2.new(UDim.new(1, 0), portraitRank))
	portrait(pin, UDim2.fromScale(0.14, 0.40), UDim2.fromScale(0.21, 0.69))
	portrait(level, UDim2.fromScale(0.27, 0.08), UDim2.new(0.73, -12, 0.34, 0))
	portrait(xp, UDim2.fromScale(0.27, 0.43), UDim2.new(0.73, -12, 0.24, 0))
	portrait(
		taskCard,
		UDim2.new(UDim.new(0, 0), portraitRank + UDim.new(0, 10)),
		UDim2.new(UDim.new(1, 0), portraitTask)
	)
	portrait(heading, UDim2.fromScale(0, 0), UDim2.new(0.54, -6, 0.18, 6))
	portrait(reward, UDim2.fromScale(0.54, 0), UDim2.new(0.46, 0, 0.18, 6))

	local lastRank: number? = nil
	local pinScale: UIScale = Ui.new("UIScale", { Parent = pin })
	return function(v: Career.View)
		if lastRank and v.level > lastRank and not Ui.Motion.reduced() then
			pinScale.Scale = 1.16
			pin.Rotation = -18
			Ui.Motion.tween(pinScale, 0.16, { Scale = 1 }, Enum.EasingStyle.Back)
			Ui.Motion.tween(pin, 0.32, { Rotation = -6 }, Enum.EasingStyle.Back)
		end
		lastRank = v.level
		level.Text = L("Career.Level", { n = v.level })
		xp.Text = L("Career.XP", { n = Ui.number(v.into), total = Ui.number(v.needed) })
		setXP(v.into / v.needed, C.gold)
		local today, tomorrow = v.today, v.tomorrow
		local done = today.done
		reward.Text = L(if done then "Career.Done" else "Career.Reward", { n = Career.TaskXP })
		reward.BackgroundColor3 = if done then C.greenLight else C.gold
		-- После награды оставляем только выполненный вариант.
		local basic = fallback(today)
		local player = Players.LocalPlayer
		local order = workspace:GetAttribute("HouseOrder") :: string?
		local unavailable = not done and not Career.fitsOrder(today.altKind, order)
		action.Position = UDim2.fromScale(0, if done or unavailable then 0.35 else 0.25)
		action.Text = if unavailable or (done and today.alt < today.altGoal)
			then basic
			else L("Career.Goal." .. today.altKind, { n = amount(today.alt, today.altGoal) })
		alternative.Visible = not done and not unavailable
		alternative.Text = if alternative.Visible then L("Career.Or", { goal = basic }) else ""
		local focus = player:GetAttribute("CareerFocus") :: string?
		local nextTask = if Career.fitsOrder(tomorrow.altKind, order)
			then L("Career.Goal." .. tomorrow.altKind, { n = Ui.number(tomorrow.altGoal) })
			else fallback(tomorrow)
		local personal = if focus
				or player:GetAttribute("CollectionClueItem")
				or done
			then Career.personalGoal(player, order)
			else nil
		nextGoal.Text = if focus and not Career.fitsOrder(focus, order)
			then L("Career.ChangeOrder", { order = L(if order == "Full" then "Order.Departure" else "Order.Full") })
			else personal or L("Career.Tomorrow", { goal = nextTask })
		setDaily(
			if unavailable then (today.cut + today.sold) / (today.cutGoal + today.soldGoal) else today.share,
			if done then C.green else C.blue
		)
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
	Departure = "ClockArt",
	Route = "MapArt",
	Weather = "SnowArt",
}
local ribbons = { C.blue, C.red, C.green, C.red, C.green, C.blue, C.green, C.blue, C.red }

local function badge(parent: Frame, index: number, portrait: PortraitPlacement): (Career.Badge) -> ()
	local col, row = (index - 1) % 3, (index - 1) // 3
	local slot: TextButton = Ui.new("TextButton", {
		Name = "Badge" .. index,
		Text = "",
		AutoButtonColor = false,
		Position = UDim2.fromScale(col / 3, row / 3),
		Size = UDim2.fromScale(1 / 3, 1 / 3),
		BackgroundColor3 = C.blueDark,
		BackgroundTransparency = 1,
		Parent = parent,
	})
	portrait(slot, UDim2.fromScale(((index - 1) % 2) / 2, ((index - 1) // 2) / 5), UDim2.fromScale(0.5, 1 / 5))
	local marker = Ui.new("Frame", {
		Name = "Chosen",
		Position = UDim2.fromScale(0, 0.12),
		Size = UDim2.new(0, 4, 0.76, 0),
		BackgroundColor3 = C.gold,
		BorderSizePixel = 0,
		Parent = slot,
	})
	local id = ""
	slot.Activated:Connect(function()
		Career.toggleFocus(id)
	end)

	-- В портрете рядом с вымпелом оставляем место для двух строк названия и полного счётчика.
	local ribbon: Frame = Ui.new("Frame", {
		Name = "Ribbon",
		Position = UDim2.fromScale(0.055, 0.09),
		Size = UDim2.fromScale(0.26, 0.83),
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
	portrait(ribbon, UDim2.new(0, 9, 0.105, 0), UDim2.new(0, 52, 0.80, 0))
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

	local icon: ImageLabel = Ui.new("ImageLabel", {
		Name = "Emblem",
		BackgroundTransparency = 1,
		ScaleType = Enum.ScaleType.Fit,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, -7),
		Size = UDim2.new(0.94, 0, 1, -24),
		Parent = ribbon,
	})
	local stars: { ImageLabel } = {}
	for i = 1, 3 do
		stars[i] = Ui.icon("Star", {
			Name = "Tier" .. i,
			ImageColor3 = C.goldLight,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, (i - 2) * 17, 1, -10),
			Size = UDim2.fromOffset(16, 16),
			Parent = ribbon,
		})
		portrait(stars[i], UDim2.new(0.5, (i - 2) * 14, 1, -11), UDim2.fromOffset(14, 14))
	end
	local title = text(slot, "Title", UDim2.fromScale(0.365, 0.045), UDim2.new(0.635, -12, 0.33, 0), C.text, 22)
	title.TextWrapped = true
	local value = text(slot, "Count", UDim2.fromScale(0.365, 0.39), UDim2.new(0.635, -12, 0.30, 0), C.textSoft, 20)
	value.FontFace = Ui.Font.numbers
	local progress, setProgress = Ui.bar({
		Name = "Progress",
		Position = UDim2.fromScale(0.365, 0.77),
		Size = UDim2.new(0.635, -16, 0.029, 4),
		BackgroundColor3 = C.inkSoft,
		Parent = slot,
	})
	portrait(title, UDim2.new(0, 68, 0.05, 0), UDim2.new(1, -74, 0.42, 0))
	portrait(value, UDim2.new(0, 68, 0.49, 0), UDim2.new(1, -74, 0.23, 0))
	portrait(progress, UDim2.new(0, 68, 0.79, 0), UDim2.new(1, -78, 0, 7))
	local lastTier: number? = nil
	return function(item: Career.Badge)
		id = item.id
		local complete = item.tier == #stars
		local selected = Players.LocalPlayer:GetAttribute("CareerFocus") == id
		marker.Visible = selected
		slot.BackgroundTransparency = if selected then 0.15 else 1
		slot.Interactable = not complete or selected
		local metal = medals[item.tier]
		Ui.setIcon(icon, emblems[item.id] or item.icon)
		pin.BackgroundColor3 = metal or C.paperLine
		ribbon.BackgroundTransparency = if metal then 0 else 0.25
		for i, star in stars do
			star.ImageTransparency = if i <= item.tier then 0 else 0.55
			star.ImageColor3 = if i <= item.tier then C.goldLight else C.textSoft
		end
		-- Mark newly earned stars once, not on every update to the counter.
		if lastTier and item.tier > lastTier and not Ui.Motion.reduced() then
			for tier = lastTier + 1, item.tier do
				local star = stars[tier]
				local scale = star:FindFirstChildOfClass("UIScale") or Ui.new("UIScale", { Parent = star })
				scale.Scale = 1.48
				Ui.Motion.tween(scale, 0.24, { Scale = 1 }, Enum.EasingStyle.Back)
			end
		end
		lastTier = item.tier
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
		Position = UDim2.fromOffset(14, 10),
		Size = UDim2.new(1, -28, 1, -20),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = parent,
	})
	-- Сохраняем исходную геометрию один раз. При повороте не пересоздаём интерфейс
	-- и не трогаем строки и прогресс, зависящие от текущего задания.
	local placements: { (boolean) -> () } = {}
	local function portrait(object: GuiObject, position: UDim2, size: UDim2)
		local widePosition, wideSize = object.Position, object.Size
		table.insert(placements, function(tall: boolean)
			object.Position = if tall then position else widePosition
			object.Size = if tall then size else wideSize
		end)
	end
	portrait(sheet, UDim2.fromOffset(8, 10), UDim2.new(1, -16, 1, -20))
	local updateSummary = summary(sheet, portrait)
	local heading = text(
		sheet,
		"Badges",
		UDim2.new(UDim.new(0, 0), summaryHeight + UDim.new(0, 4)),
		UDim2.new(UDim.new(0.35, 0), captionHeight),
		C.ink,
		23
	)
	local choice = text(
		sheet,
		"SessionGoal",
		UDim2.new(UDim.new(0.35, 6), summaryHeight + UDim.new(0, 4)),
		UDim2.new(UDim.new(0.65, -6), captionHeight),
		C.greenDark,
		19
	)
	choice.TextXAlignment = Enum.TextXAlignment.Right
	local grid: Frame = Ui.new("Frame", {
		Name = "Medals",
		Position = UDim2.new(UDim.new(0, 0), gridTop),
		Size = UDim2.new(UDim.new(1, 0), UDim.new(1, 0) - gridTop),
		BackgroundColor3 = C.white,
		Parent = sheet,
	}, {
		Ui.corner(Ui.Radius.card),
		Ui.border(1, C.nightDeep),
		Ui.new("UIGradient", { Color = ColorSequence.new(C.nightRaised, C.night), Rotation = 60 }),
	})
	portrait(heading, UDim2.new(UDim.new(0, 0), portraitSummary + UDim.new(0, 4)), UDim2.new(0.35, 0, 0, 30))
	portrait(choice, UDim2.new(UDim.new(0.35, 6), portraitSummary + UDim.new(0, 4)), UDim2.new(0.65, -6, 0, 30))
	portrait(
		grid,
		UDim2.new(UDim.new(0, 0), portraitGridTop),
		UDim2.new(UDim.new(1, 0), UDim.new(1, 0) - portraitGridTop)
	)
	-- В невысоком окне прокручивается только витрина. Заголовок с закреплённой целью остаётся на месте.
	local scroll: ScrollingFrame = Ui.new("ScrollingFrame", {
		Name = "Scroll",
		Position = UDim2.fromOffset(4, 4),
		Size = UDim2.new(1, -8, 1, -8),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = C.ice,
		BorderSizePixel = 0,
		BackgroundTransparency = 1,
		Parent = grid,
	})
	local minimum: UISizeConstraint = Ui.new("UISizeConstraint", { MinSize = Vector2.new(0, 3 * 84) })
	local patches: Frame = Ui.new("Frame", {
		Name = "Patches",
		Size = UDim2.new(1, -8, 1, 0),
		BackgroundTransparency = 1,
		Parent = scroll,
	}, { minimum })
	local lines: { Frame } = {}
	for index = 1, 4 do
		local line = Ui.new("Frame", {
			Position = UDim2.new(0, 10, index / 3, 0),
			Size = UDim2.new(1, -20, 0, 1),
			BackgroundColor3 = C.inkSoft,
			BorderSizePixel = 0,
			Parent = patches,
		})
		portrait(line, UDim2.new(0, 10, index / 5, 0), line.Size)
		table.insert(lines, line)
	end
	local rows: { (Career.Badge) -> () } = {}
	for i = 1, #ribbons do
		rows[i] = badge(patches, i, portrait)
	end

	local wasTall: boolean? = nil
	local function layout()
		local size = parent.AbsoluteSize
		local tall = size.Y > size.X
		if wasTall == tall then
			return
		end
		wasTall = tall
		minimum.MinSize = Vector2.new(0, if tall then 5 * 94 else 3 * 84)
		lines[3].Visible = tall
		lines[4].Visible = tall
		scroll.CanvasPosition = Vector2.zero
		for _, place in placements do
			place(tall)
		end
	end
	parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	layout()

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
		local focus = player:GetAttribute("CareerFocus")
		choice.Text = if typeof(focus) == "string" and Locale.has("Career.Badge." .. focus)
			then L("Career.Focus", { name = L("Career.Badge." .. focus) })
			else L("Career.PickFocus")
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
