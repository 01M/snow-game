-- GameHudClient: HUD матча и журнал (Tab). Вид HUD — общий Ui (ReplicatedStorage.Shared.Ui).
-- HUD: текущая задача (цепочка Config.Onboarding, считает OnboardingServer); когда цепочка пройдена, карточка показывает
-- следующую цель (Рука или Лопата, затем зона, инструмент или апгрейд рюкзака), без награды,
-- рюкзак, зона и таймер матча по центру (workspace.MatchStartTime/MatchEndTime ставит MatchServer),
-- Cash с множителем магазина (Shop.cashMultiplier), кнопки журнала и магазина; «+N» за Cash — в общей стопке SnowGame.Toasts. Низ экрана свободен для управления на телефоне.
-- Журнал: «Журнал» (задачи + игроки), «Апгрейды» (инструменты из Config.Tools — Remotes.BuyToolUpgrade, рюкзак — Remotes.BuyUpgrade),
-- «Коллекция» (находки ReplicatedStorage.SnowGame.Finds, атрибут игрока Collection), «Подсказки».
-- Тексты — через Locale (ReplicatedStorage.Shared.Locale): Hud.*, Task.*, Journal.*, Upgrade.*, Tool.*, Zone.*, Collection.*, Tip.*
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local TextChatService = game:GetService("TextChatService")

local snowGame = ReplicatedStorage:WaitForChild("SnowGame")
local config = require(snowGame:WaitForChild("Config"))
local zoneConfig = require(snowGame:WaitForChild("ZoneConfig"))
local ZoneProgress = require(snowGame:WaitForChild("ZoneProgress"))
local Guidance = require(snowGame:WaitForChild("Guidance"))
local finds = require(snowGame:WaitForChild("Finds"))
local buyRemote = snowGame:WaitForChild("Remotes"):WaitForChild("BuyUpgrade")
local buyToolUpgradeRemote = snowGame:WaitForChild("Remotes"):WaitForChild("BuyToolUpgrade")
local HttpService = game:GetService("HttpService")
local Locale = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Locale"))
local L = Locale.t
local Shop = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Shop"))
local ShopGui = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Shop"):WaitForChild("Gui"))
local Ui = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Ui"))
local Career = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Career"))
local CareerPanel = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CareerPanel"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
Ui.preloadIcons()

local MAX_PLAYERS = 4

-- Контрастные подписи на светлых страницах журнала.
local C = {
	white = Ui.Color.white,
	ink = Ui.Color.ink,
	inkSoft = Ui.Color.inkSoft,
	paper = Ui.Color.paper,
	ice = Ui.Color.inkSoft,
	iceDark = Ui.Color.blueDark,
	title = Ui.Color.ink,
	green = Ui.Color.greenDark,
	greenSoft = Ui.Color.greenLight,
	gray = Ui.Color.inkSoft,
	lock = Ui.Color.surface,
}

-- ============================================================
-- Помощники
-- ============================================================
local function new(class, props, children)
	local inst = Instance.new(class)
	for k, v in pairs(props) do
		if k ~= "Parent" then
			inst[k] = v
		end
	end
	for _, child in ipairs(children or {}) do
		child.Parent = inst
	end
	inst.Parent = props.Parent
	return inst
end

local function label(props, children)
	props.BackgroundTransparency = props.BackgroundTransparency or 1
	props.FontFace = props.FontFace or Ui.Font.bold
	props.TextColor3 = props.TextColor3 or C.ink
	props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
	return new("TextLabel", props, children)
end

local function formatTime(seconds)
	seconds = math.max(0, math.floor(seconds))
	local h = math.floor(seconds / 3600)
	local m = math.floor(seconds / 60) % 60
	local s = seconds % 60
	if h > 0 then
		return string.format("%d:%02d:%02d", h, m, s)
	end
	return string.format("%02d:%02d", m, s)
end

-- ============================================================
-- Данные
-- ============================================================
local mainZone = zoneConfig.Zones[1]
local function getStat(name)
	local ls = player:FindFirstChild("leaderstats")
	local v = ls and ls:FindFirstChild(name)
	return v and v.Value or 0
end

local function getBackpackUpgrade()
	return config.getBackpackUpgrade(player:GetAttribute("BackpackUpgradeLevel") or 0)
end

-- Цепочка задач новичка: шаг и прогресс считает сервер (OnboardingServer), здесь только тексты
local tasks = {}
for i, step in config.Onboarding do
	tasks[i] = {
		id = step.Id,
		text = L(step.Text, { goal = step.Goal }),
		sideText = if step.Id == "Sell" then L("Task.SellSide", { goal = step.Goal }) else nil,
		reward = step.Reward,
		zone = step.Zone,
	}
end

-- ============================================================
-- HUD (стиль Ui: тёмные плашки, низ экрана свободен для стика, прыжка и кнопки «Убирать» на телефоне)
-- Слева сверху — задача (под меню Roblox), по центру — рюкзак, зона и таймер, справа — Cash и кнопки.
-- Каждая группа масштабируется своим UIScale (Ui.autoScale), позиции групп — в точках экрана.
-- ============================================================
local hud = new("ScreenGui", {
	Name = "GameHud",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = playerGui,
}) :: ScreenGui

-- Окна сменяют друг друга, а до показа итогов идёт короткая пауза.
-- У HUD один источник видимости и для магазина, и для журнала, и для итогов.
do
	local function update()
		hud.Enabled = not Ui.hasOpenWindow() and not hud:GetAttribute("ResultsOpen")
	end
	Ui.windowChanged:Connect(update)
	hud:GetAttributeChangedSignal("ResultsOpen"):Connect(update)
	update()
end

local function group(name: string, anchor: Vector2, position: UDim2, size: Vector2)
	local frame = new("Frame", {
		Name = name,
		AnchorPoint = anchor,
		Position = position,
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundTransparency = 1,
		Parent = hud,
	}) :: Frame
	Ui.autoScale(frame, 0.75, 1.2) -- правило масштаба: не меньше 0.75
	return frame
end

-- Красная эмалевая скоба соединяет карточку заказа и большой планшет журнала.
local function paperClip(parent, width, height)
	local clip = new("Frame", {
		Name = "Clip",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromOffset(width, height),
		BackgroundColor3 = Ui.Color.red,
		ZIndex = 4,
		Parent = parent,
	}, { Ui.corner(5), Ui.border(1, Ui.Color.redDark) })
	new("Frame", {
		Position = UDim2.fromOffset(5, 2),
		Size = UDim2.new(1, -10, 0, 2),
		BackgroundColor3 = C.white,
		BackgroundTransparency = 0.55,
		BorderSizePixel = 0,
		ZIndex = 5,
		Parent = clip,
	}, { Ui.corner(1) })
	for _, x in { 0, 1 } do
		new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(x, if x == 0 then 8 else -8, 0.5, 1),
			Size = UDim2.fromOffset(4, 4),
			BackgroundColor3 = Ui.Color.paper,
			ZIndex = 5,
			Parent = clip,
		}, { Ui.corner("full"), Ui.border(1, Ui.Color.redDark) })
	end
	return clip
end

-- Заказ на листе под системным меню. Высота зависит от того, есть ли прогресс или подсказка.
local leftGroup = group("TopLeft", Vector2.zero, UDim2.fromOffset(16, 74), Vector2.new(312, 96))

local taskCard = new("Frame", {
	Name = "TaskCard",
	Size = UDim2.new(1, 0, 0, 96),
	BackgroundColor3 = C.white,
	Visible = false,
	Parent = leftGroup,
}, {
	Ui.corner(8),
	Ui.border(1, Ui.Color.outline),
	new("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Ui.Color.card),
			ColorSequenceKeypoint.new(0.94, Ui.Color.paper),
			ColorSequenceKeypoint.new(0.95, Ui.Color.paperShade),
			ColorSequenceKeypoint.new(1, Ui.Color.paperShade),
		}),
	}),
})
paperClip(taskCard, 72, 14)
local workTicket = require(snowGame:WaitForChild("WorkTicket")).mount(taskCard)

local taskTag = Ui.label({
	Name = "Tag",
	Position = UDim2.fromOffset(14, 13),
	Size = UDim2.new(1, -122, 0, 20),
	Text = L("Hud.CurrentTask"),
	TextSize = Ui.TextSize.caption,
	TextColor3 = Ui.Color.redDark,
	Parent = taskCard,
})
local taskRewardIcon = Ui.icon("CashArt", {
	Name = "RewardIcon",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -10, 0, 7),
	Size = UDim2.fromOffset(30, 30),
	ImageColor3 = C.white,
	Visible = false,
	Parent = taskCard,
})
local taskReward = Ui.label({
	Name = "Reward",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -42, 0, 11),
	Size = UDim2.fromOffset(78, 22),
	Text = "",
	TextSize = 17,
	FontFace = Ui.Font.numbers,
	TextColor3 = Ui.Color.goldDark,
	TextXAlignment = Enum.TextXAlignment.Right,
	Parent = taskCard,
})

local taskText = Ui.label({
	Name = "TaskText",
	Position = UDim2.fromOffset(14, 33),
	TextColor3 = C.ink,
	Size = UDim2.new(1, -28, 0, 26),
	Text = "",
	TextScaled = true,
	Parent = taskCard,
}, { new("UITextSizeConstraint", { MaxTextSize = 21, MinTextSize = 12 }) })
local taskBar, setTaskBar = Ui.bar({
	Name = "Progress",
	Position = UDim2.fromOffset(14, 68),
	Size = UDim2.new(1, -96, 0, 9),
	BackgroundColor3 = Ui.Color.paperLine,
	Parent = taskCard,
})
local taskCount = Ui.label({
	Name = "Count",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -14, 0, 61),
	Size = UDim2.fromOffset(66, 24),
	Text = "",
	TextScaled = true,
	FontFace = Ui.Font.numbers,
	TextColor3 = C.ink,
	TextXAlignment = Enum.TextXAlignment.Right,
	Parent = taskCard,
}, { new("UITextSizeConstraint", { MaxTextSize = 17, MinTextSize = 12 }) })

local taskHint = Ui.label({
	Name = "Hint",
	Position = UDim2.fromOffset(14, 61),
	-- The right-aligned counter occupies 66 px plus its 14 px inset. Leave 10 px between columns.
	Size = UDim2.new(1, -104, 0, 24),
	TextScaled = true,
	FontFace = Ui.Font.medium,
	TextColor3 = C.inkSoft,
	Visible = false,
	Parent = taskCard,
}, { new("UITextSizeConstraint", { MaxTextSize = 16, MinTextSize = 12 }) })

local function setTaskReward(reward: number?)
	local show = reward ~= nil and reward > 0
	taskReward.Text = if show then "+" .. Ui.number(reward :: number) else ""
	taskRewardIcon.Visible = show
end

-- Шаг выполнен: карточка на время показывает награду
local TASK_TOAST_TIME = 2
local taskToastUntil = 0
local paidSeal = Ui.art("Seal", {
	Name = "Completed",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(1, -27, 0, 19),
	Size = UDim2.fromOffset(42, 42),
	Rotation = 9,
	Visible = false,
	Parent = taskCard,
})

local function showTaskDone(reward: number)
	taskToastUntil = os.clock() + TASK_TOAST_TIME
	workTicket.hide()
	taskText.Visible = true
	taskText.Size = UDim2.new(1, -28, 0, 26)
	taskCard.Visible = true
	taskTag.Text =
		L(if workspace:GetAttribute("HouseOrder") == "Departure" then "Journal.PersonalTasks" else "Hud.CurrentTask")
	hud:SetAttribute("RouteZone", nil)
	taskText.Text = L("Hud.TaskDone", { cash = reward })
	taskBar.Visible = false
	taskHint.Visible = false
	taskCount.Text = ""
	setTaskReward(nil)
	taskCard.Size = UDim2.new(1, 0, 0, 72)
	paidSeal.Visible = true
	Ui.Motion.stamp(paidSeal)
	Ui.Sound.play("stamp")
end

local shownStepsDone = player:GetAttribute("OnboardingStep")
local toastReward = 0
player:GetAttributeChangedSignal("OnboardingStep"):Connect(function()
	local stepsDone = player:GetAttribute("OnboardingStep")
	if shownStepsDone and stepsDone > shownStepsDone then
		-- Несколько готовых шагов могут прийти одним обновлением или за время показа печати.
		if os.clock() >= taskToastUntil then
			toastReward = 0
		end
		for index = shownStepsDone + 1, stepsDone do
			toastReward += tasks[index].reward
		end
		showTaskDone(toastReward)
	end
	shownStepsDone = stepsDone
end)

-- Рюкзак, текущая зона и время в одном приборе. Нижняя строка остаётся на месте,
-- даже если с сервера ещё не пришёл таймер или появилась подсказка о кучах.
local centerGroup = group("TopCenter", Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 12), Vector2.new(396, 88))
local bag = Ui.pill({
	Name = "Bag",
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 0.04,
	Parent = centerGroup,
})
local packArt = Ui.icon("BackpackArt", {
	Name = "PackArt",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromOffset(32, 44),
	Size = UDim2.fromOffset(90, 90),
	Rotation = -7,
	ImageColor3 = C.white,
	Parent = bag,
})
local bagTitle = Ui.label({
	Name = "Title",
	Position = UDim2.fromOffset(80, 7),
	Size = UDim2.new(1, -202, 0, 24),
	Text = L("Hud.Backpack"),
	TextScaled = true,
	Parent = bag,
}, { new("UITextSizeConstraint", { MaxTextSize = 18, MinTextSize = 12 }) })
local bagCount = Ui.label({
	Name = "Count",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -14, 0, 5),
	Size = UDim2.fromOffset(110, 28),
	Text = "",
	TextScaled = true,
	FontFace = Ui.Font.numbers,
	RichText = true,
	TextXAlignment = Enum.TextXAlignment.Right,
	Parent = bag,
}, { new("UITextSizeConstraint", { MaxTextSize = 22, MinTextSize = 12 }) })
local gauge = Ui.bar({
	Name = "Fill",
	Position = UDim2.fromOffset(80, 35),
	Size = UDim2.new(1, -94, 0, 15),
	BackgroundColor3 = Ui.Color.blue,
	Parent = bag,
})
-- Only react to a replicated change. A bigger capacity is not a sale,
-- and loading an existing backpack must not play a pickup.
local updatePack
do
	local fill = gauge:FindFirstChild("Fill")
	local previous, previousLimit, previousCarry
	local lastLift = -math.huge
	local lift = new("UIScale", { Parent = packArt })
	local glint = new("Frame", {
		Name = "LeadingEdge",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0, 3, 1, 0),
		BackgroundColor3 = C.white,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 2,
		Parent = fill,
	})
	updatePack = function(amount, capacity)
		-- Объём в шкале растёт и от тонких срезов. Покупки, цифры и звук
		-- полного рюкзака по-прежнему основаны на целых порциях.
		local carry = player:GetAttribute("BackpackCarry") or 0
		if amount == previous and capacity == previousLimit and carry == previousCarry then
			return
		end
		local full = capacity > 0 and amount >= capacity
		local ratio = if capacity > 0 then math.clamp((amount + carry) / capacity, 0, 1) else 0
		local added = previous ~= nil and amount > previous
		local animate = previous ~= nil and hud.Enabled and not Ui.Motion.reduced()
		local hitLimit = added and full and previous < previousLimit
		previous, previousLimit, previousCarry = amount, capacity, carry
		if hitLimit then
			Ui.Sound.play("full")
		end
		fill.Visible = true
		local target = UDim2.fromScale(ratio, 1)
		local color = if full then Ui.Color.red else Ui.Color.gold
		Ui.Motion.tween(fill, if animate then 0.16 else 0, { Size = target, BackgroundColor3 = color })
		if animate and added then
			if ratio > 0.02 then
				glint.BackgroundTransparency = 0.12
				Ui.Motion.tween(glint, 0.24, { BackgroundTransparency = 1 })
			end
			local now = os.clock()
			if hitLimit or now - lastLift > 0.48 then
				lastLift = now
				packArt.Rotation = if hitLimit then 5 else -3
				lift.Scale = if hitLimit then 1.115 else 1.045
				Ui.Motion.tween(packArt, 0.31, { Rotation = -7 }, Enum.EasingStyle.Back)
				Ui.Motion.tween(lift, 0.26, { Scale = 1 })
			end
		end
	end
	local sold = player:GetAttribute("SnowSold") or 0
	player:GetAttributeChangedSignal("SnowSold"):Connect(function()
		local value = player:GetAttribute("SnowSold") or 0
		if value > sold and workspace:GetAttribute("MatchState") == "playing" then
			Ui.Sound.play("sale")
			if hud.Enabled and not Ui.Motion.reduced() then
				packArt.Rotation = -19
				lift.Scale = 0.91
				Ui.Motion.tween(packArt, 0.36, { Rotation = -7 }, Enum.EasingStyle.Back)
				Ui.Motion.tween(lift, 0.28, { Scale = 1 }, Enum.EasingStyle.Back)
			end
		end
		sold = value
	end)
end
-- Сетка поверх заполнения. Каждая пятая риска проходит через всю шкалу.
for i = 1, 19 do
	local major = i % 5 == 0
	new("Frame", {
		Name = "Tick",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(i / 20, 1),
		Size = UDim2.fromOffset(if major then 2 else 1, if major then 15 else 6),
		BackgroundColor3 = Ui.Color.nightDeep,
		BackgroundTransparency = if major then 0.1 else 0.22,
		BorderSizePixel = 0,
		ZIndex = 3,
		Parent = gauge,
	})
end

local function readout(name, icon, isTimer)
	local frame = new("Frame", {
		Name = name,
		Position = if isTimer then UDim2.new(1, -108, 0, 56) else UDim2.fromOffset(78, 56),
		Size = if isTimer then UDim2.fromOffset(94, 24) else UDim2.new(1, -195, 0, 24),
		BackgroundTransparency = 1,
		Parent = bag,
	})
	local symbol = Ui.icon(icon, {
		Position = UDim2.fromOffset(-2, -2),
		Size = UDim2.fromOffset(28, 28),
		ImageColor3 = C.white,
		Parent = frame,
	})
	return Ui.label({
		Position = UDim2.fromOffset(29, -4),
		Size = UDim2.new(1, -29, 1, 8),
		FontFace = if isTimer then Ui.Font.numbers else Ui.Font.medium,
		Text = "",
		TextScaled = true,
		TextXAlignment = if isTimer then Enum.TextXAlignment.Right else Enum.TextXAlignment.Left,
		Parent = frame,
	}, { new("UITextSizeConstraint", { MaxTextSize = 19, MinTextSize = 12 }) }),
		symbol
end
local zoneLabel = readout("Zone", "SnowArt", false)
local timerLabel, timerIcon = readout("Timer", "ClockArt", true)
local barZone = mainZone -- зона, в которой стоит игрок; вне зон остаётся прежняя

-- Всплывающее «+N», когда растёт Cash (продажа, награда): общая стопка SnowGame.Toasts, суммы подряд складываются
local Toasts = require(snowGame:WaitForChild("Toasts"))
do
	local previous
	local function careerChanged()
		local state = Career.read(player)
		if not state then
			return
		end
		local before = previous
		local view = Career.view(state, workspace:GetServerTimeNow())
		previous = view
		if
			not before
			or not player:FindFirstChild("leaderstats")
			or workspace:GetAttribute("MatchState") ~= "playing"
		then
			return
		end
		-- Один сигнал на действие, даже когда задание даёт уровень и нашивку одновременно.
		if view.today.done and (not before.today.done or view.today.kind ~= before.today.kind) then
			Toasts.get().show(L("Career.Applied", { n = Career.TaskXP }), "reward", "Star")
		elseif view.level > before.level then
			Toasts.get().show(L("Career.Up", { n = view.level }), "reward", "Star")
		elseif view.earned > before.earned then
			for i, badge in view.badges do
				if badge.tier > before.badges[i].tier then
					Toasts.get().show(
						L("Career.Unlock", { name = L("Career.Badge." .. badge.id), tier = badge.tier }),
						"reward",
						badge.icon
					)
					break
				end
			end
		end
	end
	Career.watch(player, careerChanged)
	careerChanged()
end
local function showCashToast(amount: number)
	Toasts.get().cash(amount)
end

-- В широкой раскладке кошелёк и действия идут в одну строку. На узком экране
-- переносим кнопки под баланс, даже если сумма выросла посреди матча.
local rightGroup = group("TopRight", Vector2.new(1, 0), UDim2.new(1, -16, 0, 12), Vector2.new(140, 66))
local cashPill = Ui.currencyPill("Cash", {
	Name = "Cash",
	AnchorPoint = Vector2.new(1, 0),
	Size = UDim2.fromOffset(0, 48),
	Parent = rightGroup,
})

local buttonRow = new("Frame", {
	Name = "Buttons",
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Parent = rightGroup,
}, {
	new("UIListLayout", {
		SortOrder = Enum.SortOrder.LayoutOrder,
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 8),
	}),
})

local function padKey(xbox: string, playStation: string): string
	return if UserInputService:GetStringForKeyCode(Enum.KeyCode.ButtonY) == "ButtonTriangle" then playStation else xbox
end

local function actionButton(name, icon, key, xbox, playStation, order)
	local button = Ui.button({
		Name = name,
		Color = "night",
		Icon = icon,
		IconSize = 46,
		Size = UDim2.fromOffset(66, 66),
		LayoutOrder = order,
		Parent = buttonRow,
	})
	local symbol = button:FindFirstChild("Icon") :: ImageLabel
	symbol.ImageColor3 = C.white
	local tag = Ui.label({
		Name = "KeyTag",
		Position = UDim2.fromOffset(0, 44),
		Size = UDim2.new(1, 0, 0, 19),
		Text = key,
		TextSize = Ui.TextSize.caption,
		TextColor3 = C.white,
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = button,
	})
	Guidance.watchInput(function()
		local mode = Guidance.inputMode()
		tag.Visible = mode == Enum.PreferredInput.KeyboardAndMouse or mode == Enum.PreferredInput.Gamepad
		tag.Text = if mode == Enum.PreferredInput.Gamepad then padKey(xbox, playStation) else key
		symbol.Size = if tag.Visible then UDim2.fromOffset(46, 46) else UDim2.fromOffset(56, 56)
		symbol.Position = UDim2.new(0.5, 0, 0.5, if tag.Visible then -9 else 0)
	end)
	return button
end

local journalButton = actionButton("JournalButton", "JournalArt", L("Hud.JournalKey"), "Y", "△", 1)
local shopButton = actionButton("ShopButton", "ShopArt", L("Hud.ShopKey"), "LT", "L2", 2)
shopButton.Activated:Connect(ShopGui.toggle)

-- Маленький огонёк у журнала, когда стало доступно улучшение.
local upgradeBadge = Ui.badge(journalButton)
upgradeBadge.Size = UDim2.fromOffset(11, 11)
upgradeBadge.Position = UDim2.new(1, -8, 0, 8)
upgradeBadge.BackgroundColor3 = Ui.Color.gold

do
	local rowLayout = buttonRow:FindFirstChildOfClass("UIListLayout")
	local function layout()
		local width = hud.AbsoluteSize.X
		local scale = Ui.screenScale(0.75, 1.2)
		local pad = if width < 880 then 10 else 16
		local top = if hud.AbsoluteSize.Y < 480 then 7 else 12
		local cash = cashPill.frame.AbsoluteSize.X
		local buttons = 140 * scale
		local row = buttons + 10 * scale + cash
		local left = 312 * scale + pad + 16 -- выступ рюкзака за край прибора
		local right = math.max(buttons, cash) + pad + 8
		-- На телефоне немного сужаем шкалу и сдвигаем её вправо,
		-- чтобы лист заказа оставался прямо под меню Roblox.
		local gaugeWidth = math.clamp(math.floor((width - left - right) / scale), 340, 396)
		local spare = width - gaugeWidth * scale
		local beside = spare >= left + right
		local below = spare < 170 + right
		local x = if below then spare / 2 else math.clamp(spare / 2, if beside then left else 170, spare - right)
		local stacked = if below then width < 170 + row + pad else spare - x < row + pad + 8
		local cashY = if below and width < 170 + cash + pad then 53 else top
		local gaugeY = if below then math.max(60, cashY + (if stacked then 48 else 66) * scale + 9) else top
		local taskY = if beside then (if top == 7 then 62 else 74) else gaugeY + 88 * scale + 10
		centerGroup.Size = UDim2.fromOffset(gaugeWidth, 88)
		centerGroup.Position = UDim2.fromOffset(x + gaugeWidth * scale / 2, gaugeY)
		leftGroup.Position = UDim2.fromOffset(pad, taskY)
		rightGroup.Position = UDim2.new(1, -pad, 0, cashY)
		cashPill.frame.Position = UDim2.new(1, if stacked then 0 else -150, 0, if stacked then 0 else 9)
		-- В портретной ориентации кнопки помещаются в столбик рядом с листом заказа.
		local vertical = below and stacked and width < left + buttons + pad
		rowLayout.FillDirection = if vertical then Enum.FillDirection.Vertical else Enum.FillDirection.Horizontal
		buttonRow.Size = if vertical then UDim2.fromOffset(66, 140) else UDim2.fromScale(1, 1)
		local buttonY = if not stacked then 0 elseif below then (taskY - cashY) / scale else 56
		buttonRow.Position = UDim2.fromOffset(if vertical then 74 else 0, buttonY)
	end
	hud:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	cashPill.frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	rightGroup:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	layout()
end

-- ============================================================
-- Журнал. На большом экране закладки слева, в низком окне сверху, на портретном телефоне только рисунки.
-- ============================================================
local ROOT_W, ROOT_H = 1180, 640
local COMPACT_W, COMPACT_H = 1050, 468
local NARROW_W, NARROW_H = 820, 388
local PORTRAIT = Vector2.new(432, 748)
local TAB_ROW_H = 66

local applyJournalLayout -- задаётся ниже, когда собраны страницы и вкладки
local layoutColumns -- в портретном режиме список игроков идёт под списком задач
local layoutWorkshop -- в низком окне уменьшаем рисунок, сохраняя место для описания
local collectionLayout -- шапка и число колонок «Коллекции» по раскладке
local onJournalOpen, onJournalClose

local journalWindow = Ui.window({
	Name = "JournalGui",
	Size = Vector2.new(ROOT_W, ROOT_H),
	Compact = Vector2.new(COMPACT_W, COMPACT_H),
	Narrow = Vector2.new(NARROW_W, NARROW_H),
	Portrait = PORTRAIT,
	Plain = true,
	DisplayOrder = 5,
	OnLayout = function(layout)
		applyJournalLayout(layout)
	end,
	OnOpen = function()
		onJournalOpen()
	end,
	OnClose = function()
		onJournalClose()
	end,
})
local root = journalWindow.root

root.BackgroundTransparency = 0
root.BackgroundColor3 = Ui.Color.night
Ui.corner(Ui.Radius.window).Parent = root
Ui.border(Ui.Stroke.window).Parent = root
local masthead = new("Frame", {
	Name = "Header",
	Position = UDim2.fromOffset(22, 16),
	Size = UDim2.new(1, -114, 0, 54),
	BackgroundTransparency = 1,
	Parent = root,
})
Ui.icon("JournalArt", {
	Position = UDim2.fromOffset(-4, 3),
	Size = UDim2.fromOffset(46, 46),
	ImageColor3 = C.white,
	Parent = masthead,
})
Ui.label({
	Position = UDim2.fromOffset(48, 0),
	Size = UDim2.new(0, 208, 1, 0),
	Text = L("Hud.Journal"),
	TextSize = Ui.TextSize.title,
	Parent = masthead,
})
local journalZone = Ui.label({
	Name = "Area",
	Position = UDim2.fromOffset(298, 0),
	Size = UDim2.new(1, -624, 1, 0),
	TextScaled = true,
	Text = "",
	TextColor3 = Ui.Color.textSoft,
	FontFace = Ui.Font.medium,
	Parent = masthead,
}, { new("UITextSizeConstraint", { MaxTextSize = 22, MinTextSize = 14 }) })
Ui.icon("ClockArt", {
	Position = UDim2.new(1, -174, 0, 8),
	Size = UDim2.fromOffset(38, 38),
	Parent = masthead,
})
local journalTime = Ui.label({
	Name = "Elapsed",
	Position = UDim2.new(1, -138, 0, 0),
	Size = UDim2.new(0, 122, 1, 0),
	Text = "",
	TextXAlignment = Enum.TextXAlignment.Right,
	TextSize = Ui.TextSize.heading,
	FontFace = Ui.Font.numbers,
	Parent = masthead,
})
local screen = new("Frame", {
	Name = "Screen",
	BackgroundColor3 = C.paper,
	ClipsDescendants = true,
	Parent = root,
}, { Ui.corner(Ui.Radius.card) })

Ui.paper(screen)

-- Переплёт с латунными кольцами остаётся снаружи прокручиваемых страниц.
local rings = new("Frame", {
	Name = "Rings",
	Position = UDim2.fromOffset(288, 86),
	Size = UDim2.new(0, 38, 1, -112),
	BackgroundTransparency = 1,
	ZIndex = 3,
	Parent = root,
})
for i = 1, 8 do
	local hole = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -8, (i - 0.5) / 8, 0),
		Size = UDim2.fromOffset(15, 15),
		BackgroundColor3 = Ui.Color.nightDeep,
		Parent = rings,
	}, { Ui.corner("full"), Ui.border(2, Ui.Color.paperShade) })
	new("Frame", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -5, 0.5, -1),
		Size = UDim2.fromOffset(31, 10),
		BackgroundColor3 = C.white,
		Parent = hole,
	}, {
		Ui.corner(5),
		Ui.border(1, Ui.Color.woodDark),
		new("UIGradient", {
			Rotation = 90,
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Ui.Color.wood),
				ColorSequenceKeypoint.new(0.34, Ui.Color.goldLight),
				ColorSequenceKeypoint.new(0.7, Ui.Color.woodLight),
				ColorSequenceKeypoint.new(1, Ui.Color.woodDark),
			}),
		}),
	})
end
local holly = Ui.art("Holly", {
	Name = "Holly",
	Position = UDim2.fromOffset(790, 4),
	Size = UDim2.fromOffset(166, 76),
	Rotation = -6,
	Parent = root,
})
local binding = Ui.art("Valley", {
	Name = "Binding",
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 12, 1, -12),
	Size = UDim2.fromOffset(274, 128),
	Parent = root,
})
binding.ImageRectOffset = Vector2.new(496, 776)
binding.ImageRectSize = Vector2.new(520, 240)
Ui.corner(Ui.Radius.card).Parent = binding
Ui.art(
	"Tape",
	{ Position = UDim2.new(0.5, -34, 0, -11), Size = UDim2.fromOffset(68, 22), Rotation = -4, Parent = binding }
)
local closeButton = journalWindow.closeButton

-- Вкладки и страницы. Каждая страница тянется по листу и сама листает свои списки
local pages = {}
local currentPage = nil
local tabs

local TABS = {
	{ Id = "Journal", Text = L("Journal.Tab.Journal"), Icon = "JournalArt" },
	{ Id = "Upgrades", Text = L("Journal.Tab.Upgrades"), Icon = "BackpackArt" },
	{ Id = "Collection", Text = L("Journal.Tab.Collection"), Icon = "MittensArt" },
	{ Id = "Career", Text = L("Career.Title"), Icon = "StarArt" },
	{ Id = "Tips", Text = L("Journal.Tab.Tips"), Icon = "LanternArt" },
}

local refreshCareer, refreshCollection, refreshUpgrades
local function showPage(id)
	if currentPage and currentPage ~= id and journalWindow.isOpen() then
		Ui.Motion.turnPage(screen, tabs.buttons[id].LayoutOrder > tabs.buttons[currentPage].LayoutOrder)
	end
	currentPage = id
	for pageId, page in pairs(pages) do
		page.Visible = pageId == id
	end
	tabs.select(id)
	if id == "Career" then
		refreshCareer()
	elseif id == "Collection" then
		refreshCollection()
	elseif id == "Upgrades" then
		refreshUpgrades()
	end
end

tabs = Ui.tabs(root, TABS, showPage)
local tabScale = new("UIScale", { Parent = tabs.frame })
journalWindow.setDefaultSelection(tabs.buttons.Journal)

for _, tab in ipairs(TABS) do
	pages[tab.Id] = new("Frame", {
		Name = tab.Id .. "Page",
		Position = UDim2.fromOffset(16, 0),
		Size = UDim2.new(1, -16, 1, 0),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = screen,
	})
end
refreshCareer = CareerPanel.mount(pages.Career)

-- «Выйти в лобби»: небольшая белая кнопка в правом нижнем углу страницы «Задачи», под списком игроков,
-- в стороне от вкладок и крестика. Первое нажатие просит подтвердить (3 с), второе — уходит (MatchServer, MatchAction).
-- При масштабе 0.75 высота кнопки остаётся больше 45 px.
local MatchAction = ReplicatedStorage:WaitForChild("SnowGame"):WaitForChild("Remotes"):WaitForChild("MatchAction")
local LEAVE_CONFIRM_TIME = 3
local LEAVE_H = 62
local leaveButton = Ui.button({
	Name = "LeaveMatch",
	Kind = "neutral",
	Icon = "Leave",
	IconSize = 36,
	Text = L("Hud.LeaveMatch"),
	TextSize = 20,
	Radius = Ui.Radius.button,
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -16, 1, -12),
	Size = UDim2.fromOffset(260, LEAVE_H),
	Parent = pages.Journal,
})
local leaveText = leaveButton:FindFirstChild("Text") :: TextLabel
local leaveArmedUntil = 0
local function refreshLeave()
	local status = player:GetAttribute("MatchSaveStatus")
	Ui.setKind(leaveButton, if status == "Saving" or status == "Saved" then "disabled" else "neutral")
	leaveText.Text = L(
		if status == "Failed"
			then "MatchEnd.RetrySave"
			elseif status == "Saving" then "MatchEnd.Saving"
			elseif status == "Saved" then "MatchEnd.Returning"
			elseif os.clock() < leaveArmedUntil then "Hud.LeaveConfirm"
			else "Hud.LeaveMatch"
	)
end
leaveButton.Activated:Connect(function()
	local status = player:GetAttribute("MatchSaveStatus")
	if status == "Saving" or status == "Saved" then
		return
	elseif status == "Failed" then
		MatchAction:FireServer("retry")
	elseif os.clock() < leaveArmedUntil then
		leaveArmedUntil = 0
		refreshLeave()
		MatchAction:FireServer("lobby")
	else
		leaveArmedUntil = os.clock() + LEAVE_CONFIRM_TIME
		refreshLeave()
		task.delay(LEAVE_CONFIRM_TIME, refreshLeave)
	end
end)
player:GetAttributeChangedSignal("MatchSaveStatus"):Connect(function()
	leaveArmedUntil = 0
	refreshLeave()
end)
refreshLeave()

-- Раскладка журнала под размер окна (правило масштаба в Ui.window)
applyJournalLayout = function(layout)
	local side = layout == "normal"
	local portrait = layout == "portrait"
	local w = if portrait
		then PORTRAIT.X
		elseif layout == "narrow" then NARROW_W
		elseif layout == "compact" then COMPACT_W
		else ROOT_W
	masthead.Visible = side
	binding.Visible = side
	holly.Visible = side
	rings.Visible = side
	-- Размер панели вкладок зависит от ширины окна и общего макета Ui.tabs.
	if side then
		tabs.setMode("column")
		tabScale.Scale = 1
		tabs.frame.Position = UDim2.fromOffset(12, 88)
		screen.Position = UDim2.fromOffset(306, 76)
		screen.Size = UDim2.new(1, -320, 1, -90)
	else
		tabs.setMode(if portrait then "portrait" elseif layout == "narrow" then "narrow" else "row")
		tabScale.Scale = if portrait then 1 else math.min(1, (w - 90) / tabs.frame.Size.X.Offset)
		tabs.frame.Position = UDim2.fromOffset(
			if portrait then 6 else 10,
			(TAB_ROW_H - tabs.frame.Size.Y.Offset * tabScale.Scale) / 2 + 2
		)
		screen.Position = UDim2.fromOffset(8, TAB_ROW_H + 4)
		screen.Size = UDim2.new(1, -16, 1, -TAB_ROW_H - 12)
	end
	closeButton.Position = UDim2.fromOffset(w - 38, 35)
	for _, page in pages do
		page.Position = UDim2.fromOffset(if portrait then 12 else 16, 0)
		page.Size = UDim2.new(1, if portrait then -24 else -16, 1, 0)
	end
	layoutColumns(portrait)
	if layoutWorkshop then
		layoutWorkshop(layout)
	end
	-- шапка и сетка «Коллекции» под выбранную раскладку
	if collectionLayout then
		collectionLayout(layout)
	end
end

local function pageTitle(page, x, text)
	return label({
		Position = UDim2.fromOffset(x, 10),
		Size = UDim2.new(1, -x - 20, 0, 36),
		Text = text,
		FontFace = Ui.Font.heavy,
		TextSize = Ui.TextSize.heading,
		TextColor3 = C.title,
		Parent = page,
	})
end

-- ---------- Журнал: задачи + игроки ----------
-- У списка задач и списка игроков своя прокрутка, в портретной раскладке они друг под другом.
local journalPage = pages.Journal
-- Небольшой запас под контур карточек и сглаживание при масштабировании.
local SCROLL_GUTTER = Ui.Stroke.card + 1
local function scrollPadding()
	return new("UIPadding", {
		PaddingLeft = UDim.new(0, SCROLL_GUTTER),
		PaddingRight = UDim.new(0, SCROLL_GUTTER),
		PaddingTop = UDim.new(0, SCROLL_GUTTER),
		PaddingBottom = UDim.new(0, SCROLL_GUTTER),
	})
end

local function journalColumn(xScale, xOffset, title, bottomPad)
	local col = new("Frame", {
		Position = UDim2.new(xScale, xOffset, 0, 0),
		Size = UDim2.new(if xScale == 0 then 0.55 else 0.45, -30, 1, 0),
		BackgroundTransparency = 1,
		Parent = journalPage,
	})
	local heading = label({
		Position = UDim2.fromOffset(0, 10),
		Size = UDim2.new(1, -88, 0, 36),
		Text = title,
		FontFace = Ui.Font.heavy,
		TextSize = Ui.TextSize.heading,
		TextColor3 = C.title,
		Parent = col,
	})
	local count = label({
		Name = "Count",
		Position = UDim2.new(1, -98, 0, 10),
		Size = UDim2.fromOffset(88, 36),
		Text = "",
		FontFace = Ui.Font.numbers,
		TextSize = 20,
		TextColor3 = C.green,
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = col,
	})
	local list = new("ScrollingFrame", {
		Position = UDim2.fromOffset(-SCROLL_GUTTER, 54 - SCROLL_GUTTER),
		Size = UDim2.new(1, 2 * SCROLL_GUTTER, 1, -62 - (bottomPad or 0) + 2 * SCROLL_GUTTER),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = C.ice,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		Parent = col,
	}, {
		new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
		scrollPadding(),
	})
	return list, count, heading
end
local taskList, taskDoneCount, taskHeading = journalColumn(0, 16, L("Journal.Tasks"))
local playerList, playerCount = journalColumn(0.55, 10, L("Journal.Players"), LEAVE_H + 16)
local columnRule = new("Frame", {
	Position = UDim2.new(0.55, -10, 0, 18),
	Size = UDim2.new(0, 1, 1, -36),
	BorderSizePixel = 0,
	BackgroundColor3 = Ui.Color.paperLine,
	Parent = journalPage,
})

layoutColumns = function(portrait)
	local left, right = taskList.Parent, playerList.Parent
	if portrait then
		-- Четыре задания и два портрета целиком. Каждый список прокручивается отдельно.
		left.Position = UDim2.fromOffset(8, 0)
		left.Size = UDim2.new(1, -16, 0, 326)
		right.Position = UDim2.fromOffset(8, 326)
		right.Size = UDim2.new(1, -16, 1, -326)
		columnRule.Position = UDim2.fromOffset(8, 326)
		columnRule.Size = UDim2.new(1, -16, 0, 1)
		leaveButton.Position = UDim2.new(1, -8, 1, -12)
		leaveButton.Size = UDim2.new(1, -16, 0, LEAVE_H)
	else
		left.Position = UDim2.fromOffset(16, 0)
		left.Size = UDim2.new(0.55, -30, 1, 0)
		right.Position = UDim2.new(0.55, 10, 0, 0)
		right.Size = UDim2.new(0.45, -30, 1, 0)
		columnRule.Position = UDim2.new(0.55, -10, 0, 18)
		columnRule.Size = UDim2.new(0, 1, 1, -36)
		leaveButton.Position = UDim2.new(1, -16, 1, -12)
		leaveButton.Size = UDim2.fromOffset(260, LEAVE_H)
	end
end

local taskRows = {}
local taskArt = {
	Collect = "ToolHandArt",
	Sell = "MelterArt",
	BuyShovel = "ToolShovelArt",
	ClearVeranda = "ChaletArt",
	UpgradeBackpack = "BackpackArt",
	ClearShed = "ShopArt",
	ClearYard = "SnowArt",
}
for i, t in ipairs(tasks) do
	local row = new("Frame", {
		LayoutOrder = i,
		Size = UDim2.new(1, -10, 0, 60),
		BackgroundTransparency = 1,
		BackgroundColor3 = Ui.Color.goldLight,
		Parent = taskList,
	}, { Ui.corner(4) })
	new("Frame", {
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = Ui.Color.paperLine,
		BorderSizePixel = 0,
		Parent = row,
	})
	local box = new("Frame", {
		Position = UDim2.fromOffset(7, 18),
		Size = UDim2.fromOffset(23, 23),
		BackgroundColor3 = Ui.Color.card,
		Parent = row,
	}, { Ui.corner(3), Ui.border(1, C.inkSoft) })
	local check = Ui.icon("Check", {
		Position = UDim2.fromOffset(-4, -10),
		Size = UDim2.fromOffset(36, 36),
		Rotation = -12,
		ImageColor3 = C.green,
		Visible = false,
		Parent = box,
	})
	Ui.icon(taskArt[t.id] or "JournalArt", {
		Position = UDim2.fromOffset(40, 6),
		Size = UDim2.fromOffset(48, 48),
		Parent = row,
	})
	local text = label({
		Position = UDim2.fromOffset(98, 0),
		Size = UDim2.new(1, -108, 1, 0),
		Text = t.text,
		TextScaled = true,
		Parent = row,
	}, { new("UITextSizeConstraint", { MinTextSize = 14, MaxTextSize = 20 }) })
	local progress = label({
		Position = UDim2.fromOffset(98, 32),
		Size = UDim2.new(1, -108, 0, 20),
		Text = "",
		TextSize = 18,
		FontFace = Ui.Font.medium,
		TextColor3 = C.green,
		Parent = row,
	})
	taskRows[i] = { frame = row, check = check, text = text, progress = progress }
end

-- На свободном месте под портретами — вклеенная в дневник открытка.
local keepsake = new("Frame", {
	Name = "Keepsake",
	LayoutOrder = MAX_PLAYERS + 1,
	Size = UDim2.new(1, -12, 0, 208),
	BackgroundTransparency = 1,
	Parent = playerList,
})
Ui.icon("ChaletArt", {
	Position = UDim2.new(0.5, -100, 0, 2),
	Size = UDim2.fromOffset(200, 200),
	Rotation = -6,
	Parent = keepsake,
})
Ui.art("Postmark", {
	Position = UDim2.new(0.5, 40, 0, 104),
	Size = UDim2.fromOffset(98, 98),
	Rotation = 9,
	Parent = keepsake,
})
local playerSlots = {}
for i = 1, MAX_PLAYERS do
	local slot = new("Frame", {
		LayoutOrder = i,
		Size = UDim2.new(1, -10, 0, 96),
		BackgroundTransparency = 1,
		Parent = playerList,
	})
	local avatar = new("ImageLabel", {
		Position = UDim2.fromOffset(4, 10),
		Size = UDim2.fromOffset(84, 84),
		BackgroundColor3 = Ui.Color.card,
		Image = "",
		Parent = slot,
	}, { Ui.corner(3), Ui.border(2, Ui.Color.card) })
	Ui.art("Tape", {
		Position = UDim2.fromOffset(14, -10),
		Size = UDim2.fromOffset(56, 18),
		Rotation = if i % 2 == 0 then 7 else -6,
		Parent = avatar,
	})
	local unknown = Ui.icon("Players", {
		Position = UDim2.fromOffset(22, 22),
		Size = UDim2.fromOffset(40, 40),
		ImageColor3 = C.inkSoft,
		Parent = avatar,
	})
	local name = label({
		Position = UDim2.fromOffset(103, 7),
		Size = UDim2.new(1, -103, 0, 28),
		Text = L("Journal.PlayerSlot", { n = i }),
		TextSize = 22,
		TextColor3 = C.gray,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = slot,
	})
	local stats = new("Frame", {
		Position = UDim2.fromOffset(103, 38),
		Size = UDim2.new(1, -103, 0, 56),
		BackgroundTransparency = 1,
		Parent = slot,
	})
	local function stat(icon, x, y, width)
		local row = new("Frame", {
			Position = UDim2.new(x, 0, 0, y),
			Size = UDim2.new(width, 0, 0, 26),
			BackgroundTransparency = 1,
			Parent = stats,
		})
		Ui.icon(icon, {
			Size = UDim2.fromOffset(26, 26),
			Parent = row,
		})
		return label({
			Position = UDim2.fromOffset(29, 0),
			Size = UDim2.new(1, -32, 0, 26),
			Text = "",
			TextScaled = true,
			TextWrapped = false,
			FontFace = Ui.Font.medium,
			Parent = row,
		}, { new("UITextSizeConstraint", { MinTextSize = 11, MaxTextSize = 20 }) })
	end
	playerSlots[i] = {
		avatar = avatar,
		unknown = unknown,
		name = name,
		frame = slot,
		cash = stat("CashArt", 0, 0, 0.35),
		snow = stat("SnowArt", 0.35, 0, 0.65),
		help = stat("ToolShovelArt", 0, 29, 1),
	}
end

local thumbCache = {}
local function getThumb(userId)
	if thumbCache[userId] ~= nil then
		return thumbCache[userId]
	end
	thumbCache[userId] = ""
	task.spawn(function()
		local ok, url = pcall(
			Players.GetUserThumbnailAsync,
			Players,
			userId,
			Enum.ThumbnailType.HeadShot,
			Enum.ThumbnailSize.Size150x150
		)
		if ok then
			thumbCache[userId] = url
		else
			thumbCache[userId] = nil -- попробуем ещё раз при следующем обновлении
		end
	end)
	return ""
end

getThumb(player.UserId) -- свой портрет запрашиваем заранее: к открытию журнала он уже загружен

-- ---------- Апгрейды ----------
-- Сначала Рука и рюкзак. Для каждого закрытого инструмента одна карточка с ролью и ценой.
local upgradesPage = pages.Upgrades
local Crystals = require(ReplicatedStorage.Shared:WaitForChild("Crystals"))
local EFFECT_ICONS = { hold = "GripArt", speed = "SpeedArt", range = "AimArt", width = "WidthArt" }
local TOOL_ART =
	{ Hand = "ToolHandArt", Shovel = "ToolShovelArt", Blower = "ToolSnowPusherArt", Vacuum = "ToolSnowblowerArt" }

-- Используем тот же расчёт параметров, что и сервер. Скорость дана относительно базового инструмента.
local function compareTag(key, now, after)
	local function amount(value)
		local n = string.format("%.2f", value):gsub("0+$", ""):gsub("%.$", "")
		return L("Upgrade.Tag." .. key, { value = n })
	end
	return if after then L("Upgrade.Compare", { a = amount(now), b = amount(after) }) else amount(now)
end

local function toolTag(item, levels, lv)
	local u = item.upgrade
	if u.Effect == "hold" then
		return L(if lv == 0 then "Upgrade.Tag.Hold" else "Upgrade.Bought")
	end
	local tool = config.getTool(item.toolId)
	local preview = table.clone(levels[item.toolId] or {})
	local function sample(level)
		preview[u.Id] = level
		local stats = config.getToolStats(tool, preview, Crystals.cutMultiplier(player))
		if u.Effect == "speed" then
			return stats.Speed * 100, "Cut"
		elseif u.Effect == "range" then
			return stats.Range, "Studs"
		elseif stats.StripWidth then
			return stats.StripWidth, "Studs"
		end
		return math.min(stats.HalfAngle, 85) * 2, "Angle"
	end
	local before, key = sample(lv)
	return compareTag(key, before, if lv < u.MaxLevel then sample(lv + 1) else nil)
end

local rawLevels, cachedLevels = nil, {}
local function decodeLevels()
	local raw = player:GetAttribute("ToolUpgrades") or "{}"
	if raw ~= rawLevels then
		rawLevels = raw
		local ok, all = pcall(HttpService.JSONDecode, HttpService, raw)
		cachedLevels = ok and type(all) == "table" and all or {}
	end
	return cachedLevels
end

local function ownsTool(toolId)
	return Guidance.ownsTool(player, toolId)
end

-- string.upper не трогает кириллицу: а-я → А-Я, ё → Ё
local function upperRu(s: string): string
	local out = {}
	for _, code in utf8.codes(s) do
		if code >= 0x430 and code <= 0x44F then
			code -= 0x20
		elseif code == 0x451 then
			code = 0x401
		elseif code >= 97 and code <= 122 then
			code -= 32
		end
		table.insert(out, utf8.char(code))
	end
	return table.concat(out)
end

local UPGRADE_ROWS = {}
for _, tool in ipairs(config.Tools) do
	local items = {}
	local toolName = L("Tool." .. tool.Id)
	for _, u in ipairs(tool.Upgrades or {}) do
		local key = "Upgrade." .. tool.Id .. "." .. u.Id
		table.insert(items, {
			kind = "tool",
			toolId = tool.Id,
			toolName = toolName,
			upgrade = u,
			name = L(key .. ".Name"),
			desc = L(key .. ".Desc"),
			icon = EFFECT_ICONS[u.Effect] or "UpgradeArt",
		})
	end
	table.insert(UPGRADE_ROWS, { category = upperRu(toolName), toolId = tool.Id, tool = tool, items = items })
end
table.insert(UPGRADE_ROWS, 2, {
	category = L("Upgrade.Backpack.Category"),
	items = {
		{
			kind = "backpack",
			id = "BackpackCapacity",
			name = L("Upgrade.Backpack.Name"),
			icon = "BackpackArt",
			desc = L("Upgrade.Backpack.Desc"),
		},
	},
})

-- Список инструментов прокручивается, выбранная модификация с ценой и кнопкой покупки остаётся на месте.
local selectedUpgrade = nil
local descTitle, descTag, descText, descIcon, levelText, levelPips, walletLabel, buyPrice
local sawChoice = false
local function hasToolChoice()
	return ownsTool("Shovel") and not ownsTool("Blower") and not ownsTool("Vacuum")
end

local function selectUpgrade(item)
	local changed = selectedUpgrade and selectedUpgrade ~= item
	selectedUpgrade = item
	refreshUpgrades()
	if changed and journalWindow.isOpen() and not Ui.Motion.reduced() then
		descIcon.Rotation = -13
		Ui.Motion.tween(descIcon, 0.26, { Rotation = 0 }, Enum.EasingStyle.Back)
	end
end

-- Состояние карточки инструмента: уровень, цена следующего, открыт ли (инструмент куплен)
local function toolUpgradeState(item, levels)
	local u = item.upgrade
	local lv = levels[item.toolId] and tonumber(levels[item.toolId][u.Id]) or 0
	local nextPrice = config.getToolUpgradePrice(u, lv)
	return lv, nextPrice, ownsTool(item.toolId)
end

local DETAIL_W = 288
local ROW_LABEL_H = 26
local CARD_H = 68

local upgradeList = new("ScrollingFrame", {
	Name = "Rows",
	Position = UDim2.fromOffset(14 - SCROLL_GUTTER, 12 - SCROLL_GUTTER),
	Size = UDim2.new(1, -(DETAIL_W + 14 + 12 + 14) + 2 * SCROLL_GUTTER, 1, -24 + 2 * SCROLL_GUTTER),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ClipsDescendants = true,
	ScrollBarThickness = 6,
	ScrollBarImageColor3 = C.ice,
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	CanvasSize = UDim2.new(),
	Parent = upgradesPage,
}, {
	new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	scrollPadding(),
})

for r, rowData in ipairs(UPGRADE_ROWS) do
	local row = new("Frame", {
		Name = "Row" .. r,
		LayoutOrder = r,
		Size = UDim2.new(1, -12, 0, ROW_LABEL_H + CARD_H + 4),
		BackgroundTransparency = 1,
		Parent = upgradeList,
	})
	label({
		Position = UDim2.fromOffset(4, 0),
		Size = UDim2.new(1, -8, 0, ROW_LABEL_H),
		Text = rowData.category,
		FontFace = Ui.Font.heavy,
		TextSize = 19,
		TextColor3 = C.green,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = row,
	})
	local cardsRow = new("Frame", {
		Position = UDim2.fromOffset(2, ROW_LABEL_H + 2),
		Size = UDim2.new(1, -4, 0, CARD_H),
		BackgroundTransparency = 1,
		Parent = row,
	}, {
		new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, 8),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})

	rowData.cards = cardsRow
	if rowData.tool and rowData.tool.Price > 0 then
		local tool = rowData.tool
		local offer = Ui.card({
			Name = "Goal_" .. tool.Id,
			Position = cardsRow.Position,
			Size = cardsRow.Size,
			Parent = row,
		}, true)
		rowData.offer = offer
		Ui.icon(TOOL_ART[tool.Id], {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 8, 0.5, 0),
			Size = UDim2.fromOffset(56, 56),
			Parent = offer,
		})
		rowData.role = label({
			Name = "Role",
			Position = UDim2.fromOffset(74, 6),
			Size = UDim2.new(1, -177, 1, -12),
			FontFace = Ui.Font.medium,
			Text = L(
				"Upgrade." .. tool.Id .. ".Role",
				{ pct = math.round(config.ManholePayRatio * 100), n = tool.StripWidth }
			),
			TextColor3 = C.ink,
			TextWrapped = true,
			TextScaled = true,
			Parent = offer,
		}, { new("UITextSizeConstraint", { MaxTextSize = 19, MinTextSize = 13 }) })
		rowData.symbol = Ui.icon("CashArt", {
			Position = UDim2.new(1, -94, 0.5, -19),
			Size = UDim2.fromOffset(38, 38),
			Parent = offer,
		})
		rowData.priceLabel = label({
			Name = "Price",
			Position = UDim2.new(1, -49, 0, 0),
			Size = UDim2.new(0, 45, 1, 0),
			Text = Ui.number(Guidance.price(player, tool)),
			TextSize = 21,
			FontFace = Ui.Font.heavy,
			Parent = offer,
		})
		offer.Activated:Connect(function()
			selectUpgrade(rowData)
		end)
	end
	for j, item in ipairs(rowData.items) do
		local card = Ui.card({
			Name = item.kind == "tool" and ("Card_" .. item.toolId .. "_" .. item.upgrade.Id) or ("Card_" .. item.id),
			LayoutOrder = j,
			Size = if item.kind == "backpack" then UDim2.fromScale(1, 1) else UDim2.new(1 / 3, -6, 1, 0),
			Parent = cardsRow,
		}, true)
		item.card = card
		local isBag = item.kind == "backpack"
		local textLeft = if isBag then 74 else 50
		local nameLeft = if isBag then textLeft else 6
		item.iconLabel = Ui.icon(item.icon, {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, if isBag then 8 else 6, 0.5, if isBag then 0 else 11),
			Size = if isBag then UDim2.fromOffset(56, 56) else UDim2.fromOffset(40, 40),
			Parent = card,
		})
		item.nameLabel = label({
			Position = UDim2.fromOffset(nameLeft, 4),
			Size = UDim2.new(1, -nameLeft - 6, 0, 24),
			TextXAlignment = if isBag then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center,
			Text = item.name,
			FontFace = Ui.Font.heavy,
			TextScaled = true,
			Parent = card,
		}, { new("UITextSizeConstraint", { MaxTextSize = 19, MinTextSize = 12 }) })
		-- цена следующего уровня, «МАКС» или «КУПЛЕНО»; у рюкзака ещё уровень
		item.priceLabel = label({
			Position = UDim2.fromOffset(textLeft, if isBag then 34 else 28),
			Size = UDim2.new(1, -textLeft - 6, 0, 22),
			Text = "",
			TextScaled = true,
			TextColor3 = C.inkSoft,
			Parent = card,
		}, { new("UITextSizeConstraint", { MaxTextSize = 18, MinTextSize = 12 }) })
		-- Полоска уровней внизу карточки (у разового «Удержания» — одно деление)
		item.pips = {}
		if item.kind == "tool" then
			local n = item.upgrade.MaxLevel
			local strip = new("Frame", {
				Position = UDim2.new(0, textLeft, 1, -14),
				Size = UDim2.new(1, -textLeft - 6, 0, 7),
				BackgroundTransparency = 1,
				Parent = card,
			}, {
				new("UIListLayout", {
					FillDirection = Enum.FillDirection.Horizontal,
					Padding = UDim.new(0, 4),
					SortOrder = Enum.SortOrder.LayoutOrder,
				}),
			})
			for k = 1, n do
				item.pips[k] = new("Frame", {
					LayoutOrder = k,
					Size = UDim2.new(1 / n, -4, 1, 0),
					BackgroundColor3 = Ui.Color.surfaceLine,
					Parent = strip,
				}, { Ui.corner(3) })
			end
		end
		card.Activated:Connect(function()
			selectUpgrade(item)
		end)
	end
end

-- Блок описания справа: название, эффект, текст, деньги игрока, кнопка покупки
local detail = new("Frame", {
	BackgroundColor3 = Ui.Color.card,
	Name = "Detail",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -14, 0, 12),
	Size = UDim2.new(0, DETAIL_W, 1, -24),
	Parent = upgradesPage,
}, { Ui.corner(Ui.Radius.card) })
Ui.paper(detail)

-- На большом листе помещается эскиз инструмента в клетку, под ним — данные модификации.
local blueprint = new("Frame", {
	Name = "Blueprint",
	Size = UDim2.new(1, -16, 0, 160),
	Position = UDim2.fromOffset(8, 8),
	BackgroundColor3 = Ui.Color.nightRaised,
	Parent = detail,
}, { Ui.corner(6) })
for i = 1, 13 do
	local function rule(position, size)
		new("Frame", {
			Position = position,
			Size = size,
			BackgroundColor3 = Ui.Color.textSoft,
			BackgroundTransparency = if i % 4 == 0 then 0.76 else 0.90,
			BorderSizePixel = 0,
			Parent = blueprint,
		})
	end
	rule(UDim2.fromOffset(i * 20 - 4, 0), UDim2.new(0, 1, 1, 0))
	if i < 8 then
		rule(UDim2.fromOffset(0, i * 20), UDim2.new(1, 0, 0, 1))
	end
end
local upgradeArt = Ui.icon("BackpackArt", {
	Name = "Art",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(148, 148),
	Parent = blueprint,
})
Ui.art("Tape", {
	Position = UDim2.fromOffset(-8, -4),
	Size = UDim2.fromOffset(68, 24),
	Rotation = -18,
	Parent = blueprint,
})
descIcon = Ui.icon("UpgradeArt", {
	Name = "Icon",
	Position = UDim2.fromOffset(12, 12),
	Size = UDim2.fromOffset(64, 64),
	Parent = detail,
})
descTitle = label({
	Position = UDim2.fromOffset(86, 12),
	Size = UDim2.new(1, -98, 0, 30),
	Text = "",
	FontFace = Ui.Font.heavy,
	TextScaled = true,
	Parent = detail,
}, { new("UITextSizeConstraint", { MaxTextSize = 24, MinTextSize = Ui.TextSize.caption }) })
descTag = label({
	Position = UDim2.fromOffset(86, 46),
	Size = UDim2.new(1, -98, 0, 28),
	BackgroundColor3 = C.greenSoft,
	BackgroundTransparency = 0,
	Text = "",
	TextScaled = true,
	TextColor3 = C.green,
	TextXAlignment = Enum.TextXAlignment.Center,
	Parent = detail,
}, {
	Ui.corner(8),
	new("UITextSizeConstraint", { MaxTextSize = 18, MinTextSize = 12 }),
	new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }),
})
descText = label({
	FontFace = Ui.Font.medium,
	Position = UDim2.fromOffset(14, 88),
	Size = UDim2.new(1, -28, 1, -88 - 158),
	Text = "",
	TextSize = 20,
	TextColor3 = C.ink,
	TextWrapped = true,
	TextYAlignment = Enum.TextYAlignment.Top,
	Parent = detail,
}, { new("UITextSizeConstraint", { MaxTextSize = 20, MinTextSize = 14 }) })
descText.TextScaled = true -- в низкой раскладке длинное описание мельчает, а не обрезается
-- уровень: подпись и крупные деления
levelText = label({
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 14, 1, -128),
	Size = UDim2.new(1, -28, 0, 22),
	Text = "",
	FontFace = Ui.Font.heavy,
	TextScaled = true,
	Parent = detail,
}, { new("UITextSizeConstraint", { MaxTextSize = 18, MinTextSize = 12 }) })
local levelStrip = new("Frame", {
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 14, 1, -110),
	Size = UDim2.new(1, -28, 0, 12),
	BackgroundTransparency = 1,
	Parent = detail,
}, {
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 6),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}),
})
levelPips = {}
for k = 1, config.BackpackMaxLevel do
	levelPips[k] = new("Frame", {
		LayoutOrder = k,
		BackgroundColor3 = Ui.Color.surfaceLine,
		Parent = levelStrip,
	}, { Ui.corner(6) })
end
-- Уровень lv из max делений; max = 0 прячет деления.
local function setDetailLevel(text, lv, max)
	levelText.Text = text
	for k, pip in ipairs(levelPips) do
		pip.Visible = k <= max
		if max > 0 then
			pip.Size = UDim2.new(1 / max, -6 + 6 / max, 1, 0)
		end
		pip.BackgroundColor3 = k <= lv and C.green or Ui.Color.surfaceLine
	end
end
local walletCaption = label({
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 14, 1, -80),
	Size = UDim2.new(0.5, -14, 0, 24),
	Text = L("Upgrade.YourCash"),
	TextSize = 18,
	TextColor3 = C.inkSoft,
	Parent = detail,
})
walletLabel = label({
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -14, 1, -80),
	Size = UDim2.new(0.5, -14, 0, 24),
	Text = "",
	FontFace = Ui.Font.numbers,
	TextScaled = true,
	TextXAlignment = Enum.TextXAlignment.Right,
	Parent = detail,
}, { new("UITextSizeConstraint", { MaxTextSize = 20, MinTextSize = 12 }) })
buyPrice = Ui.priceButton("CashArt", {
	Name = "BuyButton",
	TextSize = 21,
	IconSize = 30,
	Radius = Ui.Radius.button,
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -12),
	Size = UDim2.new(1, -24, 0, 60),
	Parent = detail,
})

local trackButton = Ui.button({
	Name = "Track",
	Kind = "primary",
	Icon = "MapArt",
	Text = L("Upgrade.Track"),
	TextSize = 18,
	IconSize = 30,
	AnchorPoint = buyPrice.button.AnchorPoint,
	Position = buyPrice.button.Position,
	Size = buyPrice.button.Size,
	Parent = detail,
})
-- В короткой раскладке уровень и баланс занимают одну строку.
-- Для описания остаётся 80 точек даже при высоте листа 310.
layoutWorkshop = function(layout)
	local tall = layout == "normal"
	local portrait = layout == "portrait"
	local short = layout == "narrow" or portrait
	-- Три ряда над выбранным улучшением. Выбор и покупка доступны одновременно.
	if portrait then
		upgradeList.Position = UDim2.fromOffset(4 - SCROLL_GUTTER, 12 - SCROLL_GUTTER)
		upgradeList.Size = UDim2.new(1, -8 + 2 * SCROLL_GUTTER, 0, 326 + 2 * SCROLL_GUTTER)
		detail.Position = UDim2.new(1, -4, 0, 350)
		detail.Size = UDim2.new(1, -8, 1, -362)
	else
		upgradeList.Position = UDim2.fromOffset(14 - SCROLL_GUTTER, 12 - SCROLL_GUTTER)
		upgradeList.Size = UDim2.new(1, -(DETAIL_W + 40) + 2 * SCROLL_GUTTER, 1, -24 + 2 * SCROLL_GUTTER)
		detail.Position = UDim2.new(1, -14, 0, 12)
		detail.Size = UDim2.new(0, DETAIL_W, 1, -24)
	end
	local cardH = if portrait then 74 else CARD_H
	for _, row in UPGRADE_ROWS do
		row.cards.Parent.Size = UDim2.new(1, -12, 0, ROW_LABEL_H + cardH + 4)
		row.cards.Size = UDim2.new(1, -4, 0, cardH)
		if row.offer then
			row.offer.Size = row.cards.Size
		end
		for _, item in row.items do
			if item.kind == "tool" then
				item.nameLabel.Position = UDim2.fromOffset(6, if portrait then 1 else 4)
				item.nameLabel.Size = UDim2.new(1, -12, 0, if portrait then 32 else 24)
				item.iconLabel.Position = UDim2.fromOffset(6, cardH - 23)
				item.priceLabel.Position = UDim2.fromOffset(50, if portrait then 34 else 28)
			end
		end
	end
	blueprint.Visible = tall
	local y = if tall then 182 elseif short then 6 else 12
	descIcon.Position = UDim2.fromOffset(14, y)
	descTitle.Position = UDim2.fromOffset(86, y)
	descTag.Position = UDim2.fromOffset(86, y + 34)
	local textY = y + (if short then 68 else 76)
	descText.Position = UDim2.fromOffset(14, textY)
	descText.Size = UDim2.new(1, -28, 1, -(textY + (if short then 132 else 158)))
	levelText.Position = UDim2.new(0, 14, 1, if short then -106 else -128)
	levelText.Size = UDim2.new(if short then 0.59 else 1, if short then -16 else -28, 0, 24)
	levelStrip.Position = UDim2.new(0, 14, 1, if short then -88 else -110)
	walletCaption.Visible = not short
	walletLabel.Position = UDim2.new(1, -14, 1, if short then -106 else -80)
	walletLabel.Size = UDim2.new(if short then 0.41 else 0.5, -14, 0, 24)
end

trackButton.Visible = false
trackButton.Activated:Connect(function()
	local row = selectedUpgrade
	if row and row.offer and not ownsTool(row.toolId) then
		Guidance.toggleTarget(row.toolId)
		refreshUpgrades()
	end
end)

buyPrice.button.Activated:Connect(function()
	local item = selectedUpgrade
	if not item then
		return
	end
	if item.kind == "backpack" then
		local price = getBackpackUpgrade()
		if price and getStat("Cash") >= price then
			buyRemote:FireServer("BackpackCapacity")
		end
	elseif item.kind == "tool" then
		local _, nextPrice, open = toolUpgradeState(item, decodeLevels())
		if open and nextPrice and getStat("Cash") >= nextPrice then
			buyToolUpgradeRemote:FireServer(item.toolId, item.upgrade.Id)
		end
	end
end)

-- ---------- Коллекция ----------
-- Ненайденные вещи оставляют силуэты. Секретный предмет до открытия скрыт полностью.
local collectionPage = pages.Collection
local collectionRows = {}

local collectionHead = new("Frame", {
	Name = "Head",
	Position = UDim2.fromOffset(16, 10),
	Size = UDim2.new(1, -32, 0, 104),
	BackgroundTransparency = 1,
	Parent = collectionPage,
})
label({
	Name = "Title",
	Size = UDim2.new(1, -236, 0, 34),
	Text = L("Collection.Title"),
	FontFace = Ui.Font.heavy,
	TextSize = Ui.TextSize.heading,
	TextColor3 = C.title,
	Parent = collectionHead,
})
local collectionInfo = label({
	Name = "Text",
	Position = UDim2.fromOffset(0, 36),
	Size = UDim2.new(1, -236, 1, -36),
	Text = "",
	FontFace = Ui.Font.medium,
	TextScaled = true,
	TextWrapped = true,
	TextYAlignment = Enum.TextYAlignment.Top,
	TextColor3 = C.inkSoft,
	Parent = collectionHead,
}, { new("UITextSizeConstraint", { MaxTextSize = 19, MinTextSize = 14 }) })

local foundBox = new("Frame", {
	BackgroundColor3 = Ui.Color.card,
	BackgroundTransparency = 0.1,
	Name = "Found",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.fromScale(1, 0),
	Size = UDim2.new(0, 220, 1, 0),
	Parent = collectionHead,
}, { Ui.corner(7), Ui.border(1, Ui.Color.paperLine) })
Ui.art("Seam", {
	Size = UDim2.fromScale(1, 1),
	ScaleType = Enum.ScaleType.Stretch,
	ImageTransparency = 0.35,
	Parent = foundBox,
})
label({
	Name = "Caption",
	Position = UDim2.fromOffset(14, 6),
	Size = UDim2.new(0.5, -14, 0.55, 0),
	Text = L("Collection.Found"),
	FontFace = Ui.Font.heavy,
	TextSize = 18,
	TextColor3 = C.inkSoft,
	Parent = foundBox,
})
local collectionCount = label({
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -14, 0, 6),
	Size = UDim2.new(0.5, -14, 0.55, 0),
	Text = "0 / " .. #finds.Items,
	FontFace = Ui.Font.numbers,
	TextSize = 30,
	TextColor3 = C.title,
	TextXAlignment = Enum.TextXAlignment.Right,
	Parent = foundBox,
})
local collectionBar, setCollectionBar = Ui.bar({
	Name = "Bar",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -25),
	Size = UDim2.new(1, -28, 0, 9),
	BackgroundColor3 = Ui.Color.surfaceLine,
	Parent = foundBox,
})

local collectionList = new("ScrollingFrame", {
	Name = "Cards",
	Position = UDim2.fromOffset(12, 122),
	Size = UDim2.new(1, -24, 1, -130),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 6,
	ScrollBarImageColor3 = C.ice,
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	CanvasSize = UDim2.new(),
	Parent = collectionPage,
}, {
	new("UIGridLayout", {
		CellSize = UDim2.new(1 / 3, -32 / 3, 0, 112),
		CellPadding = UDim2.fromOffset(10, 10),
		FillDirectionMaxCells = 3,
		SortOrder = Enum.SortOrder.LayoutOrder,
	}),
	-- отступы, чтобы контур крайних карточек не срезался краем прокрутки
	new("UIPadding", {
		PaddingTop = UDim.new(0, 4),
		PaddingLeft = UDim.new(0, 4),
		PaddingRight = UDim.new(0, 10),
		PaddingBottom = UDim.new(0, 6),
	}),
})
local collectionGrid = collectionList:FindFirstChildOfClass("UIGridLayout")

for i, item in ipairs(finds.Items) do
	local entry = new("Frame", {
		Name = "Find_" .. item.Id,
		LayoutOrder = i,
		BackgroundTransparency = 1,
		Parent = collectionList,
	})
	local photo = new("Frame", {
		Name = "Photo",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 7, 0.5, 0),
		Size = UDim2.fromOffset(100, 106),
		Rotation = ({ -4, 2, -2, 4 })[1 + (i - 1) % 4],
		BackgroundColor3 = Ui.Color.card,
		Parent = entry,
	}, { Ui.corner(2), Ui.border(1, Ui.Color.paperLine) })
	local plate = new("Frame", {
		Position = UDim2.fromOffset(6, 6),
		Size = UDim2.fromOffset(88, 88),
		BackgroundColor3 = C.paper,
		Parent = photo,
	})
	local icon = Ui.icon(if item.Hidden then "Question" else item.Icon, {
		Position = UDim2.fromOffset(5, 5),
		Size = UDim2.fromOffset(78, 78),
		Parent = plate,
	})
	Ui.art("Tape", {
		Position = UDim2.fromOffset(22, -9),
		Size = UDim2.fromOffset(56, 18),
		Rotation = if i % 2 == 0 then -7 else 8,
		Parent = photo,
	})
	Ui.art("BrassCorner", {
		Position = UDim2.fromOffset(-3, -3),
		Size = UDim2.fromOffset(23, 23),
		Parent = photo,
	})
	local check = Ui.art("Seal", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(86, 91),
		Size = UDim2.fromOffset(42, 42),
		Parent = photo,
	})
	local nameLabel = label({
		Position = UDim2.new(0, 122, 0.5, -38),
		Size = UDim2.new(1, -127, 0, 46),
		FontFace = Ui.Font.heavy,
		TextScaled = true,
		TextWrapped = true,
		Text = "",
		Parent = entry,
	}, { new("UITextSizeConstraint", { MinTextSize = 14, MaxTextSize = 21 }) })
	local statusLabel = label({
		Position = UDim2.new(0, 122, 0.5, 11),
		Size = UDim2.new(1, -127, 0, 24),
		Text = "",
		TextScaled = true,
		FontFace = Ui.Font.medium,
		Parent = entry,
	}, { new("UITextSizeConstraint", { MinTextSize = 12, MaxTextSize = 17 }) })
	collectionRows[i] = {
		item = item,
		photoScale = new("UIScale", { Parent = photo }),
		frame = plate,
		icon = icon,
		name = nameLabel,
		status = statusLabel,
		check = check,
	}
end

collectionLayout = function(layout)
	local small = layout ~= "normal"
	local short = layout == "narrow"
	local portrait = layout == "portrait"
	local headH = if portrait then 174 elseif small then 88 else 104
	local title = collectionHead:FindFirstChild("Title")
	local copy = collectionHead:FindFirstChild("Text")
	local caption = foundBox:FindFirstChild("Caption")
	title.Size = UDim2.new(1, if portrait then 0 else -236, 0, 34)
	copy.Size = if portrait then UDim2.new(1, 0, 0, 76) else UDim2.new(1, -236, 1, -36)
	foundBox.Position = if portrait then UDim2.new(1, 0, 0, 116) else UDim2.fromScale(1, 0)
	foundBox.Size = if portrait then UDim2.new(1, 0, 0, 58) else UDim2.new(0, 220, 1, 0)
	collectionCount.Size = if portrait then UDim2.new(0, 84, 1, -12) else UDim2.new(0.5, -14, 0.55, 0)
	caption.Size = if portrait then UDim2.new(0, 104, 1, -12) else UDim2.new(0.5, -14, 0.55, 0)
	collectionBar.Position = if portrait then UDim2.new(0.5, 8, 0.5, 5) else UDim2.new(0.5, 0, 1, -25)
	collectionBar.Size = UDim2.new(1, if portrait then -226 else -28, 0, 9)
	for _, row in collectionRows do
		local photo = row.frame.Parent
		if portrait then
			-- В двух колонках подписи под снимком, чтобы длинное имя не сжималось до мелкого кегля.
			photo.Position = UDim2.new(0.5, -50, 0, 62)
			row.photoScale.Scale = 1
			row.name.Position = UDim2.fromOffset(0, 120)
			row.status.Position = UDim2.fromOffset(0, 151)
			row.name.Size = UDim2.new(1, 0, 0, 30)
			row.status.Size = UDim2.new(1, 0, 0, 24)
		else
			photo.Position = UDim2.new(0, 7, 0.5, 0)
			row.photoScale.Scale = if short then 0.71 elseif small then 0.9 else 1
			local left = if short then 92 elseif small then 110 else 122
			row.name.Position = UDim2.new(0, left, 0.5, -38)
			row.status.Position = UDim2.new(0, left, 0.5, 11)
			row.name.Size = UDim2.new(1, -left - 5, 0, 46)
			row.status.Size = UDim2.new(1, -left - 5, 0, 24)
		end
		for _, text in { row.name, row.status } do
			text.TextXAlignment = if portrait then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left
		end
	end
	collectionHead.Size = UDim2.new(1, -32, 0, headH)
	collectionList.Position = UDim2.fromOffset(12, headH + 13)
	collectionList.Size = UDim2.new(1, -24, 1, -(headH + 21))
	collectionGrid.FillDirectionMaxCells = if portrait then 2 else 3
	collectionGrid.CellSize = if portrait
		then UDim2.new(0.5, -8, 0, 178)
		else UDim2.new(1 / 3, -32 / 3, 0, if short then 90 elseif small then 116 else 129)
end

local lastAlbum = player:GetAttribute("Collection")
refreshCollection = function()
	local have = string.split(player:GetAttribute("Collection") or "", ",")
	local lead, area = player:GetAttribute("CollectionClueItem"), player:GetAttribute("CollectionClueZone")
	local hasLead = lead and area and not table.find(have, lead)
	collectionInfo.Text = if hasLead
		then L("Collection.LeadBody", { item = L("Find.Item." .. lead), zone = L("Zone." .. area) })
		elseif workspace:GetAttribute("HouseOrder") == "Departure" then L("Order.NoFinds")
		else (string.gsub(L("Collection.Text", { n = finds.SetCrystals }), "\n+", " "))
	local count = 0
	for i, row in collectionRows do
		local found = table.find(have, row.item.Id) ~= nil
		if found then
			count += 1
		end
		local hidden = row.item.Hidden and not found
		local marked = hasLead and row.item.Id == lead
		row.frame.BackgroundColor3 = if marked
			then Ui.Color.gold:Lerp(Ui.Color.card, 0.6)
			elseif found then row.item.Color:Lerp(Ui.Color.card, 0.8)
			else Ui.Color.paperShade
		Ui.setIcon(row.icon, if hidden then "Question" else row.item.Icon)
		row.icon.ImageColor3 = if found then C.white else C.ink
		row.icon.ImageTransparency = if found or marked then 0 else 0.6
		if found and lastAlbum ~= nil and not row.check.Visible then
			row.unstamped = true
		end
		row.check.Visible = found
		if row.unstamped and found and currentPage == "Collection" and journalWindow.isOpen() then
			row.unstamped = false
			Ui.Motion.stamp(row.check)
		end
		row.name.Text = if found or marked
			then L("Find.Item." .. row.item.Id)
			elseif hidden then L("Collection.Unknown")
			else string.format("%02d", i)
		row.name.TextColor3 = if found then C.ink else C.inkSoft
		row.status.Text = if marked
			then L("Zone." .. area)
			else L(if found then "Collection.Have" else "Collection.NotFound")
		row.status.TextColor3 = if found then C.green else C.inkSoft
	end
	lastAlbum = player:GetAttribute("Collection")
	collectionCount.Text = count .. " / " .. #finds.Items
	setCollectionBar(count / #finds.Items, Ui.Color.green)
end
for _, key in { "Collection", "CollectionClueItem", "CollectionClueZone" } do
	player:GetAttributeChangedSignal(key):Connect(refreshCollection)
end
workspace:GetAttributeChangedSignal("HouseOrder"):Connect(refreshCollection)
refreshCollection()

-- Один раз на старте напомнить о цели. Подсказка появляется только после назначения реального предмета.
do
	local announced = false
	local function remind()
		if announced or workspace:GetAttribute("MatchState") ~= "playing" or not Career.read(player) then
			return
		end
		local item, area = player:GetAttribute("CollectionClueItem"), player:GetAttribute("CollectionClueZone")
		local order = workspace:GetAttribute("HouseOrder")
		local focus = player:GetAttribute("CareerFocus")
		if item and area then
			announced = true
			Toasts.get()
				.show(
					L("Collection.Lead", { item = L("Find.Item." .. item), zone = L("Zone." .. area) }),
					"info",
					"MittensArt"
				)
		elseif focus and order and Career.fitsOrder(focus, order) then
			local goal = Career.personalGoal(player, order)
			if goal then
				announced = true
				Toasts.get().show(goal, "info", "Star")
			end
		end
	end
	task.delay(3, function()
		remind()
		if not announced then
			player:GetAttributeChangedSignal("CollectionClueItem"):Connect(remind)
			player:GetAttributeChangedSignal("CollectionClueZone"):Connect(remind)
			workspace:GetAttributeChangedSignal("MatchState"):Connect(remind)
		end
	end)
end

-- ---------- Подсказки ----------
-- Список на всю страницу; строка растёт по высоте под свой текст, у каждой подсказки своя иконка
local tipsPage = pages.Tips
pageTitle(tipsPage, 22, L("Journal.TipsTitle"))
Ui.art("Postmark", {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -22, 0, 0),
	Size = UDim2.fromOffset(56, 56),
	Rotation = 9,
	Parent = tipsPage,
})
local TIPS = {
	{ "Tip.Hand", "ToolHand" },
	{ "Tip.Shed", "Shop" },
	{ "Tip.Backpack", "Backpack" },
	{ "Tip.BackpackUpgrades", "DeepPockets" },
	{ "Tip.Pusher", "ToolSnowPusher" },
	{ "Tip.Manhole", "Melter", { pct = math.round(config.ManholePayRatio * 100) } },
	{ "Tip.Snowblower", "ToolSnowblower" },
	{ "Tip.YardClean", "Chalet" },
	{ "Tip.Together", "Invite" },
	{ "Tip.MatchEnd", "Star" },
}
local tipsList = new("ScrollingFrame", {
	Position = UDim2.fromOffset(16, 56),
	Size = UDim2.new(1, -28, 1, -64),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 6,
	ScrollBarImageColor3 = C.ice,
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	CanvasSize = UDim2.new(),
	Parent = tipsPage,
}, {
	new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	new("UIPadding", {
		PaddingTop = UDim.new(0, 4),
		PaddingLeft = UDim.new(0, 4),
		PaddingRight = UDim.new(0, 12),
		PaddingBottom = UDim.new(0, 6),
	}),
})
for i, tip in ipairs(TIPS) do
	local row = new("Frame", {
		Name = "Tip" .. i,
		LayoutOrder = i * 2 - 1,
		Size = UDim2.new(1, 0, 0, 0),
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = tipsList,
	})
	new("Frame", {
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = Ui.Color.paperLine,
		BorderSizePixel = 0,
		Parent = row,
	})
	Ui.icon(tip[2] .. "Art", {
		Position = UDim2.fromOffset(6, 10),
		Size = UDim2.fromOffset(64, 64),
		Rotation = if i % 2 == 0 then 4 else -4,
		Parent = row,
	})
	local tipText = label({
		Position = UDim2.fromOffset(88, 12),
		Size = UDim2.new(1, -100, 0, 62),
		AutomaticSize = Enum.AutomaticSize.Y,
		Text = L(tip[1], tip[3]),
		FontFace = Ui.Font.medium,
		TextSize = 20,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Center,
		Parent = row,
	})
	if tip[1] == "Tip.Hand" then
		Guidance.watchInput(function()
			local mode = Guidance.inputMode()
			tipText.Text = if mode == Enum.PreferredInput.Touch
				then L("Tip.HandTouch")
				elseif mode == Enum.PreferredInput.Gamepad then L("Tip.HandPad", { key = padKey("RT", "R2") })
				elseif mode == Enum.PreferredInput.MicroGamepad then L("Hud.ConnectPad")
				else L("Tip.Hand")
		end)
	elseif tip[1] == "Tip.MatchEnd" then
		local function refreshOrderTip()
			local short = workspace:GetAttribute("HouseOrder") == "Departure"
			taskHeading.Text = L(if short then "Journal.PersonalTasks" else "Journal.Tasks")
			tipText.Text = L(if short then "Tip.DepartureEnd" else "Tip.MatchEnd")
			row.LayoutOrder = if short then 2 else i * 2 - 1
		end
		workspace:GetAttributeChangedSignal("HouseOrder"):Connect(refreshOrderTip)
		refreshOrderTip()
	end
end

-- ============================================================
-- Открытие / закрытие (само окно — Ui.window: анимация, затемнение, ButtonB на геймпаде)
-- ============================================================
onJournalOpen = function()
	Toasts.get().setCompact(true)
	-- Окно чата слева по центру налезает на вкладки журнала — пока журнал открыт, прячем его
	local chatWindow = TextChatService:FindFirstChildOfClass("ChatWindowConfiguration")
	if chatWindow then
		chatWindow.Enabled = false
	end
	if not currentPage then
		showPage("Journal")
	elseif currentPage == "Collection" then
		refreshCollection()
	elseif currentPage == "Career" then
		refreshCareer()
	elseif currentPage == "Upgrades" then
		refreshUpgrades()
	end
end

onJournalClose = function()
	Toasts.get().setCompact(false)
	local chatWindow = TextChatService:FindFirstChildOfClass("ChatWindowConfiguration")
	if chatWindow then
		chatWindow.Enabled = true
	end
end

local function setJournalOpen(open)
	if open and workspace:GetAttribute("MatchState") == "finished" then
		open = false
	end
	if open then
		journalWindow.open()
	else
		journalWindow.close()
	end
end

journalButton.Activated:Connect(function()
	setJournalOpen(not journalWindow.isOpen())
end)

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then
		return
	end
	if input.KeyCode == Enum.KeyCode.Tab then
		setJournalOpen(not journalWindow.isOpen())
	elseif input.KeyCode == Enum.KeyCode.B then
		ShopGui.toggle()
	end
end)

-- Геймпад: Y — журнал, L2 — магазин. X занят: это кнопка ProximityPrompt (сарай, прилавок, пропуска),
-- A — прыжок, B — закрыть окно (Ui.window), R2 — инструмент, L1/R1 — слоты хотбара
ContextActionService:BindAction("OpenJournal", function(_, state)
	if state == Enum.UserInputState.Begin then
		setJournalOpen(not journalWindow.isOpen())
	end
	return Enum.ContextActionResult.Sink
end, false, Enum.KeyCode.ButtonY)
ContextActionService:BindAction("OpenShop", function(_, state)
	if state == Enum.UserInputState.Begin then
		ShopGui.toggle()
	end
	return Enum.ContextActionResult.Sink
end, false, Enum.KeyCode.ButtonL2)

workspace:GetAttributeChangedSignal("MatchState"):Connect(function()
	if workspace:GetAttribute("MatchState") == "finished" then
		setJournalOpen(false)
	end
end)

-- ============================================================
-- Обновление
-- ============================================================
local function canAffordToolUpgrade(cash: number): boolean
	local levels = decodeLevels()
	for _, rowData in ipairs(UPGRADE_ROWS) do
		for _, item in ipairs(rowData.items) do
			if item.kind == "tool" then
				local _, nextPrice, open = toolUpgradeState(item, levels)
				if open and nextPrice and cash >= nextPrice then
					return true
				end
			end
		end
	end
	return false
end

-- Следующая цель после цепочки новичка: считает клиент из уже известных данных, награды нет.
local SHOVEL = assert(config.getTool("Shovel"))

local function pileHint(zoneName, full, autoSell)
	local character = player.Character
	local tool = character and character:FindFirstChildOfClass("Tool")
	local id = tool and tool:GetAttribute("SnowToolId") or "Hand"
	-- Движок может сдавать кучи даже с полным рюкзаком, но только в своей открытой зоне.
	if id == "Blower" then
		local yard = workspace:FindFirstChild("SnowYard")
		local folder = yard and yard:FindFirstChild(zoneName)
		local state = folder and folder:FindFirstChild("State")
		local holes = yard and yard:FindFirstChild("Manholes")
		if holes and state and state:IsA("StringValue") and state.Value ~= "locked" then
			for _, model in holes:GetChildren() do
				local lid = model:IsA("Model") and model.PrimaryPart
				local area = lid and zoneConfig.zoneAt(lid.Position.X, lid.Position.Z)
				if area and area.Name == zoneName then
					return L("Hud.Pile.Push")
				end
			end
		end
	end
	if full then
		return L(if autoSell then "Hud.AutoSelling" else "Hud.Pile.Sell")
	end
	if id == "Shovel" then
		return L("Hud.Pile.Shovel")
	end
	if Guidance.ownsTool(player, "Shovel") then
		return L("Hud.Pile.Equip")
	end
	return L(if id == "Hand" then "Hud.Pile.Hand" else "Hud.Pile.Switch")
end

local function nextTool()
	local best = nil
	for _, tool in ipairs(config.Tools) do
		if
			tool.Price > 0
			and tool.Id ~= "Shovel"
			and not ownsTool(tool.Id)
			and (not best or Guidance.price(player, tool) < Guidance.price(player, best))
		then
			best = tool
		end
	end
	return best
end

local function nextGoal(cash: number, best)
	local zone = barZone
	local progress = ZoneProgress.read(zone.Name)
	if progress.state ~= "active" then
		for _, z in zoneConfig.Zones do
			local candidate = ZoneProgress.read(z.Name)
			if candidate.state == "active" then
				zone, progress = z, candidate
				break
			end
		end
	end
	if progress.state == "active" then
		local yard = workspace:FindFirstChild("SnowYard")
		local folder = yard and yard:FindFirstChild(zone.Name)
		local route = folder and folder:GetAttribute("RoutePercent")
		if route and route < 100 and not progress.waitingForPiles then
			return {
				isZone = true,
				text = L(
					if zone.Name == "Yard" and workspace:GetAttribute("PorchShortcut")
						then "Route.Shortcut"
						else "Route." .. zone.Name
				),
				share = route / 100,
				count = ZoneProgress.percent(route / 100),
				optional = true,
				routeZone = zone.Name,
				pileZone = if folder:GetAttribute("RoutePile") then zone.Name else nil,
			}
		end
		local share = ZoneProgress.share(progress.score, progress.total, false)
		return {
			isZone = true,
			text = L("Hud.Goal.Zone", { zone = L("Zone." .. zone.Name) }),
			share = share,
			count = ZoneProgress.percent(share),
			pileZone = if progress.waitingForPiles then zone.Name else nil,
		}
	end
	if best then
		local price = Guidance.price(player, best)
		return {
			text = L(if cash >= price then "Hud.ToolReady" else "Hud.Goal.Tool", { tool = L("Tool." .. best.Id) }),
			share = math.clamp(cash / price, 0, 1),
			count = Ui.number(price),
		}
	end
	local price = getBackpackUpgrade()
	if not price then
		return nil
	end
	return {
		text = L("Task.UpgradeBackpack"),
		share = math.clamp(cash / price, 0, 1),
		count = Ui.number(price),
	}
end

local function firstGesture(): string
	local mode = Guidance.inputMode()
	local equipped = player.Character and player.Character:FindFirstChildOfClass("Tool")
	local hold = equipped or player:GetAttribute("HasHold") == true
	if mode == Enum.PreferredInput.Touch then
		return L(if hold then "Hud.HoldTouch" else "Hud.TapMitten")
	elseif mode == Enum.PreferredInput.MicroGamepad then
		return L("Hud.ConnectPad")
	end
	local key = if mode == Enum.PreferredInput.Gamepad then padKey("RT", "R2") else L("Hud.LeftMouse")
	return L(if hold then "Hud.HoldKey" else "Hud.PressKey", { key = key })
end

local lastCash: number? = nil
local shownCash: number? = nil
local lastTrial: string? = nil

local function refreshHud()
	local cash = getStat("Cash")
	local snow = getStat("Backpack")
	local capacity = player:GetAttribute("BackpackCapacity") or config.BackpackCapacity
	local price = getBackpackUpgrade()

	if lastCash and cash > lastCash then
		showCashToast(cash - lastCash)
	end
	lastCash = cash
	if cash ~= shownCash then
		cashPill.set(cash, shownCash ~= nil) -- первое значение сразу, дальше число досчитывается
		shownCash = cash
	end
	local multiplier = Shop.cashMultiplier(player)
	cashPill.setTag(if multiplier > 1.001 then string.format("x%g", math.floor(multiplier * 100 + 0.5) / 100) else nil)
	local best = nextTool()
	local toolReady = best and cash >= Guidance.price(player, best)
	local trial = player:GetAttribute("VacuumTrialState")
	local offerTrial = Guidance.trialReady(player)
	local trialSeconds = Guidance.trialSeconds(player)
	if trial ~= lastTrial and workspace:GetAttribute("MatchState") == "playing" then
		if offerTrial then
			Toasts.get().show(L("Trial.Ready", { n = config.VacuumTrialDuration }), "info", "ToolSnowblower")
		elseif trial == "active" then
			Toasts.get().show(L("Trial.Start"), "info", "ToolSnowblower")
		elseif trial == "done" and lastTrial == "active" then
			Toasts.get().show(L("Trial.End"), "info", "ToolSnowblower")
		end
		lastTrial = trial
	end
	upgradeBadge.Visible = offerTrial or toolReady or (price ~= nil and cash >= price) or canAffordToolUpgrade(cash)

	local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local standing = hrp and zoneConfig.zoneAt(hrp.Position.X, hrp.Position.Z)
	if standing and standing ~= barZone then
		barZone = standing
	end
	local barProgress = ZoneProgress.read(barZone.Name)

	local autoSell = Shop.hasPass(player, "AutoSell")
	local full = capacity > 0 and snow >= capacity
	local drop = hrp and Guidance.sellZone(hrp.Position)
	local atSide = drop and drop.Name == "LateSnowDrop"
	local title = "Hud.Backpack"
	if full then
		title = if autoSell then "Hud.AutoSelling" elseif atSide then "Hud.FullSide" else "Hud.BackpackFull"
	end
	bagCount.Text = string.format('%d<font color="#%s"> / %d</font>', snow, Ui.Color.textSoft:ToHex(), capacity)
	bagTitle.Text = L(title)
	bagTitle.TextColor3 = if full then Ui.Color.gold else Ui.Color.text
	updatePack(snow, capacity)

	-- задачи: nil — данные ещё не загружены
	local stepsDone = player:GetAttribute("OnboardingStep")
	local current, currentGoal, currentValue = nil, 1, 0
	local currentText = ""
	local currentZoneShare, currentZoneWaiting
	for i, t in ipairs(tasks) do
		local done = stepsDone ~= nil and i <= stepsDone
		local row = taskRows[i]
		local stepText = t.text
		if t.id == "Sell" then
			stepText = if atSide then t.sideText else t.text
			row.text.Text = stepText
		end
		row.check.Visible = done
		local active = stepsDone ~= nil and i == stepsDone + 1
		row.frame.BackgroundTransparency = if active then 0.12 else 1
		row.text.Size = if active then UDim2.new(1, -108, 0, 34) else UDim2.new(1, -108, 1, 0)
		row.text.TextColor3 = done and C.inkSoft or C.ink
		row.progress.Text = ""
		if active then
			currentGoal = player:GetAttribute("OnboardingGoal") or 1
			currentValue = math.min(player:GetAttribute("OnboardingProgress") or 0, currentGoal)
			if t.zone then
				local progress = ZoneProgress.read(t.zone)
				currentZoneShare = ZoneProgress.share(progress.score, progress.total, progress.state == "finished")
				currentZoneWaiting = progress.waitingForPiles
				row.progress.Text = ZoneProgress.percent(currentZoneShare)
					.. (currentZoneWaiting and " · " .. L("Zone.ClearPiles") or "")
			else
				row.progress.Text = string.format("(%d/%d)", currentValue, currentGoal)
			end
			current = t
			currentText = stepText
		end
	end
	if os.clock() >= taskToastUntil then
		local routeZone: string? = nil
		local zoneGoal = false
		local paired, sketch = false, false
		paidSeal.Visible = false
		taskHint.Visible = false
		local matchState = workspace:GetAttribute("MatchState")
		local onboardingDone = stepsDone ~= nil and stepsDone >= #tasks
		local shovelGoal = matchState == "playing" and Guidance.wantsShovel(player)
		local targetId = Guidance.target(player)
		local target = targetId and config.getTool(targetId)
		if matchState == "playing" and workspace:GetAttribute("HouseOrder") == "Departure" then
			local step = workspace:GetAttribute("OrderStep")
			local tracks = step == "Tracks" or step == "Sent"
			routeZone = if tracks then "Driveway" else "Yard"
			taskCard.Visible = true
			paired = true
			local pile, canSplit = workTicket.route(tracks)
			taskTag.Text =
				L(if tracks and pile then "Order.Blocked" elseif tracks then "Order.Tracks" else "Order.Front")
			setTaskReward(nil)
			taskBar.Visible = false
			if pile then
				taskHint.Text = pileHint(pile, full, autoSell)
				taskHint.Visible = true
			elseif stepsDone == 0 and not full then
				taskHint.Text = firstGesture()
				taskHint.Visible = true
			elseif full and not autoSell and current and current.id == "Sell" then
				taskHint.Text = currentText
				taskHint.Visible = true
			elseif canSplit and #Players:GetPlayers() > 1 then
				taskHint.Text = L("Order.Split")
				taskHint.Visible = true
			end
		-- Цель из журнала не перекрывает первые сбор и сдачу или подсказку про кучи.
		elseif
			target
			and matchState == "playing"
			and not (target.Id == "Shovel" and current and current.id == "BuyShovel")
			and not currentZoneWaiting
			and not barProgress.waitingForPiles
			and (onboardingDone or (current and current.id ~= "Collect" and current.id ~= "Sell"))
		then
			local ready = cash >= Guidance.price(player, target)
			local tryFirst = target.Id == "Vacuum" and offerTrial
			taskCard.Visible = true
			taskTag.Text = L("Hud.FundTag")
			setTaskReward(nil)
			taskBar.Visible = not tryFirst
			if tryFirst then
				taskText.Text = L("Trial.Name")
				taskHint.Text = L("Trial.AtShelf")
				taskHint.Visible = true
				taskCount.Text = formatTime(config.VacuumTrialDuration)
			else
				local toolPrice = Guidance.price(player, target)
				taskText.Text = L(if ready then "Hud.ToolReady" else "Hud.ToolFund", {
					tool = L("Tool." .. target.Id),
					n = toolPrice - cash,
				})
				setTaskBar(math.min(1, cash / toolPrice), if ready then Ui.Color.green else Ui.Color.blue)
				taskCount.Text = Ui.number(toolPrice)
			end
		elseif shovelGoal then
			taskCard.Visible = true
			taskTag.Text = L(if current then "Hud.CurrentTask" else "Hud.NextGoal")
			local shovelPrice = Guidance.price(player, SHOVEL)
			local credit = SHOVEL.Price - shovelPrice
			local remaining = math.max(0, shovelPrice - cash)
			sketch = true
			workTicket.shovel(remaining, SHOVEL.Price)
			taskText.Text = if remaining == 0 then L("Hud.ShovelReady") else L("Hud.ShovelGoal", { n = remaining })
			setTaskReward(current and current.reward)
			taskHint.Text = if cash >= shovelPrice
				then L("Hud.ShovelShelf")
				elseif credit > 0 then L("Hud.HoldCredit", { price = credit })
				else L("Hud.HoldOffer")
			taskHint.Visible = true
			taskBar.Visible = false
			taskCount.Text = ""
		elseif current then
			taskCard.Visible = true
			taskTag.Text = L("Hud.CurrentTask")
			taskText.Text = currentText
			setTaskReward(current.reward)
			if currentZoneShare then
				zoneGoal = true
				taskBar.Visible = not currentZoneWaiting
				if currentZoneWaiting then
					taskHint.Text = pileHint(current.zone, full, autoSell)
				end
				taskHint.Visible = currentZoneWaiting
				setTaskBar(currentZoneShare, Ui.Color.green)
				taskCount.Text = ZoneProgress.percent(currentZoneShare)
			else
				if current.id == "Collect" and currentValue == 0 then
					taskHint.Text = firstGesture()
					taskHint.Visible = true
				elseif current.id == "Sell" and currentValue < currentGoal then
					local missing = currentGoal - currentValue - snow
					taskHint.Text = if missing > 0
						then L("Hud.SellGather", { n = missing })
						elseif autoSell then L("Task.AutoSell")
						else L("Hud.SellReady")
					taskHint.Visible = true
				end
				taskBar.Visible = currentGoal > 1 and not taskHint.Visible
				setTaskBar(currentValue / currentGoal, Ui.Color.green)
				taskCount.Text = if current.id == "Sell"
					then L("Hud.Sold", { n = currentValue, goal = currentGoal })
					elseif currentGoal > 1 then string.format("%d/%d", currentValue, currentGoal)
					else ""
			end
		elseif onboardingDone and matchState ~= "finished" then
			-- Цепочка пройдена: карточка показывает следующую цель (без награды)
			local goal = nextGoal(cash, best)
			taskCard.Visible = goal ~= nil
			if goal then
				taskTag.Text = L(if goal.optional then "Route.Optional" else "Hud.NextGoal")
				routeZone = goal.routeZone
				if goal.routeZone == "Driveway" then
					paired = true
					workTicket.route(true)
					taskTag.Text = L(if goal.pileZone then "Order.Blocked" else "Order.Tracks")
				end
				zoneGoal = goal.isZone == true
				taskText.Text = goal.text
				setTaskReward(nil)
				taskBar.Visible = not goal.pileZone and not paired
				if goal.pileZone then
					taskHint.Text = pileHint(goal.pileZone, full, autoSell)
				end
				taskHint.Visible = goal.pileZone ~= nil
				setTaskBar(goal.share, Ui.Color.blue)
				taskCount.Text = goal.count
			end
		else
			taskCard.Visible = false
		end
		-- Полка остаётся добровольной целью из журнала. Процент участка и маршрут не исчезают.
		if zoneGoal and not taskHint.Visible and not barProgress.waitingForPiles and not full and not trialSeconds then
			local hint = if offerTrial
				then L("Trial.Shed", { n = config.VacuumTrialDuration })
				elseif toolReady then L(
					"Hud.ShedOffer",
					{ tool = L("Tool." .. best.Id), price = Guidance.price(player, best) }
				)
				elseif not sawChoice and hasToolChoice() then L("Hud.ChooseTool")
				else nil
			if hint then
				taskHint.Text = hint
				taskHint.Visible = true
				taskBar.Visible = false
			end
		end
		if hud:GetAttribute("RouteZone") ~= routeZone then
			hud:SetAttribute("RouteZone", routeZone)
		end
		if not paired and not sketch then
			workTicket.hide()
		end
		taskText.Visible = not paired
		taskText.Size = UDim2.new(1, if sketch then -84 else -28, 0, 26)
		taskCount.Visible = not paired and not sketch
		taskHint.Position = UDim2.fromOffset(14, if paired then 86 else 61)
		taskHint.Size = UDim2.new(1, if paired then -28 elseif sketch then -84 else -104, 0, 24)
		taskCard.Size = UDim2.new(
			1,
			0,
			0,
			if paired and taskHint.Visible then 119 elseif paired or taskBar.Visible or taskHint.Visible then 96 else 72
		)
	end

	-- зона, в которой стоит игрок
	local share = ZoneProgress.share(barProgress.score, barProgress.total, barProgress.state == "finished")
	local zoneText = L("Zone." .. barZone.Name)
		.. " · "
		.. ZoneProgress.percent(share)
		.. (barProgress.waitingForPiles and "\n" .. L("Zone.ClearPiles") or "")

	if workspace:GetAttribute("HouseOrder") == "Departure" then
		zoneText = L("Order.Departure")
	end
	zoneLabel.Text = zoneText
	-- таймер
	local startTime = workspace:GetAttribute("MatchStartTime")
	local elapsed = ""
	timerLabel.Parent.Visible = startTime ~= nil
	if startTime then
		local endTime = workspace:GetAttribute("MatchEndTime") or workspace:GetServerTimeNow()
		elapsed = formatTime(endTime - startTime)
		-- Во время пробы вместо часов — оставшееся время машины. В журнале остаётся время матча.
		Ui.setIcon(timerIcon, if trialSeconds then "ToolSnowblower" else "ClockArt")
		timerLabel.TextColor3 = if trialSeconds then Ui.Color.gold else Ui.Color.text
		timerLabel.Text = if trialSeconds then formatTime(trialSeconds) else elapsed
	end
	return zoneText, elapsed
end

local function refreshJournal(zoneText: string, elapsed: string)
	journalZone.Text = string.gsub(zoneText, "\n", " · ")
	journalTime.Text = elapsed
	-- игроки
	local list = Players:GetPlayers()
	taskDoneCount.Text = string.format("%d / %d", player:GetAttribute("OnboardingStep") or 0, #tasks)
	playerCount.Text = string.format("%d / %d", #list, MAX_PLAYERS)
	keepsake.Visible = #list <= 2 and masthead.Visible
	for i = 1, MAX_PLAYERS do
		local slot = playerSlots[i]
		local p = list[i]
		slot.frame.Visible = p ~= nil
		if p then
			local ls = p:FindFirstChild("leaderstats")
			local cashValue = ls and ls:FindFirstChild("Cash")
			slot.avatar.Image = getThumb(p.UserId)
			slot.unknown.Visible = slot.avatar.Image == ""
			slot.name.Text = p.DisplayName
			slot.name.TextColor3 = p == player and C.iceDark or C.ink
			slot.cash.Text = Ui.number(cashValue and cashValue.Value or 0)
			local helped = p:GetAttribute("MatchAssisted") or 0
			slot.snow.Text = L("MatchEnd.Cut", { n = Ui.number(p:GetAttribute("SnowCut") or 0) })
			slot.help.Parent.Visible = helped > 0
			slot.help.Text = if helped > 0 then L("Journal.Assisted", { n = Ui.number(helped) }) else ""
		end
	end

	refreshUpgrades()
end

refreshUpgrades = function()
	local cash = getStat("Cash")
	local price, gain = getBackpackUpgrade()
	local level = player:GetAttribute("BackpackUpgradeLevel") or 0
	local capacity = player:GetAttribute("BackpackCapacity") or config.BackpackCapacity
	local levels = decodeLevels()
	local goal = Guidance.target(player)
	local choice = hasToolChoice()
	local tryVacuum = Guidance.trialReady(player)
	local trialSeconds = Guidance.trialSeconds(player)
	local crew = #Players:GetPlayers() > 1
	-- После лопаты обе ещё не купленные машины видны без прокрутки. Подробности и
	-- закрепление остаются на той же карточке. Выбор игрока не меняем на каждом обновлении.
	local firstLook = choice and not sawChoice and currentPage == "Upgrades" and journalWindow.isOpen()
	if firstLook then
		sawChoice = true
		upgradeList.CanvasPosition = Vector2.zero
	elseif not ownsTool("Shovel") then
		sawChoice = false
	end
	walletLabel.Text = L("Shop.CashPrice", { price = Ui.number(cash) })

	for index, row in ipairs(UPGRADE_ROWS) do
		local open = not row.offer or ownsTool(row.toolId)
		row.cards.Visible = open
		if row.offer then
			local vacuum = row.toolId == "Vacuum"
			local forward = (choice and (vacuum or row.toolId == "Blower")) or (vacuum and (tryVacuum or trialSeconds))
			row.cards.Parent.LayoutOrder = if forward then (if vacuum then -1 else -2) else index
			row.offer.Visible = not open
			if not open then
				if firstLook and row.toolId == (goal or (if tryVacuum then "Vacuum" else "Blower")) then
					selectedUpgrade = row
				end
				if vacuum then
					row.role.Text = if tryVacuum
						then L("Trial.Shed", { n = config.VacuumTrialDuration })
						elseif trialSeconds then L("Trial.Active", { time = formatTime(trialSeconds) })
						else L("Upgrade.Vacuum.Role", { n = row.tool.StripWidth })
				elseif row.toolId == "Blower" then
					row.role.Text = L(if crew then "Upgrade.Blower.Crew" else "Upgrade.Blower.Role", {
						pct = math.round(config.ManholePayRatio * 100),
					})
				end
				row.priceLabel.Text = Ui.number(Guidance.price(player, row.tool))
				Ui.setIcon(row.symbol, if goal == row.toolId then "StarArt" else "CashArt")
				row.offer.BackgroundTransparency = if selectedUpgrade == row then 0 else 0.5
				Ui.setCardState(row.offer, if selectedUpgrade == row then "selected" else "normal")
				if selectedUpgrade and selectedUpgrade.kind == "tool" and selectedUpgrade.toolId == row.toolId then
					selectedUpgrade = row
				end
				continue
			elseif selectedUpgrade == row then
				selectedUpgrade = row.items[1]
			end
		end
		for _, item in ipairs(row.items) do
			local done
			if item.kind == "backpack" then
				item.nameLabel.Text = item.name
					.. "  "
					.. compareTag(
						"Snow",
						capacity,
						if price then capacity + gain * Shop.backpackMultiplier(player) else nil
					)
				item.priceLabel.Text = if price
					then L("Shop.CashPrice", { price = price }) .. " · " .. L(
						"Upgrade.LevelLine",
						{ lv = level, max = config.BackpackMaxLevel }
					)
					else L("Upgrade.Max")
				done = not price
			else
				local lv, nextPrice = toolUpgradeState(item, levels)
				item.priceLabel.Text = if nextPrice
					then L("Shop.CashPrice", { price = nextPrice })
					else L(if item.upgrade.MaxLevel > 1 then "Upgrade.Max" else "Upgrade.Bought")
				for k, pip in ipairs(item.pips) do
					pip.BackgroundColor3 = k <= lv and C.green or Ui.Color.surfaceLine
				end
				done = not nextPrice
			end
			Ui.setCardState(item.card, if item == selectedUpgrade then "selected" elseif done then "done" else "normal")
		end
	end

	local item = selectedUpgrade
	local isOffer = item.offer ~= nil
	trackButton.Visible = isOffer
	buyPrice.button.Visible = not isOffer
	if isOffer then
		local tool = item.tool
		local pinned = goal == tool.Id
		local trialOffer = tool.Id == "Vacuum" and tryVacuum
		local params = {
			pct = math.round(config.ManholePayRatio * 100),
			n = tool.StripWidth
				or (tool.PileTake and math.round(tool.PileTake * Crystals.cutMultiplier(player) * 10) / 10),
		}
		descTitle.Text = L("Tool." .. tool.Id)
		Ui.setIcon(descIcon, if blueprint.Visible then "ShopArt" else TOOL_ART[tool.Id])
		Ui.setIcon(upgradeArt, TOOL_ART[tool.Id])
		descTag.Text = L("Shop.CashPrice", { price = Ui.number(Guidance.price(player, tool)) })
		descText.Text = if trialOffer
			then L("Trial.Use", { n = config.VacuumTrialDuration })
			elseif tool.Id == "Blower" and crew then L("Upgrade.Blower.CrewUse", params)
			else L("Upgrade." .. tool.Id .. ".Use", params)
		setDetailLevel(
			if trialOffer
				then L("Trial.Free")
				elseif cash >= Guidance.price(player, tool) then L("Upgrade.InShed")
				else L("Upgrade.Short", { n = Guidance.price(player, tool) - cash }),
			0,
			0
		)
		Ui.setKind(trackButton, if pinned then "neutral" else "primary")
		trackButton:FindFirstChild("Text").Text =
			L(if pinned then "Upgrade.Untrack" elseif trialOffer then "Trial.ShowShelf" else "Upgrade.Track")
		return
	end

	descTitle.Text = item.name
	Ui.setIcon(descIcon, if item.kind == "backpack" and blueprint.Visible then "UpgradeArt" else item.icon)
	descText.Text = item.desc
	local maxLevel = config.BackpackMaxLevel
	if item.kind == "backpack" then
		Ui.setIcon(upgradeArt, "BackpackArt")
		descTag.Text =
			compareTag("Snow", capacity, if price then capacity + gain * Shop.backpackMultiplier(player) else nil)
	else
		level, price = toolUpgradeState(item, levels)
		maxLevel = item.upgrade.MaxLevel
		Ui.setIcon(upgradeArt, TOOL_ART[item.toolId])
		descTag.Text = toolTag(item, levels, level)
	end
	setDetailLevel(L("Upgrade.LevelLine", { lv = level, max = maxLevel }), level, maxLevel)
	buyPrice.button.Interactable = price ~= nil and cash >= price
	if not price then
		if maxLevel > 1 then
			buyPrice.set("max", L("Upgrade.MaxButton"))
		else
			buyPrice.set("owned", L("Upgrade.BoughtButton"))
		end
	elseif cash >= price then
		buyPrice.set("buy", L("Upgrade.Buy", { price = price }))
	else
		buyPrice.set("need", L("Upgrade.Need", { price = price - cash }))
	end
end

selectUpgrade(UPGRADE_ROWS[1].items[1])

while true do
	local zoneText, elapsed = refreshHud()
	if journalWindow.isOpen() then
		refreshJournal(zoneText, elapsed)
	end
	task.wait(0.2)
end
