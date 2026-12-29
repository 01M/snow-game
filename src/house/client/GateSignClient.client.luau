--!strict
-- У створок виден только замок. При подходе над ним раскрывается подсказка с прогрессом.
-- Состояние ворот и условия открытия по-прежнему задаёт сервер.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local snowGame = ReplicatedStorage:WaitForChild("SnowGame")
local zoneConfig = require(snowGame:WaitForChild("ZoneConfig"))
local ZoneProgress = require(snowGame:WaitForChild("ZoneProgress"))
local Locale = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Locale"))
local Ui = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Ui"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local new = Ui.new

local SHOW_DISTANCE, HIDE_DISTANCE = 13, 16
local UPDATE_EVERY = 0.2
local iron = Color3.fromHex("374754")
local nickel = Color3.fromHex("BECAD0")
local brass = Color3.fromHex("E9AB54")
local deep = Color3.fromHex("292E33")

type Zone = typeof(zoneConfig.Zones[1])
type Sign = {
	zone: Zone,
	previous: { Zone },
	lock: Model?,
	gui: BillboardGui,
	hint: TextLabel,
	percent: TextLabel,
	bar: Frame,
	setBar: (number, Color3?) -> (),
	near: boolean,
	panel: BasePart?,
}

-- Накладка охватывает стык створок. Дужка и скважина смотрят в сторону подхода.
-- У коллизии высота 20, поэтому привязываемся к реальной высоте штакетника.
local function latch(gate: BasePart, panel: BasePart): Model
	local model = Instance.new("Model")
	model.Name = "GateLock"
	local center = Vector3.new(gate.Position.X, panel.Position.Y + panel.Size.Y / 2 - 1.43, gate.Position.Z)
	local front = if gate.Size.X > gate.Size.Z then Vector3.zAxis else -math.sign(gate.Position.X) * Vector3.xAxis
	local mount = CFrame.lookAt(center, center + front)
	local function metal(name: string, size: Vector3, pose: CFrame, tint: Color3, round: boolean?)
		local part = Instance.new("Part")
		part.Name = name
		part.Anchored = true
		part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
		part.Material = Enum.Material.Metal
		part.Color = tint
		if round then
			part.Shape = Enum.PartType.Cylinder
		end
		part.Size = size
		part.CFrame = mount * pose
		part.Parent = model
	end

	metal("Hasp", Vector3.new(1.34, 0.24, 0.56), CFrame.new(0, 0.26, 0), iron)
	local face = CFrame.Angles(0, math.pi / 2, 0)
	for _, side in { -1, 1 } do
		metal("Rivet", Vector3.new(0.61, 0.095, 0.095), CFrame.new(side * 0.54, 0.26, 0) * face, nickel, true)
		metal(
			"Shackle",
			Vector3.new(0.21, 0.08, 0.08),
			CFrame.new(side * 0.2, 0.3, -0.39) * CFrame.Angles(0, 0, math.pi / 2),
			nickel,
			true
		)
	end
	metal("Eye", Vector3.new(0.18, 0.18, 0.22), CFrame.new(0, 0.34, -0.36), iron)
	for i = 1, 6 do
		local t = (i - 0.5) * math.pi / 6
		local pose = CFrame.new(0.2 * math.cos(t), 0.39 + 0.2 * math.sin(t), -0.39)
		metal("Shackle", Vector3.new(0.13, 0.08, 0.08), pose * CFrame.Angles(0, 0, t + math.pi / 2), nickel, true)
	end
	metal("Lock", Vector3.new(0.7, 0.48, 0.26), CFrame.new(0, 0, -0.4), brass)
	metal("Lip", Vector3.new(0.73, 0.055, 0.29), CFrame.new(0, -0.21, -0.4), Color3.fromHex("AA6930"))
	metal("Keyhole", Vector3.new(0.025, 0.14, 0.14), CFrame.new(0, 0.056, -0.525) * face, deep, true)
	metal("Slot", Vector3.new(0.07, 0.14, 0.02), CFrame.new(0, -0.055, -0.525), deep)
	model.Parent = gate
	return model
end

-- Размер в пикселях остаётся читаемым рядом с воротами даже при приближении камеры.
local function build(gate: BasePart, zone: Zone, previous: { Zone }): Sign
	local gui = new("BillboardGui", {
		Name = "GateSign_" .. gate.Name,
		Size = UDim2.fromOffset(238, 50),
		SizeOffset = Vector2.new(0, 0.5),
		LightInfluence = 0,
		MaxDistance = 55,
		Active = false,
		ResetOnSpawn = false,
		Enabled = false,
		Parent = playerGui,
	})
	local board = Ui.pill({
		Name = "GateHint",
		Position = UDim2.fromOffset(2, 2),
		Size = UDim2.new(1, -4, 1, -4),
		BackgroundColor3 = Ui.Color.night,
		Parent = gui,
	})
	local hint = Ui.label({
		Name = "Hint",
		Position = UDim2.fromOffset(10, 2),
		Size = UDim2.new(1, -20, 1, -11),
		FontFace = Ui.Font.bold,
		TextColor3 = Ui.Color.text,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextScaled = true,
		TextWrapped = true,
		Text = "",
		Parent = board,
	}, { new("UITextSizeConstraint", { MaxTextSize = 17 }) })
	local percent = Ui.label({
		Name = "Percent",
		Position = UDim2.new(1, -56, 0, 2),
		Size = UDim2.new(0, 46, 1, -11),
		FontFace = Ui.Font.numbers,
		TextColor3 = Ui.Color.gold,
		TextSize = 17,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "",
		Parent = board,
	})
	local bar, setBar = Ui.bar({
		Name = "Progress",
		Position = UDim2.new(0, 12, 1, -8),
		Size = UDim2.new(1, -24, 0, 3),
		BackgroundColor3 = Ui.Color.inkSoft,
		BorderSizePixel = 0,
		Parent = board,
	})
	return {
		zone = zone,
		previous = previous,
		gui = gui,
		hint = hint,
		percent = percent,
		bar = bar,
		setBar = setBar,
		near = false,
	}
end

local signs: { [BasePart]: Sign } = {}
local fences = workspace:WaitForChild("Blockout"):WaitForChild("Fences")
local zonesByGate: { [string]: Zone } = {}
for _, zone in zoneConfig.Zones do
	if type(zone.Gate) == "string" then
		zonesByGate[zone.Gate] = zone
	end
end

local function mount(gate: Instance)
	local zone = zonesByGate[gate.Name]
	if not zone or not gate:IsA("BasePart") or signs[gate] or gate.Parent ~= fences then
		return
	end
	local previous: { Zone } = {}
	for _, z in zoneConfig.Zones do
		if z.Stage == zone.Stage - 1 then
			table.insert(previous, z)
		end
	end
	signs[gate] = build(gate, zone, previous)
end

fences.ChildAdded:Connect(mount)
fences.ChildRemoved:Connect(function(gate)
	if not gate:IsA("BasePart") then
		return
	end
	local sign = signs[gate]
	if sign then
		signs[gate] = nil
		sign.gui:Destroy()
		if sign.lock then
			sign.lock:Destroy()
		end
	end
end)
for _, gate in fences:GetChildren() do
	mount(gate)
end

-- Доля относится к условию открытия. У недоступных ворот в коротком заказе шкалы нет.
local function requirement(sign: Sign): (string?, number?)
	local yard = workspace:FindFirstChild("SnowYard")
	local short = workspace:GetAttribute("HouseOrder") == "Departure"
	if
		workspace:GetAttribute("MatchState") == "finished" or (short and workspace:GetAttribute("OrderStep") == "Sent")
	then
		return nil, nil
	end
	if short and sign.zone.Name ~= "Driveway" then
		return Locale.t("Order.Closed"), nil
	end
	if sign.zone.Name == "Driveway" and (short or workspace:GetAttribute("PorchShortcut")) then
		local front = yard and yard:FindFirstChild("Yard")
		local path = (tonumber(if front then front:GetAttribute("RoutePercent") else nil) or 0) / 100
		local pathPile = path < 1 and front and front:GetAttribute("RoutePile")
		if short then
			local porch = ZoneProgress.read("Veranda")
			local share = (path + ZoneProgress.share(porch.score, porch.total, porch.state == "finished")) / 2
			if share >= 1 then
				return nil, nil
			elseif pathPile or porch.waitingForPiles then
				local zone = if pathPile then "Zone.Yard" else "Zone.Veranda"
				return Locale.t("Gate.ClearPiles", { zones = Locale.t(zone) }), share
			elseif path >= 1 then
				return Locale.t("Order.Porch"), share
			end
			return Locale.t(if porch.state == "finished" then "Gate.Porch" else "Order.PathGate"), share
		end
		if pathPile then
			return Locale.t("Gate.ClearPiles", { zones = Locale.t("Zone.Yard") }), path
		elseif path < 1 then
			return Locale.t("Gate.Porch"), path
		end
		-- Если ветеран пришёл уже после расчистки маршрута, сервер не открывает
		-- ворота задним числом. До открытия показываем оставшиеся зоны этапа.
	end

	local names, waiting = {}, {}
	local score, total = 0, 0
	local function include(z: Zone)
		local progress = ZoneProgress.read(z.Name)
		if progress.state ~= "finished" then
			table.insert(names, Locale.t("Gate.Area." .. z.Name))
		end
		if progress.waitingForPiles then
			table.insert(waiting, Locale.t("Zone." .. z.Name))
		end
		score += if progress.state == "finished" then progress.total else progress.score
		total += progress.total
	end
	for _, z in sign.previous do
		include(z)
	end
	-- При раннем открытии выезда нужны оба этапа. Уже готовые зоны входят в долю,
	-- но не в текст. Так процент не падает в момент завершения переднего двора.
	local both = false
	local drive = yard and yard:FindFirstChild("Driveway")
	if sign.zone.Name == "SideYard" and drive and drive:GetAttribute("OpenedEarly") then
		local drivePending = #names > 0
		for _, other in zoneConfig.Zones do
			if other.Stage == 1 then
				include(other)
			end
		end
		both = drivePending and #names > 1
	end
	local share = ZoneProgress.share(score, total, false)
	if #waiting > 0 then
		return Locale.t("Gate.ClearPiles", { zones = table.concat(waiting, ", ") }), share
	elseif both then
		return Locale.t("Gate.Both"), share
	elseif #names == 0 then
		return nil, nil
	end
	local areas = if #names > 1
		then Locale.t("Gate.Join", { first = table.concat(names, ", ", 1, #names - 1), last = names[#names] })
		else names[1]
	return Locale.t("Gate.Hint", { zones = areas }), share
end

local function update()
	local character = player.Character
	local position = if character then character:GetPivot().Position else nil
	for gate, sign in signs do
		-- Меш может прийти по стримингу позже самой коллизии или выгрузиться отдельно.
		local model = gate:FindFirstChild("GateModel")
		local mesh = model and model:FindFirstChild("Snow")
		local panel = if mesh and mesh:IsA("BasePart") then mesh else nil
		if panel and ZoneProgress.read(sign.zone.Name).state ~= "locked" then
			panel = nil
		end
		if sign.panel ~= panel then
			sign.panel = panel
			if sign.lock then
				sign.lock:Destroy()
				sign.lock = nil
			end
			if panel then
				sign.gui.Adornee = panel
				sign.lock = latch(gate, panel)
				sign.gui.StudsOffsetWorldSpace = Vector3.yAxis * (panel.Size.Y / 2 - 0.45)
			end
		end
		local distance = if position and panel then (position - panel.Position).Magnitude else math.huge
		local near = distance <= (if sign.near then HIDE_DISTANCE else SHOW_DISTANCE) and not Ui.hasOpenWindow()
		sign.near = near
		if not near then
			sign.gui.Enabled = false
			continue
		end
		local hint, share = requirement(sign)
		sign.gui.Enabled = hint ~= nil
		if hint then
			sign.hint.Text = hint
			sign.hint.Size = if share then UDim2.new(1, -66, 1, -11) else UDim2.new(1, -20, 1, -4)
			sign.bar.Visible = share ~= nil
			sign.percent.Visible = share ~= nil
			if share then
				sign.percent.Text = ZoneProgress.percent(share)
				sign.setBar(share, brass)
			end
		end
	end
end

while true do
	update()
	task.wait(UPDATE_EVERY)
end
