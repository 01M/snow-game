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

local PIXELS_PER_STUD = 60
local PLATE = UDim2.fromOffset(388, 146)
local CLOSED = UDim2.fromOffset(PLATE.X.Offset, 0)
local SHOW_DISTANCE, HIDE_DISTANCE = 13, 16
local UPDATE_EVERY = 0.2
local enamel = Color3.fromHex("244844")
local brass = Color3.fromHex("EFC67E")

type Zone = typeof(zoneConfig.Zones[1])
type Face = {
	gui: SurfaceGui,
	badge: Frame,
	reveal: Frame,
	hint: TextLabel,
	percent: TextLabel,
	setBar: (number, Color3?) -> (),
}
type Sign = {
	zone: Zone,
	previous: { Zone },
	faces: { Face },
	near: boolean,
	panel: BasePart?,
}

local function buildFace(gate: BasePart, face: Enum.NormalId): Face
	-- Над узким мешем Snow движок отсекает строки текста даже при ClipsDescendants = false.
	-- Высокая коллизия ворот вмещает и сам замок, и раскрывшуюся табличку.
	local gui = new("SurfaceGui", {
		Name = "GateSign_" .. gate.Name,
		Face = face,
		SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
		PixelsPerStud = PIXELS_PER_STUD,
		LightInfluence = 0.42,
		MaxDistance = 55,
		Adornee = gate,
		Active = false,
		ResetOnSpawn = false,
		Enabled = false,
		Parent = playerGui,
	})
	local badge = new("Frame", {
		Name = "GateLock",
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(98, 78),
		BackgroundColor3 = enamel,
		BorderSizePixel = 0,
		Parent = gui,
	}, { Ui.corner(9), Ui.border(3, Ui.Color.nightDeep) })
	Ui.icon("Lock", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(68, 68),
		ImageColor3 = brass,
		Parent = badge,
	})
	for _, x in { 10, 88 } do
		new("Frame", {
			Name = "Rivet",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0, x, 0.5, 0),
			Size = UDim2.fromOffset(7, 7),
			BackgroundColor3 = Ui.Color.paperLine,
			BorderSizePixel = 0,
			Parent = badge,
		}, { Ui.corner("full"), Ui.border(1) })
	end
	-- Раскрываем маску, а не шрифт. Текст не меняет переносы во время движения.
	local reveal = new("Frame", {
		Name = "Reveal",
		AnchorPoint = Vector2.new(0.5, 1),
		Size = CLOSED,
		ClipsDescendants = true,
		BackgroundTransparency = 1,
		Parent = gui,
	})
	local board = new("Frame", {
		Name = "GatePlate",
		Position = UDim2.fromOffset(4, 4),
		Size = UDim2.fromOffset(PLATE.X.Offset - 8, PLATE.Y.Offset - 8),
		BackgroundColor3 = enamel,
		BorderSizePixel = 0,
		Parent = reveal,
	}, { Ui.corner(7), Ui.border(3, Ui.Color.nightDeep) })
	new("Frame", {
		Name = "Pinstripe",
		Position = UDim2.fromOffset(6, 6),
		Size = UDim2.new(1, -12, 1, -12),
		BackgroundTransparency = 1,
		Parent = board,
	}, { Ui.corner(4), Ui.border(2, Ui.Color.paperLine) })
	local hint = Ui.label({
		Name = "Hint",
		Position = UDim2.fromOffset(15, 10),
		Size = UDim2.new(1, -30, 0, 82),
		FontFace = Ui.Font.bold,
		TextColor3 = Ui.Color.text,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextScaled = true,
		TextWrapped = true,
		Text = "",
		Parent = board,
	}, { new("UITextSizeConstraint", { MaxTextSize = 34 }) })
	local _, setBar = Ui.bar({
		Name = "Progress",
		Position = UDim2.fromOffset(22, 103),
		Size = UDim2.new(1, -122, 0, 9),
		BorderSizePixel = 0,
		Parent = board,
	})
	local percent = Ui.label({
		Name = "Percent",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -20, 0, 107),
		Size = UDim2.fromOffset(72, 32),
		FontFace = Ui.Font.numbers,
		TextColor3 = brass,
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "",
		Parent = board,
	})
	return { gui = gui, badge = badge, reveal = reveal, hint = hint, percent = percent, setBar = setBar }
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
	local acrossX = gate.Size.X > gate.Size.Z
	signs[gate] = {
		zone = zone,
		previous = previous,
		faces = {
			buildFace(gate, if acrossX then Enum.NormalId.Front else Enum.NormalId.Right),
			buildFace(gate, if acrossX then Enum.NormalId.Back else Enum.NormalId.Left),
		},
		near = false,
	}
end

fences.ChildAdded:Connect(mount)
fences.ChildRemoved:Connect(function(gate)
	if not gate:IsA("BasePart") then
		return
	end
	local sign = signs[gate]
	if sign then
		signs[gate] = nil
		for _, face in sign.faces do
			face.gui:Destroy()
		end
	end
end)
for _, gate in fences:GetChildren() do
	mount(gate)
end

local function update()
	local character = player.Character
	local position = if character then character:GetPivot().Position else nil
	for gate, sign in signs do
		-- Меш может прийти по стримингу позже самой коллизии или выгрузиться отдельно.
		local model = gate:FindFirstChild("GateModel")
		local mesh = model and model:FindFirstChild("Snow")
		local panel = if mesh and mesh:IsA("BasePart") then mesh else nil
		local locked = panel ~= nil and ZoneProgress.read(sign.zone.Name).state == "locked"
		local distance = if position and panel then (position - panel.Position).Magnitude else math.huge
		local near = locked and distance <= (if sign.near then HIDE_DISTANCE else SHOW_DISTANCE)
		if sign.panel ~= panel then
			sign.panel = panel
			if panel then
				local top = math.round((gate.Position.Y - panel.Position.Y - panel.Size.Y / 2) * PIXELS_PER_STUD)
				for _, face in sign.faces do
					face.badge.Position = UDim2.new(0.5, 0, 0.5, top + 23)
					face.reveal.Position = UDim2.new(0.5, 0, 0.5, top + 26)
				end
			end
		end
		for _, face in sign.faces do
			if face.gui.Enabled ~= locked then
				face.gui.Enabled = locked
			end
			if sign.near ~= near then
				Ui.Motion.tween(face.reveal, 0.17, { Size = if near then PLATE else CLOSED })
			end
		end
		sign.near = near
		if not near then
			continue
		end
		local names, waiting = {}, {}
		local score, total = 0, 0
		for _, z in sign.previous do
			local name = Locale.t("Zone." .. z.Name)
			local progress = ZoneProgress.read(z.Name)
			table.insert(names, name)
			if progress.waitingForPiles then
				table.insert(waiting, name)
			end
			score += if progress.state == "finished" then progress.total else progress.score
			total += progress.total
		end
		local share = ZoneProgress.share(score, total, false)
		local hint = if #waiting > 0
			then Locale.t("Gate.ClearPiles", { zones = table.concat(waiting, ", ") })
			else Locale.t("Gate.Hint", { zones = table.concat(names, ", ") })
		local yard = workspace:FindFirstChild("SnowYard")
		local short = workspace:GetAttribute("HouseOrder") == "Departure"
		local closed = short and sign.zone.Name ~= "Driveway"
		if closed then
			hint = Locale.t("Order.Closed")
			share = 0
		elseif short then
			local front = yard and yard:FindFirstChild("Yard")
			local path = (tonumber(if front then front:GetAttribute("RoutePercent") else nil) or 0) / 100
			local porch = ZoneProgress.read("Veranda")
			hint = Locale.t("Order.PathGate")
			share = (path + ZoneProgress.share(porch.score, porch.total, porch.state == "finished")) / 2
		elseif sign.zone.Name == "Driveway" and workspace:GetAttribute("PorchShortcut") then
			local front = yard and yard:FindFirstChild("Yard")
			hint = Locale.t("Gate.Porch")
			share = (tonumber(if front then front:GetAttribute("RoutePercent") else nil) or 0) / 100
		elseif sign.zone.Name == "SideYard" then
			local drive = yard and yard:FindFirstChild("Driveway")
			if drive and drive:GetAttribute("OpenedEarly") then
				local frontPending = false
				for _, other in zoneConfig.Zones do
					if other.Stage ~= 1 then
						continue
					end
					local first = ZoneProgress.read(other.Name)
					frontPending = frontPending or first.state ~= "finished"
					score += if first.state == "finished" then first.total else first.score
					total += first.total
				end
				if frontPending then
					share = ZoneProgress.share(score, total, false)
					hint = Locale.t("Gate.Both")
				end
			end
		end
		local pct = if closed then "" else ZoneProgress.percent(share)
		for _, face in sign.faces do
			face.hint.Text = hint
			face.percent.Text = pct
			face.setBar(share, brass)
		end
	end
end

while true do
	update()
	task.wait(UPDATE_EVERY)
end
