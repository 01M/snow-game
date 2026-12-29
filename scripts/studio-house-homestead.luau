-- House Map, Studio Edit. Run this file once after inserting the eight source models
-- in ServerStorage. Re-run with REMOVE to restore the previous scene and lighting.
local REMOVE = false
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsEdit() and game.PlaceId == 77433112786408, "House Map Edit only")
local storage = game:GetService("ServerStorage")
local history = game:GetService("ChangeHistoryService")
local light = game:GetService("Lighting")
local block = workspace.Blockout
local archiveName = "_HomesteadRollback"
local previous = storage:FindFirstChild(archiveName)
local installed = workspace:FindFirstChild("Homestead")
local function restore(archive)
	local records = archive:GetChildren()
	for _, item in records do
		assert(item:IsA("ObjectValue") and item.Value, "Broken Homestead reference")
		if item.Name == "Park" then
			assert(#item:GetChildren() == 1, "Changed contents in Homestead archive")
		else
			assert(item.Name == "Properties", "Unexpected rollback entry")
		end
	end
	for _, item in records do
		if item.Name == "Park" then
			item:GetChildren()[1].Parent = item.Value
		else
			for key, value in item:GetAttributes() do
				item.Value[key] = value
			end
		end
	end
	archive:Destroy()
end
assert((previous == nil) == (installed == nil), "Inspect Homestead rollback before proceeding")
if installed then
	assert(
		installed:GetAttribute("Revision") == 1 and #previous:GetChildren() == previous:GetAttribute("Count"),
		"Inspect Homestead revision"
	)
	if not REMOVE then
		return "Already installed"
	end
	assert(installed:GetAttribute("SnowlineRevision") == nil, "Remove Snowline before Homestead")
	assert(
		#installed:GetDescendants() == previous:GetAttribute("SceneSize"),
		"Homestead scene changed, inspect before removal"
	)
	for _, record in previous:GetChildren() do
		if record.Name == "Properties" then
			local expected = assert(record:FindFirstChild("Installed"), "Missing property history")
			for key, value in expected:GetAttributes() do
				local actual = record.Value[key]
				local same = if type(value) == "number" then math.abs(actual - value) < 0.0001 else actual == value
				assert(
					same and record:GetAttribute(key) ~= nil,
					"Inspect " .. record.Value.Name .. "." .. key .. " before removal"
				)
			end
		end
	end
	restore(previous)
	installed:Destroy()
	history:SetWaypoint("Restore House before Homestead")
	return "Restored original House scene"
end
if REMOVE then
	return "Already restored"
end

local V, C, RGB = Vector3.new, CFrame.new, Color3.fromRGB
local function heading(degrees)
	return CFrame.Angles(0, math.rad(degrees), 0)
end
local flip = heading(180)
local function group(parent, name, mode)
	local g = Instance.new(if mode then "Model" else "Folder")
	g.Name = name
	if mode then
		g.ModelStreamingMode = mode
	end
	g.Parent = parent
	return g
end
local scene = group(nil, "Homestead")
scene:SetAttribute("Revision", 1)
local archive = group(nil, archiveName)
local jobs = {}
local function record(name, object, child)
	local link = Instance.new("ObjectValue")
	link.Name = name
	link.Value = object
	if child then
		child.Parent = link
	end
	link.Parent = archive
	return link
end
local function park(item)
	local parent = item.Parent
	assert(parent and item:IsDescendantOf(workspace), "Unexpected object to retire")
	local function check(part)
		if part:IsA("BasePart") then
			assert(not part.CanCollide, "Keep collision " .. part:GetFullName())
		end
		assert(
			not part:IsA("LuaSourceContainer") and not part:IsA("ProximityPrompt") and not part:HasTag("RewardLight"),
			"Keep interactive " .. part:GetFullName()
		)
	end
	check(item)
	for _, obj in item:GetDescendants() do
		check(obj)
	end
	table.insert(jobs, function()
		record("Park", parent, item)
	end)
end
local function update(object, settings)
	local old = {}
	for k in settings do
		old[k] = object[k]
	end
	table.insert(jobs, function()
		local backup = record("Properties", object)
		for k, v in old do
			backup:SetAttribute(k, v)
		end
		local expected = group(backup, "Installed")
		for k, v in settings do
			object[k] = v
			expected:SetAttribute(k, object[k])
		end
	end)
end

-- The center in the manifest is the mesh bounds center, not its Blender origin.
-- All imported parts have a 180 degree axis correction and a .28 m/stud scale.
local shapes = {}
local function kit(name, manifest)
	local source = assert(storage:FindFirstChild("SCS " .. name), "Missing SCS " .. name)
	for key, info in manifest do
		local p = source:FindFirstChild(key, true)
		assert(p and p:IsA("MeshPart") and not shapes[key], key)
		local size = info[2] or p.Size / 0.28
		assert((p.Size - size * 0.28).Magnitude < 0.012, "Unexpected scale for " .. key)
		shapes[key] = { mesh = p, center = info[1], size = size }
	end
end
kit("White Fir", {
	Fir = { V(-0.18531, 13.06, -0.35222), V(14.2, 26.12, 13.9) },
	Spire = { V(0.42313, 13.06, 0.20096), V(11.8, 26.12, 11.6) },
	Balsam = { V(-0.19255, 13.06, -0.09742), V(15.8, 26.12, 15.2) },
	Timberline = { V(0.14324, 13.06, 0.21185), V(13.44, 26.12, 13.18) },
	Grove = { V(-1.97092, 14.33112, -0.08429), V(106.49461, 32.06223, 26.41088) },
})
kit("Alpine Joinery", {
	Chalet = { V(0.0026, 13.1325, 0.29797), V(32.41294, 26.265, 27.43552) },
	Cottage = { V(0.0339, 9.75711, -0.00354), V(24.4791, 19.51578, 22.07045) },
	Workshop = { V(-0.00108, 14.21608, 0.33202), V(37.51943, 28.43216, 29.66741) },
})
kit("April Frost", {
	YardThaw = { V(0, 0.9975, -26), V(64, 0.161, 114) },
	SideThaw = { V(-46, 0.9975, -27), V(28, 0.161, 116) },
	SaltedDrive = { V(42, 0.967, -10.5), V(20, 0.1, 83) },
})
kit("Snow Basin", {
	Moraine = { V(-2.23099, 13.37804, -47.7787), V(675.94913, 122.75608, 672.72357) },
	AlpinePass = { V(19.04515, 56.84447, -51.20249), V(1218.61564, 209.68895, 1224.73485) },
	SkiLodges = { V(120.59282, 80.47052, -42.42697), V(850.20056, 169.66779, 487.47792) },
	Schist = { V(17.85572, 70.44242, -8.61165), V(1039.56992, 155.6448, 971.81776) },
	EastFir = { V(298.40508, 87.23653, -336.31603), V(593.66611, 177.19022, 577.06829) },
	SouthFir = { V(295.58693, 71.66798, 241.86156), V(598.71708, 146.0096, 589.57362) },
	WestFir = { V(-279.25183, 80.34818, 236.73849), V(564.2453, 163.19319, 577.90935) },
	NorthFir = { V(-278.19331, 79.98533, -338.48981), V(559.26118, 162.7334, 586.88648) },
})
kit("Cedar House", {
	Casements = { V(13.5, 10.9045, -65.8), V(78.54, 14.849, 33.94) },
	RoofJoinery = { V(13.0365, 21.0305, -66.31846), V(80.977, 21.939, 35.94092) },
	Galleries = { V(-0.007, 12.239, -66.3626), V(40.034, 4.928, 40.51346) },
	Porches = { V(19.46721, 7.35659, -64.18125), V(61.26542, 12.66319, 42.7535) },
	Carriage = { V(13.48903, 20.31375, -67.31314), V(80.5637, 38.5925, 32.88628) },
})
kit("Skating Pond", {
	PondGlass = { V(-3.60386, 1.0355, -114.74007), V(42.419167, 0.163, 23.771515) },
	SkateBench = { V(-8, 2.63245, -96.43972), V(5.6, 3.264895, 3.052849) },
	ThermosBench = { V(8, 2.597, -96.97702), V(5.6, 3.194, 1.585945) },
	HockeyBox = { V(5.89225, 3.39816, -99.06625), V(5.195157, 4.722319, 2.239937) },
	SaunaTrim = { V(-38.09335, 9.79636, -134.11137), V(18.211906, 17.547278, 16.177826) },
})
kit("Snowbound Yard", {
	WorkshopGlass = { V(-19.5, 5.41, -45.188), V(15.544, 2.564, 7.96) },
	WorkshopTrim = { V(-19.5, 7.77125, -44.50025), V(15.932, 10.2235, 9.9285) },
	Tools = { V(-19.5, 6.722, -50.61175), V(13.308, 2.712, 0.3735) },
	Stove = { V(-28.854, 6.358, -19.7), V(1.504, 9.476, 0.938) },
	Firewood = { V(-27.437, 4.708, -19.7028), V(4.353, 6.176, 0.9084) },
	Toboggan = { V(0.01335, 0.66591, -0.01778), V(2.29354, 1.33183, 4.32444) },
	Birch = { V(1.0607, 13.70016, 0.7802), V(10.55481, 28.60358, 11.79048) },
	Aspen = { V(-0.61678, 12.9794, -0.1604), V(10.56594, 27.17502, 11.15208) },
})

kit("Granite Pass", { Gneiss = { V() }, Slate = { V() }, Scree = { V() } })
local count = 0
local function add(parent, key, frame, scale, shadow, mask, energy)
	local shape = shapes[key]
	local p = shape.mesh:Clone()
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = shadow
	p.Color = RGB(255, 255, 255)
	p.PivotOffset = CFrame.identity
	p.Size = shape.size * scale
	p.CFrame = frame * C(shape.center * scale) * flip
	if mask then
		local surface = assert(p:FindFirstChildOfClass("SurfaceAppearance"), "Missing skin for " .. key)
		surface.EmissiveMaskContent = Content.fromUri("rbxassetid://" .. mask)
		surface.EmissiveStrength = energy
	end
	p.Parent = parent
	count += 1
	return p
end

local valley = group(scene, "SnowBasin", Enum.ModelStreamingMode.Persistent)
for _, key in { "Moraine", "AlpinePass", "SkiLodges", "Schist", "WestFir", "EastFir", "NorthFir", "SouthFir" } do
	add(valley, key, CFrame.identity, 1, false)
end
park(block.Town)
park(block.Neighborhood)
for _, p in block.Street:GetChildren() do
	if p.Name == "NeighborDrive" then
		park(p)
	end
end
local village = group(scene, "AcrossTheRoad")
-- Open the gap over the gate, stagger the eaves below the ridge line.
for _, row in
	{
		{ "Cottage", -131, 94, 155, 1.26 },
		{ "Workshop", -82, 96, 191, 1.08 },
		{ "Chalet", -33, 90, 172, 1.13 },
		{ "Cottage", 8, 102, 201, 0.96 },
		{ "Workshop", 52, 93, 163, 1.12 },
		{ "Cottage", 97, 90, 195, 1.21 },
		{ "Chalet", 143, 102, 164, 1.01 },
		{ "Cottage", -112, -66, 67, 1.04 },
		{ "Chalet", 110, -113, -74, 0.94 },
		{ "Cottage", 45, -188, -23, 1.05 },
	}
do
	add(village, row[1], C(row[2], -0.24, row[3]) * heading(row[4]), row[5], true, "106448291316083", 1.08)
end
-- Retain the original trunks used by the navigation and snow systems.
local woods = group(scene, "Woodland")
local anchors = 0
for _, tree in block.Trees:GetChildren() do
	assert(tree.Name == "Pine", "Check legacy tree " .. tree.Name)
	local trunk = tree:FindFirstChild("TrunkCollision")
	if trunk then
		anchors += 1
		for _, part in tree:GetChildren() do
			if part ~= trunk then
				park(part)
			end
		end
		local pos = trunk.Position
		add(
			woods,
			if pos.X > 0 then "Spire" elseif pos.Z < -100 then "Fir" else "Balsam",
			C(pos.X, 0.94, pos.Z) * heading(pos.Z),
			1.29,
			true
		)
	else
		park(tree)
	end
end
assert(anchors == 3, "Check the gameplay pines")
park(workspace.AlpineLight.FirLine)
-- Clearings on both sides of the garden keep the chalets and passes visible.
local groveRows = {
	{ -107, 15, 92, 1.28 },
	{ -122, -98, 86, 1.17 },
	{ -79, -168, 15, 1.22 },
	{ 1, -190, 0, 0.85 },
	{ 95, -176, -29, 1.21 },
	{ 122, -49, -93, 1.29 },
	{ 123, 16, 82, 0.88 },
	{ -98, 127, 11, 1.04 },
	{ -5, 137, -7, 1.32 },
	{ 91, 130, -9, 1.19 },
}
for _, row in groveRows do
	add(woods, "Grove", C(row[1], -0.48, row[2]) * heading(row[3]), row[4], false)
end
local trees = {
	-- Species, position on the XZ plane and height
	{ "Fir", -71, 22, 33 },
	{ "Spire", -80, 12, 38 },
	{ "Balsam", -74, -22, 27 },
	{ "Fir", -83, -48, 44 },
	{ "Spire", -70, -73, 34 },
	{ "Balsam", -83, -97, 42 },
	{ "Spire", -69, -114, 36 },
	{ "Fir", -76, -134, 32 },
	{ "Balsam", -48, -154, 31 },
	{ "Spire", -26, -163, 40 },
	{ "Fir", 19, -158, 29 },
	{ "Balsam", 63, -152, 39 },
	{ "Spire", 86, -142, 37 },
	{ "Fir", 74, -97, 34 },
	{ "Balsam", 79, -75, 46 },
	{ "Spire", 69, -57, 29 },
	{ "Fir", 71, -16, 38 },
	{ "Balsam", 88, 7, 33 },
	{ "Spire", 68, 27, 29 },
	{ "Fir", -61, 79, 36 },
	{ "Spire", -6, 82, 28 },
	{ "Balsam", 27, 85, 31 },
	{ "Fir", 82, 81, 36 },
}
for i, row in trees do
	add(woods, row[1], C(row[2], -0.32, row[3]) * heading(i * 137), row[4] / 26.12, true)
end
for i, pos in
	{
		{ -90, 28 },
		{ -67, 4 },
		{ -89, -5 },
		{ -92, -34 },
		{ -70, -43 },
		{ -82, -81 },
		{ -90, -122 },
		{ -62, -139 },
		{ -56, -163 },
		{ -38, -151 },
		{ -11, -172 },
		{ 12, -180 },
		{ 32, -169 },
		{ 56, -165 },
		{ 92, -157 },
		{ 80, -127 },
		{ 82, -109 },
		{ 68, -88 },
		{ 91, -69 },
		{ 73, -39 },
		{ 88, -31 },
		{ 92, -5 },
		{ 79, 21 },
		{ -126, 77 },
		{ -103, 87 },
		{ -57, 93 },
		{ -49, 107 },
		{ -16, 113 },
		{ 26, 96 },
		{ 75, 99 },
		{ 116, 76 },
		{ 139, 78 },
	}
do
	add(woods, "Timberline", C(pos[1], -0.36, pos[2]) * heading(i * 67), 0.84 + ((i * 37) % 11) * 0.06, false)
end
for i, pos in
	{
		{ -65, 15, 1.16 },
		{ -68, -37, 1.28 },
		{ -63, -85, 1.06 },
		{ -80, -129, 1.43 },
		{ -28, -149, 1.19 },
		{ -19, -150, 0.82 },
		{ 8, -159, 0.96 },
		{ 36, -149, 1.27 },
		{ 68, -130, 0.95 },
		{ 71, -68, 1.31 },
		{ 66, -23, 1.13 },
		{ 71, 13, 0.98 },
		{ -54, 73, 1.01 },
		{ -11, 79, 0.94 },
		{ 22, 74, 1.24 },
		{ 78, 77, 1.19 },
	}
do
	add(woods, if i % 3 == 0 then "Aspen" else "Birch", C(pos[1], -0.2, pos[2]) * heading(i * 151), pos[3], true)
end
for i, row in
	{
		{ -82, 9, 32, 11, 17 },
		{ -88, -38, 24, 15, 30 },
		{ -79, -95, 23, 10, 18 },
		{ -83, -139, 31, 14, 29 },
		{ -52, -166, 28, 13, 33 },
		{ -18, -169, 31, 9, 26 },
		{ 18, -174, 27, 10, 24 },
		{ 33, -172, 20, 6, 17 },
		{ 79, -157, 37, 15, 30 },
		{ 86, -101, 22, 10, 24 },
		{ 86, -56, 31, 13, 24 },
		{ 82, -24, 25, 9, 27 },
		{ 92, 17, 24, 14, 24 },
		{ -117, 86, 16, 7, 14 },
		{ -59, 88, 12, 6, 11 },
		{ 25, 91, 16, 6, 14 },
		{ 81, 91, 17, 7, 11 },
	}
do
	local p = add(
		woods,
		({ "Scree", "Gneiss", "Slate" })[i % 3 + 1],
		C(row[1], row[4] * 0.26, row[2]) * heading(67 * i),
		1,
		true
	)
	p.Size = V(row[3], row[4], row[5])
end
-- Match the footprint of each garden evergreen, including the small groups
-- bordering the snow masks. The large spruces need full detail at eye height.
local garden = group(scene, "GardenFirs")
for _, source in { workspace.AlpineLight.DwarfPines, workspace.AlpineEstate.Needles } do
	for _, p in source:GetChildren() do
		if p:IsA("BasePart") and p.Name:match("_Bark$") then
			local pos = p.Position
			local key = if p.Size.Y >= 10 then "Spire" else "Timberline"
			local height = p.Size.Y * 1.08
			add(garden, key, C(pos.X, 0.82, pos.Z) * heading(pos.X * 17 + pos.Z * 3), height / 26.12, true)
		end
	end
	park(source)
end
assert(#garden:GetChildren() == 38, "Check garden conifers")
local ground = group(scene, "FirstThaw", Enum.ModelStreamingMode.Atomic)
for _, key in { "YardThaw", "SideThaw", "SaltedDrive" } do
	add(ground, key, CFrame.identity, 1, false)
end
local chalet = group(scene, "CedarHouse", Enum.ModelStreamingMode.Atomic)
for _, key in { "Casements", "RoofJoinery", "Galleries", "Porches", "Carriage" } do
	add(chalet, key, CFrame.identity, 1, true, "83764242186719", 0.34)
end
local shop = group(scene, "Workshop", Enum.ModelStreamingMode.Atomic)
for _, key in { "WorkshopGlass", "WorkshopTrim", "Tools", "Stove", "Firewood" } do
	local glow = key == "WorkshopGlass" or key == "Stove"
	add(shop, key, CFrame.identity, 1, true, if glow then "113146020558395" else nil, 0.46)
end
local rink = group(scene, "Rink", Enum.ModelStreamingMode.Atomic)
-- The lake is part of the original lot contract. Preserve the exact boundary,
-- keep it addressable, and leave its permanent snow rim in place.
local ice = workspace.AlpineEstate.Pond.Lake
local glass = add(rink, "PondGlass", CFrame.identity, 1, false)
assert(
	(glass.Position - ice.Position).Magnitude < 0.05 and (glass.Size - ice.Size).Magnitude < 0.05,
	"Unexpected Lake footprint"
)
update(ice, { Transparency = 1 })
for _, key in { "SkateBench", "ThermosBench", "HockeyBox", "SaunaTrim" } do
	add(rink, key, CFrame.identity, 1, true)
end
local sleds = group(scene, "Toboggans")
local benches = 0
for _, prop in block.Props:GetChildren() do
	if prop.Name == "Bench" and math.abs(prop.Collision.Position.Z + 97) < 0.1 then
		assert(math.abs(math.abs(prop.Collision.Position.X) - 8) < 0.1, "Bench moved")
		for _, name in { "Wood", "Snow", "Iron" } do
			park(prop[name])
		end
		benches += 1
	elseif prop.Name == "Sled" then
		local seat = prop.Wood
		local pos = seat.Position
		add(sleds, "Toboggan", C(pos.X, 1.035, pos.Z) * heading(seat.Orientation.Y), 1, true)
		park(prop)
	end
end
assert(benches == 2 and #sleds:GetChildren() == 3, "Check bench and sled placements")
-- Keep midday visibility over the work area with warmer, low raking sun.
update(light.WinterSky, {
	SkyboxFt = "rbxassetid://116697100236423",
	SkyboxBk = "rbxassetid://107400696920523",
	SkyboxLf = "rbxassetid://96953538768308",
	SkyboxRt = "rbxassetid://117128476694921",
	SkyboxUp = "rbxassetid://113811124171328",
	SkyboxDn = "rbxassetid://138259992153696",
	SkyboxOrientation = V(5, -90, 0),
})
update(light, {
	ClockTime = 8.21,
	GeographicLatitude = 51,
	Brightness = 3.06,
	ColorShift_Top = RGB(98, 58, 28),
	ColorShift_Bottom = RGB(8, 12, 22),
	Ambient = RGB(105, 103, 112),
	OutdoorAmbient = RGB(142, 162, 192),
	ExposureCompensation = -0.056,
	ShadowSoftness = 0.47,
	EnvironmentDiffuseScale = 0.46,
	EnvironmentSpecularScale = 0.65,
})
update(light.Atmosphere, {
	Density = 0.266,
	Haze = 1.58,
	Offset = 0.038,
	StartDistance = 66,
	Glare = 0.31,
	Color = RGB(222, 236, 255),
	Decay = RGB(244, 228, 211),
})
update(light.WinterColor, { Saturation = -0.086, Contrast = 0.049, TintColor = RGB(255, 250, 244) })
update(light.Bloom, { Intensity = 0.085, Size = 21, Threshold = 1.76 })
update(light.SunRays, { Enabled = true, Intensity = 0.022, Spread = 0.81 })

-- Prepare everything off-tree. Only this section mutates the authored world.
archive.Parent = storage
local ok, message = pcall(function()
	for _, apply in jobs do
		apply()
	end
	archive:SetAttribute("Count", #archive:GetChildren())
	archive:SetAttribute("SceneSize", #scene:GetDescendants())
	scene.Parent = workspace
end)
if not ok then
	restore(archive)
	error(message)
end
history:SetWaypoint("House Map - Homestead")
return { parts = count, changes = #jobs, gameplayTrunks = anchors, benches = benches }
