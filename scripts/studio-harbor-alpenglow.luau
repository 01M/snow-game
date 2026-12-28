--!strict
-- Edit only. Install after the fleet trim pass. See docs/art.md for the source packages.
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsEdit() and game.PlaceId == 91608833946402, "Lobby Edit only")
local storage = game:GetService("ServerStorage")
local scene = workspace.WinterHarbor
local light = game:GetService("Lighting")
local history: any = game:GetService("ChangeHistoryService")
assert(
	scene:GetAttribute("Revision") == 6 and scene:GetAttribute("TrimRevision") == 1,
	"Install the harbor and its trim first"
)
local archiveName = "_AlpineRollback"
if storage:FindFirstChild(archiveName) or scene:GetAttribute("AlpineRevision") then
	assert(
		storage:FindFirstChild(archiveName) and scene:GetAttribute("AlpineRevision") == 1,
		"Inspect partial Alpine installation"
	)
	return "Already installed"
end
local V = Vector3.new
local C = CFrame.new
local flip = CFrame.Angles(0, math.pi, 0)
local rgb = Color3.fromRGB
local sources: { [string]: MeshPart } = {}
local function source(name: string, keys: { string }, plain: boolean?)
	local group = storage[name]
	for _, key in keys do
		local p = group:FindFirstChild(key, true)
		assert(p and p:IsA("MeshPart") and p.Archivable and not p:FindFirstChildOfClass("PackageLink"), key)
		if plain then
			assert(p.TextureID ~= "", key)
		else
			local skin = p:FindFirstChildOfClass("SurfaceAppearance")
			assert(
				skin
					and skin.ColorMap ~= ""
					and skin.NormalMap ~= ""
					and skin.RoughnessMap ~= ""
					and skin.MetalnessMap ~= "",
				key
			)
		end
		sources[key] = p
	end
end
source("SCS White Fir", { "Fir", "Spire", "Balsam", "Timberline", "Grove" })
source("SCS Hinterland", { "Moraine", "Divide" }, true)
source("SCS Alpine Joinery", { "Chalet", "Cottage", "Workshop" })
source("SCS Railway Arcade", { "Lodge", "Shop", "Outfitter", "Station" })
assert(
	sources.Fir.Position.X > sources.Grove.Position.X
		and sources.Lodge.Position.X > sources.Station.Position.X
		and sources.Chalet.Position.X > sources.Workshop.Position.X
		and sources.Moraine.Position.X < sources.Divide.Position.X,
	"Import orientation"
)
-- MeshPart centers are not the pivots of trunks, foundations or lift stations.
-- Use the old part's placement to recover its origin and anisotropic scale.
local old: { [string]: { Vector3 } } = {
	Pine = { V(-0.23886, 13.05956, -0.20306), V(13.44089, 26.11912, 13.18534) },
	Chalet = { V(0.0026, 13.1325, 0.13011), V(32.41294, 26.265, 27.09979) },
	Workshop = { V(-0.00108, 14.21608, 0.16416), V(37.51943, 28.43216, 29.33168) },
	Cottage = { V(0.0339, 9.7575, -0.00354), V(24.4791, 19.515, 22.07045) },
}
local centers: { [string]: Vector3 } = {
	Moraine = V(16.63717, 30.53858, 0.80137),
	Divide = V(-13.65995, 61.19565, -17.89248),
	Chalet = V(0.0026, 13.1325, 0.29797),
	Cottage = V(0.0339, 9.75711, -0.00354),
	Workshop = V(-0.00108, 14.21608, 0.33202),
	Fir = V(-0.18531, 13.06, -0.35222),
	Spire = V(0.42313, 13.06, 0.20096),
	Balsam = V(-0.19255, 13.06, -0.09742),
	Timberline = V(0.14324, 13.06, 0.21185),
}
local windowMask = Content.fromUri("rbxassetid://106448291316083")
local arcadeMask = Content.fromUri("rbxassetid://128739576584212")
local glow: { [string]: number } =
	{ Chalet = 1.14, Cottage = 1.09, Workshop = 1.23, Shop = 0.69, Outfitter = 0.69, Lodge = 0.91, Station = 0.8 }
local archive = Instance.new("Folder")
archive.Name = archiveName
local jobs: { () -> () } = {}
local function record(name: string, value: Instance)
	local ref = Instance.new("ObjectValue")
	ref.Name = name
	ref.Value = value
	ref.Parent = archive
	return ref
end
local function model(key: string): MeshPart
	local p = sources[key]:Clone()
	p.Name = key
	p:SetAttribute("AlpineSource", key)
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Color = Color3.new(1, 1, 1)
	p.Size = p.Size / 0.28
	p.PivotOffset = CFrame.identity
	return p
end
-- Leave the middle arches visible at ice level. Values are relative to the rail deck,
-- with the tree bases measured from the inlet rather than the top of a snow bank.
local rail = scene.MountainLine:GetAttribute("Rail")
assert(typeof(rail) == "CFrame")
local groves = {
	-- Original local X and Z, new X and Z, height above ice, width, height, yaw
	{ 8, -7, 9, -86, 7, 92, 34, 3 },
	{ -59, 11, -89, 28, 0, 55, 26, -48 },
	{ -94, 40, -112, 53, 3, 60, 34, -66 },
	{ 66, 24, 97, 30, 0, 57, 28, 48 },
	{ 52, 13, 74, 14, 0, 41, 20, 33 },
	{ 76, -26, 79, -51, 2, 64, 33, -11 },
	{ -66, -40, -77, -57, 2, 78, 33, 6 },
	{ -1, -40, -13, -45, 0, 76, 23, -7 },
	{ 63, -40, 46, -37, 0, 61, 24, 13 },
}
local replanted = 0
local function replant(p: MeshPart)
	local v = rail:PointToObjectSpace(p.Position)
	for _, row in groves do
		if math.abs(v.X - row[1]) < 1.6 and math.abs(v.Z - row[2]) < 1.6 then
			local height = row[7]
			p.Size = V(row[6], height, height * 0.75)
			p.CFrame = rail
				* C(row[3], -39 + row[5] + height * 0.5, row[4])
				* CFrame.Angles(0, math.rad(row[8]), 0)
				* flip
			replanted += 1
			break
		end
	end
end
local adjusted = 0
for _, p in scene.Slopes:GetChildren() do
	if not p:IsA("MeshPart") or p.Name ~= "Fold" then
		continue
	end
	local v = rail:PointToObjectSpace(p.Position)
	if math.abs(v.X) < 102 and v.Z > -90 and v.Z < 40 then
		local shift = Vector3.zero
		if v.Z < -30 then
			shift = V(0, -4, -31)
		elseif v.Z < 6 then
			shift = V(math.sign(v.X) * 33, -5, -22)
		else
			shift = V(math.sign(v.X) * 19, -5, 1)
		end
		assert(not p.CanCollide and not p.CanQuery and not p.CanTouch)
		local ref = record("Shore", p)
		ref:SetAttribute("Original", p.CFrame)
		local dest = p.CFrame + rail:VectorToWorldSpace(shift)
		table.insert(jobs, function()
			p.CFrame = dest
		end)
		adjusted += 1
	end
end
-- Frame the abutments and the foot of the village with the same granite as the quay.
source("SCS Granite Pass", { "Gneiss", "Scree", "Slate" })
local function plant(p: MeshPart, group: Instance)
	record("Added", p)
	table.insert(jobs, function()
		p.Parent = group
	end)
end
for _, row in
	{
		{ -49, -25, 0, 42, 18, 16 },
		{ -63, -39, 3, 47, 24, 64 },
		{ 69, 58, 0, 49, 32, 55 },
		{ 71, 89, 0, 37, 26, 74 },
	}
do
	local p = model("Grove")
	p.Name = "Copse"
	p.CastShadow = false
	p.Size = V(row[4], row[5], row[5] * 0.73)
	p.CFrame = rail * C(row[1], -39 + row[3] + row[5] * 0.5, row[2]) * CFrame.Angles(0, math.rad(row[6]), 0) * flip
	plant(p, scene.Woods)
end
local granite = { "Slate", "Scree", "Gneiss" }
for i, row in
	{
		{ -61, -22, -1, 18, 9, 36 },
		{ -48, -18, -2, 13, 6, 16 },
		{ -39, -24, -2, 9, 5, -12 },
		{ -82, 15, -0.5, 23, 13, 40 },
		{ -74, 21, -2, 13, 7, 9 },
		{ -67, 19, -2.5, 8, 4, 0 },
		{ 66, 44, 2, 24, 17, 8 },
		{ 61, 55, 0, 15, 12, 42 },
		{ 64, 69, 2, 24, 14, 18 },
		{ 68, 81, 1, 18, 12, 37 },
		{ 66, 90, -1, 19, 9, -49 },
		{ 58, 66, -2, 9, 6, 0 },
	}
do
	local key = granite[1 + i % 3]
	local p = model(key)
	p.Name = "Rock"
	p:SetAttribute("AlpineSource", nil)
	p:SetAttribute("TrimSource", key)
	p.Size = V(row[4], row[5], row[4] * 0.78)
	p.CFrame = rail * C(row[1], row[3] - 35, row[2]) * CFrame.Angles(0, math.rad(row[6]), 0) * flip
	plant(p, scene.Slopes)
end
-- The uphill station overhangs its original terrace. Preserve cable and car clearances.
local snow = scene.Slopes.Terrace:Clone()
assert(not snow.CanCollide and not snow.CanQuery and not snow.CanTouch and #snow:GetChildren() == 0)
snow.Name = "SummitFooting"
snow.Size = V(45, 28, 40)
snow.CFrame = C(236, 68.32, -148) * flip
plant(snow, scene.Slopes)
for i, site in { V(216, 72, -140), V(219, 70, -132), V(214, 70, -156) } do
	local key = granite[i]
	local p = model(key)
	p.Name = "Rock"
	p:SetAttribute("AlpineSource", nil)
	p:SetAttribute("TrimSource", key)
	p.Size = V(19 - 2 * i, 18 - 2 * i, 15)
	p.CFrame = C(site) * CFrame.Angles(0, i * 1.17, 0)
	plant(p, scene.Slopes)
end
-- The left edge of the large snow bank buried the two cottages next to the lift.
local bankCount = 0
for _, p in scene.Slopes:GetChildren() do
	if p:IsA("MeshPart") and p.Name == "Fold" and (p.Position - V(117.9, 19.3, -110.2)).Magnitude < 0.5 then
		local ref = record("Shore", p)
		ref:SetAttribute("Original", p.CFrame)
		table.insert(jobs, function()
			p.CFrame += V(44, 0, 0)
		end)
		bankCount += 1
	end
end
assert(bankCount == 1, "Check the snow bank by the lift")
-- The kiosk windows now give off their own light.
for _, name in { "Shop", "Outfitter" } do
	local lamps = 0
	for _, lamp in scene.Square[name]:GetDescendants() do
		if lamp:IsA("PointLight") then
			local ref = record("Light", lamp)
			ref:SetAttribute("Brightness", lamp.Brightness)
			table.insert(jobs, function()
				lamp.Brightness = if lamp.Range == 11 then 1.24 else 0.67
			end)
			lamps += 1
		end
	end
	assert(lamps == 2, name)
end
local function replace(prev: MeshPart, key: string)
	assert(not prev.CanCollide and not prev.CanTouch and not prev.CanQuery and #prev:GetTags() == 0, prev:GetFullName())
	local target = assert(prev.Parent)
	local item = model(key)
	item.Name = prev.Name
	item.CastShadow = prev.CastShadow
	local src = old[prev.Name]
	if src then
		local scale = prev.Size / src[2]
		local anchor = prev.CFrame * flip * C(-src[1] * scale)
		item.CFrame = anchor * C(centers[key] * scale) * flip
		item.Size = item.Size * scale
	else
		-- Grove and the arcade have the same extents and center as their predecessors.
		item.CFrame = prev.CFrame
		item.Size = prev.Size
	end
	if key == "Grove" then
		replant(item)
		if (item.Position - V(117.5, 35.5, -93.8)).Magnitude < 0.5 then
			item.CFrame += V(44, 0, 0)
		end
	end
	if glow[key] then
		local skin = assert(item:FindFirstChildOfClass("SurfaceAppearance"))
		skin.EmissiveMaskContent = if src then windowMask else arcadeMask
		skin.EmissiveStrength = glow[key]
	end
	local slot = record("ReturnTo", target)
	record("Added", item)
	for _, point in prev:GetChildren() do
		if point:IsA("Attachment") then
			local world = point.WorldCFrame
			local ref = record("Anchor", point)
			ref:SetAttribute("Original", point.CFrame)
			ref.Parent = slot
			table.insert(jobs, function()
				point.CFrame = item.CFrame:ToObjectSpace(world)
				point.Parent = item
			end)
		else
			assert(point:IsA("SurfaceAppearance"), point:GetFullName())
		end
	end
	table.insert(jobs, function()
		prev.Parent = slot
		item.Parent = target
	end)
end
assert(
	math.abs(sources.Fir.Size.Y / 0.28 - 26.12) < 0.02
		and math.abs(sources.Chalet.Size.X / 0.28 - 32.413) < 0.02
		and math.abs(sources.Lodge.Size.X / 0.28 - 25.781) < 0.02
		and math.abs(sources.Divide.Size.X / 0.28 - 1189.179) < 0.02,
	"Import scale"
)
assert(scene.Square.Lodge.DailySpot.DailyPrompt:HasTag("DailyPrompt"), "Calendar anchor")
local firs = { "Spire", "Fir", "Balsam" }
local detail, trees, stands, buildings = 0, 0, 0, 0
for _, p in scene.Woods:GetChildren() do
	if not p:IsA("MeshPart") then
		continue
	end
	if p.Name == "Pine" then
		local pos = p.Position
		local d = Vector2.new(pos.X, pos.Z).Magnitude
		local key = "Timberline"
		if d < 80 or (d < 109 and pos.Z < 0 and pos.Y < 35 and p.Size.Y > 28) then
			key = firs[1 + math.floor(pos.X * 7 + pos.Z * 11) % #firs]
			detail += 1
		end
		replace(p, key)
		trees += 1
	elseif p.Name == "Copse" then
		replace(p, "Grove")
		stands += 1
	end
end
for _, group in { scene.Village, scene.MountainLine, scene.Square } do
	for _, p in group:GetChildren() do
		if p:IsA("MeshPart") and glow[p.Name] then
			replace(p, p.Name)
			buildings += 1
		end
	end
end
assert(adjusted == 9 and replanted == 9, "Check the river banks")
assert(trees == 233 and stands == 22 and buildings == 23, "Check the layout before replacing props")
for _, key in { "Moraine", "Divide" } do
	local p = model(key)
	p.CastShadow = false
	p.CFrame = C(centers[key]) * flip
	record("Added", p)
	table.insert(jobs, function()
		p.Parent = scene.Slopes
	end)
end

-- Light only the fixed Edit scene. Do not bind a render step or alter the sky maps.
local function set(target: any, values: { [string]: any })
	local ref = record("Light", target)
	for k in values do
		ref:SetAttribute(k, target[k])
	end
	table.insert(jobs, function()
		for k, v in values do
			target[k] = v
		end
	end)
end
set(light, {
	ClockTime = 16.84,
	GeographicLatitude = 31,
	Brightness = 3.13,
	ColorShift_Top = rgb(120, 68, 29),
	ColorShift_Bottom = rgb(7, 11, 18),
	Ambient = rgb(103, 99, 110),
	OutdoorAmbient = rgb(146, 162, 190),
	ExposureCompensation = 0.016,
	ShadowSoftness = 0.51,
	EnvironmentDiffuseScale = 0.48,
	EnvironmentSpecularScale = 0.67,
})
set(light.Atmosphere, {
	Density = 0.353,
	Haze = 1.915,
	Offset = 0.017,
	StartDistance = 78,
	Glare = 0.56,
	Color = rgb(255, 230, 212),
	Decay = rgb(251, 218, 192),
})
set(light.WinterColor, { Saturation = -0.11, Contrast = 0.055, TintColor = rgb(255, 248, 241) })
set(light.Bloom, { Intensity = 0.096, Size = 24, Threshold = 1.77 })
set(light.SunRays, { Intensity = 0.033, Spread = 0.77 })
archive.Parent = storage
for _, f in jobs do
	f()
end
scene:SetAttribute("AlpineRevision", 1)
history:SetWaypoint("Winter Harbor - Alpine village, forest and light")
return { trees = trees, detailed = detail, groves = stands + 4, rocks = 15, buildings = buildings, slopes = 2 }
