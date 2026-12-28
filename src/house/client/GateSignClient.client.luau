--!strict
-- GateSignClient: табличка на закрытых воротах зоны (V-5). Только клиент.
-- Ворота — Workspace.Blockout.Fences.<Gate> из ZoneConfig (невидимая коллизия, меш ворот внутри).
-- На обеих широких гранях — SurfaceGui с замком, подсказкой «Очисти <зоны прошлого этапа>» и общим прогрессом этих зон.
-- Табличка видна, пока State зоны за воротами = "locked" (SnowYard.<Зона>.State ставит BlowServer).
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

local PIXELS_PER_STUD = 50
local SIGN_STUDS = Vector2.new(7.5, 3) -- размер таблички
local SIGN_CENTER_Y = 8 -- высота центра таблички: над воротами (~1..7), снег у забора их почти засыпает
local UPDATE_EVERY = 0.25

type Zone = typeof(zoneConfig.Zones[1])
type Sign = {
	zone: Zone,
	previous: { Zone },
	guis: { SurfaceGui },
	hints: { TextLabel },
	percents: { TextLabel },
	setBars: { (number, Color3?) -> () },
}

-- Две широкие грани детали ворот
local function wideFaces(part: BasePart): { Enum.NormalId }
	if part.Size.X < part.Size.Z then
		return { Enum.NormalId.Right, Enum.NormalId.Left }
	end
	return { Enum.NormalId.Front, Enum.NormalId.Back }
end

local function buildFace(part: BasePart, face: Enum.NormalId, sign: Sign)
	local wide = if face == Enum.NormalId.Right or face == Enum.NormalId.Left then part.Size.Z else part.Size.X
	local bottom = part.Position.Y - part.Size.Y / 2
	local fromTop = (part.Size.Y - (SIGN_CENTER_Y - bottom)) / part.Size.Y
	local gui = new("SurfaceGui", {
		Name = "GateSign_" .. part.Name,
		Adornee = part,
		Face = face,
		SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud,
		PixelsPerStud = PIXELS_PER_STUD,
		LightInfluence = 0.3,
		MaxDistance = 34,
		ResetOnSpawn = false,
		Enabled = false,
		Parent = playerGui,
	})
	local board = new("Frame", {
		Name = "GatePlate",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, fromTop),
		Size = UDim2.fromOffset(SIGN_STUDS.X * PIXELS_PER_STUD, SIGN_STUDS.Y * PIXELS_PER_STUD),
		BackgroundColor3 = Ui.Color.nightRaised,
		BorderSizePixel = 0,
		Parent = gui,
	}, { Ui.corner(6), Ui.border(2) })
	local lock = Ui.icon("Lock", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromOffset(16, 52),
		Size = UDim2.fromOffset(58, 58),
		Parent = board,
	})
	lock.ImageColor3 = Ui.Color.gold
	local hint = Ui.label({
		Position = UDim2.fromOffset(88, 9),
		Size = UDim2.new(1, -106, 0, 86),
		FontFace = Ui.Font.bold,
		TextColor3 = Ui.Color.text,
		TextScaled = true,
		TextWrapped = true,
		Text = "",
		Parent = board,
	}, { new("UITextSizeConstraint", { MaxTextSize = 34 }) })
	local _bar, setBar = Ui.bar({
		Position = UDim2.fromOffset(20, 111),
		Size = UDim2.new(1, -120, 0, 12),
		Parent = board,
	})
	local percent = Ui.label({
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -18, 0, 117),
		Size = UDim2.fromOffset(74, 36),
		FontFace = Ui.Font.numbers,
		TextColor3 = Ui.Color.text,
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "",
		Parent = board,
	})
	-- ширина грани нужна только чтобы табличка не вылезла за ворота
	if wide < SIGN_STUDS.X then
		board.Size = UDim2.fromOffset(wide * PIXELS_PER_STUD, SIGN_STUDS.Y * PIXELS_PER_STUD)
	end
	table.insert(sign.guis, gui)
	table.insert(sign.hints, hint)
	table.insert(sign.percents, percent)
	table.insert(sign.setBars, setBar)
end

local signs: { [Instance]: Sign } = {}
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
	local sign: Sign = { zone = zone, previous = previous, guis = {}, hints = {}, percents = {}, setBars = {} }
	for _, face in wideFaces(gate) do
		buildFace(gate, face, sign)
	end
	signs[gate] = sign
end

fences.ChildAdded:Connect(mount)
fences.ChildRemoved:Connect(function(gate)
	local sign = signs[gate]
	if sign then
		signs[gate] = nil
		for _, gui in sign.guis do
			gui:Destroy()
		end
	end
end)
for _, gate in fences:GetChildren() do
	mount(gate)
end

local function update()
	for _, sign in signs do
		local locked = ZoneProgress.read(sign.zone.Name).state == "locked"
		for _, gui in sign.guis do
			gui.Enabled = locked
		end
		if not locked then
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
		if sign.zone.Name == "Driveway" and workspace:GetAttribute("PorchShortcut") then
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
		local pct = ZoneProgress.percent(share)
		for i in sign.guis do
			sign.hints[i].Text = hint
			sign.percents[i].Text = pct
			sign.setBars[i](share, Ui.Color.gold)
		end
	end
end

while true do
	update()
	task.wait(UPDATE_EVERY)
end
