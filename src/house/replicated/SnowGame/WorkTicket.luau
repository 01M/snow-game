--!strict
-- The two work lines share the existing paper ticket with tutorial tasks and the shovel sketch.
local Players = game:GetService("Players")
local shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Ui = require(shared:WaitForChild("Ui"))
local L = require(shared:WaitForChild("Locale")).t
local ZoneProgress = require(script.Parent:WaitForChild("ZoneProgress"))
local Routes = require(script.Parent:WaitForChild("Routes"))
local Zones = require(script.Parent:WaitForChild("ZoneConfig"))
local ink = Ui.Color
local Ticket = {}

-- Only actual cuts near the job leave a little crew mark. No ownership or role lock.
local function activeLine(sample: Vector3, tracks: boolean): number?
	local x, z = math.round(sample.X), math.round(sample.Z)
	if tracks then
		local drive = Routes.byZone.Driveway
		if z >= drive.startZ and z < drive.startZ + drive.length then
			for i, lane in drive.tracks do
				if math.abs(x - lane) <= drive.halfWidth then
					return i
				end
			end
		end
	elseif Routes.imprint(Routes.byZone.Yard, x, z) > 0 then
		return 1
	else
		local zone = Zones.zoneAt(x, z)
		if zone and zone.Name == "Veranda" then
			return 2
		end
	end
	return nil
end

local function line(parent: Frame, index: number)
	local row = Ui.new("Frame", {
		Name = "Line" .. index,
		Position = UDim2.fromOffset(12, 31 + (index - 1) * 28),
		Size = UDim2.new(1, -24, 0, 26),
		BackgroundTransparency = 1,
		Parent = parent,
	})
	local icon = Ui.icon("MapArt", { Name = "Mark", Size = UDim2.fromOffset(26, 26), Parent = row })
	local label = Ui.label({
		Name = "Objective",
		Position = UDim2.fromOffset(31, 0),
		Size = UDim2.fromOffset(130, 26),
		Text = "",
		TextScaled = true,
		TextColor3 = ink.ink,
		Parent = row,
	}, { Ui.new("UITextSizeConstraint", { MaxTextSize = 17, MinTextSize = 11 }) })
	local meter = Ui.new("Frame", {
		Name = "Meter",
		Position = UDim2.fromOffset(166, 9),
		Size = UDim2.fromOffset(74, 9),
		BackgroundColor3 = ink.paperLine,
		BorderSizePixel = 0,
		Parent = row,
	}, { Ui.corner(2) })
	local fill = Ui.new("Frame", {
		Name = "Ink",
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = ink.blue,
		BorderSizePixel = 0,
		Parent = meter,
	}, { Ui.corner(2) })
	local ticks = {}
	for i = 1, 8 do
		ticks[i] = Ui.new("Frame", {
			Name = "Groove",
			Position = UDim2.new(i / 9, -1, 0, -1),
			Size = UDim2.fromOffset(2, 11),
			BackgroundColor3 = ink.paper,
			BorderSizePixel = 0,
			Parent = meter,
		})
	end
	local percent = Ui.label({
		Name = "Percent",
		Position = UDim2.new(1, -46, 0, 0),
		Size = UDim2.fromOffset(46, 26),
		Text = "",
		FontFace = Ui.Font.numbers,
		TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = row,
	})
	local last: number? = nil
	local wasTracks: boolean? = nil
	local lastMark = ""
	return function(tracks: boolean, value: number, helping: boolean, animate: boolean)
		local ready = value >= 1
		local title = if tracks
			then (if index == 1 then "Order.HouseLane" else "Order.FenceLane")
			else (if index == 1 then "Order.PathRow" else "Order.PorchRow")
		label.Text = L(title)
		local houseSide = if tracks then index == 1 else index == 2
		local picture = if houseSide then "ChaletArt" else "LanternArt"
		local mark = if ready then "Check" elseif helping then "Players" else picture
		if mark ~= lastMark then
			Ui.setIcon(icon, mark)
			icon.ImageColor3 = if ready then ink.green elseif helping then ink.blue else ink.white
			lastMark = mark
		end
		if last == value and wasTracks == tracks then
			return
		end
		for i, groove in ticks do
			groove.Rotation = if tracks then 18 else 0
			groove.Visible = tracks or index == 1 or i % 3 == 0
		end
		percent.Text = ZoneProgress.percent(value)
		percent.TextColor3 = if ready then ink.greenDark else ink.ink
		fill.BackgroundColor3 = if ready then ink.green else ink.blue
		local size = UDim2.fromScale(value, 1)
		if animate and last ~= nil and wasTracks == tracks then
			Ui.Motion.tween(fill, 0.16, { Size = size })
			if ready and last < 1 then
				Ui.Motion.stamp(icon)
			end
		else
			fill.Size = size
		end
		wasTracks, last = tracks, value
	end
end

function Ticket.mount(card: Frame)
	local rows = Ui.new("Frame", {
		Name = "WorkLines",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = card,
	})
	local first, second = line(rows, 1), line(rows, 2)
	local nextStep = Ui.label({
		Name = "Destination",
		Position = UDim2.new(1, -111, 0, 13),
		Size = UDim2.fromOffset(97, 20),
		Text = "",
		TextSize = 15,
		TextColor3 = ink.inkSoft,
		FontFace = Ui.Font.bold,
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = rows,
	})
	local nearby: { [number]: number } = {}
	local mode: boolean? = nil
	local cuts = script.Parent:WaitForChild("Remotes"):WaitForChild("BlowParticles") :: RemoteEvent
	cuts.OnClientEvent:Connect(function(worker: Player, _, samples: { Vector3 })
		if worker == Players.LocalPlayer or not rows.Visible or mode == nil then
			return
		end
		for _, sample in samples do
			local i = activeLine(sample, mode == true)
			if i then
				nearby[i] = os.clock() + 3
			end
		end
	end)

	-- Reveal colour from the shovel blade upwards. Both copies stay at the same scale.
	local sketch = Ui.icon("ToolShovelArt", {
		Name = "ShovelSketch",
		Position = UDim2.new(1, -65, 0, 33),
		Size = UDim2.fromOffset(51, 51),
		ImageColor3 = ink.inkSoft,
		ImageTransparency = 0.72,
		Visible = false,
		Parent = card,
	})
	local reveal = Ui.new("Frame", {
		Name = "Reveal",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.fromScale(1, 0),
		ClipsDescendants = true,
		BackgroundTransparency = 1,
		Parent = sketch,
	})
	Ui.icon("ToolShovelArt", {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = sketch.Size,
		ImageColor3 = ink.white,
		Parent = reveal,
	})
	local fraction: number? = nil
	local function shovel(remaining: number, price: number)
		local value = math.clamp(1 - remaining / price, 0, 1)
		if fraction ~= value then
			local size = UDim2.fromScale(1, value)
			if sketch.Visible then
				Ui.Motion.tween(reveal, 0.35, { Size = size })
			else
				reveal.Size = size
			end
			fraction = value
		end
		sketch.Visible = true
		rows.Visible = false
	end
	local function route(tracks: boolean)
		local yard = workspace:FindFirstChild("SnowYard")
		local zone = yard and yard:FindFirstChild(if tracks then "Driveway" else "Yard")
		local animate = rows.Visible and mode == tracks
		if not animate then
			table.clear(nearby)
		end
		mode = tracks
		nextStep.Text = L(
			if workspace:GetAttribute("HouseOrder") ~= "Departure"
				then "Route.Optional"
				elseif tracks then "Order.ToCar"
				else "Order.ToTracks"
		)
		rows.Visible, sketch.Visible = true, false
		local a, b = 0, 0
		local pile: string? = nil
		if tracks then
			local lanes = zone and zone:GetAttribute("RouteLanes")
			if typeof(lanes) == "Vector2" then
				a, b = math.round(lanes.X * 100) / 100, math.round(lanes.Y * 100) / 100
			end
			if zone and zone:GetAttribute("RoutePile") then
				pile = "Driveway"
			end
		else
			local porch = ZoneProgress.read("Veranda")
			a = (tonumber(if zone then zone:GetAttribute("RoutePercent") else nil) or 0) / 100
			b = ZoneProgress.share(porch.score, porch.total, porch.state == "finished")
			if zone and zone:GetAttribute("RoutePile") then
				pile = "Yard"
			elseif porch.waitingForPiles then
				pile = "Veranda"
			end
		end
		local now = os.clock()
		first(tracks, a, (nearby[1] or 0) > now, animate)
		second(tracks, b, (nearby[2] or 0) > now, animate)
		return pile, (a == 0 or b == 0) and a < 1 and b < 1
	end
	local function hide()
		rows.Visible, sketch.Visible = false, false
	end
	return { route = route, shovel = shovel, hide = hide }
end

return Ticket
