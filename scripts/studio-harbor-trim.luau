-- One-time Edit migration on Winter Harbor 6. Keep linked originals in ServerStorage.
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsEdit() and game.PlaceId == 91608833946402, "Lobby Edit only")
local storage = game:GetService("ServerStorage")
local scene = workspace.WinterHarbor
local queues = workspace.Blockout.QueuePads
assert(scene:GetAttribute("Revision") == 6, "Install Winter Harbor first")
local archiveName = "_HarborTrimRollback"
if scene:GetAttribute("TrimRevision") == 1 and storage:FindFirstChild(archiveName) then
	return "Already installed. Run studio-scene-check."
end
assert(
	scene:GetAttribute("TrimRevision") == nil and not storage:FindFirstChild(archiveName),
	"Inspect partial migration"
)

-- Inspect every source before touching the scene. The importer reverses both horizontal axes.
local V = Vector3.new
local kit = {}
local function source(packageName, names)
	local package = storage[packageName]
	for _, key in names do
		local p = package:FindFirstChild(key, true)
		assert(p and p:IsA("MeshPart") and p.Archivable, key)
		local skin = p:FindFirstChildOfClass("SurfaceAppearance")
		assert(
			skin
				and skin.ColorMap ~= ""
				and skin.NormalMap ~= ""
				and skin.RoughnessMap ~= ""
				and skin.MetalnessMap ~= "",
			key
		)
		assert(not p:FindFirstChildOfClass("PackageLink"), key)
		kit[key] = p
	end
end
local rocks = { "Slate", "Gneiss", "Scree" }
source("SCS Summit Motor Works", { "RunningGear", "Hauler", "Spruce", "Ochre", "Moldboard" })
source("SCS Granite Pass", rocks)
source("SCS Alpine Forecourt", { "Paving" })
assert(
	kit.RunningGear.Position.X > kit.Moldboard.Position.X and kit.Slate.Position.X > kit.Scree.Position.X,
	"Import orientation"
)
local centers = {
	RunningGear = V(0, 1.81035, -3.87343),
	Hauler = V(0, 5.9425, -5.0155),
	Spruce = V(0, 7.7225, -14.44),
	Ochre = V(0, 7.7225, -14.44),
	Moldboard = V(0, 3.29965, -21.51595),
}
local paving = scene.Square.Piazza
assert(
	(kit.Paving.Size / 0.28 - paving.Size).Magnitude < 0.01 and math.abs(kit.RunningGear.Size.X / 0.28 - 16.7) < 0.01,
	"Import scale"
)
local legacy = {
	RampMetal = true,
	RampEdge = true,
	Snow = true,
	Body = true,
	Dark = true,
	BulbGold = true,
	BulbBlue = true,
	BulbRed = true,
	BulbGreen = true,
	TailLight = true,
	Light = true,
	Glass = true,
	Cream = true,
	Yellow = true,
	Metal = true,
}
local jobs = {}
local saved = Instance.new("Folder")
saved.Name = archiveName
local function remember(name, value, parent)
	local ref = Instance.new("ObjectValue")
	ref.Name, ref.Value, ref.Parent = name, value, parent
	return ref
end
local function retire(p)
	local ref = remember(p.Name, p.Parent, saved)
	table.insert(jobs, function()
		p.Parent = ref
	end)
end
local function install(key, name, parent, cf, size)
	local p = kit[key]:Clone()
	p.Name = name
	p:SetAttribute("TrimSource", key)
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Color = Color3.new(1, 1, 1)
	p.Size = size or kit[key].Size / 0.28
	p.PivotOffset = CFrame.identity
	p.CFrame = cf
	remember("Added", p, saved)
	table.insert(jobs, function()
		p.Parent = parent
	end)
	return p
end
local function transfer(item, parent)
	local record = remember("Moved", item, saved)
	remember("ReturnTo", item.Parent, record)
	local world
	if item:IsA("Attachment") then
		world = item.WorldCFrame
		record:SetAttribute("CFrame", item.CFrame)
	end
	table.insert(jobs, function()
		item.Parent = parent
		if world then
			item.WorldCFrame = world
		end
	end)
end

-- Keep all queue instances, collision proxies, number plates, standby lights and audio wires.
for i = 1, 5 do
	local q = queues["Queue" .. i]
	local pad, truck = q.Pad, q.Truck
	local fleet = truck.ThawFleet
	local press = fleet.Presswork
	assert(pad:GetAttribute("QueueIndex") == i and pad.CanCollide and q.TruckCollision.Ramp.CanCollide, q.Name)
	assert(
		press.FleetPlate.Fleet.Number.Text == ("%02d"):format(i) and q.Sign.BoardGui.Board:HasTag("QueueBoard"),
		q.Name
	)
	assert(
		truck.Beacon:IsA("BasePart")
			and fleet.WorkLamp.Lens
			and truck.Metal.Motor.Ignition
			and truck.Metal.Exhaust:IsA("Attachment"),
		q.Name
	)
	local oldPad = remember("Pad", pad, saved)
	oldPad:SetAttribute("Transparency", pad.Transparency)
	table.insert(jobs, function()
		pad.Transparency = 1
	end)
	for _, p in truck:GetChildren() do
		if legacy[p.Name] and p:IsA("MeshPart") then
			retire(p)
		end
	end
	retire(truck.Depot)
	retire(fleet.Grating)
	retire(fleet.Cab)
	for _, p in press:GetChildren() do
		if p.Name == "Dark" or p.Name == "Body" or p.Name == "Rack" then
			retire(p)
		end
	end
	local base = pad.CFrame - Vector3.yAxis * pad.Position.Y
	local function fit(key, name, parent)
		return install(key, name, parent, base * CFrame.new(centers[key]) * CFrame.Angles(0, math.pi, 0))
	end
	local chassis = fit("RunningGear", "Metal", truck)
	transfer(truck.Metal.Motor, chassis)
	transfer(truck.Metal.Exhaust, chassis)
	fit("Hauler", "Rack", press)
	fit(if i == 1 or i == 5 then "Spruce" else "Ochre", "Body", press)
	fit("Moldboard", "Yellow", press)
	-- Enamel guards run along the floor, just inside the corrugated sides.
	for _, side in { -1, 1 } do
		local liner = Instance.new("Part")
		liner.Name = "Kickboard"
		liner.Anchored = true
		liner.CanTouch = false
		liner.CanQuery = false
		liner.CanCollide = false
		liner.Size = V(11.57, 1.57, 0.14)
		liner.Material = Enum.Material.Metal
		liner.MaterialVariant = "SCS Service Enamel"
		liner.Color = Color3.fromRGB(211, 148, 69)
		liner.CFrame = base * CFrame.new(side * 5.96, 3.575, 0.15) * CFrame.Angles(0, math.pi / 2, 0)
		remember("Added", liner, saved)
		table.insert(jobs, function()
			liner.Parent = chassis
		end)
	end
end

-- Same bounding boxes, different silhouettes. Choose by position, independent of GetChildren order.
local count = 0
for _, p in scene.Slopes:GetChildren() do
	if p.Name == "Rock" then
		local pos = p.Position
		local key = rocks[1 + math.floor(pos.X * 13 + pos.Z * 17) % #rocks]
		retire(p)
		install(key, "Rock", scene.Slopes, p.CFrame, p.Size).CastShadow = p.CastShadow
		count += 1
	end
end
assert(count == 79, "Check harbor rock layout")
-- Two unsupported pines beyond the west ridge were visible over the truck roofs.
for _, p in scene.Woods:GetChildren() do
	if
		p.Name == "Pine"
		and (
			(p.Position - V(-269.98, 64.27, 71.87)).Magnitude < 0.1
			or (p.Position - V(-239.66, 68.9, 74.42)).Magnitude < 0.1
		)
	then
		retire(p)
	end
end
retire(paving)
install("Paving", "Piazza", paving.Parent, paving.CFrame, paving.Size).CastShadow = false

-- All clones are staged off-world. A partial application leaves its recovery records in storage.
saved.Parent = storage
for _, apply in jobs do
	apply()
end
scene:SetAttribute("TrimRevision", 1)
game:GetService("ChangeHistoryService"):SetWaypoint("Winter Harbor - fleet, slopes and square")
return ("Installed 5 trucks, %d rocks and piazza"):format(count)
