--!strict
-- Контур на видимой поверхности снега. У ветра две дуги соединены прямыми, у круглых целей span = 0.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Ui = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Ui"))
local Weather = require(script.Parent:WaitForChild("Weather"))
local gui = Players.LocalPlayer:WaitForChild("PlayerGui")

type Surface = (Vector3) -> number?
local SPACING = 2.2

local function anchor(position: Vector3): Attachment
	local point = Instance.new("Attachment")
	point.Name = "WeatherTarget"
	point.Parent = workspace.Terrain
	point.WorldPosition = position
	return point
end

local function line(a: Attachment, b: Attachment, color: Color3): Beam
	local beam = Instance.new("Beam")
	beam.Enabled = false
	beam.Attachment0, beam.Attachment1 = a, b
	beam.FaceCamera = true
	beam.Segments = 1
	beam.LightInfluence = 0
	beam.Transparency = NumberSequence.new(0.08)
	beam.Color = ColorSequence.new(color)
	beam.Width0, beam.Width1 = 0.17, 0.17
	beam.Parent = a
	return beam
end

local function outline(e: Weather.Event, center: Vector3, axis: Vector3): { Attachment }
	local normal = Vector3.new(-axis.Z, 0, axis.X)
	local arc = math.ceil(math.pi * e.radius / SPACING)
	local side = math.ceil(2 * e.span / SPACING)
	local points: { Attachment } = {}
	for _, sign in { 1, -1 } do
		for i = 0, arc - 1 do
			local t = math.pi * i / arc
			local offset = axis * (e.span + e.radius * math.sin(t)) + normal * (e.radius * math.cos(t))
			table.insert(points, anchor(center + offset * sign))
		end
		for i = 0, side - 1 do
			local offset = axis * (e.span * (1 - 2 * i / side)) - normal * e.radius
			table.insert(points, anchor(center + offset * sign))
		end
	end
	return points
end

local function showPin(e: Weather.Event, top: Attachment): boolean
	local char = Players.LocalPlayer.Character
	local sell = gui:FindFirstChild("SellPointer")
	local hud = gui:FindFirstChild("GameHud")
	if
		not char
		or not hud
		or not hud:IsA("ScreenGui")
		or not hud.Enabled
		or (sell and sell:IsA("ScreenGui") and sell.Enabled)
	then
		return false
	end
	local pos = char:GetPivot().Position
	if Weather.distanceSquared(e, pos.X, pos.Z) <= (e.radius + 19) ^ 2 then
		return false
	end
	-- При совпадении направлений оставляем читаемым указатель мини-заказа.
	local route = gui:FindFirstChild("RouteGuide")
	local camera = workspace.CurrentCamera
	if camera and route and route:IsA("BillboardGui") and route.Enabled then
		local target = route.Adornee
		if
			target
			and target:IsA("Attachment")
			and (target.WorldPosition - camera.CFrame.Position).Magnitude <= route.MaxDistance
		then
			local a, visible = camera:WorldToViewportPoint(target.WorldPosition)
			local b = camera:WorldToViewportPoint(top.WorldPosition)
			if visible and math.abs(a.X - b.X) < route.Size.X.Offset / 2 + 26 and math.abs(a.Y - b.Y) < 58 then
				return false
			end
		end
	end
	return true
end

local function draw(e: Weather.Event, surface: Surface): () -> ()
	local color = Weather.colors[e.kind]
	local center = Vector3.new(e.x, 0, e.z)
	local axis = if e.alongX then Vector3.xAxis else Vector3.zAxis
	local points = outline(e, center, axis)
	local edges: { Beam } = {}
	local visible: { boolean } = {}
	for i, point in points do
		edges[i] = line(point, points[i % #points + 1], color)
	end

	-- Издалека виден значок события. Вблизи оставляем только границу под ногами.
	local top = anchor(center + Vector3.yAxis * 12)
	local foot = anchor(center + Vector3.yAxis)
	local guide = line(top, foot, color)
	guide.Width0, guide.Width1 = 0.1, 0.65
	guide.Transparency = NumberSequence.new(0.46, 0.88)
	local pin = Ui.new("BillboardGui", {
		Name = "WeatherPin",
		Adornee = top,
		Enabled = false,
		AlwaysOnTop = false,
		Size = UDim2.fromOffset(48, 48),
		LightInfluence = 0,
		Parent = top,
	})
	local disc = Ui.new("Frame", {
		Position = UDim2.fromOffset(4, 4),
		Size = UDim2.fromOffset(40, 40),
		BackgroundColor3 = color,
		Parent = pin,
	}, { Ui.corner("full"), Ui.border(2) })
	Ui.icon("Snow", { Position = UDim2.fromOffset(4, 4), Size = UDim2.fromOffset(32, 32), Parent = disc })

	local running = true
	local function clear()
		if not running then
			return
		end
		running = false
		top:Destroy()
		foot:Destroy()
		for _, point in points do
			point:Destroy()
		end
	end
	task.spawn(function()
		while running and workspace:GetServerTimeNow() < e.endsAt do
			for i, point in points do
				local pos = point.WorldPosition
				local h = surface(pos)
				visible[i] = h ~= nil
				if h and math.abs(pos.Y - (h + 0.14)) > 0.025 then
					point.WorldPosition = Vector3.new(pos.X, h + 0.14, pos.Z)
				end
			end
			for i, beam in edges do
				beam.Enabled = visible[i] and visible[i % #points + 1]
			end

			local show = showPin(e, top)
			pin.Enabled = show
			guide.Enabled = show
			task.wait(0.2)
		end
		clear()
	end)
	return clear
end

return function(surface: Surface)
	local current: Weather.Event? = nil
	local stop: (() -> ())? = nil
	local function refresh()
		local e = Weather.read()
		if not e or e.phase ~= "active" or workspace:GetAttribute("MatchState") ~= "playing" then
			e = nil
		end
		if e and current and e.id == current.id and e.step == current.step then
			return
		end
		if stop then
			stop()
		end
		current = e
		stop = if e then draw(e, surface) else nil
	end
	workspace:GetAttributeChangedSignal("SnowEvent"):Connect(refresh)
	workspace:GetAttributeChangedSignal("MatchState"):Connect(refresh)
	refresh()
end
