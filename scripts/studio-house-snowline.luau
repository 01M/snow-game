--!strict
-- Run in House Edit after Homestead. Keep the source packages unchanged in ServerStorage.
local REMOVE = false
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsEdit() and game.PlaceId == 77433112786408, "House Map Edit only")
local history = game:GetService("ChangeHistoryService") :: any
local storage = game:GetService("ServerStorage")
local materials = game:GetService("MaterialService")
local http = game:GetService("HttpService")
local home = workspace.Homestead
local block = workspace.Blockout
assert(home:GetAttribute("Revision") == 1, "Install Homestead first")
local archiveName = "_SnowlineRollback"
local variantName = "SCS Wind Powder"
local saved = storage:FindFirstChild(archiveName)
local revision = home:GetAttribute("SnowlineRevision")
assert((not saved and revision == nil) or (saved and revision == 1), "Check Snowline rollback state")

local function restore(backup: Instance, partial: boolean)
	local records = backup:GetChildren()
	if not partial then
		assert(#records == backup:GetAttribute("Count"), "Incomplete Snowline archive")
		for _, r in records do
			assert(r:IsA("ObjectValue") and r.Value, "Lost Snowline reference")
			local target: any = r.Value
			if r.Name == "Original" then
				assert(#r:GetChildren() == 1, "Missing original")
			elseif r.Name == "Added" then
				assert(
					target.Parent == r.Destination.Value and #target:GetDescendants() == r:GetAttribute("Children"),
					"Inspect " .. target.Name
				)
			elseif r.Name == "Property" then
				local k = r:GetAttribute("Key")
				local now = target[k]
				local expected = r:GetAttribute("Installed")
				assert(
					r:GetAttribute("Old") ~= nil
						and (if typeof(now) == "CFrame" then now:FuzzyEq(expected, 0.0002) else now == expected),
					"Inspect " .. target.Name .. "." .. k
				)
			else
				error("Unexpected rollback entry")
			end
		end
		assert(
			workspace:GetAttribute("YardSnowContacts") == backup:GetAttribute("InstalledContacts"),
			"Changed snow contacts"
		)
	end
	for i = #records, 1, -1 do
		local r: any = records[i]
		if r.Name == "Original" then
			r:GetChildren()[1].Parent = r.Value
		elseif r.Name == "Added" then
			r.Value:Destroy()
		else
			r.Value[r:GetAttribute("Key")] = r:GetAttribute("Old")
		end
	end
	workspace:SetAttribute("YardSnowContacts", backup:GetAttribute("Contacts"))
	home:SetAttribute("SnowlineRevision", nil)
	backup:Destroy()
end
if REMOVE then
	assert(
		not storage:FindFirstChild("_ThawRollback") and not workspace:FindFirstChild("SpringThaw"),
		"Remove SpringThaw first"
	)
	if not saved then
		return "Already removed"
	end
	restore(saved, false)
	history:SetWaypoint("Restore Homestead before Snowline")
	return "Restored Homestead"
end
if saved then
	return "Already installed"
end
assert(not materials:FindFirstChild(variantName), "Inspect existing snow variant")
local V, C = Vector3.new, CFrame.new
local function yaw(angle: number)
	return CFrame.Angles(0, math.rad(angle), 0)
end
local flip = yaw(180)
local backup = Instance.new("Folder")
backup.Name = archiveName
local jobs: { () -> () } = {}
local function reference(kind: string, target: Instance)
	local r = Instance.new("ObjectValue")
	r.Name = kind
	r.Value = target
	return r
end
local function keep(object: Instance)
	local parent = assert(object.Parent, "Detached object " .. object.Name)
	table.insert(jobs, function()
		local ref = reference("Original", parent)
		object.Parent = ref
		ref.Parent = backup
	end)
end
local function put(parent: Instance, new: Instance)
	table.insert(jobs, function()
		local ref = reference("Added", new)
		reference("Destination", parent).Parent = ref
		ref:SetAttribute("Children", #new:GetDescendants())
		ref.Parent = backup
		new.Parent = parent
	end)
end
local function change(object: any, key: string, value: any)
	local old = object[key]
	assert(old ~= nil, "Missing " .. key)
	table.insert(jobs, function()
		local ref = reference("Property", object)
		ref:SetAttribute("Key", key)
		ref:SetAttribute("Old", old)
		ref.Parent = backup
		object[key] = value
		ref:SetAttribute("Installed", object[key])
	end)
end
local function move(p: BasePart, delta: Vector3)
	assert(not p.CanCollide and not p:GetAttribute("SnowBlock"), p:GetFullName())
	change(p, "CFrame", p.CFrame + delta)
end

local powder = Instance.new("MaterialVariant")
powder.Name = variantName
powder.BaseMaterial = Enum.Material.Snow
powder.StudsPerTile = 22
powder.MaterialPattern = Enum.MaterialPattern.Organic
powder.ColorMap = "rbxassetid://74871363556302"
powder.NormalMap = "rbxassetid://87859393898921"
powder.RoughnessMap = "rbxassetid://127124714598229"
put(materials, powder)

-- Stud-space mesh centers. Source glTF is in metres, +Z forward after yaw correction.
type Shape = { part: MeshPart, center: Vector3, size: Vector3 }
local mesh: { [string]: Shape } = {}
local function kit(name: string, specs: { [string]: { Vector3 } })
	local source = assert(storage:FindFirstChild("SCS " .. name), "Missing SCS " .. name)
	for key, row in specs do
		local p = source:FindFirstChild(key, true)
		assert(p and p:IsA("MeshPart") and (p.Size - 0.28 * row[2]).Magnitude < 0.01, "Inspect " .. key)
		local s = p:FindFirstChildOfClass("SurfaceAppearance")
		assert(s and s.ColorMap ~= "" and s.NormalMap ~= "" and s.RoughnessMap ~= "", key .. " material")
		mesh[key] = { part = p, center = row[1], size = row[2] }
	end
end
kit("Alpine Touring", {
	Paint = { V(0, 2.84, -0.065), V(6.345204, 4.24, 14.91) },
	Lens = { V(0, 2.5355, -0.00682), V(7.399, 4.411, 15.774647) },
	Glass = { V(0, 3.8925, -2.09252), V(6.06064, 1.745, 10.55608) },
	Snow = { V(0.00594, 4.07617, -0.27317), V(7.326327, 2.238605, 12.87107) },
	Wheel = { V(2.807, 1.1, 4.7), V(0.866, 2.2, 2.2) },
	Skis = { V(0, 5.32365, -3.23033), V(5.523, 1.202308, 7.210476) },
	Plates = { V(0, 1.9595, 0.1415), V(1.719, 1.33, 15.485) },
})
kit("Rime Boughs", {
	SnowFir = { V(-0.18531, 13.06, -0.35222), V(14.2, 26.12, 13.9) },
	SnowSpire = { V(0.42313, 13.06, 0.20096), V(11.8, 26.12, 11.6) },
	SnowBalsam = { V(-0.19255, 13.06, -0.09742), V(15.8, 26.12, 15.2) },
	SnowTimberline = { V(0.14324, 13.06, 0.21185), V(13.44, 26.12, 13.18) },
})
kit("Winter Copse", {
	Rowan = { V(0, 1.772, 0), V(4.27, 3.684, 3.262) },
	Hazel = { V(0, 1.865, 0), V(4.125, 3.87, 3.32) },
	Juniper = { V(0, 1.6655, 0), V(4.32, 3.471, 3.46) },
})
local function part(key: string, frame: CFrame): MeshPart
	local shape = mesh[key]
	local p = shape.part:Clone()
	p.PivotOffset = CFrame.identity
	p.Anchored = true
	p.CanTouch = false
	p.CanCollide = false
	p.CanQuery = false
	p.Color = Color3.new(1, 1, 1)
	p.Size = shape.size
	p.CFrame = frame * C(shape.center) * flip
	return p
end
local function near(p: BasePart, x: number, z: number): boolean
	return math.abs(p.Position.X - x) < 0.06 and math.abs(p.Position.Z - z) < 0.06
end

-- Preserve the authored pivot, the collider and the atomic streaming boundary.
-- Wheels keep their rest transform in vehicle space for mid-turn streaming.
local function replaceCar(old: Model, hero: boolean)
	local parked = old:GetPivot()
	local x = parked.X
	local frame = if hero then parked else parked + V(0, 0, 1.3)
	local car = Instance.new("Model")
	car.Name = "Car"
	car.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	car:SetAttribute("AlpineTouring", true)
	car.WorldPivot = frame
	local collision = old.Collision:Clone()
	collision.CFrame = frame * parked:ToObjectSpace(collision.CFrame)
	collision.PivotOffset = collision.CFrame:ToObjectSpace(frame)
	collision.Parent = car
	car.PrimaryPart = collision
	local color = if hero then "275D72" elseif x < 0 then "C4BFAE" elseif x < 60 then "793639" else "56685B"
	for _, key in { "Paint", "Lens", "Glass", "Snow", "Plates", "Skis" } do
		if not hero and (key == "Skis" or key == "Plates") then
			continue
		end
		local p = part(key, frame)
		if key == "Paint" then
			local surface = assert(p:FindFirstChildOfClass("SurfaceAppearance"))
			surface.Color = Color3.fromHex(color)
		end
		p.Parent = car
	end
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local center = mesh.Wheel.center
			local rest = C(center.X * sx, center.Y, center.Z * sz) * (if sx > 0 then flip else CFrame.identity)
			local wheel = part("Wheel", frame)
			wheel.Name = "Wheel" .. (if sz > 0 then "F" else "R") .. (if sx > 0 then "L" else "R")
			wheel.CFrame = frame * rest
			wheel:SetAttribute("Rest", rest)
			wheel.Parent = car
		end
	end
	assert(
		(car:GetPivot().Position - frame.Position).Magnitude < 0.001
			and collision.CanCollide
			and collision.Transparency == 1,
		"Inspect car pivot"
	)
	keep(old)
	put(assert(old.Parent, "Detached original car"), car)
end
assert((block.Props.Car:GetPivot().Position - V(42.5, 1, -28)).Magnitude < 0.01, "Check driveway")
replaceCar(block.Props.Car, true)
assert(#block.ParkedCars:GetChildren() == 3, "Check parking")
for _, car in block.ParkedCars:GetChildren() do
	assert(car:IsA("Model") and math.abs(car:GetPivot().Z - 57) < 0.01, "Check street car")
	replaceCar(car, false)
end
-- Clear the verge by the near lane. Never move the invisible player boundary.
local banks = 0
for _, model in block.Snowbanks:GetChildren() do
	local snow = model:FindFirstChild("Snow")
	if
		model.Name == "RoadBank"
		and snow
		and snow:IsA("BasePart")
		and snow.Transparency == 0
		and snow.Position.X > 50
	then
		move(snow, V(0, 0, 43.1 - snow.Position.Z))
		banks += 1
	end
end
assert(banks == 4, "Check roadside snowbanks")

-- The template bounds are identical to White Fir. Move only the trees that
-- clip constructed objects. Keep all three gameplay trunk centers fixed.
local transplants = {
	{ -54.07, -91.99, -4.1, -2.5 }, -- keep the garden hinge and latch clear
	{ -49.20, -137.03, -4.4, 0.65 }, -- sauna eaves and hedge
	{ -26.08, -138.02, -0.7, 0.1 }, -- stacked logs
	{ -29.22, -137.12, 0.55, 2.9 }, -- leave room beside the gable
	{ 58.63, -41.38, 2.7, -1.5 }, -- garage corner
	{ 56.77, -21.08, 0.7, 0.55 },
	{ 57.90, 5.37, 0.9, -0.6 },
	{ 35.85, 15.60, -0.3, -0.94 }, -- snow gauge
}
local trees, relocated = 0, 0
for _, parent in { home.GardenFirs, home.Woodland } do
	for _, old in parent:GetChildren() do
		local key = "Snow" .. old.Name
		if not mesh[key] then
			continue
		end
		assert(old:IsA("MeshPart") and not old.CanCollide and not old.CanQuery, old.Name)
		local p = part(key, CFrame.identity)
		p.Name = old.Name
		p.CastShadow = old.CastShadow
		p.Size = old.Size
		p.CFrame = old.CFrame
		for _, row in transplants do
			if near(old, row[1], row[2]) then
				p.CFrame += V(row[3], 0, row[4])
				relocated += 1
				break
			end
		end
		keep(old)
		put(parent, p)
		trees += 1
	end
end
assert(trees == 96 and relocated == #transplants, "Check Homestead conifers")

-- The old shrub meshes can extend four studs past their small stone collider.
-- Replace full crowns with compact rock gardens. Keep the seven stone-only beds.
local planted = 0
for _, bush in block.Props:GetChildren() do
	if bush.Name ~= "Bush" then
		continue
	end
	local hit = bush.Collision
	local origin = hit.Position
	if bush.Rowan_Sprig.Transparency == 0 then
		local key = if origin.X > 45 then "Juniper" elseif origin.X < -40 then "Hazel" else "Rowan"
		local angle = if origin.X > 45 or origin.X < -40 then 82 else -8
		local frame = C(origin.X, 1, origin.Z) * yaw(angle + (if origin.Z < -100 then 180 else 0))
		local shrub = part(key, frame)
		for _, old in bush:GetChildren() do
			if old == hit then
				continue
			end
			assert(old:IsA("MeshPart") and not old.CanCollide and old.Name:match("^Rowan_"), "Unexpected shrub child")
			keep(old)
		end
		put(bush, shrub)
		planted += 1
	elseif near(hit, 34.54, 16) then
		local stone = bush.Rowan_Stone
		change(stone, "Size", stone.Size * V(0.63, 1, 0.8))
		change(stone, "CFrame", C(34.2, stone.Position.Y, 15.3) * stone.CFrame.Rotation)
	end
end
assert(planted == 8, "Check rowan beds")

-- Move both complete lamp models in front of the rails. Their RewardLight
-- instances stay intact, including the zone and order attributes.
local raw = workspace:GetAttribute("YardSnowContacts")
assert(typeof(raw) == "string", "Missing YardSnowContacts")
backup:SetAttribute("Contacts", raw)
local contacts = http:JSONDecode(raw)
local shifted, lamps = 0, 0
for _, model in block.Props:GetChildren() do
	if model.Name ~= "GardenLamp" then
		continue
	end
	local light = model.Light
	if light:GetAttribute("Zone") ~= "Yard" or light:GetAttribute("Order") > 2 then
		continue
	end
	local pos = light.Position
	assert(math.abs(pos.Z - 27) < 0.03 and math.abs(math.abs(pos.X) - 9.3) < 0.03, "Check entry lamps")
	local delta = V(0, 0, 1.52)
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") then
			move(p, delta)
		end
	end
	for _, spot in contacts do
		local dx = spot[1] - pos.X
		if
			(math.abs(dx) < 0.02 and math.abs(spot[2] - 27) < 0.02)
			or (math.abs(dx + 1.1) < 0.02 and math.abs(spot[2] - 26.6) < 0.02)
		then
			spot[2] += delta.Z
			shifted += 1
		end
	end
	lamps += 1
end
assert(lamps == 2 and shifted == 4, "Inspect lamp contact shading")
-- A fifth value limits only the rendered drift. Keep the same snow volume for tools.
local markers = 0
for _, group in { workspace.RewardLights.Lamps_Driveway, workspace.RewardLights.Lamps_SideYard } do
	for _, model in group:GetChildren() do
		local light = model:FindFirstChild("Light")
		if model.Name == "GardenLamp" and light and light:IsA("BasePart") then
			table.insert(contacts, { light.Position.X, light.Position.Z, 4.5, 0.15, 2.52 })
			markers += 1
		end
	end
end
assert(markers == 8, "Check driveway and side lights")

-- Open just the garden leaf around its two iron hinges. The wing stays fixed.
local hinge = C(-51.68, 0, -88.32)
local swing = hinge * yaw(-37) * hinge:Inverse()
local leaf = 0
for _, p in workspace.AlpineEstate.GardenGate:GetChildren() do
	if p:IsA("BasePart") then
		local pos = p.Position
		if pos.X >= -56 and pos.X < -51 and pos.Z < -88.31 and (pos.Z < -89 or p.Name == "iron" or p.Name == "log") then
			assert(not p.CanCollide, "Check gate collider " .. p.Name)
			change(p, "CFrame", swing * p.CFrame)
			leaf += 1
		end
	end
end
assert(leaf == 16, "Check garden leaf and hardware")
-- Set the service pole inboard of the fence. Leave both insulators and
-- cable endpoints in place. The crossarm spans the asymmetric braces.
local pole = 0
for _, p in workspace.Thaw.ServiceDrop:GetChildren() do
	if p:IsA("BasePart") then
		if
			(p.Name == "Post" and near(p, -31.1, -38.3))
			or (p.Name == "Strut" and math.abs(p.Size.Z - 2.329) < 0.01 and math.abs(p.Position.Z + 37.9) < 0.1)
		then
			move(p, V(0.93, 0, 0))
			pole += 1
		elseif p.Name == "Crossarm" then
			change(p, "Size", p.Size + V(0.44, 0, 0))
			move(p, V(0.22, 0, 0))
			pole += 1
		end
	end
end
assert(pole == 4, "Check service pole and braces")
-- Runners belong in the snow beside the walk, not halfway through the paving.
local sleds = 0
for _, p in home.Toboggans:GetChildren() do
	assert(p:IsA("MeshPart"), "Check sleds")
	local pos = p.Position
	if near(p, -49.98, -48) then
		local delta = V(-4, 0, 0)
		move(p, delta)
		pos += delta
		sleds += 1
	end
	table.insert(contacts, { pos.X, pos.Z, 5.6, 0.18, 0.69 })
end
assert(sleds == 1, "Check west sled")
local updated = http:JSONEncode(contacts)
backup:SetAttribute("InstalledContacts", updated)
backup.Parent = storage
local ok, message = pcall(function()
	for _, apply in jobs do
		apply()
	end
	backup:SetAttribute("Count", #backup:GetChildren())
	workspace:SetAttribute("YardSnowContacts", updated)
	home:SetAttribute("SnowlineRevision", 1)
end)
if not ok then
	restore(backup, true)
	error(message)
end
history:SetWaypoint("Snowline - House snow, winter touring car and clearances")
return {
	trees = trees,
	relocated = relocated,
	beds = planted,
	lamps = lamps,
	banks = banks,
	archive = #backup:GetChildren(),
}
