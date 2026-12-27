--!strict
-- Общая цель под задачей матча. Масштаб, безопасные отступы и видимость задаёт GameHud.
local Players = game:GetService("Players")
local storage = game:GetService("ReplicatedStorage")
local shared = storage:WaitForChild("Shared")
local Ui = require(shared:WaitForChild("Ui"))
local L = require(shared:WaitForChild("Locale")).t
local Weather = require(storage:WaitForChild("SnowGame"):WaitForChild("Weather"))
local chat = game:GetService("TextChatService"):FindFirstChildOfClass("ChatInputBarConfiguration")
local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
local hud = playerGui:WaitForChild("GameHud")
local group = hud:WaitForChild("TopLeft")
local taskCard = group:WaitForChild("TaskCard") :: Frame
local pct = math.round((Weather.Power - 1) * 100)

local card: Frame = Ui.pill({
	Name = "Weather",
	Visible = false,
	Size = UDim2.new(1, 0, 0, 90),
	Parent = group,
})

local function position()
	card.Position = UDim2.fromOffset(0, if taskCard.Visible then taskCard.Size.Y.Offset + 8 else 0)
end
taskCard:GetPropertyChangedSignal("Visible"):Connect(position)
taskCard:GetPropertyChangedSignal("Size"):Connect(position)
position()

-- Компас на значке указывает на площадку даже за спиной. Сам снежок не вращается.
local direction = Ui.new("Frame", {
	Name = "Direction",
	Position = UDim2.fromOffset(14, 12),
	Size = UDim2.fromOffset(36, 36),
	BackgroundTransparency = 1,
	Parent = card,
}, {
	Ui.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0),
		Size = UDim2.fromOffset(12, 12),
		Rotation = 45,
		BackgroundColor3 = Ui.Color.text,
		BorderSizePixel = 0,
	}),
})
local function pointTo(e: Weather.Event)
	local camera, character = workspace.CurrentCamera, Players.LocalPlayer.Character
	if not camera or not character or e.phase ~= "active" then
		direction.Visible = false
		return
	end
	local p = character:GetPivot().Position
	direction.Visible = Weather.distanceSquared(e, p.X, p.Z) > e.radius ^ 2
	if direction.Visible then
		local right = camera.CFrame.RightVector
		local x, z = e.x - p.X, e.z - p.Z
		direction.Rotation = math.deg(math.atan2(x * right.X + z * right.Z, x * right.Z - z * right.X))
	end
end
local emblem = Ui.new("Frame", {
	Name = "Emblem",
	Position = direction.Position,
	Size = direction.Size,
	Parent = card,
}, { Ui.corner("full"), Ui.border(1) })
local icon = Ui.icon("Snow", {
	Position = UDim2.fromOffset(6, 6),
	Size = UDim2.fromOffset(24, 24),
	ImageColor3 = Ui.Color.ink,
	Parent = emblem,
})

local function label(name: string, x: number, y: number, width: number, size: number, right: boolean?): TextLabel
	return Ui.label({
		Name = name,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(width, 24),
		Text = "",
		TextScaled = true,
		TextXAlignment = if right then Enum.TextXAlignment.Right else Enum.TextXAlignment.Left,
		Parent = card,
	}, { Ui.new("UITextSizeConstraint", { MaxTextSize = size, MinTextSize = 13 }) })
end
local title = label("Title", 60, 6, 178, 18)
local clock = label("Time", 238, 6, 60, 18, true)
clock.FontFace = Ui.Font.numbers
local action = label("Action", 60, 28, 184, 17)
action.FontFace = Ui.Font.medium
local count = label("Count", 246, 28, 52, 16, true)
count.FontFace = Ui.Font.numbers
count.TextColor3 = Ui.Color.textSoft
local bar, setBar = Ui.bar({
	Name = "Progress",
	Position = UDim2.fromOffset(14, 55),
	Size = UDim2.new(1, -28, 0, 5),
	Parent = card,
})
local reward = label("Reward", 14, 62, 284, 16)
reward.FontFace = Ui.Font.medium
reward.Text = L("Weather.Reward", { pct = pct, seconds = Weather.BoostSeconds })
reward.TextColor3 = Ui.Color.textSoft

-- Пока открыт ввод чата или длинный тост заходит на карточку, уступаем ему место.
local function hasRoom(): boolean
	if chat and chat.IsFocused then
		return false
	end
	local notices = playerGui:FindFirstChild("MatchToasts")
	local stack = notices and notices:FindFirstChild("Toasts")
	if stack then
		local start = card.AbsolutePosition
		local finish = start + card.AbsoluteSize
		for _, item in stack:GetChildren() do
			if item:IsA("Frame") and item.Visible then
				local pos = item.AbsolutePosition
				if pos.X < finish.X + 6 and pos.Y < finish.Y + 6 and pos.Y + item.AbsoluteSize.Y > start.Y - 6 then
					return false
				end
			end
		end
	end
	return true
end

-- Таймер идёт по серверному времени, в том числе при входе посреди события.
local pending: thread? = nil
local function countdown(event: Weather.Event)
	pending = nil
	local time = event.endsAt - workspace:GetServerTimeNow()
	if time <= 0 then
		card.Visible = false
		return
	end
	local seconds = math.ceil(time)
	card.Visible = hasRoom()
	pointTo(event)
	clock.Text = string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
	clock.TextColor3 = if seconds <= 10 then Ui.Color.gold else Ui.Color.text
	pending = task.delay(math.min(time, 0.15), countdown, event)
end

local function refresh()
	if pending then
		task.cancel(pending)
		pending = nil
	end
	local event = Weather.read()
	if not event or workspace:GetAttribute("MatchState") ~= "playing" then
		card.Visible = false
		return
	end
	local boost = event.phase == "boost"
	local color = if boost then Ui.Color.gold else Weather.colors[event.kind]:Lerp(Ui.Color.textSoft, 0.4)
	title.TextColor3 = color
	emblem.BackgroundColor3 = color
	Ui.setIcon(icon, if boost then "Boost" else "Snow")
	card.Size = UDim2.new(1, 0, 0, if boost then 58 else 90)
	count.Visible = not boost
	reward.Visible = not boost
	bar.Visible = not boost
	action.Size = UDim2.fromOffset(if boost then 238 else 184, 24)
	if boost then
		title.Text = L("Weather.Boost")
		action.Text = L("Weather.Power", { pct = pct })
	else
		title.Text = L("Weather." .. event.kind, { n = event.step, total = event.steps })
		action.Text = L(if event.kind == "Gust" then "Weather.Lane" else "Weather.Circle")
		count.Text = string.format("%d/%d", event.count, event.goal)
		setBar(event.count / math.max(1, event.goal), color)
	end
	countdown(event)
end
workspace:GetAttributeChangedSignal("SnowEvent"):Connect(refresh)
workspace:GetAttributeChangedSignal("MatchState"):Connect(refresh)
refresh()
