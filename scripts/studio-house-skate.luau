--!strict
-- House Edit. The entire layer sits on top of Homestead. Keep the original pond for rollback.
local REMOVE = false
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsEdit() and game.PlaceId == 77433112786408, "House Edit only")
local history = game:GetService("ChangeHistoryService") :: any
local live = workspace:FindFirstChild("Skate")
if live then
	assert(
		live:GetAttribute("Revision") == 1 and live:GetAttribute("Size") == #live:GetDescendants(),
		"Check Skate edits"
	)
	if not REMOVE then
		return "Already installed"
	end
	live:Destroy()
	history:SetWaypoint("Restore Lamplight rink")
	return "Restored Lamplight"
elseif REMOVE then
	return "Already removed"
end
assert(workspace:FindFirstChild("Lamplight"), "Install Lamplight first")
local V, C, rgb = Vector3.new, CFrame.new, Color3.fromRGB
local pond = workspace.Homestead.Rink.PondGlass
assert(
	pond.MeshId == "rbxassetid://137492458604983" and math.abs(pond.Position.Y + pond.Size.Y / 2 - 1.117) < 0.001,
	"Check PondGlass"
)
local snow = workspace.ShovelChunkTemplates.SnowChunk2
assert(snow.MeshId == "rbxassetid://100195352168328" and #snow:GetChildren() == 0, "Check snow template")
local layer = Instance.new("Model")
layer.Name = "Skate"
layer.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
local function place(p: BasePart, name: string, cf: CFrame, size: Vector3, material: Enum.Material, color: Color3)
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = material
	p.Color = color
	p.Parent = layer
end
-- A thin wash keeps the original roughness and colour variations visible through the new ice.
local wash = pond:Clone()
wash:ClearAllChildren()
place(wash, "Wash", pond.CFrame + V(0, 0.011, 0), pond.Size, Enum.Material.Ice, rgb(110, 158, 169))
wash.Transparency = 0.44
wash.Reflectance = 0.05
wash:AddTag("SkateWash")
local function patch(name: string, x: number, y: number, z: number, w: number, h: number, d: number, angle: number)
	local p = snow:Clone()
	place(p, name, C(x, y, z) * CFrame.Angles(0, angle, 0), V(w, h, d), Enum.Material.Snow, rgb(233, 241, 248))
	p.MaterialVariant = "SCS Wind Powder"
	p.Transparency = 0
end
-- Cross-grain planks between the benches. Keep the right end clear of the two loose pucks.
local deck = Instance.new("Part")
place(deck, "Bearer", C(-0.67, 1.011, -98.26), V(6.2, 0.104, 6.18), Enum.Material.Wood, rgb(65, 56, 53))
local wood = { rgb(184, 153, 128), rgb(164, 138, 120), rgb(180, 147, 120), rgb(169, 144, 129), rgb(156, 130, 111) }
local widths = { 6.63, 6.45, 6.48, 6.49, 6.52, 6.46, 6.56, 6.47, 6.59 }
for i, width in widths do
	local z = -94.76 - i * 0.70
	local plank = Instance.new("Part")
	place(plank, "Tread", C(-0.67, 1.009, z), V(width, 0.2, 0.66), Enum.Material.Wood, wood[1 + (i * 3) % #wood])
	plank.MaterialVariant = "SCS Valley Pine"
	for _, side in { -1, 1 } do
		local pin = Instance.new("Part")
		pin.Shape = Enum.PartType.Cylinder
		place(
			pin,
			"Pin",
			C(-0.67 + side * 2.86, 1.1, z) * CFrame.Angles(0, 0, math.pi / 2),
			V(0.024, 0.083, 0.083),
			Enum.Material.Metal,
			rgb(72, 67, 61)
		)
	end
end
-- Drift remnants along the exposed ends. The centre must stay clear enough to spot lost items.
local random = Random.new(27012)
local function surface(x: number, z: number): number
	if x > 10 and z < -110 then
		return 1.128
	end
	if x >= -3.9 and x <= 2.56 and z >= -101.39 and z <= -95.13 then
		return 1.109
	end
	return if z >= -100 then 1.05 else 1
end
local function scatter(x: number, z: number, w: number, d: number, h: number)
	patch("Crust", x, surface(x, z), z, w, h * 1.38, d, random:NextNumber(-0.53, 0.48))
	for _ = 1, 3 do
		local k = random:NextNumber(0.093, 0.34)
		local xx, zz = x + w * random:NextNumber(-0.77, 0.77), z + d * random:NextNumber(-0.65, 0.65)
		patch("Chip", xx, surface(xx, zz), zz, w * k, h * k * 1.73, d * k, random:NextNumber(-1.4, 1.4))
	end
end
scatter(-3.68, -100.85, 1.35, 3.35, 0.3)
scatter(-4.02, -100.06, 2.04, 1.43, 0.27)
scatter(-3.82, -99.17, 0.92, 0.85, 0.12)
scatter(-3.87, -96.15, 0.92, 1.53, 0.128)
scatter(-6.55, -99.91, 3.79, 1.27, 0.215)
scatter(9.81, -99.88, 4.72, 1.22, 0.24)
scatter(7.67, -100.1, 1.44, 0.68, 0.13)
scatter(2.37, -101.47, 1.26, 2.52, 0.25)
scatter(2.25, -100.66, 1.19, 1.36, 0.19)
scatter(2.37, -97.6, 0.77, 1.49, 0.18)
-- Snow shaved off by skaters collects against the posts.
scatter(12.48, -118.16, 0.93, 1.29, 0.17)
scatter(12.25, -111.81, 1.07, 0.74, 0.14)

-- A cubic cut on the horizontal plane. The secondary axes set the width in the ice, even at low angles.
local function line(
	name: string,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	d: Vector3,
	w: number,
	ink: Color3,
	strength: number,
	steps: number
)
	local function tip(point: Vector3, delta: Vector3)
		local t = Instance.new("Attachment")
		t.Name = name
		local direction = delta.Unit
		t.CFrame = wash.CFrame:ToObjectSpace(CFrame.fromMatrix(point, direction, V(direction.Z, 0, -direction.X)))
		t.Parent = wash
		return t
	end
	local s = Instance.new("Beam")
	s.Name = name
	s.Attachment0 = tip(a, b - a)
	s.Attachment1 = tip(d, d - c)
	s.CurveSize0 = (b - a).Magnitude
	s.CurveSize1 = (d - c).Magnitude
	s.Segments = steps
	s.FaceCamera = false
	s.Width0 = w
	s.Width1 = w * 0.75
	s.LightInfluence = 0.74
	s.Color = ColorSequence.new(ink)
	local key = NumberSequenceKeypoint.new
	s.Transparency = NumberSequence.new({
		key(0, 1),
		key(0.22, 1 - strength * 0.8),
		key(0.58, 1 - strength),
		key(0.87, 1 - strength * 0.62),
		key(1, 1),
	})
	s.Parent = wash
	return s
end
local function diffuse(s: Beam)
	s.Texture = "rbxasset://textures/particles/smoke_main.dds"
	s.TextureMode = Enum.TextureMode.Stretch
	s.TextureLength = 1
end
local white = rgb(227, 244, 249)
local function pair(a: Vector3, b: Vector3, c: Vector3, d: Vector3)
	local offset = (b - a).Unit:Cross(Vector3.yAxis) * 0.112
	local finish = (d - c).Unit:Cross(Vector3.yAxis) * 0.112
	line("OutsideEdge", a, b, c, d, 0.046, white, 0.5, 34)
	line("InsideEdge", a + offset, b + offset, c + finish, d + finish, 0.031, white, 0.41, 34)
end
local function at(x: number, z: number)
	return V(x, 1.138, z)
end
pair(at(-3.9, -105), at(-10.5, -108.7), at(-13.4, -114.4), at(-10.3, -119.8))
pair(at(-12.7, -120.1), at(-8.8, -124.3), at(0.8, -122.9), at(6, -117.1))
-- Soft shoreline frost extends across the inner edge of the 136-station pond mesh.
local function shore(t: number)
	local j = 0.48 * math.sin(5 * t + 0.42) + 0.33 * math.cos(9 * t) + 0.19 * math.cos(19 * t) + 0.11 * math.cos(31 * t)
	return at(-4 + (19.68 + j) * math.cos(t), -115 + (10.38 + j) * math.sin(t))
end
for n = 1, 17 do
	local t = n * 2 * math.pi / 17
	local s = line(
		"Hoarfrost",
		shore(t - 0.39),
		shore(t - 0.135),
		shore(t + 0.135),
		shore(t + 0.39),
		6.1 + 1.4 * math.cos(7 * t),
		rgb(207, 227, 239),
		1,
		13
	)
	s.LightInfluence = 0.88
	diffuse(s)
end
-- Short stops fan out in front of the net, well away from the long gliding arcs.
for _ = 1, 13 do
	local start = at(random:NextNumber(6, 10.9), random:NextNumber(-117, -112))
	local step = V(random:NextNumber(0.66, 2.05), 0, random:NextNumber(-1.8, 1.55))
	local bend = V(0.33, 0, -0.12)
	line(
		"Brake",
		start,
		start + step * 0.38 + bend,
		start + step * 0.65 + bend,
		start + step,
		random:NextNumber(0.017, 0.052),
		white,
		random:NextNumber(0.15, 0.39),
		8
	)
end
-- Damp, interrupted heel and forefoot prints fade toward the steps.
for i = 1, 5 do
	local sign = if i % 2 == 0 then 1 else -1
	local cf = C(-1.32 + sign * 0.325 + 0.054 * i * i, 1.116, -100.87 + (i - 1) * 1.253)
		* CFrame.Angles(0, 0.072 * i + sign * 0.127, 0)
	local function mark(z: number, length: number, width: number, alpha: number)
		local a = cf * V(0, 0, z - length / 2)
		local b = cf * V(0, 0, z + length / 2)
		local s =
			line("Wet", a, a:Lerp(b, 0.33), a:Lerp(b, 0.66), b, width, rgb(40, 29, 28), alpha * (1 - i * 0.081), 7)
		s.Width1 = width * 0.97
		diffuse(s)
	end
	mark(-0.234, 0.49, 0.52, 0.77)
	mark(0.227, 0.65, 0.68, 0.87)
	-- Broad heel, three curved forefoot ribs and a short, rounded toe.
	local function rib(z: number, span: number, depth: number)
		local p = cf * V(-span / 2, 0, z)
		local q = cf * V(span / 2, 0, z + 0.012 * sign)
		local offset = cf.LookVector * 0.067
		local bar = line(
			"TreadMark",
			p,
			p:Lerp(q, 0.28) + offset,
			q:Lerp(p, 0.28) + offset,
			q,
			depth,
			rgb(51, 39, 35),
			0.36 * (1 - i * 0.103),
			8
		)
		bar.Width1 = depth * 0.91
	end
	rib(-0.22, 0.38, 0.176)
	rib(0.142, 0.41, 0.079)
	rib(0.239, 0.46, 0.075)
	rib(0.335, 0.422, 0.081)
	rib(0.412, 0.306, 0.073)
end
layer:SetAttribute("Revision", 1)
layer:SetAttribute("Size", #layer:GetDescendants())
layer.Parent = workspace
history:SetWaypoint("Install House Skate")
return "Skate installed"
