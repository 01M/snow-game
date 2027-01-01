--!strict
-- Одна метка над работой, которую ещё можно сделать. Не перехватывает указатель продажи или полки.
local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")
local storage = game:GetService("ReplicatedStorage")
local shared = storage:WaitForChild("Shared")
local Ui = require(shared:WaitForChild("Ui"))
local L = require(shared:WaitForChild("Locale")).t
local snowGame = storage:WaitForChild("SnowGame")
local zoneConfig = require(snowGame:WaitForChild("ZoneConfig"))
local zones = zoneConfig.Zones
local Guidance = require(snowGame:WaitForChild("Guidance"))
local CleanupGuide = require(snowGame:WaitForChild("CleanupGuide"))
local CrewFeedback = require(snowGame:WaitForChild("CrewFeedback"))
local CutSurface = require(snowGame:WaitForChild("CutSurface"))
local Routes = require(snowGame:WaitForChild("Routes"))
local Rink = require(snowGame:WaitForChild("Rink"))
local Toasts = require(snowGame:WaitForChild("Toasts"))
local yard = workspace:WaitForChild("SnowYard")
local backyard = yard:WaitForChild("Backyard")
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
local card = Ui.pill({
	Name = "Order",
	Size = UDim2.new(1, -8, 0, 43),
	Position = UDim2.fromOffset(4, 4),
	BackgroundColor3 = Ui.Color.night,
	Parent = marker,
})
Ui.icon(
	"Map",
	{ ImageColor3 = Ui.Color.gold, Position = UDim2.fromOffset(8, 8), Size = UDim2.fromOffset(26, 26), Parent = card }
)
local title = Ui.label({
	Name = "Action",
	Text = "",
	TextColor3 = Ui.Color.text,
	TextScaled = true,
	TextXAlignment = Enum.TextXAlignment.Center,
	Position = UDim2.fromOffset(40, 3),
	Size = UDim2.new(1, -50, 0, 23),
	Parent = card,
}, { Ui.new("UITextSizeConstraint", { MaxTextSize = 16, MinTextSize = 10 }) })
local bars: { Frame } = {}
for n = 1, 9 do
	bars[n] = Ui.new("Frame", {
		Name = "Segment" .. n,
		Position = UDim2.fromOffset(42 + (n - 1) * 56, 30),
		Size = UDim2.fromOffset(52, 6),
		BackgroundColor3 = Ui.Color.blue,
		Parent = card,
	}, { Ui.corner(3) })
end
local tip = Ui.new("Frame", {
	Name = "Tip",
	Position = UDim2.new(0.5, -5, 0, 50),
	Size = UDim2.fromOffset(10, 10),
	Rotation = 45,
	BackgroundColor3 = Ui.Color.gold,
	BorderSizePixel = 0,
	Parent = marker,
}, { Ui.corner(2), Ui.border(1) })

local areas: { [string]: Instance } = {}
for name in Routes.byZone do
	local zone = yard:WaitForChild(name)
	areas[name] = zone
	zone:GetAttributeChangedSignal("RouteMask"):Connect(function()
		-- На коротком выезде сам билет итогов сообщает об отъезде. Не закрывать машину вторым сообщением.
		if name == "Driveway" and workspace:GetAttribute("HouseOrder") == "Departure" then
			return
		end
		local state = zone:FindFirstChild("State")
		if zone:GetAttribute("RouteMask") == 7 and state and state:IsA("StringValue") and state.Value == "active" then
			local shortcut = name == "Yard" and workspace:GetAttribute("PorchShortcut")
			Toasts.get()
				.show(L(if shortcut then "Route.ShortcutDone" else "Route." .. name .. "Done"), "reward", "Check")
		end
	end)
end

local treads = {}
for i = 1, 2 do
	local rail, fill = Ui.bar({
		Name = "Lane" .. i,
		BackgroundColor3 = Ui.Color.blue,
		Visible = false,
		Parent = card,
	})
	treads[i] = { rail = rail, fill = fill }
end

-- Reuse RouteGuide's anchor so the crew pickup hint still skips this pile.
-- The two small edge marks are local, depth-tested and leave the cut unobstructed.
local strokes = {}
for _, side in { -1, 1 } do
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Parent, b.Parent = point, point
	local function line(color: Color3, offset: number)
		local beam = Instance.new("Beam")
		beam.Name = "CleanupEdge"
		beam.Enabled = false
		beam.Attachment0, beam.Attachment1 = a, b
		beam.Segments = 1
		beam.FaceCamera = true
		beam.LightInfluence = 0
		beam.Transparency = NumberSequence.new(0.08)
		beam.Color = ColorSequence.new(color)
		beam.ZOffset = offset
		beam.Parent = a
		return beam
	end
	table.insert(
		strokes,
		{ side = side, a = a, b = b, border = line(Ui.Color.night, 0), ink = line(Ui.Color.gold, 0.012) }
	)
end

local wasNear, near = false, false
local closeTarget: Vector3? = nil
local lastCut = -math.huge
local cuts = snowGame:WaitForChild("Remotes"):WaitForChild("BlowParticles") :: RemoteEvent
local listen = cuts.OnClientEvent:Connect(function(owner: Player)
	if owner == player then
		lastCut = os.clock()
	end
end)

local function closeMode(target: Vector3, distance: number, progress: number?, pile: boolean): string
	-- Cutting hides the marks briefly without losing the one-stud return margin.
	local same = closeTarget ~= nil and CrewFeedback.samePile(target, closeTarget)
	local mode, close = CleanupGuide.mode(distance, progress, pile, same, os.clock() - lastCut)
	closeTarget = if close then target else nil
	return mode
end

local function markEdges(target: Vector3, pile: boolean, halfWidth: number?): boolean
	local radius: number? = nil
	if pile then
		local piles = yard:FindFirstChild("Piles")
		local part = piles and CleanupGuide.pile(target, piles:GetChildren())
		if not part then
			return false
		end
		target, radius = part.Position, part.Size.X / 2
	elseif not CutSurface.height(target) then
		return false
	end
	point.WorldPosition = target
	marker.Size = UDim2.fromOffset(24, 18)
	for _, s in strokes do
		s.a.WorldPosition, s.b.WorldPosition =
			CleanupGuide.stroke(target, s.side, halfWidth, radius, CutSurface.height, zoneConfig.groundAt)
	end
	near = true
	return true
end

local function reveal(beam: Beam, wide: number, narrow: number)
	beam.Enabled = near
	if near then
		beam.Width0, beam.Width1 = 0, 0
		Ui.Motion.tween(beam, 0.14, { Width0 = wide, Width1 = narrow })
	end
end

local function pinpoint(target: Vector3, key: string, range: number): boolean
	point.WorldPosition = target + Vector3.new(0, 3.4, 0)
	title.Text = L(key)
	title.Visible = true
	title.Position = UDim2.fromOffset(40, 10)
	marker.Size = UDim2.fromOffset(if range > 55 then 177 else 212, 64)
	marker.AlwaysOnTop = range > 55
	marker.MaxDistance = range
	for _, bar in bars do
		bar.Visible = false
	end
	return true
end

-- Подсказка живёт только у бортов. На самой точке её заменяет штатная кнопка броска.
local function rinkLane(pos: Vector3): boolean
	local state = backyard:FindFirstChild("State")
	if
		not state
		or not state:IsA("StringValue")
		or state.Value ~= "active"
		or backyard:GetAttribute("RinkShotAt")
		or math.abs(pos.X + 4) > 31
		or math.abs(pos.Z - Rink.Start.Z) > 18
	then
		return false
	end
	local open = backyard:GetAttribute("RinkOpen")
	local target = if open then Rink.Start else backyard:GetAttribute("RinkGap")
	if typeof(target) ~= "Vector3" or (target - pos).Magnitude < 9 then
		return false
	end
	local key = if open then "Rink.Ready" elseif backyard:GetAttribute("RinkPile") then "Route.Pile" else "Rink.Lane"
	return pinpoint(target, key, 55)
end

-- Дать команде закончить самой. Если счёт не менялся четыре секунды, указать
-- ближайший настоящий остаток. Вблизи оставляем только засечки по краям.
local tails: { [string]: { score: number, changed: number } } = {}
local function lastPatch(pos: Vector3, only: string?): boolean
	local nearest: Vector3? = nil
	local distance = 90
	local pile = false
	for _, def in zones do
		if only and def.Name ~= only then
			continue
		end
		local zone = yard:FindFirstChild(def.Name)
		local target = zone and zone:GetAttribute("CleanupTarget")
		local score = zone and zone:FindFirstChild("Score")
		local state = zone and zone:FindFirstChild("State")
		if
			not zone
			or typeof(target) ~= "Vector3"
			or not score
			or not score:IsA("IntValue")
			or not state
			or not state:IsA("StringValue")
			or state.Value ~= "active"
		then
			tails[def.Name] = nil
			continue
		end
		local old = tails[def.Name]
		if not old or old.score ~= score.Value then
			tails[def.Name] = { score = score.Value, changed = os.clock() }
		elseif os.clock() - old.changed >= 4 then
			local d = (target - pos).Magnitude
			if d < distance then
				distance, nearest, pile = d, target, zone:GetAttribute("CleanupPile") == true
			end
		end
	end
	if not nearest then
		return false
	end
	local mode = closeMode(nearest, distance, nil, pile)
	if mode ~= "card" then
		return mode == "edges" and markEdges(nearest, pile, nil)
	end
	return pinpoint(nearest, if pile then "Hud.LastPile" else "Hud.LastSnow", 105)
end

local function show(): boolean
	for _, line in treads do
		line.rail.Visible = false
	end
	local hud = gui:FindFirstChild("GameHud")
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if
		not hud
		or not hud:IsA("ScreenGui")
		or not hud.Enabled
		or GuiService.MenuIsOpen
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

	local step = workspace:GetAttribute("OrderStep")
	-- The porch can be done first. Don't point back to the path while someone is working on the steps.
	if step == "Path" then
		local here = zoneConfig.zoneAt(root.Position.X, root.Position.Z)
		local porch = yard:FindFirstChild("Veranda")
		local state = porch and porch:FindFirstChild("State")
		if here and here.Name == "Veranda" and state and state:IsA("StringValue") and state.Value == "active" then
			return lastPatch(root.Position, "Veranda")
		end
	end
	if step == "Porch" then
		local target = Vector3.new(0, 3, -48)
		return lastPatch(root.Position, "Veranda")
			or ((target - root.Position).Magnitude >= 12 and pinpoint(target, "Order.Porch", 105))
	end
	if step == "Tracks" and math.abs(root.Position.X - Routes.byZone.Driveway.center) > 22 then
		return pinpoint(Vector3.new(42, 3, -27), "Order.GoDrive", 105)
	end
	if not step and not Guidance.shedGoal(player) and lastPatch(root.Position) then
		return true
	end
	if rinkLane(root.Position) then
		return true
	end
	marker.AlwaysOnTop = false
	marker.MaxDistance = if step then 115 else 55
	title.Position = UDim2.fromOffset(40, 3)
	for _, bar in bars do
		bar.Visible = true
	end
	for name, route in Routes.byZone do
		local zone = areas[name]
		local state = zone:FindFirstChild("State")
		local gap = zone:GetAttribute("RouteGap")
		if not state or not state:IsA("StringValue") or state.Value ~= "active" or typeof(gap) ~= "Vector3" then
			continue
		end
		if not step and name == "Yard" and (tonumber(player:GetAttribute("OnboardingStep")) or 0) < 2 then
			continue
		end
		local pos = root.Position
		if
			not step
			and (math.abs(pos.X - route.center - Routes.offset(route, pos.Z)) > 22 or pos.Z < -55 or pos.Z > 44)
		then
			continue
		end
		local patches = tonumber(zone:GetAttribute("RoutePatches")) or 0
		local progress = tonumber(zone:GetAttribute("RoutePercent")) or 0
		local pile = zone:GetAttribute("RoutePile") == true
		local previewZ = route.startZ + route.step * 14
		local lanes = zone:GetAttribute("RouteLanes")
		local hasTracks = typeof(lanes) == "Vector2" and lanes.Magnitude > 0
		local target = if progress == 0
				and not pile
				and not hasTracks
			then Vector3.new(route.center + Routes.offset(route, previewZ), 1, previewZ)
			else gap
		local mode = closeMode(target, (target - pos).Magnitude, progress, pile)
		if mode == "edges" then
			local center, width = CleanupGuide.row(target, route.halfWidth, zone:GetAttribute("RouteSpan"))
			if markEdges(if pile then target else center, pile, width) then
				return true
			end
		end
		if mode ~= "card" then
			continue
		end
		-- Не дублируем заголовок карточки HUD. При пропуске оставляем точную подсказку.
		local jobKey = if name == "Yard" and workspace:GetAttribute("PorchShortcut")
			then "Route.Shortcut"
			else "Route." .. name
		local compact = not pile and progress < 75 and hud:GetAttribute("RouteZone") == name
		marker.Size = UDim2.fromOffset(if compact then 132 else 226, 64)
		title.Visible = not compact
		title.Text = L(if pile then "Route.Pile" elseif progress >= 75 then "Route.Gap" else jobKey)
		-- Со стороны улицы метка проходит над крышей автомобиля и оставляет фары открытыми.
		local aboveCar = name == "Driveway" and pos.Z > target.Z and not pile
		point.WorldPosition = target + Vector3.new(0, if aboveCar then 7.5 else 4.4, 0)
		if typeof(lanes) == "Vector2" then
			for _, bar in bars do
				bar.Visible = false
			end
			for i, line in treads do
				line.rail.Position = UDim2.fromOffset(42, (if compact then 15 else 27) + (i - 1) * 6)
				line.rail.Size = UDim2.fromOffset(if compact then 72 else 164, 4)
				line.rail.Visible = true
				line.fill(if i == 1 then lanes.X else lanes.Y, Ui.Color.gold)
			end
			return true
		end
		for i, bar in bars do
			local span = if compact then 8 else 18
			local section = math.floor((i - 1) / 3)
			bar.Size = UDim2.fromOffset(span - 2, if compact then 7 else 5)
			bar.Position = UDim2.fromOffset(42 + (i - 1) * span + section * 2, if compact then 18 else 30)
			bar.BackgroundColor3 = if bit32.btest(patches, 2 ^ (i - 1)) then Ui.Color.gold else Ui.Color.blue
		end
		return true
	end
	return false
end

while workspace:GetAttribute("MatchState") ~= "finished" do
	near = false
	marker.Enabled = show()
	if near ~= wasNear then
		card.Visible, tip.Visible = not near, not near
		for _, s in strokes do
			reveal(s.border, 0.14, 0.065)
			reveal(s.ink, 0.09, 0.025)
		end
		wasNear = near
	end
	task.wait(0.25)
end
listen:Disconnect()
marker:Destroy()
point:Destroy()
