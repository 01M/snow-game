--!strict
-- Один указатель к цели: люк для активной кучи, продажа, выбранная полка или помощь рядом.
-- В поле зрения показываем метку, за краем обзора — стрелку. Вблизи цели указатель скрывается.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local snowGame = ReplicatedStorage:WaitForChild("SnowGame")
local config = require(snowGame:WaitForChild("Config"))
local Guidance = require(snowGame:WaitForChild("Guidance"))
local CrewFeedback = require(snowGame:WaitForChild("CrewFeedback"))
local pilePath = require(snowGame:WaitForChild("PilePath")).watch()
local ZoneConfig = require(snowGame:WaitForChild("ZoneConfig"))
local Toasts = require(snowGame:WaitForChild("Toasts"))
local Locale = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Locale"))
local Shop = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Shop"))
local Ui = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Ui"))

local player = Players.LocalPlayer
local new = Ui.new

local FULL_RATIO = 0.9 -- показывать с 90% рюкзака
local METERS_PER_STUD = 0.28
local ELLIPSE_X, ELLIPSE_Y = 0.3, 0.26 -- полуоси эллипса стрелки (доля экрана)
local UPDATE_EVERY = 0.1
local SELL = { Icon = "MelterArt", Text = "Hud.SellMarker", Offset = Vector3.new(0, 7, 0), Near = 16 }
local MANHOLE = { Icon = "ToolSnowPusher", Text = "Hud.ManholeMarker", Offset = Vector3.new(0, 4, 0), Near = 0 }
local ASSIST = { Icon = "ToolShovel", Text = "Hud.Pile.Help", Offset = Vector3.new(0, 5, 0), Near = 4 }
local TRIAL = { Icon = "ToolSnowblower", Text = "Trial.Marker", Offset = Vector3.new(0, 6, 0), Near = 7 }
local MANHOLE_RATE = math.round(config.ManholePayRatio * 100)
local TOOL_ICONS: { [string]: string } = { Shovel = "ToolShovel", Blower = "ToolSnowPusher", Vacuum = "ToolSnowblower" }
local SHELVES: { [string]: typeof(SELL) } = {}
for id, icon in TOOL_ICONS do
	SHELVES[id] = { Icon = icon, Text = "Hud.ShedMarker", Offset = Vector3.new(0, 6, 0), Near = 7 }
end

-- Проекция камеры и обе подсказки используют одну область без отступа верхней панели Roblox.
local playerGui = player:WaitForChild("PlayerGui")
local screen = new("ScreenGui", {
	Name = "SellPointer",
	ResetOnSpawn = false,
	ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	DisplayOrder = -1, -- под HUD
	Enabled = false,
	Parent = playerGui,
})
local marker = Ui.pill({
	Name = "SellMarker",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Size = UDim2.fromOffset(170, 38),
	BackgroundColor3 = Ui.Color.night,
	Parent = screen,
}, {
	Ui.icon("MelterArt", {
		Name = "Icon",
		Size = UDim2.fromOffset(26, 26),
		Position = UDim2.fromOffset(8, 6),
	}),
	Ui.label({
		Name = "Text",
		Size = UDim2.new(1, -44, 1, 0),
		Position = UDim2.fromOffset(38, 0),
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = Ui.Color.text,
		Text = "",
	}, { new("UITextSizeConstraint", { MaxTextSize = 18 }) }),
})
local markerText = marker:FindFirstChild("Text") :: TextLabel
local markerIcon = marker:FindFirstChild("Icon") :: ImageLabel
local markerScale = new("UIScale", { Parent = marker })

-- Стрелка у края обзора
local arrow = new("Frame", {
	Name = "Arrow",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Size = UDim2.fromOffset(46, 46),
	BackgroundTransparency = 1,
	Parent = screen,
}, {
	-- остриё: квадрат, повёрнутый на 45°, торчит вправо (вращаем весь Frame)
	new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.86, 0.5),
		Size = UDim2.fromOffset(23, 23),
		Rotation = 45,
		BackgroundColor3 = Ui.Color.amber,
		BorderSizePixel = 0,
	}),
	new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Ui.Color.night,
		BorderSizePixel = 0,
	}, { Ui.corner("full") }),
})
local arrowIcon = Ui.icon("MelterArt", {
	Name = "ArrowIcon",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Size = UDim2.fromOffset(28, 28),
	Parent = screen,
})
local scale = new("UIScale", { Parent = arrow })
local iconScale = new("UIScale", { Parent = arrowIcon })

local function stat(name: string): number
	local stats = player:FindFirstChild("leaderstats")
	local value = stats and stats:FindFirstChild(name)
	return if value and value:IsA("IntValue") then value.Value else 0
end

local teamHintShown = false
local function pileDestination(): BasePart?
	local character = player.Character
	local tool = character and character:FindFirstChildOfClass("Tool")
	if not tool or tool:GetAttribute("SnowToolId") ~= "Blower" then
		return nil
	end
	local yard = workspace:FindFirstChild("SnowYard")
	local piles = yard and yard:FindFirstChild("Piles")
	if not piles then
		return nil
	end
	for _, pile in piles:GetChildren() do
		if not pile:IsA("BasePart") or pile:GetAttribute("PusherId") ~= player.UserId then
			continue
		end
		local pos = pile.Position
		local area = ZoneConfig.zoneAt(pos.X, pos.Z)
		local holes = yard and yard:FindFirstChild("Manholes")
		-- Проверяем и зону кучи, и зону крышки. Ближайший по прямой люк может быть за забором.
		local folder = area and yard and yard:FindFirstChild(area.Name)
		local state = folder and folder:FindFirstChild("State")
		if area and state and state:IsA("StringValue") and state.Value ~= "locked" and holes then
			local nearest: BasePart? = nil
			local best = math.huge
			for _, model in holes:GetChildren() do
				local lid = model:IsA("Model") and model.PrimaryPart
				if lid and ZoneConfig.zoneAt(lid.Position.X, lid.Position.Z) == area then
					local distance = (lid.Position - pos).Magnitude
					if distance < best then
						nearest, best = lid, distance
					end
				end
			end
			if nearest then
				return nearest
			end
		end
		if not teamHintShown and #Players:GetPlayers() > 1 then
			teamHintShown = true
			Toasts.get().show(Locale.t("Hud.Pile.Team"), "info", "ToolShovel")
		end
		break
	end
	return nil
end

-- PusherId обозначает того, кто сейчас толкает кучу. После отпускания не называем
-- автора, но оставляем доступную для подбора чужую или смешанную кучу.
local function nearbyCrewPile(position: Vector3): BasePart?
	if #Players:GetPlayers() < 2 or (tonumber(player:GetAttribute("OnboardingStep")) or 0) < 2 then
		return nil
	end
	local tool = player.Character and player.Character:FindFirstChildOfClass("Tool")
	if tool and tool:GetAttribute("SnowToolId") ~= "Shovel" then
		return nil
	end
	local yard = workspace:FindFirstChild("SnowYard")
	local piles = yard and yard:FindFirstChild("Piles")
	local area = ZoneConfig.zoneAt(position.X, position.Z)
	local camera = workspace.CurrentCamera
	if not area or not piles or not camera then
		return nil
	end
	-- У кучи на дорожке, на катке или в конце зоны уже может быть метка.
	local guide = playerGui:FindFirstChild("RouteGuide")
	local point = if guide and guide:IsA("BillboardGui") and guide.Enabled then guide.Adornee else nil
	local target = if point and point:IsA("Attachment") then point.WorldPosition else nil
	local nearest: BasePart? = nil
	local best = 42
	local flat = Vector3.new(position.X, 0, position.Z)
	for _, pile in piles:GetChildren() do
		local id = pile:GetAttribute("PusherId")
		local source = pile:GetAttribute("SoleSourceId")
		if not pile:IsA("BasePart") or not CrewFeedback.offersHelp(player.UserId, id, source) then
			continue
		end
		local pos = pile.Position
		if target and CrewFeedback.samePile(pos, target) then
			continue
		end
		local distance = (pos - position).Magnitude
		if distance < best and ZoneConfig.zoneAt(pos.X, pos.Z) == area then
			local _, visible = camera:WorldToViewportPoint(pos + ASSIST.Offset)
			if visible and pilePath.clear(flat, Vector3.new(pos.X, 0, pos.Z)) then
				nearest, best = pile, distance
			end
		end
	end
	return nearest
end

local function destination(position: Vector3): (BasePart?, typeof(SELL))
	local lid = pileDestination()
	if lid then
		return lid, MANHOLE
	end
	local snow = stat("Backpack")
	if snow > 0 then
		local capacity = (player:GetAttribute("BackpackCapacity") or config.BackpackCapacity) :: number
		local stepsDone = player:GetAttribute("OnboardingStep")
		local step = if typeof(stepsDone) == "number" then config.Onboarding[stepsDone + 1] else nil
		local remaining = if step and step.Id == "Sell"
			then (step.Goal or 0) - ((player:GetAttribute("OnboardingProgress") or 0) :: number)
			else 0
		-- Даже с автопродажей задание можно закрыть у печки, не заполняя весь рюкзак.
		local autoSell = Shop.hasPass(player, "AutoSell")
		local ready = remaining > 0 and snow >= remaining and not (autoSell and snow >= capacity)
		if ready or (not autoSell and capacity > 0 and snow >= capacity * FULL_RATIO) then
			return Guidance.sellZone(position), SELL
		end
	end
	local goal = Guidance.shedGoal(player)
	if goal and SHELVES[goal] then
		local shop = workspace:FindFirstChild("ToolShop")
		local shelves = shop and shop:FindFirstChild("Shelves")
		local shelf = shelves and shelves:FindFirstChild("Shelf_" .. goal)
		local anchor = shelf and shelf:FindFirstChild("PromptAnchor")
		if anchor and anchor:IsA("BasePart") then
			return anchor, if goal == "Vacuum" and Guidance.trialReady(player) then TRIAL else SHELVES[goal]
		end
	end
	if snow < (tonumber(player:GetAttribute("BackpackCapacity")) or config.BackpackCapacity) then
		local pile = nearbyCrewPile(position)
		if pile then
			return pile, ASSIST
		end
	end
	return nil, SELL
end

-- Не прячем подсказку за карточками HUD. Их фактический размер уже учитывает UIScale.
local HUD_EDGES = {
	{ "TopLeft", "TaskCard" },
	{ "TopLeft", "Weather" },
	{ "TopCenter", "Bag" },
	{ "TopRight", "Cash" },
	{ "TopRight", "Buttons" },
}
local function belowHud(x: number, y: number, half: Vector2, vp: Vector2): UDim2
	local hud = playerGui:FindFirstChild("GameHud")
	if hud and y - half.Y < vp.Y * 0.5 then
		for _, edge in HUD_EDGES do
			local group = hud:FindFirstChild(edge[1])
			local item = group and group:FindFirstChild(edge[2])
			if item and item:IsA("GuiObject") and item.Visible then
				local pos = item.AbsolutePosition - screen.AbsolutePosition
				local endPos = pos + item.AbsoluteSize
				if x + half.X > pos.X and x - half.X < endPos.X then
					y = math.max(y, math.min(endPos.Y + half.Y, vp.Y * 0.5))
				end
			end
		end
	end
	return UDim2.fromOffset(x, y)
end

local acc = UPDATE_EVERY
local rateShown = false
local zone: BasePart?
local style = SELL
RunService:BindToRenderStep("SellPointer", Enum.RenderPriority.Camera.Value + 1, function(dt)
	acc += dt
	if workspace:GetAttribute("MatchState") ~= "playing" then
		zone = nil
		acc = UPDATE_EVERY
		screen.Enabled = false
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local camera = workspace.CurrentCamera
	if not root or not camera then
		screen.Enabled = false
		return
	end
	local refresh = acc >= UPDATE_EVERY
	if refresh then
		acc = 0
		local nextZone, nextStyle = destination(root.Position)
		zone = nextZone
		if style ~= nextStyle then
			style = nextStyle
			marker.Size = UDim2.fromOffset(if style == ASSIST then 208 else 170, 38)
			Ui.setIcon(markerIcon, style.Icon)
			Ui.setIcon(arrowIcon, style.Icon)
		end
	end
	if not zone or not zone.Parent then
		screen.Enabled = false
		return
	end
	local target = zone.Position
	local distance = (target - root.Position).Magnitude
	if distance <= style.Near then
		screen.Enabled = false
		return
	end

	-- Метка сменяется стрелкой, когда целиком перестаёт помещаться на экране.
	local vp = camera.ViewportSize
	local aim = target + style.Offset
	local point, inView = camera:WorldToViewportPoint(aim)
	local s = Ui.screenScale(0.75, 1)
	local margin = Vector2.new(marker.Size.X.Offset, marker.Size.Y.Offset) * (s / 2) + Vector2.new(8, 8)
	local onScreen = inView
		and point.X > margin.X
		and point.X < vp.X - margin.X
		and point.Y > margin.Y
		and point.Y < vp.Y - margin.Y
	-- Помощь — короткая подпись над видимой кучей, без второй навигационной стрелки.
	if style == ASSIST and not onScreen then
		screen.Enabled = false
		return
	end
	arrow.Visible = not onScreen
	arrowIcon.Visible = not onScreen
	if style == MANHOLE and not rateShown then
		-- На метке уже виден тариф. Если первой показалась стрелка, объясняем его один раз.
		if not onScreen then
			Toasts.get().show(Locale.t(style.Text, { pct = MANHOLE_RATE }), "info", style.Icon)
		end
		rateShown = true
	end
	if onScreen then
		if refresh or not screen.Enabled or not marker.Visible then
			if style == ASSIST then
				local id = zone:GetAttribute("PusherId")
				local driver = if typeof(id) == "number" then Players:GetPlayerByUserId(id) else nil
				markerText.Text = if driver
					then Locale.t(style.Text, { name = driver.DisplayName })
					else Locale.t("Hud.Pile.Handoff")
				local equipped = character and character:FindFirstChildOfClass("Tool")
				Ui.setIcon(markerIcon, if equipped then "ToolShovelArt" else "ToolHandArt")
			else
				markerText.Text =
					Locale.t(style.Text, { m = math.floor(distance * METERS_PER_STUD + 0.5), pct = MANHOLE_RATE })
			end
		end
		markerScale.Scale = s
		marker.Position = belowHud(point.X, point.Y, margin, vp)
		marker.Visible = true
		screen.Enabled = true
		return
	end
	marker.Visible = false

	-- В координатах камеры X всегда направлен вправо. Для цели за спиной ведём вниз, к развороту.
	local relative = camera.CFrame:PointToObjectSpace(aim)
	local angle = math.atan2(if relative.Z > 0 then relative.Z else -relative.Y, relative.X)
	local pos = vp / 2 + Vector2.new(math.cos(angle) * vp.X * ELLIPSE_X, math.sin(angle) * vp.Y * ELLIPSE_Y)
	scale.Scale = s
	iconScale.Scale = s
	arrow.Position = belowHud(pos.X, pos.Y, Vector2.new(42, 42) * s, vp)
	arrow.Rotation = math.deg(angle)
	arrowIcon.Position = arrow.Position
	screen.Enabled = true
end)
