--!strict
-- Один указатель к цели: первая покупка, первая продажа или почти полный рюкзак.
-- В поле зрения показываем метку, за краем обзора — стрелку. Вблизи цели указатель скрывается.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local config = require(ReplicatedStorage:WaitForChild("SnowGame"):WaitForChild("Config"))
local Locale = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Locale"))
local Shop = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Shop"))
local Ui = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Ui"))

local player = Players.LocalPlayer
local new = Ui.new

local FULL_RATIO = 0.9 -- показывать с 90% рюкзака
local METERS_PER_STUD = 0.28
local ELLIPSE_X, ELLIPSE_Y = 0.3, 0.26 -- полуоси эллипса стрелки (доля экрана)
local UPDATE_EVERY = 0.1
local SHOVEL_PRICE = assert(config.getTool("Shovel"), "Missing Shovel in Config.Tools").Price
local SELL = { Icon = "Melter", Text = "Hud.SellMarker", Offset = Vector3.new(0, 7, 0), Near = 16 }
local SHED = { Icon = "ToolShovel", Text = "Hud.ShedMarker", Offset = Vector3.new(0, 6, 0), Near = 7 }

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
	Size = UDim2.fromOffset(150, 40),
	BackgroundColor3 = Ui.Color.amber,
	Parent = screen,
}, {
	Ui.icon("Melter", { Name = "Icon", Size = UDim2.fromOffset(32, 32), Position = UDim2.fromOffset(4, 4) }),
	Ui.label({
		Name = "Text",
		Size = UDim2.new(1, -44, 1, 0),
		Position = UDim2.fromOffset(38, 0),
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = Ui.Color.ink,
		Text = "",
	}, { new("UITextSizeConstraint", { MaxTextSize = 22 }) }),
})
local markerText = marker:FindFirstChild("Text") :: TextLabel
local markerIcon = marker:FindFirstChild("Icon") :: ImageLabel
local markerScale = new("UIScale", { Parent = marker })

-- Стрелка у края обзора
local arrow = new("Frame", {
	Name = "Arrow",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Size = UDim2.fromOffset(52, 52),
	BackgroundTransparency = 1,
	Parent = screen,
}, {
	-- остриё: квадрат, повёрнутый на 45°, торчит вправо (вращаем весь Frame)
	new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.86, 0.5),
		Size = UDim2.fromOffset(26, 26),
		Rotation = 45,
		BackgroundColor3 = Ui.Color.amber,
		BorderSizePixel = 0,
	}),
	new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Ui.Color.amber,
		BorderSizePixel = 0,
	}, { Ui.corner("full") }),
})
local arrowIcon = Ui.icon("Melter", {
	Name = "ArrowIcon",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Size = UDim2.fromOffset(36, 36),
	Parent = screen,
})
local scale = new("UIScale", { Parent = arrow })
local iconScale = new("UIScale", { Parent = arrowIcon })

local function stat(name: string): number
	local stats = player:FindFirstChild("leaderstats")
	local value = stats and stats:FindFirstChild(name)
	return if value and value:IsA("IntValue") then value.Value else 0
end

local function lateSellZone(): BasePart?
	local yard = workspace:FindFirstChild("SnowYard")
	local zone = yard and yard:FindFirstChild("LateSnowDrop")
	return if zone and zone:IsA("BasePart") then zone else nil
end

local function horizontalDistance(a: Vector3, b: Vector3): number
	return Vector2.new(a.X - b.X, a.Z - b.Z).Magnitude
end

local function sellZone(position: Vector3, late: BasePart?): BasePart?
	local yard = workspace:FindFirstChild("SnowYard")
	local melter = yard and yard:FindFirstChild("Snowmelter")
	local zone = melter and melter:FindFirstChild("SellZone")
	local front = if zone and zone:IsA("BasePart") then zone else nil
	if not late or not front then
		return late or front
	end

	local blockout = workspace:FindFirstChild("Blockout")
	local fences = blockout and blockout:FindFirstChild("Fences")
	local sideGate = fences and fences:FindFirstChild("Gate_SideYard")
	local backGate = fences and fences:FindFirstChild("Gate_Backyard")
	if backGate and backGate:IsA("BasePart") and position.Z < backGate.Position.Z then
		return late
	end
	if sideGate and sideGate:IsA("BasePart") and position.X < sideGate.Position.X then
		-- До первой плавилки из бокового двора нужно сначала выйти через ворота.
		local viaGate = horizontalDistance(position, sideGate.Position)
			+ horizontalDistance(sideGate.Position, front.Position)
		if horizontalDistance(position, late.Position) < viaGate then
			return late
		end
	end
	return front
end

local function destination(position: Vector3, late: BasePart?): (BasePart?, typeof(SELL))
	local stepsDone = player:GetAttribute("OnboardingStep")
	local step = if typeof(stepsDone) == "number" then config.Onboarding[stepsDone + 1] else nil
	local snow = stat("Backpack")
	local capacity = (player:GetAttribute("BackpackCapacity") or config.BackpackCapacity) :: number
	local needsSale = snow > 0 and not Shop.hasPass(player, "AutoSell")
	local nearlyFull = capacity > 0 and snow >= capacity * FULL_RATIO
	local saleZone = if needsSale then sellZone(position, late) else nil
	-- В дальних зонах полный рюкзак важнее подсказки о покупке у дома.
	if late and saleZone == late and nearlyFull then
		return late, SELL
	end
	if (step and step.Id == "BuyShovel") or (typeof(stepsDone) == "number" and stepsDone >= #config.Onboarding) then
		local owned = (player:GetAttribute("OwnedTools") or "") :: string
		if stat("Cash") >= SHOVEL_PRICE and not string.find("," .. owned .. ",", ",Shovel,", 1, true) then
			local shop = workspace:FindFirstChild("ToolShop")
			local shelves = shop and shop:FindFirstChild("Shelves")
			local shelf = shelves and shelves:FindFirstChild("Shelf_Shovel")
			local anchor = shelf and shelf:FindFirstChild("PromptAnchor")
			if anchor and anchor:IsA("BasePart") then
				return anchor, SHED
			end
		end
	end

	if needsSale then
		local remaining = if step and step.Id == "Sell"
			then (step.Goal or 0) - ((player:GetAttribute("OnboardingProgress") or 0) :: number)
			else 0
		if (remaining > 0 and snow >= remaining) or nearlyFull then
			return saleZone, SELL
		end
	end
	return nil, SELL
end

-- Не прячем подсказку за карточками HUD. Их фактический размер уже учитывает UIScale.
local HUD_EDGES: { [string]: string } = { TopLeft = "TaskCard", TopCenter = "Chips", TopRight = "Buttons" }
local function belowHud(x: number, y: number, half: Vector2, vp: Vector2): UDim2
	local hud = playerGui:FindFirstChild("GameHud")
	if hud and y - half.Y < vp.Y * 0.5 then
		for name, edge in HUD_EDGES do
			local group = hud:FindFirstChild(name)
			local item = group and group:FindFirstChild(edge)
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
		local nextZone, nextStyle = destination(root.Position, lateSellZone())
		zone = nextZone
		if style ~= nextStyle then
			style = nextStyle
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
	arrow.Visible = not onScreen
	arrowIcon.Visible = not onScreen
	if onScreen then
		if refresh or not screen.Enabled or not marker.Visible then
			markerText.Text = Locale.t(style.Text, { m = math.floor(distance * METERS_PER_STUD + 0.5) })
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
