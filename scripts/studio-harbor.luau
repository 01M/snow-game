--!strict
-- Edit-only migration from the signed Winter Station. Keep the four unmodified import packages
-- in ServerStorage. Installation uses their MeshParts, not another copy of their PackageLink.
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsEdit() and game.PlaceId == 91608833946402, "Lobby Edit only")
local storage = game:GetService("ServerStorage")
local lighting = game:GetService("Lighting")
local history: any = game:GetService("ChangeHistoryService")
local block = workspace.Blockout
local world = block.World
local V, C, A, rad = Vector3.new, CFrame.new, CFrame.Angles, math.rad
local function pose(x, y, z, angle)
	return C(x, y, z) * A(0, rad(angle or 0), 0)
end

local old = storage:FindFirstChild("_HarborRollback")
if old then
	local current = workspace:FindFirstChild("WinterHarbor")
	assert(
		current and current:GetAttribute("Revision") == 6,
		"Incomplete migration. Check the Edit history and the saved originals."
	)
	return "Already installed"
end
assert(not workspace:FindFirstChild("WinterHarbor"))
local centers = {
	Lodge = V(0.011, 10.56402, -0.03294),
	Trophies = V(0, 1.882, 0),
	Medals = V(-0.06301, 5.0075, 0),
	Startgate = V(0.15486, 7.425, 0.00105),
	Sled = V(0, 1.068, 0.0484),
	Bank = V(-1, 6.88981, -2.99),
	Piste = V(1.5, 7.91521, 0),
	Rack = V(0, 7.575, -7.145),
	Fold = V(3.82419, 8.20163, 2.8798),
	Copse = V(-1.97092, 14.33112, -0.08429),
	Shop = V(-0.05738, 6.18658, -0.18163),
	Outfitter = V(0.0339, 6.19929, -0.16666),
	Chalet = V(0.0026, 13.1325, 0.13011),
	Cottage = V(0.0339, 9.7575, -0.00354),
	Workshop = V(-0.00108, 14.21608, 0.16416),
	Station = V(-0.01385, 15.50269, -0.01195),
	Viaduct = V(0, -22.8, 0),
	Gondola = V(0, -4.5725, 0),
	Mast = V(0, -16, 0),
	Portal = V(3.54, 7.5175, 0),
	Train = V(0, 4.7175, 0),
	Rock = V(-0.41289, 4.25418, 0.283),
	Bench = V(0, 1.87684, -0.23312),
	Quay = V(0, -0.7, 0),
	Pier = V(0, -0.65056, 11.5),
	Pine = V(-0.23886, 13.05956, -0.20306),
	Boat = V(0.17301, 1.42033, 0),
	Lamp = V(0, 5.607, 0),
	Drift = V(0.75, -0.18, 0.19),
	Terrace = V(0, -10, 0),
	Stairs = V(0, 6.24307, -8.55),
	Piazza = V(8, 2.925, 10),
	Inlet = V(-154, -2.8, -130),
}
local kit = {}
for _, name in { "SCS Lakeside Express", "SCS Winter Esplanade", "SCS Harbor Trades", "SCS Summit Club" } do
	for _, mesh in storage[name]:GetDescendants() do
		if mesh:IsA("MeshPart") then
			assert(centers[mesh.Name] and not kit[mesh.Name], mesh.Name)
			local skin = mesh:FindFirstChildWhichIsA("SurfaceAppearance")
			assert(mesh.TextureID ~= "" or (skin and skin.ColorMap ~= ""), mesh.Name)
			kit[mesh.Name] = mesh
		end
	end
end
for key in centers do
	assert(kit[key], key)
end
assert(math.abs(kit.Viaduct.Size.X / 0.28 - 32) < 0.01 and math.abs(kit.Piazza.Size.Z / 0.28 - 148) < 0.01)
assert(kit.Train.Position.X > kit.Rock.Position.X and kit.Workshop.Position.Z < kit.Viaduct.Position.Z)
for i = 1, 5 do
	local q = block.QueuePads["Queue" .. i]
	assert(q.Pad:GetAttribute("QueueIndex") == i and q.Sign.BoardGui.Board:HasTag("QueueBoard"))
	assert(q.Truck.ThawFleet.Presswork.FleetPlate.Fleet.Number.Text == ("%02d"):format(i))
end

local function folder(name, parent, kind)
	local item = Instance.new(kind or "Folder")
	item.Name = name
	item.Parent = parent
	return item
end
local backup = folder("_HarborRollback", nil)
local originals = folder("Originals", backup)
local retired = folder("Retired", backup)
local added = folder("Additions", backup)
local indexed = {}
local function ref(parent, p, name)
	local entry = folder(name or p.Name, parent, "ObjectValue")
	entry.Value = p
	return entry
end
local function record(item)
	if not indexed[item] then
		indexed[item] = ref(originals, item)
	end
	return indexed[item]
end
local function edit(item, values)
	local entry = record(item)
	for key, value in values do
		if entry:GetAttribute(key) == nil then
			entry:SetAttribute(key, item[key])
		end
		item[key] = value
	end
end
local function retire(item)
	ref(record(item), item.Parent, "ReturnTo")
	item.Parent = retired
end
local function shift(group, transform)
	for _, p in group:GetDescendants() do
		if p:IsA("BasePart") then
			edit(p, { CFrame = transform * p.CFrame })
		end
	end
end

local scene = folder("WinterHarbor", nil)
local street = folder("Square", scene)
local hills = folder("Slopes", scene)
local houses = folder("Village", scene)
local water = folder("Waterfront", scene)
local forest = folder("Woods", scene)
local transit = folder("MountainLine", scene, "Model")
transit.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
local barriers = folder("Walkable", scene)
local rng = Random.new(202612)
local function between(a, b)
	return rng:NextNumber(a, b)
end
local function collision(name, cf, size)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Anchored = true
	p.Transparency = 1
	p.CastShadow = false
	p.CanTouch = false
	p.Parent = barriers
	return p
end
local luminous = { Chalet = 0.68, Workshop = 0.82, Cottage = 0.61, Station = 0.8, Train = 1.18, Lamp = 1.56 }
local function mesh(parent, key, cf, scale)
	scale = scale or 1
	if typeof(scale) == "number" then
		scale = V(scale, scale, scale)
	end
	local p = kit[key]:Clone()
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Size = p.Size * scale / 0.28
	p.PivotOffset = CFrame.identity
	p.CFrame = cf * C(centers[key] * scale) * A(0, math.pi, 0)
	p.Color = Color3.new(1, 1, 1)
	if luminous[key] then
		local skin = Instance.new("SurfaceAppearance")
		skin.ColorMap = p.TextureID
		skin.EmissiveMaskContent = Content.fromUri("rbxassetid://121374159782933")
		skin.EmissiveStrength = luminous[key]
		p.TextureID = ""
		skin.Parent = p
	end
	if key == "Terrace" or key == "Drift" then
		p.TextureID = ""
		p.Material = Enum.Material.Snow
		p.MaterialVariant = "SCS Fresh Powder"
		p.Color = Color3.fromRGB(228, 236, 243)
	end
	p.Parent = parent
	return p
end
local function anchor(part, point, name)
	local a = Instance.new("Attachment")
	a.Name = name
	a.Position = part.CFrame:PointToObjectSpace(point)
	a.Parent = part
	return a
end
local function pool(part, pos, range, strength)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 191, 119)
	light.Range = range
	light.Brightness = strength
	light.Shadows = false
	light.Parent = anchor(part, pos, "Lamplight")
end
local function puff(part, pos)
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(Color3.fromRGB(247, 237, 218), Color3.fromRGB(218, 228, 240))
	smoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.18, 0.72),
		NumberSequenceKeypoint.new(1, 1),
	})
	smoke.Size = NumberSequence.new(2.1, 10)
	smoke.Rate = 2.8
	smoke.Lifetime = NumberRange.new(3.8, 5.6)
	smoke.Speed = NumberRange.new(2.7, 3.8)
	smoke.Acceleration = V(0.85, 0.42, -0.22)
	smoke.SpreadAngle = Vector2.new(6, 6)
	smoke.Rotation = NumberRange.new(0, 360)
	smoke.RotSpeed = NumberRange.new(-16, 16)
	smoke.LightInfluence = 0.24
	smoke.Parent = anchor(part, pos, "Flue")
end
local function lamp(x, y, z, scale)
	local p = mesh(street, "Lamp", C(x, y, z), scale)
	pool(p, V(x, y + 9.4 * (scale or 1), z), 15, 1.35)
	collision("Post", C(x, y + 4.3, z), V(0.7, 8.6, 0.7))
end
local function tree(x, y, z, s)
	local p = mesh(forest, "Pine", pose(x, y, z, between(0, 360)), V(s, s * between(0.86, 1.1), s))
	if s < 0.7 or math.abs(x) > 170 or math.abs(z) > 178 then
		p.CastShadow = false
	end
end
local function snow(x, y, z, angle, w, h, d)
	mesh(hills, "Drift", pose(x, y, z, angle), V(w / 16, h / 1.9, d / 5.8))
end
local function rise(x, y, z, w, h, d, angle)
	mesh(hills, "Terrace", pose(x, y, z, angle), V(w / 50, h / 20, d / 42))
end
local function ridge(x, y, z, s)
	mesh(hills, "Rock", pose(x, y, z, between(0, 360)), V(s, s * between(0.72, 1.23), s))
end
local chimneys = { Cottage = V(-4.33, 19.6, -2.2), Chalet = V(6.6, 26.35, -3.3), Workshop = V(-8.2, 28.35, -2) }
local function home(key, x, y, z, angle, s, lit)
	local cf = pose(x, y, z, angle)
	local p = mesh(houses, key, cf, s)
	if lit then
		puff(p, cf * (chimneys[key] * s))
	end
	if key == "Workshop" then
		pool(p, cf * (V(0, 7.8, 5.5) * s), 15, 2.1)
		pool(p, cf * (V(0, 8.5, 12) * s), 15, 1.42)
	end
	if key == "Chalet" and lit then
		pool(p, cf * (V(0, 5, 12) * s), 12, 1.2)
	end
end

local function plaza()
	local paving = mesh(street, "Piazza", C())
	local ice = mesh(water, "Inlet", C())
	paving.CastShadow = false
	ice.CastShadow = false
	collision("Yard", C(8, -0.5, -30), V(144, 1, 68))
	collision("Market", C(8, 5.9, 56), V(144, 1, 56))
	local pitch = math.atan(6.4 / 24)
	collision("Rise", C(8, 3.2, 16) * A(-pitch, 0, 0) * C(0, -0.5, 0), V(144, 1, 24 / math.cos(pitch)))
	local rink = collision("Ice", C(-154, -3.01, -130), V(440, 1, 440))
	rink.Material = Enum.Material.Ice
	rink.CustomPhysicalProperties = PhysicalProperties.new(0.92, 0.12, 0.1, 10, 1)
	-- The promenade leads down to the pier and an open patch of skating ice.
	for z = -58, 2, 12 do
		if z ~= -22 then
			mesh(water, "Quay", pose(-63.5, 0, z, 90))
			collision("Chain", C(-63.5, 1.35, z), V(1.3, 2.7, 12))
		end
	end
	for x = -58, -22, 12 do
		mesh(water, "Quay", C(x, 0, -63.5))
		collision("Chain", C(x, 1.35, -63.5), V(12, 2.7, 1.3))
	end
	mesh(water, "Pier", pose(-63.6, 0.04, -22, -90))
	collision("Pier", C(-75, -0.21, -22), V(23, 0.5, 10.2))
	mesh(water, "Boat", pose(-75, -2.53, -31, -7))
	collision("Skiff", pose(-75, -1.62, -31, -7), V(13, 1.85, 4.35))
	mesh(water, "Pier", pose(-47.5, -0.05, -65, 180), 0.86)
	mesh(water, "Boat", pose(-39, -2.51, -75, 78), 0.78)
	for _, p in
		{
			{ -61, 0, -15 },
			{ -60, 0, -57 },
			{ -21, 0, -61 },
			{ 17, 0, -57 },
			{ 59, 0, -39 },
			{ 59, 0, -7 },
			{ -20, 6.4, 29 },
			{ 20, 6.4, 29 },
			{ -21, 6.4, 54 },
			{ 22, 6.4, 54 },
		}
	do
		lamp(p[1], p[2], p[3])
	end
	for _, p in
		{ { -60, 0, -4, 90 }, { -60, 0, -46, 90 }, { -39, 0, -60, 0 }, { -15, 6.4, 52, 180 }, { 16, 6.4, 52, 180 } }
	do
		local cf = pose(table.unpack(p))
		mesh(street, "Bench", cf)
		collision("Seat", cf * C(0, 1.15, 0), V(7.5, 2.3, 2.4))
	end
	for _, s in { -1, 1 } do
		snow(24 * s, 6.4, 30, 4, 10, 1.1, 4.5)
		snow(16 * s, 6.4, 54, 10, 15, 1.45, 5)
		snow(51 * s, 0, -9, 21 * s, 16, 1.6, 6)
		snow(29 * s, 0, -52, -12 * s, 20, 1.13, 5)
		tree(34 * s, 6.3, if s == 1 then 61 else 56.2, 0.75)
	end
	-- A snow-covered edge closes the underside of the raised pedestrian square.
	rise(-6, 6.28, 62, 151, 14, 66)
	rise(85, 6.22, 61, 83, 13, 69)
	rise(93, -0.1, -19, 52, 8, 105)
	rise(-69, 0.05, 30, 18, 8, 56)
	for s = -1, 1, 2 do
		for i = 0, 3 do
			local x, z = 60 * s, 7 + 6 * i
			local y = (z - 4) * 6.4 / 24
			snow(x, y, z, 90, 16, 2 + i * 0.4, 13)
		end
		for i = 0, 3 do
			local z = 31 + i * 15
			tree(s * between(58, 62), 5.7, z, between(0.85, 1.34))
			snow(s * 59, 6.4, z, 90, 21, between(2, 4.2), 14)
		end
	end
	for z = -57, 5, 15 do
		snow(66, 0, z, 81, 23, 2.3, 12)
		tree(68, -0.3, z, between(0.87, 1.35))
	end
	-- Natural boundaries follow the visible banks. Stop skating before the backdrop.
	for _, v in
		{
			{ 0, -63, 129, 1 },
			{ 63, 10, 1, 147 },
			{ 0, 82, 129, 1 },
			{ -58, 44, 1, 78 },
			{ -91, -26, 1, 77 },
			{ -77, 7, 30, 1 },
			{ -77, -62, 30, 1 },
		}
	do
		collision("Limit", C(v[1], 21, v[2]), V(v[3], 52, v[4]))
	end
	for i = 1, 16 do
		local z = between(-62, 9)
		ridge(-99 + between(-6, 0), -4.1, z, between(0.49, 1.06))
		snow(-93, -2.45, z, 80, 17, between(1, 3), 11)
	end
	for i = 1, 9 do
		snow(-76, -2.49, -60 + between(-4, 1), between(-10, 10), between(17, 30), 1.2, 5)
		snow(-80, -2.43, 6 + between(-2, 3), between(-15, 15), between(15, 35), 2.1, 7)
	end
end

local function valley()
	-- Three elevations, with the water visible through the gap on the left.
	rise(42, 0.04, -78, 128, 12, 43)
	rise(19, 8.5, -104, 99, 19, 40, -5)
	rise(87, 13.4, -90, 77, 22, 60, 27)
	rise(75, 21.3, -139, 122, 38, 77, -13)
	rise(42, 34.2, -149, 68, 57, 65, 6)
	rise(-5, 17, -140, 64, 33, 65, -10)
	rise(0, 30, -185, 88, 45, 79, 6)
	rise(92, 30, -185, 118, 48, 100)
	rise(157, 50, -173, 80, 64, 119)
	rise(267, 82, -155, 104, 101, 136)
	home("Chalet", 7, 0.02, -79, -6, 1.08, true)
	home("Workshop", 51, 0.01, -73, -19, 1.22, true)
	home("Cottage", -15, 8.42, -105, 13, 0.97, true)
	home("Chalet", 27, 8.35, -105, 13, 0.87, false)
	home("Cottage", 78, 13.28, -83, -32, 1.02, true)
	home("Chalet", -5, 16.9, -143, 10, 0.88, true)
	home("Cottage", 73, 21.2, -127, -25, 1.15, false)
	home("Chalet", 117, 29.9, -182, -29, 1.23, true)
	home("Cottage", 7, 29.9, -183, -25, 1.03, false)
	home("Chalet", 98, 29.87, -204, 12, 1, false)
	mesh(houses, "Stairs", C(-14, -0.07, -70))
	mesh(houses, "Stairs", C(6, 8.4, -111))
	for _, p in
		{ { -7, 0, -69 }, { 18, 0, -66 }, { -22, 8.4, -90 }, { 20, 8.2, -93 }, { 40, 0, -59 }, { -18, 16.7, -131 } }
	do
		lamp(p[1], p[2], p[3], 0.83)
	end
	for _, p in
		{
			{ -20, 0, -79, 83 },
			{ -6, 0, -67, 0 },
			{ 20, 0, -65, -15 },
			{ 45, 0, -58, 10 },
			{ 61, 0, -56, -27 },
			{
				6,
				8.4,
				-95,
				0,
			},
			{
				-22,
				8.5,
				-98,
				90,
			},
		}
	do
		snow(p[1], p[2], p[3], p[4], 12, 1.5, 5)
	end
	-- A staggered slope of firs, granite and snow irregularly interrupts the roof line.
	for _, p in
		{
			{ -24, 0, -81 },
			{ -8, 0, -87 },
			{ 21, 0, -78 },
			{ 38, 0, -93 },
			{ 65, 1, -66 },
			{ -29, 9, -108 },
			{ 4, 8, -101 },
			{ 48, 11, -106 },
			{ -20, 16, -134 },
			{ 13, 17, -137 },
			{ 55, 21, -121 },
			{ 87, 18, -117 },
			{ -23, 25, -171 },
			{ 23, 31, -179 },
			{ 61, 29, -174 },
			{ 132, 36, -140 },
			{ 150, 43, -135 },
		}
	do
		local x, y, z = table.unpack(p)
		ridge(x, y - 2, z, between(0.82, 1.45))
		tree(x, y, z - 1, between(0.71, 1.26))
		tree(x + 6, y - 2, z + 2, between(0.5, 0.8))
	end
	for _, v in
		{
			{ 105, 4, -35 },
			{ 116, 11, 15 },
			{ 100, 14, 72 },
			{ 71, 14, 118 },
			{ 18, 11, 121 },
			{ -31, 9, 119 },
			{
				-85,
				5,
				104,
			},
			{
				-101,
				4,
				51,
			},
		}
	do
		local x, y, z = table.unpack(v)
		local yaw = math.deg(math.atan2(-x, -z))
		rise(x, y, z, 82, 30, 78, yaw)
		home(if x > 80 then "Chalet" else "Cottage", x, y - 0.08, z, yaw, between(1, 1.4), x == 105)
		for _ = 1, 6 do
			local a = between(-1, 1) * 30
			local pos = pose(x, y, z, yaw) * V(a, y * -0.03, between(16, 26))
			tree(pos.X, pos.Y - 1, pos.Z, between(0.66, 1.43))
		end
	end
	for i = 0, 8 do
		local x = -52 + 14 * i
		snow(x, 6.13, 83, 0, 23, between(2.1, 4.5), 14)
		tree(x, 6.05, 85, between(0.9, 1.5))
	end
	for i = 0, 12 do
		local angle = rad(101 + 15 * i)
		local x, z = math.sin(angle) * 285, math.cos(angle) * 285
		local h = between(22, 51)
		rise(x, h, z, 138, h + 23, 118, between(-34, 34))
		for _ = 1, 5 do
			tree(x + between(-42, 42), h - 4, z + between(-26, 26), between(0.82, 1.72))
		end
	end
end

local function railway()
	local rail = pose(-112, 35, -176, 26)
	transit:SetAttribute("Rail", rail)
	for i = -3, 3 do
		mesh(transit, "Viaduct", rail * C(i * 32, 0, 0))
	end
	for _, s in { -1, 1 } do
		local gate = rail * pose(112 * s, 0, 0, if s == 1 then 0 else 180)
		mesh(transit, "Portal", gate)
		-- Back the tunnel with solid rock for the full hidden train length.
		for i = 0, 3 do
			local p = gate * V(33 + 34 * i, 0, 0)
			rise(p.X, 57 + i * 6, p.Z, 58, 87, 83, 26)
			ridge(p.X, 52 + i * 6, p.Z, 3.8)
			for _ = 1, 3 do
				tree(p.X + between(-13, 15), 55 + i * 6, p.Z + between(-25, 25), between(0.88, 1.58))
			end
		end
		for _, side in { -1, 1 } do
			for i = 1, 4 do
				local p = gate * V(6 + between(0, 8), 0, (14 + i * 6) * side)
				ridge(p.X, -5, p.Z, 3.5)
				ridge(p.X, 22, p.Z, 2.4)
				tree(p.X, 35, p.Z, between(0.7, 1.24))
			end
		end
		local lower = gate * V(9, 0, 0)
		rise(lower.X, 34.4, lower.Z, 25, 48, 36, 26)
		local crown = gate * V(14, 0, 0)
		snow(crown.X, 53.1, crown.Z, 116, 43, 7, 30)
	end
	local train = mesh(transit, "Train", rail)
	train:SetAttribute("Mount", rail:ToObjectSpace(train.CFrame))
	local lift = pose(42, 54, -148, 0)
	transit:SetAttribute("Lift", lift)
	local steps = { V(0, 0, 0), V(16, 0, 0), V(82, 9, 0), V(138, 24, 0), V(178, 48, 0), V(194, 48, 0) }
	for i, pt in steps do
		local foundation = if i == 1 or i == #steps then "Station" else "Mast"
		if i ~= 2 and i ~= #steps - 1 then
			mesh(transit, foundation, lift * C(pt) * C(0, if foundation == "Station" then -20 else 0, 0))
		end
		transit:SetAttribute("Guide" .. i, pt)
	end
	-- Sample the same parabolic sag as the two moving cabins.
	local function drop(i)
		return if i == 1 or i == #steps - 1 then 0 else 1.65
	end
	for _, side in { -1, 1 } do
		for i = 1, #steps - 1 do
			local u, v = steps[i], steps[i + 1]
			local fall = drop(i)
			transit:SetAttribute("Sag" .. i, fall)
			local last = nil
			for j = 0, 8 do
				local t = j / 8
				local point = lift * (u:Lerp(v, t) + V(0, -4 * fall * t * (1 - t), side * 5.5))
				if j % 4 == 0 or fall > 0 then
					if last then
						local link = collision(
							"HaulRope",
							CFrame.lookAt((last + point) / 2, point),
							V(0.143, 0.143, (point - last).Magnitude + 0.04)
						)
						link.CanCollide = false
						link.CanQuery = false
						link.Transparency = 0
						link.Color = Color3.fromRGB(39, 44, 55)
						link.Parent = transit
					end
					last = point
				end
			end
		end
		local cf = lift
			* pose(
				if side == 1 then 42 else 112,
				if side == 1 then 1.97 else 15.39,
				side * 5.5,
				if side == 1 then 0 else 180
			)
		local cab = mesh(transit, "Gondola", cf)
		cab:SetAttribute("Mount", C(cf.Position):ToObjectSpace(cab.CFrame))
		cab.Name = if side == 1 then "Uphill" else "Downhill"
	end
end

local function moveStation()
	for _, group in
		{
			workspace.Thaw,
			workspace.AlpineLight,
			block.Decor,
			block.Bounds,
			world.Street,
			world.Fence,
			world.Props,
			world.Lamps,
			world.GardenLamps,
			world.Plaza,
			world.Houses,
			world.BigTree,
		}
	do
		retire(group)
		task.wait()
	end
	edit(workspace.Baseplate, { CFrame = C(0, -12.5, 0) })
	edit(workspace.SpawnLocation, { CFrame = C(0, 6.51, 34) })
	local market = pose(39, 6.4, 42, 180) * C(48, 0, 1)
	shift(block.LeftStalls, market)
	shift(world.ShopKiosk, market)
	shift(world.UpgradeKiosk, market)
	local gazebo = pose(-38, 6.4, 40, 180) * C(-48, 0, 1)
	shift(block.RightArea, gazebo)
	shift(world.Gazebo, gazebo)
	shift(block.Records, gazebo)
	shift(world.Hill, C(6, 6.4, 41))
	local source = block.QueuePads.Queue3
	local lightRef = source.Pad.CFrame
	local sample = source.Truck.ThawFleet.WorkLamp:Clone()
	for i = 1, 5 do
		local q = block.QueuePads["Queue" .. i]
		local target = pose(0, q.Pad.Position.Y, 49, (3 - i) * 15) * C(0, 0, -72)
		shift(q, target * q.Pad.CFrame:Inverse())
		local fleet = q.Truck.ThawFleet
		local press = fleet.Presswork
		if not fleet:FindFirstChild("WorkLamp") then
			local work = sample:Clone()
			for _, p in work:GetDescendants() do
				if p:IsA("BasePart") then
					p.CFrame = target * lightRef:ToObjectSpace(p.CFrame)
				end
				if p:IsA("Light") then
					p.Enabled = false
				end
			end
			work.Parent = fleet
			ref(added, work)
		end
		for _, p in press:GetChildren() do
			if p.Name == "Body" and p.Size.X > 15 then
				edit(p, { Color = Color3.fromRGB(128, 133, 130) })
			end
		end
		local bed = fleet.Grating.Bed
		edit(bed, { Color = Color3.fromRGB(89, 83, 76) })
		task.wait()
	end
	sample:Destroy()
end

local function afternoon()
	edit(lighting, {
		GeographicLatitude = 15,
		ClockTime = 16.78,
		Brightness = 3.55,
		ColorShift_Top = Color3.fromRGB(85, 51, 21),
		ExposureCompensation = 0.012,
		OutdoorAmbient = Color3.fromRGB(151, 168, 187),
		ShadowSoftness = 0.68,
		Ambient = Color3.fromRGB(91, 92, 109),
		ColorShift_Bottom = Color3.fromRGB(5, 11, 19),
		EnvironmentDiffuseScale = 0.4,
		EnvironmentSpecularScale = 0.6,
	})
	edit(lighting.Atmosphere, {
		Density = 0.314,
		Offset = 0.02,
		Haze = 1.79,
		Glare = 0.24,
		Color = Color3.fromRGB(230, 232, 241),
		Decay = Color3.fromRGB(255, 215, 193),
	})
	edit(lighting.WinterColor, { Saturation = -0.079, Contrast = 0.04, TintColor = Color3.fromRGB(255, 248, 241) })
	edit(lighting.Bloom, { Intensity = 0.24, Threshold = 1.5, Size = 28 })
	edit(lighting.SunRays, { Enabled = true, Intensity = 0.023, Spread = 0.73 })
	edit(lighting.WinterSky, {
		SkyboxBk = "rbxassetid://136718126456723",
		SkyboxFt = "rbxassetid://74490128360480",
		SkyboxLf = "rbxassetid://85204550347756",
		SkyboxRt = "rbxassetid://106007898161536",
		SkyboxUp = "rbxassetid://121405185601503",
	})
end

local function waterfront()
	-- Clear the lake view and substitute a contoured bank for the distant blockout.
	retire(block.Town)
	for _, p in hills:GetChildren() do
		if p.Name == "Terrace" and p.Size.X > 137 and p.Size.X < 139 and p.Position.X < 35 then
			retire(p)
		end
	end
	for _, p in forest:GetChildren() do
		if
			p.Position.X < 35
			and (
				p.Position.Z < -242
				or (p.Position.X < -137 and p.Position.Z < 65 and (p.Position - V(-112, 0, -176)).Magnitude > 120)
			)
		then
			if p.Position.Y < 60 and p.Position.X > -304 then
				retire(p)
			end
		end
	end
	for i = 0, 5 do
		local x, z = -282 + i * 53, -78 - i * 47
		local cf = pose(x, -5, z, 29)
		mesh(hills, "Fold", cf, V(1.43, between(1.1, 1.85), 1.6))
		local trees = mesh(forest, "Copse", cf * C(0, 6, 36), V(1.14, 1.17, 1.2))
		trees.CastShadow = false
	end
	local rail = transit:GetAttribute("Rail")
	for _, u in { -65, 0, 65 } do
		mesh(hills, "Fold", rail * C(u, -40, -79), V(1.52, 1.14, 2.38))
		mesh(forest, "Copse", rail * C(u, -33, -40), V(1, 1.19, 1)).CastShadow = false
	end
	-- Keep the abutments free, including the opening through the rock.
	for _, s in { -1, 1 } do
		local gate = rail * pose(112 * s, 0, 0, if s == 1 then 0 else 180)
		for _, p in hills:GetChildren() do
			local v = gate:PointToObjectSpace(p.Position)
			if p.Name == "Rock" and v.X < 18 and v.X > -29 and math.abs(v.Z) < 31 and p.Size.X > 37 then
				p.CFrame += gate.ZVector * (if v.Z > 0 then 22 else -22)
			end
		end
		mesh(forest, "Copse", gate * C(8, -2, 32) * A(0, rad(68), 0), 0.55)
		for i = 1, 6 do
			local p = gate * V(between(-17, 5), -38, between(20, 41))
			snow(p.X, -2.8, p.Z, 25, 32, between(3, 8), 29)
			tree(p.X, -2.7, p.Z, between(0.52, 1.1))
		end
	end
	for _, set in
		{
			{ 112, 7, -112, 22 },
			{ 164, 18, -116, -17 },
			{ 206, 49, -97, 11 },
			{ -157, -4, -74, -22 },
			{ -55, -5, -130, 86 },
		}
	do
		local base = pose(table.unpack(set))
		local small = set[1] < 0
		mesh(hills, "Fold", base, if small then V(0.65, 0.48, 0.62) else V(1.26, 1.5, 1.35))
		if not small then
			mesh(forest, "Copse", base * C(0, 16, 19), 0.87)
		end
	end
	for i = 0, 6 do
		local x = between(-180, -112)
		tree(x, -2.75, -66, between(0.61, 1.02))
	end
	for i = 1, 6 do
		local x = between(182, 251)
		tree(x, 75, -117, between(1, 1.44))
	end
	-- Market facades are centered on the existing localized prints and trigger anchors.
	for _, name in { "ShopKiosk", "UpgradeKiosk" } do
		retire(world[name])
	end
	for _, stall in { { "Shop", 34.4 }, { "Outfitter", 49.6 } } do
		local cf = pose(39.6, 6.4, stall[2], -90)
		local shop = mesh(street, stall[1], cf)
		collision("Counter", cf * C(0, 4.62, 0), V(13, 9.24, 10.6))
		pool(shop, cf * V(0, 7.35, 4), 11, 2.32)
		pool(shop, cf * V(0, 6, 6), 12, 1.09)
		snow(45, 6.4, stall[2], 90, 15, 2.1, 5.3)
	end
	for _, treePos in { { 49, 6.28, 27 }, { 48, 6.29, 44 }, { -51, 6.25, 28 }, { -52, 6.24, 51 } } do
		tree(treePos[1], treePos[2], treePos[3], between(0.7, 0.96))
	end
	-- The right-hand workshop is open to pedestrians. Keep the residential street as backdrop.
	for _, part in barriers:GetChildren() do
		if part.Name == "Limit" and part.Position.Z == -63 then
			part.Size = V(50, 52, 1)
			part.CFrame = C(-39, 21, -63)
		end
	end
	collision("North", C(24.75, 21, -82), V(80, 52, 1))
	collision("Quayside", C(-14, 21, -72), V(1, 52, 19))
	collision("Return", C(63, 21, -72), V(1, 52, 20))
	collision("Lane", C(24, -0.51, -73), V(80, 1, 18))
	collision("House", pose(7, 11, -79, -6), V(30, 22, 23))
	local garage = pose(51, 0, -73, -19)
	for s = -1, 1, 2 do
		collision("Jamb", garage * C(s * 14, 10, 0), V(11.9, 20, 28))
	end
	collision("Tools", garage * C(0, 10, -4), V(18, 20, 14))
	collision("GarageFloor", garage * C(0, -0.24, 9), V(16, 1.05, 11))
	-- Supplemental ironwork, interchangeable route board, local work light and engine.
	for _, q in block.QueuePads:GetChildren() do
		local fleet = q.Truck.ThawFleet
		local press = fleet.Presswork
		local cf = q.Pad.CFrame * C(0, -q.Pad.Position.Y, 0)
		retire(press.FleetBulkhead)
		edit(q.TruckCollision.SignFrame, { Size = V(7.84, 4.25, 0.78) })
		ref(added, mesh(press, "Rack", cf))
		if q.Pad:GetAttribute("QueueIndex") == 3 then
			for _, l in fleet.WorkLamp:GetDescendants() do
				if l:IsA("Light") then
					l:SetAttribute("GuideLight", true)
				end
			end
		end
		local emitter = Instance.new("AudioEmitter")
		emitter.Name = "Motor"
		emitter:SetDistanceAttenuation({ [0] = 1, [12] = 0.8, [23] = 0.22, [43] = 0 })
		local player = Instance.new("AudioPlayer")
		player.Name = "Ignition"
		player.Asset = "rbxassetid://9125350177"
		player.Volume = 0.17
		player.Parent = emitter
		local wire = Instance.new("Wire")
		wire.SourceInstance = player
		wire.TargetInstance = emitter
		wire.Parent = player
		emitter.Parent = q.Truck.Metal
		ref(added, emitter)
	end
	-- Ramps and mast foundations stay fixed. Only the three moving meshes are driven in Play.
	transit:AddTag("HarborLine")
end

local function summitClub()
	local cf = pose(-39, 6.4, 40, 90)
	local lodge = mesh(street, "Lodge", cf)
	local stand = cf * C(-5.85, 1.1, 4.12)
	mesh(street, "Trophies", stand)
	local gold = mesh(street, "Medals", stand)
	gold.Material = Enum.Material.Metal
	for _, s in { -1, 1 } do
		pool(lodge, cf * V(5.85 * s, 8.94, 5.25), 10.6, 1.35)
	end
	pool(lodge, cf * V(0, 14.4, 7.15), 11, 0.86)
	collision("Hall", cf * C(0, 7, 0), V(24, 14, 12.7))
	local function mount(root, face, target)
		local delta = target * face.CFrame:Inverse()
		shift(root, delta)
		edit(root, { CFrame = delta * root.CFrame })
	end
	local stage = block.RightArea.Stage
	local board = block.Records.Board
	local art = board.LobbySignArt
	local spot = world.Gazebo.Floor.DailySpot
	retire(art.Record_Posts)
	retire(art.Record_Shoes)
	mount(stage, stage.LobbySignArt.Gazebo_Print, cf * pose(0, 11.45, 7.15, 180))
	mount(board, art.Record_Print, cf * pose(5.85, 5.25, 5.96, 180))
	edit(art.Record_Print.RecordsGui, { MaxDistance = 72 })
	ref(record(spot), spot.Parent, "ReturnTo")
	edit(spot, { CFrame = lodge.CFrame:ToObjectSpace(cf * C(-5.85, 3.8, 7.35)) })
	spot.Parent = lodge
	retire(world.Gazebo)
	-- The downhill slide keeps its authored trigger, low-friction ice and stair colliders.
	for _, p in world.Hill:GetChildren() do
		if p.Name == "Snow" or p.Name == "Red" or p.Name == "Light" or p.Name:sub(1, 4) == "Bulb" then
			retire(p)
		end
	end
	local bank = mesh(street, "Bank", C(-28, 6.4, 68))
	bank.TextureID = ""
	bank.Material = Enum.Material.Snow
	bank.MaterialVariant = "SCS Fresh Powder"
	bank.Color = Color3.fromRGB(228, 236, 243)
	mesh(street, "Piste", C(-28, 6.4, 68))
	mesh(street, "Startgate", pose(-46.5, 20.2, 68, 90))
	local sled = pose(-12, 6.42, 59, 61)
	mesh(street, "Sled", sled)
	collision("Runner", sled * C(0, 0.64, 0), V(2.4, 1.28, 5.8))
	-- Step down the hillside below the moving cabins and clear the two cable lanes.
	for _, p in forest:GetChildren() do
		if p.Position.X > 125 and p.Position.X < 160 and p.Position.Z < -131 and p.Position.Z > -156 then
			p.CFrame += V(0, 0, 11)
		end
		if p.Position.Y > 75 and p.Position.X > 175 and p.Position.X < 216 and math.abs(p.Position.Z + 117) < 1 then
			p.CFrame += V(39, 0, 0)
		end
	end
	rise(210, 59, -148, 43, 43, 42)
	rise(223, 70, -148, 36, 39, 39)
	mesh(hills, "Fold", C(188, 41, -158), V(0.81, 0.8, 1.22))
	mesh(hills, "Fold", C(209, 48, -119), V(0.86, 1.03, 1.03))
	for _, set in
		{
			{ 183, 45, -162 },
			{ 199, 56, -135 },
			{ 214, 60, -166 },
			{ 196, 58, -128 },
			{ 220, 67, -122 },
			{ 212, 64, -130 },
		}
	do
		tree(set[1], set[2], set[3], between(0.62, 1.18))
	end
end

local function treeLine()
	for _, p in forest:GetChildren() do
		local x, z = p.Position.X, p.Position.Z
		if p.Name == "Pine" and x < -278 and z > -42 then
			p.CFrame += V(0, -p.Position.Y + p.Size.Y * 0.5 + 7, 0)
		elseif p.Name == "Pine" and x < -70 and x > -209 and z < -202 and p.Position.Y < 60 then
			p.CFrame += V(0, math.min(0, -p.Position.Y + p.Size.Y * 0.5 + 8), 0)
		end
	end
	-- A second line of firs across the far shore breaks up the tunnel embankments.
	for _, v in
		{
			{ -306, 0, 29, 79 },
			{ -248, -2, 8, 66 },
			{ -213, -3, -56, 78 },
			{ -193, -3, -104, 74 },
			{ -62, -5, -202, 18 },
			{ -33, -3, -195, -28 },
			{ 45, 20, -202, -6 },
			{ 102, 27, -217, 0 },
		}
	do
		local cf = pose(table.unpack(v))
		mesh(hills, "Fold", cf, V(1.48, 1.05, 1.4))
		mesh(forest, "Copse", cf * C(0, 11, 15), V(1.09, 1.18, 1)).CastShadow = false
	end
	for _, v in
		{
			{ -199, 8, -89 },
			{ -201, 5, -68 },
			{ -193, 8, -124 },
			{ -189, 6, -97 },
			{ -245, 9, -45 },
			{ -239, 8, -33 },
			{ -226, 6, -21 },
			{ -40, 11, -182 },
			{ -23, 13, -178 },
			{ -17, 15, -174 },
			{ 30, 32, -181 },
			{ 57, 34, -191 },
			{ 78, 34, -178 },
			{ 91, 35, -189 },
			{ 104, 36, -208 },
		}
	do
		tree(v[1], v[2], v[3], between(1.23, 1.72))
	end
	-- Add a thaw line and a sheltered snow pocket at the open end of the pier.
	for _, v in { { -137, -42 }, { -139, -32 }, { -131, -16 }, { -144, -22 }, { -138, -10 } } do
		ridge(v[1], -3.1, v[2], between(1.4, 2.1))
		tree(v[1] + 4, 1.8, v[2], between(0.9, 1.15))
	end
end

local function frost()
	-- One transparent tile supplies close-up detail over the unique UV ground maps.
	for _, key in { "Market", "Yard", "Rise", "Ice", "Lane" } do
		local base = barriers[key]
		local surface = collision("Frost", base.CFrame * C(0, base.Size.Y * 0.5, 0), V(base.Size.X, 0.116, base.Size.Z))
		surface.CanCollide = false
		surface.CanQuery = false
		surface.Parent = street
		local grit = Instance.new("Texture")
		grit.Name = "Rime"
		grit.Face = Enum.NormalId.Top
		grit.Texture = "rbxassetid://99727011917669"
		grit.StudsPerTileU = 13
		grit.StudsPerTileV = 13
		grit.Transparency = if key == "Ice" then 0.18 else 0.1
		grit.Parent = surface
	end
end

local function jetty()
	-- Connect the second pier to the skating area. Keep the residential stairs behind the quay.
	for _, p in barriers:GetChildren() do
		if p.Name == "Limit" then
			if p.Position.Z == 7 then
				p.Size = V(34, 52, 1)
				p.CFrame = C(-75, 21, 7)
			elseif p.Position.X == -91 then
				p.Size = V(1, 52, 96)
				p.CFrame = C(-91, 21, -40)
			elseif p.Position.Z == -62 then
				p.Size = V(60, 52, 1)
				p.CFrame = C(-61.5, 21, -87)
			elseif p.Position.Z == -63 then
				p.Size = V(18, 52, 1)
				p.CFrame = C(-23, 21, -63)
			end
		elseif p.Name == "Chain" and p.Position.X == -46 then
			retire(p)
		end
	end
	for _, p in water:GetChildren() do
		if p.Name == "Quay" and math.abs(p.Position.X + 46) < 0.1 then
			retire(p)
		end
	end
	collision("Bluff", C(-31.5, 21, -75), V(1, 52, 25))
	collision("Landing", C(-47.5, -0.31, -74), V(8.7, 0.51, 21))
	collision("Dinghy", pose(-39, -1.81, -75, 78), V(10, 1.49, 3.37))
	for _, p in hills:GetChildren() do
		if p.Name == "Rock" and (p.Position - V(-23, 4, -81)).Magnitude < 2 then
			p.Size = p.Size * V(0.63, 0.61, 0.8)
			p.CFrame += V(-1, -2, 0)
		end
	end
	tree(-29, -1.2, -79, 1.1)
	tree(-22, 0, -75, 0.77)
	tree(-22, 2.4, -85, 1.29)
	snow(-32, -2.43, -72, 87, 20, 3.1, 8.5)
	snow(-77, -2.48, -88, 3, 33, 1.43, 11)
end

local function headland()
	mesh(hills, "Fold", C(-38, -5, -112), V(0.63, 0.65, 0.74))
	ridge(-38, -4, -104, 1.04)
	tree(-35, 3.8, -97, 0.92)
	tree(-40, 3, -101, 0.84)
	tree(-48, 1, -111, 0.93)
	tree(-47, 2, -105, 0.54)
end

history:SetWaypoint("Before Winter Harbor")
local ok, err = pcall(function()
	plaza()
	valley()
	railway()
	backup.Parent = storage
	moveStation()
	afternoon()
	task.wait()
	rng = Random.new(202612)
	waterfront()
	rng = Random.new(202612)
	summitClub()
	rng = Random.new(202612)
	treeLine()
	frost()
	rng = Random.new(202612)
	jetty()
	rng = Random.new(202612)
	headland()
	scene:SetAttribute("Revision", 6)
	scene.Parent = workspace
end)
if not ok then
	history:SetWaypoint("Incomplete Winter Harbor - undo before retrying")
	error(err)
end
history:SetWaypoint("Winter Harbor")
return "Installed " .. #scene:GetDescendants() .. " harbor instances"
