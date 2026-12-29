--!strict
-- House Edit after SpringThaw. Only the authored set and the recorded properties change.
local REMOVE = false
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsEdit() and game.PlaceId == 77433112786408, "House Edit only")
local history = game:GetService("ChangeHistoryService") :: any
local storage = game:GetService("ServerStorage")
local archiveName = "_LamplightRollback"
local saved = storage:FindFirstChild(archiveName)
local live = workspace:FindFirstChild("Lamplight")
assert((not saved and not live) or (saved and live), "Check Lamplight archive")

local function restore(archive: Instance, scene: Instance, partial: boolean)
	local changes = archive:GetChildren()
	if not partial then
		assert(
			#changes == archive:GetAttribute("Count") and #scene:GetDescendants() == archive:GetAttribute("Size"),
			"Check Lamplight records"
		)
		for _, ref in changes do
			assert(
				ref:IsA("ObjectValue") and ref.Value and ref:GetAttribute("Old") ~= nil,
				"Missing Lamplight reference"
			)
			local target: any = ref.Value
			local key = ref:GetAttribute("Key")
			local current, expected = target[key], ref:GetAttribute("Installed")
			assert(
				expected ~= nil
					and (
						current == expected
						or (typeof(current) == "number" and math.abs(current - expected) < 0.0001)
						or (typeof(current) == "Color3" and current:ToHex() == expected:ToHex())
					),
				"Changed " .. target.Name .. "." .. key
			)
		end
	end
	for _, value in changes do
		local ref: any = value
		ref.Value[ref:GetAttribute("Key")] = ref:GetAttribute("Old")
	end
	scene:Destroy()
	archive:Destroy()
end
if REMOVE then
	if not saved or not live then
		return "Already removed"
	end
	assert(not storage:FindFirstChild("_WindowsRollback"), "Remove the window refit first")
	assert(not workspace:FindFirstChild("Skate"), "Remove Skate first")
	restore(saved, live, false)
	history:SetWaypoint("Restore SpringThaw facade")
	return "Restored SpringThaw"
end
if saved then
	return "Already installed"
end
assert(workspace:FindFirstChild("SpringThaw") and storage:FindFirstChild("_ThawRollback"), "Install SpringThaw first")

local V, C, RGB = Vector3.new, CFrame.new, Color3.fromRGB
local home = workspace.Homestead
local house = home.CedarHouse
local shop = workspace.ToolShop
local casements = assert(house.Casements:FindFirstChildOfClass("SurfaceAppearance"))
local workshopGlass = assert(home.Workshop.WorkshopGlass:FindFirstChildOfClass("SurfaceAppearance"))
local cedar = casements.ColorMap
assert(cedar == "rbxassetid://122924009476628", "Check Cedar interior atlas")
local function bathPart(pos: Vector3): BasePart
	for _, part in workspace.AlpineEstate.Bathhouse:GetChildren() do
		if part.Name == "warm" and part:IsA("BasePart") and (part.Position - pos).Magnitude < 0.02 then
			return part
		end
	end
	error("Check sauna lights")
end
local saunaGlass = bathPart(V(-40.35, 6.28, -128.88))
local bathLamp = bathPart(V(-38.55, 6.63, -128.63))
local day = shop.Structure.DayWorkshop
local scene = Instance.new("Folder")
scene.Name = "Lamplight"
local function group(name: string)
	local g = Instance.new("Model")
	g.Name = name
	g.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	g.Parent = scene
	return g
end
local front, shopfront, bath = group("Porch"), group("Workshop"), group("Sauna")
local function piece(parent: Instance, key: string, pos: Vector3, size: Vector3, color: Color3, material: Enum.Material)
	local p = Instance.new("Part")
	p.Name = key
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Material = material
	p.Color = color
	p.Size = size
	p.CFrame = C(pos)
	p.Parent = parent
	return p
end

-- Use the existing six-column Cedar atlas. Crop by fraction so a smaller
-- downloaded mip still has the same framing, with 10 px of bleed excluded.
local function room(
	parent: Instance,
	name: string,
	pos: Vector3,
	width: number,
	height: number,
	col: number,
	row: number,
	tint: Color3,
	gain: number
)
	local plane = piece(parent, name, pos, V(width, height, 0.018), tint, Enum.Material.SmoothPlastic)
	plane.Transparency = 1
	local window = Instance.new("SurfaceGui")
	window.Name = "Interior"
	window.Face = Enum.NormalId.Back
	window.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	window.CanvasSize = Vector2.new(256, 256)
	window.ClipsDescendants = true
	window.LightInfluence = 0
	window.Brightness = gain
	window.MaxDistance = 180
	window.Active = false
	window.Parent = plane
	local art = Instance.new("ImageLabel")
	art.Name = "Cedar"
	art.Image = cedar
	art.ImageColor3 = tint
	art.BackgroundTransparency = 1
	art.Size = UDim2.fromScale(1536 / 236, 1536 / 236)
	art.Position = UDim2.fromScale(-(col * 256 + 10) / 236, -(row * 256 + 10) / 236)
	art.Parent = window
	local sky = Instance.new("Frame")
	sky.Name = "Skylight"
	sky.Size = UDim2.fromScale(1, 1)
	sky.BorderSizePixel = 0
	sky.Active = false
	sky.BackgroundColor3 = Color3.new(1, 1, 1)
	sky.ZIndex = 2
	sky.Parent = window
	local shade = Instance.new("UIGradient")
	shade.Rotation = 90
	shade.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, RGB(27, 34, 44)),
		ColorSequenceKeypoint.new(0.33, RGB(162, 196, 222)),
		ColorSequenceKeypoint.new(0.82, RGB(84, 107, 127)),
		ColorSequenceKeypoint.new(1, RGB(42, 32, 31)),
	})
	shade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.39),
		NumberSequenceKeypoint.new(0.13, 0.72),
		NumberSequenceKeypoint.new(0.5, 0.91),
		NumberSequenceKeypoint.new(0.84, 0.98),
		NumberSequenceKeypoint.new(1, 0.53),
	})
	shade.Parent = sky
	return plane
end
-- The upper transoms remain live. Fit below their sill and behind the existing sash bars.
room(front, "Library", V(-18, 14.405, -49.351), 4.96, 3.597, 2, 0, RGB(221, 235, 246), 1.04)
room(front, "Curtain", V(-8, 14.405, -49.351), 4.96, 3.597, 4, 0, RGB(255, 237, 210), 1.72)
room(front, "Landing", V(0, 15.49, -51.751), 4.16, 2.97, 3, 0, RGB(230, 236, 245), 1.09)
room(front, "Balcony", V(13, 14.405, -49.351), 6.36, 3.597, 4, 1, RGB(221, 233, 246), 1.06)
local pane = room(bath, "ReadingLamp", V(-40.35, 6.28, -128.804), 2.35, 2.37, 5, 1, RGB(255, 229, 195), 1.62)

-- Braced header, hanging fixture and a wool mat inset from the top step.
local oak = RGB(83, 55, 43)
local iron = RGB(43, 49, 53)
local brass = RGB(175, 124, 66)
local wood = Enum.Material.Wood
local metal = Enum.Material.Metal
local header = piece(front, "Header", V(0, 9.98, -48.54), V(8.28, 0.28, 0.46), oak, wood)
header.CastShadow = true
for _, s in { -1, 1 } do
	local joist = piece(front, "Rafter", V(s * 3.94, 10.03, -48.65), V(0.45, 0.43, 6.38), RGB(105, 70, 52), wood)
	joist.CastShadow = true
	piece(front, "IronTie", V(s * 3.94, 9.805, -48.54), V(0.464, 0.043, 0.626), iron, metal)
	piece(front, "Kickplate", V(s * 1.267, 2.698, -51.258), V(2.13, 0.247, 0.051), RGB(144, 94, 49), metal)
end
local function drum(name: string, y: number, d: number, h: number, color: Color3, m: Enum.Material)
	local ring = piece(front, name, V(0, y, -48.54), V(h, d, d), color, m)
	ring.Shape = Enum.PartType.Cylinder
	ring.CFrame *= CFrame.Angles(0, 0, math.pi / 2)
	return ring
end
drum("Mount", 9.785, 0.51, 0.136, iron, metal)
drum("Drop", 9.505, 0.102, 0.49, brass, metal)
drum("Hood", 9.23, 0.825, 0.14, iron, metal)
drum("BrassRim", 9.132, 1.09, 0.075, brass, metal)
local shade = drum("PrismaticGlass", 8.975, 0.681, 0.24, RGB(255, 190, 104), Enum.Material.Neon)
drum("ShadeRing", 8.84, 0.69, 0.041, iron, metal)
drum("Diffuser", 8.812, 0.575, 0.025, RGB(255, 213, 153), Enum.Material.Neon)
piece(front, "BootMat", V(0, 2.445, -49.59), V(4.84, 0.09, 2.33), RGB(36, 64, 61), Enum.Material.Fabric)
for _, s in { -1, 1 } do
	piece(
		front,
		"Binding",
		V(0, 2.498, -49.59 + 0.963 * s),
		V(4.77, 0.019, 0.092),
		RGB(183, 136, 75),
		Enum.Material.Fabric
	)
	piece(
		front,
		"InnerSeam",
		V(0, 2.498, -49.59 + 0.81 * s),
		V(4.77, 0.019, 0.037),
		RGB(169, 133, 89),
		Enum.Material.Fabric
	)
	piece(front, "BootRail", V(s * 2.428, 2.461, -49.59), V(0.047, 0.119, 2.34), iron, metal)
end
-- Preserve the raised face and both languages of the existing enamel sign.
for _, s in { -1, 1 } do
	piece(
		shopfront,
		"SignFillet",
		V(-19.5, 9.15 + 0.573 * s, -40.123),
		V(6.72, 0.039, 0.059),
		RGB(211, 169, 106),
		metal
	)
	local x = -19.5 + 3.315 * s
	piece(shopfront, "SignEnd", V(x, 9.15, -40.125), V(0.043, 1.145, 0.055), brass, metal)
	local lensX = -19.5 + 3.86 * s
	piece(shopfront, "LensBelt", V(lensX, 6.03, -40.47), V(0.62, 0.05, 0.584), iron, metal)
	piece(shopfront, "LensRim", V(lensX, 5.669, -40.47), V(0.625, 0.052, 0.589), brass, metal)
end
-- A brass hood and one practical light over each tool. Keep the price plates and prompts free.
local function spot(
	parent: BasePart,
	key: string,
	pos: Vector3,
	aim: Vector3,
	color: Color3,
	power: number,
	reach: number,
	angle: number
)
	local a = Instance.new("Attachment")
	a.Name = key
	a.CFrame = parent.CFrame:ToObjectSpace(CFrame.lookAt(pos, aim))
	a.Parent = parent
	local l = Instance.new("SpotLight")
	l.Name = key
	l.Face = Enum.NormalId.Front
	l.Range = reach
	l.Angle = angle
	l.Brightness = power
	l.Color = color
	l.Shadows = false
	l.Parent = a
end
for i, x in { -24.1, -19.5, -14.9 } do
	local hood = piece(shopfront, "Shade" .. i, V(x, 8.205, -50.19), V(3.85, 0.206, 0.145), iron, metal)
	piece(shopfront, "BrassLip", V(x, 8.127, -50.103), V(3.73, 0.046, 0.045), brass, metal)
	spot(hood, "Task", V(x, 7.989, -49.019), V(x, 4.93, -50.37), RGB(255, 219, 164), 3.65, 6.63, 79)
end
for _, s in { -1, 1 } do
	spot(
		header,
		if s < 0 then "LeftSconce" else "RightSconce",
		V(s * 3.9, 7.74, -50.75),
		V(s * 2.31, 4.1, -51.42),
		RGB(255, 190, 115),
		1.47,
		7.4,
		112
	)
end
spot(shade, "Step", V(0, 8.78, -48.54), V(0, 1.55, -44.025), RGB(255, 209, 134), 2.55, 12.45, 72)
-- Period hardware for the bathhouse door. Straps sit over the two horizontal oak rails.
for _, y in { 3.12, 6.97 } do
	piece(bath, "Hinge", V(-37.17, y, -128.467), V(1.03, 0.13, 0.13), iron, metal)
	piece(bath, "Pintle", V(-37.594, y, -128.423), V(0.128, 0.294, 0.149), iron, metal)
	piece(bath, "Pin", V(-36.847, y, -128.383), V(0.081, 0.081, 0.051), brass, metal)
end
piece(bath, "LampBase", V(-38.55, 6.231, -128.625), V(0.56, 0.076, 0.53), iron, metal)
piece(bath, "LampCap", V(-38.55, 7.024, -128.625), V(0.654, 0.109, 0.581), iron, metal)
piece(bath, "Fitting", V(-38.55, 6.632, -128.625), V(0.502, 0.045, 0.488), brass, metal)
spot(pane, "PorchLight", V(-38.55, 6.34, -128.13), V(-36.91, 1.93, -126.27), RGB(255, 189, 112), 3.35, 9.1, 101)

local archive = Instance.new("Folder")
archive.Name = archiveName
local function change(target: any, key: string, value: any)
	local ref = Instance.new("ObjectValue")
	ref.Name = target.Name .. "_" .. key
	ref.Value = target
	ref:SetAttribute("Key", key)
	ref:SetAttribute("Old", target[key])
	ref.Parent = archive
	target[key] = value
	ref:SetAttribute("Installed", target[key])
end
local ok, message = pcall(function()
	archive.Parent = storage
	change(casements, "EmissiveStrength", 0.13)
	change(workshopGlass, "EmissiveStrength", 0.068)
	change(workshopGlass, "Color", RGB(180, 195, 215))
	change(day.Day_LampLens, "Color", RGB(154, 122, 81))
	change(day.Day_Jade, "Color", RGB(44, 70, 78))
	change(shop.Shelves.Lamp.PointLight, "Brightness", 0.42)
	change(saunaGlass, "Color", RGB(89, 61, 42))
	change(saunaGlass.PointLight, "Brightness", 0.24)
	change(bathLamp, "Color", RGB(189, 116, 69))
	archive:SetAttribute("Count", #archive:GetChildren())
	archive:SetAttribute("Size", #scene:GetDescendants())
	scene.Parent = workspace
end)
if not ok then
	restore(archive, scene, true)
	error(tostring(message))
end
history:SetWaypoint("Set House Lamplight")
return "Lamplight installed"
