--!strict
-- Одна метка над работой, которую ещё можно сделать. Не перехватывает указатель продажи или полки.
local Players = game:GetService("Players")
local storage = game:GetService("ReplicatedStorage")
local sound = game:GetService("SoundService")
local shared = storage:WaitForChild("Shared")
local Ui = require(shared:WaitForChild("Ui"))
local L = require(shared:WaitForChild("Locale")).t
local snowGame = storage:WaitForChild("SnowGame")
local Routes = require(snowGame:WaitForChild("Routes"))
local Toasts = require(snowGame:WaitForChild("Toasts"))
local yard = workspace:WaitForChild("SnowYard")
local player = Players.LocalPlayer
local gui = player:WaitForChild("PlayerGui")
local point = Instance.new("Attachment")
point.Name = "RouteTarget"
point.Parent = workspace.Terrain
local marker = Ui.new("BillboardGui", {
	Name = "RouteGuide",
	Adornee = point,
	Enabled = false,
	ResetOnSpawn = false,
	LightInfluence = 0,
	MaxDistance = 55,
	Size = UDim2.fromOffset(226, 64),
	Parent = gui,
})
local card = Ui.new("Frame", {
	Name = "Order",
	Size = UDim2.new(1, -8, 0, 43),
	Position = UDim2.fromOffset(4, 4),
	BackgroundColor3 = Ui.Color.card,
	Parent = marker,
}, { Ui.corner(13), Ui.border(2) })
Ui.icon("Map", { Position = UDim2.fromOffset(6, 5), Size = UDim2.fromOffset(32, 32), Parent = card })
local title = Ui.label({
	Name = "Action",
	Text = "",
	TextColor3 = Ui.Color.ink,
	TextScaled = true,
	TextXAlignment = Enum.TextXAlignment.Center,
	Position = UDim2.fromOffset(40, 3),
	Size = UDim2.new(1, -50, 0, 23),
	Parent = card,
}, { Ui.new("UITextSizeConstraint", { MaxTextSize = 16, MinTextSize = 10 }) })
local bars: { Frame } = {}
for n = 1, 3 do
	bars[n] = Ui.new("Frame", {
		Name = "Segment" .. n,
		Position = UDim2.fromOffset(42 + (n - 1) * 56, 30),
		Size = UDim2.fromOffset(52, 6),
		BackgroundColor3 = Ui.Color.surfaceLine,
		Parent = card,
	}, { Ui.corner(3) })
end
Ui.new("Frame", {
	Name = "Tip",
	Position = UDim2.new(0.5, -5, 0, 50),
	Size = UDim2.fromOffset(10, 10),
	Rotation = 45,
	BackgroundColor3 = Ui.Color.blue,
	BorderSizePixel = 0,
	Parent = marker,
}, { Ui.corner(2), Ui.border(1) })

local chime = Instance.new("Sound")
chime.Name = "RouteDone"
chime.SoundId = "rbxasset://sounds/electronicpingshort.wav"
chime.Volume = 0.26
chime.PlaybackSpeed = 1.25
chime.Parent = sound

local areas: { [string]: Instance } = {}
for name in Routes.byZone do
	local zone = yard:WaitForChild(name)
	areas[name] = zone
	zone:GetAttributeChangedSignal("RouteMask"):Connect(function()
		local state = zone:FindFirstChild("State")
		if zone:GetAttribute("RouteMask") == 7 and state and state:IsA("StringValue") and state.Value == "active" then
			local shortcut = name == "Yard" and workspace:GetAttribute("PorchShortcut")
			Toasts.get()
				.show(L(if shortcut then "Route.ShortcutDone" else "Route." .. name .. "Done"), "reward", "Check")
			chime:Play()
		end
	end)
end

local function show(): boolean
	local hud = gui:FindFirstChild("GameHud")
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if
		not hud
		or not hud:IsA("ScreenGui")
		or not hud.Enabled
		or not root
		or not root:IsA("BasePart")
		or workspace:GetAttribute("MatchState") ~= "playing"
	then
		return false
	end
	local stats = player:FindFirstChild("leaderstats")
	local bag = stats and stats:FindFirstChild("Backpack")
	if
		bag
		and bag:IsA("IntValue")
		and bag.Value >= (tonumber(player:GetAttribute("BackpackCapacity")) or math.huge)
	then
		return false
	end

	for name, route in Routes.byZone do
		local zone = areas[name]
		local state = zone:FindFirstChild("State")
		local gap = zone:GetAttribute("RouteGap")
		if not state or not state:IsA("StringValue") or state.Value ~= "active" or typeof(gap) ~= "Vector3" then
			continue
		end
		if name == "Yard" and (tonumber(player:GetAttribute("OnboardingStep")) or 0) < 2 then
			continue
		end
		local pos = root.Position
		if math.abs(pos.X - route.center) > 22 or pos.Z < -55 or pos.Z > 44 then
			continue
		end
		local mask = tonumber(zone:GetAttribute("RouteMask")) or 0
		local progress = tonumber(zone:GetAttribute("RoutePercent")) or 0
		local pile = zone:GetAttribute("RoutePile") == true
		local target = if progress == 0 and not pile
			then Vector3.new(route.center, 1, route.startZ + route.step * 14)
			else gap
		if (target - pos).Magnitude < 8 then
			continue
		end
		-- Не дублируем заголовок карточки HUD. При пропуске оставляем точную подсказку.
		local jobKey = if name == "Yard" and workspace:GetAttribute("PorchShortcut")
			then "Route.Shortcut"
			else "Route." .. name
		local job = L(jobKey)
		local taskText = hud:FindFirstChild("TaskText", true)
		local compact = not pile and progress < 75 and taskText and taskText:IsA("TextLabel") and taskText.Text == job
		marker.Size = UDim2.fromOffset(if compact then 132 else 226, 64)
		title.Visible = not compact
		title.Text = L(if pile then "Route.Pile" elseif progress >= 75 then "Route.Gap" else jobKey)
		-- Со стороны улицы метка проходит над крышей автомобиля и оставляет фары открытыми.
		local aboveCar = name == "Driveway" and pos.Z > target.Z and not pile
		point.WorldPosition = target + Vector3.new(0, if aboveCar then 7.5 else 4.4, 0)
		for i, bar in bars do
			local span = if compact then 25 else 56
			bar.Size = UDim2.fromOffset(span - 4, if compact then 10 else 6)
			bar.Position = UDim2.fromOffset(42 + (i - 1) * span, if compact then 17 else 30)
			bar.BackgroundColor3 = if bit32.btest(mask, 2 ^ (i - 1)) then Ui.Color.green else Ui.Color.surfaceLine
		end
		return true
	end
	return false
end

while workspace:GetAttribute("MatchState") ~= "finished" do
	marker.Enabled = show()
	task.wait(0.25)
end
marker:Destroy()
point:Destroy()
chime:Destroy()
