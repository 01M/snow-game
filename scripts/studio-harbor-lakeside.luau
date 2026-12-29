--!strict
-- Run in Lobby Edit after High Valley. Set REMOVE to restore the previous shore.
local REMOVE = false
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsEdit() and game.PlaceId == 91608833946402, "Lobby Edit only")
local storage = game:GetService("ServerStorage")
local scene = workspace.WinterHarbor
if REMOVE then
	assert(not scene.Walkable:FindFirstChild("HarborCollisions"), "Remove harbor collisions before Lakeside")
end
local slopes, woods = scene.Slopes, scene.Woods
local square, water = scene.Square, scene.Waterfront
local rail = scene.MountainLine:GetAttribute("Rail")
local V, C = Vector3.new, CFrame.new
assert(typeof(rail) == "CFrame" and (rail.Position - V(-112, 35, -176)).Magnitude < 0.01, "Verify rail")
assert(scene:GetAttribute("Revision") == 6 and scene:GetAttribute("TrimRevision") == 1, "Check harbor")
assert(scene:GetAttribute("AlpineRevision") == 1 and scene:GetAttribute("SkyRevision") == 1, "Check alpine sky")
assert(scene:GetAttribute("ValleyRevision") == 1, "Install the high valley")
local archiveName = "_LakesideRollback"
local archive = storage:FindFirstChild(archiveName)
local lake = scene:FindFirstChild("Lakeside")
local train = scene.MountainLine.Train
local revision = scene:GetAttribute("LakesideRevision")
local installed = revision == 1 or revision == 2 or revision == 3
assert(if installed then lake and archive else revision == nil and not lake and not archive, "Check Lakeside state")

local function visual(part: Instance)
	assert(
		part:IsA("BasePart") and part.Anchored and not part.CanTouch and not part.CanCollide and not part.CanQuery,
		part:GetFullName()
	)
end

local function folder(name: string, parent: Instance?): Folder
	local item = Instance.new("Folder")
	item.Name = name
	item.Parent = parent
	return item
end

local function pbr(p: MeshPart)
	local skin = p:FindFirstChildOfClass("SurfaceAppearance")
	assert(
		skin and skin.ColorMap ~= "" and skin.NormalMap ~= "" and skin.MetalnessMap ~= "" and skin.RoughnessMap ~= "",
		p.Name
	)
end

local function original(parent: Instance, key: string, id: string)
	local root = if archive then assert(archive:FindFirstChild(parent.Name)) else parent
	local p = root:FindFirstChild(key)
	assert(p and p:IsA("MeshPart") and p.MeshId == "rbxassetid://" .. id, key)
	visual(p)
	return p
end
local plaza = original(square, "Piazza", "102507689497074")
local ice = original(water, "Inlet", "82952147020143")
assert(
	(plaza.Position - V(8, 2.925, 10)).Magnitude < 0.01 and (ice.Position - V(-154, -2.8, -130)).Magnitude < 0.01,
	"Check shore alignment"
)

-- A second run validates the installation. Never discard unknown objects or a
-- partial backup. Restore the exact former instances, including their children.
local counts: { [string]: number } = { Square = 5, Waterfront = 1, Slopes = 46 }
local function outcrop(x: number, z: number, width: number, height: number, yaw: number, stone: string)
	return {
		size = V(width, height, width * 0.76),
		pose = rail * C(x, -2.42 - rail.Position.Y, z) * CFrame.Angles(0, math.rad(yaw), 0),
		stone = stone,
	}
end
local rocks = {
	-- Along the two banks in rail coordinates. x, z, width, height, yaw, stone.
	outcrop(-49, 65, 6, 2.4, 48, "Gneiss"),
	outcrop(-54, 69, 11, 5.1, 62, "Slate"),
	outcrop(-47, 135, 12, 4.7, 30, "Gneiss"),
	outcrop(-46, 131, 5, 2, 68, "Scree"),
	outcrop(11, 86, 13, 6.4, 14, "Gneiss"),
	outcrop(8, 82, 8, 2.8, 118, "Slate"),
	outcrop(16, 80, 11, 5.2, 68, "Scree"),
	outcrop(16, 88, 17, 8, 82, "Slate"),
	outcrop(5, 81, 4, 1.8, 65, "Gneiss"),
	outcrop(-33, 5, 11, 4, 36, "Slate"),
	outcrop(-29, 8, 5.1, 2.1, 122, "Scree"),
	outcrop(-35, 11, 7, 3.8, 64, "Gneiss"),
	outcrop(43, -16, 12, 6, 56, "Gneiss"),
	outcrop(37, -20, 4, 2, 38, "Slate"),
	outcrop(-29, -72, 8, 4, 92, "Scree"),
	outcrop(-24, -76, 5, 2.1, 112, "Gneiss"),
	outcrop(19, -73, 8, 3, 155, "Slate"),
	outcrop(17, -80, 4, 2, 101, "Scree"),
	outcrop(-58, 47, 10, 5.2, 155, "Gneiss"),
	outcrop(-53, 45, 6, 2.3, 1, "Slate"),
	outcrop(-60, 54, 13, 6.6, 76, "Scree"),
	outcrop(46, 49, 12, 5.8, 111, "Slate"),
	outcrop(42, 52, 5, 2.6, 59, "Gneiss"),
	outcrop(42, 54, 7, 3.1, 34, "Scree"),
	outcrop(-45, 85, 11, 6, 73, "Slate"),
	outcrop(-39, 88, 5.7, 2.3, 132, "Scree"),
	outcrop(-43, 90, 8, 3.8, 22, "Gneiss"),
	outcrop(20, 97, 9.3, 4.7, 132, "Gneiss"),
	outcrop(16, 96, 4.2, 2, 153, "Slate"),
}
-- All poses use the track frame in blender/harbor/rail.py. The imported
-- mesh has a reversed local X axis. Stage both sides before changing the train.
local function trainEffects(engine: MeshPart, previous: { [string]: Attachment }?)
	local mount = engine:GetAttribute("Mount")
	assert(typeof(mount) == "CFrame", "Check train mount")
	local function socket(name: string, pose: CFrame)
		assert(not engine:FindFirstChild(name) or (previous and previous[name]), name)
		local anchor = Instance.new("Attachment")
		anchor.Name = name
		anchor:SetAttribute("LakesideSource", "Rail")
		anchor.CFrame = mount:Inverse() * pose
		return anchor
	end

	local effects = {}
	if not previous then
		-- One soft pool just ahead of the two lamps catches the arch and rails.
		local lamps = socket("HeadlightSpill", C(55.5, 3.8, 0))
		local light = Instance.new("PointLight")
		light.Name = "Reflection"
		light.Enabled = false
		light.Shadows = false
		light.Color = Color3.fromRGB(255, 205, 143)
		light.Range = 11.7
		light.Brightness = 2.1
		light.Parent = lamps
		table.insert(effects, lamps)
	end

	for suffix, side in { Left = -1, Right = 1 } do
		local pos = V(46.67, 0.78, side * 3.72)
		local anchor = socket("Bogie" .. suffix, CFrame.lookAlong(pos, V(-0.32, 1.32, side)))
		local powder = Instance.new("ParticleEmitter")
		powder.Name = "Powder"
		powder.Enabled = false
		powder.Texture = "rbxasset://textures/particles/smoke_main.dds"
		powder.EmissionDirection = Enum.NormalId.Front
		powder.Color = ColorSequence.new(Color3.fromRGB(216, 234, 250), Color3.fromRGB(250, 253, 255))
		powder.LightInfluence = 0.17
		powder.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.11, 0.26),
			NumberSequenceKeypoint.new(0.48, 0.47),
			NumberSequenceKeypoint.new(1, 1),
		})
		powder.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1.1),
			NumberSequenceKeypoint.new(0.32, 2.85, 0.43),
			NumberSequenceKeypoint.new(1, 4.1),
		})
		powder.Speed = NumberRange.new(6.2, 8.6)
		powder.Lifetime = NumberRange.new(0.48, 0.76)
		powder.SpreadAngle = Vector2.new(16, 12)
		powder.Rotation = NumberRange.new(0, 360)
		powder.RotSpeed = NumberRange.new(-65, 65)
		powder.Acceleration = V(0, -13, 0)
		powder.Drag = 0.68
		powder.Rate = 21

		-- The fastest grains clear the 2.4 stud railing, then fall past the deck.
		local grains = powder:Clone()
		grains.Name = "Grains"
		grains.Rate = 18
		grains.LightInfluence = 0.07
		grains.Size = NumberSequence.new(0.38, 0.16)
		grains.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.06),
			NumberSequenceKeypoint.new(0.63, 0.15),
			NumberSequenceKeypoint.new(1, 1),
		})
		grains.Speed = NumberRange.new(10.4, 12.2)
		grains.SpreadAngle = Vector2.new(14, 9)
		grains.Lifetime = NumberRange.new(0.85, 1.13)
		grains.Drag = 0.35
		grains.Acceleration = V(0, -20, 0)
		grains.Parent = anchor

		-- Counter-rotating wisps at the rear step of the last coach.
		local rearPos = V(-50.4, 0.82, side * 3.84)
		local rear = socket("Wake" .. suffix, CFrame.lookAlong(rearPos, V(-0.8, 0.92, side)))
		local wake = powder:Clone()
		wake.Rate = 5
		wake.Lifetime = NumberRange.new(0.72, 0.96)
		wake.LightInfluence = 0.18
		wake.Speed = NumberRange.new(6.2, 8)
		wake.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1.1),
			NumberSequenceKeypoint.new(0.4, 3.35, 0.6),
			NumberSequenceKeypoint.new(1, 4.85),
		})
		wake.Acceleration = V(0, -9, 0)
		wake.Drag = 0.78
		wake.RotSpeed = NumberRange.new(side * 118 - 34, side * 118 + 34)
		wake.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.18, 0.39),
			NumberSequenceKeypoint.new(0.55, 0.59),
			NumberSequenceKeypoint.new(1, 1),
		})
		wake.Parent = rear
		powder.Parent = anchor
		table.insert(effects, anchor)
		table.insert(effects, rear)
	end
	return effects
end

local function savePose(p: MeshPart, parent: Instance)
	local ref = Instance.new("ObjectValue")
	ref.Name = p.Name
	ref.Value = p
	ref:SetAttribute("Pose", p.CFrame)
	ref:SetAttribute("Size", p.Size)
	ref.Parent = parent
end

local function installDeparture(poses: Instance)
	-- The old hillside cut across the bore in front of its dark back wall.
	-- Keep the rock summit fixed and leave the clearance above the arch intact.
	local function findSlope(name: string, pos: Vector3): MeshPart
		for _, p in slopes:GetChildren() do
			if
				p.Name == name
				and p:IsA("MeshPart")
				and (rail:PointToObjectSpace(p.Position) - pos).Magnitude < 0.05
			then
				visual(p)
				return p
			end
		end
		error("West portal: check " .. name)
	end
	local bank = findSlope("Terrace", V(-145, -21.5, 0))
	local rock = findSlope("Rock", V(-146.86, 32.58, -0.42))
	local cap = findSlope("Drift", V(-125.02, 17.44, -2.02))
	local effects = trainEffects(train, nil)
	for _, p in { bank, rock, cap } do
		savePose(p, poses)
	end
	bank.CFrame += rail:VectorToWorldSpace(V(-4.6, 0, 0))
	rock.Size -= V(0, 6.6, 0)
	rock.CFrame += V(0, 3.3, 0)
	cap.CFrame += rail:VectorToWorldSpace(V(-2.8, 4.4, 0))
	for _, anchor in effects do
		anchor.Parent = train
	end
end
local parents: { [string]: Instance } = { Square = square, Waterfront = water, Slopes = slopes }
if archive and lake then
	local rig: { [string]: Attachment } = {}
	local function check(name: string, source: string, child: string, class: string, grains: boolean?)
		local anchor = train:FindFirstChild(name)
		assert(
			anchor
				and anchor:IsA("Attachment")
				and anchor:GetAttribute("LakesideSource") == source
				and #anchor:GetDescendants() == (if grains then 2 else 1)
				and (not grains or (anchor:FindFirstChild("Grains") and anchor.Grains:IsA("ParticleEmitter")))
				and anchor:FindFirstChild(child)
				and anchor[child]:IsA(class),
			"Check locomotive " .. name
		)
		rig[name] = anchor
	end
	if revision == 1 then
		check("Exhaust", "Plume", "Plume", "ParticleEmitter")
	else
		assert(not train:FindFirstChild("Exhaust"), "Unexpected locomotive exhaust")
		check("HeadlightSpill", "Rail", "Reflection", "PointLight")
		check("BogieLeft", "Rail", "Powder", "ParticleEmitter", revision == 3)
		check("BogieRight", "Rail", "Powder", "ParticleEmitter", revision == 3)
		if revision == 3 then
			check("WakeLeft", "Rail", "Powder", "ParticleEmitter")
			check("WakeRight", "Rail", "Powder", "ParticleEmitter")
		end
	end
	local restore = archive:FindFirstChild("Poses")
	local expectedPoses = if revision == 1 then 23 else 26
	assert(restore and #archive:GetChildren() == 4 and #restore:GetChildren() == expectedPoses, "Check saved positions")
	local replacements =
		{ square.Piazza, water.Inlet, assert(lake:FindFirstChild("Narrows")), assert(lake:FindFirstChild("Icefoot")) }
	for _, p in replacements do
		assert(p:IsA("MeshPart") and p:GetAttribute("LakesideSource") and #p:GetDescendants() == 1, p.Name)
		visual(p)
		pbr(p)
	end
	assert(#lake:GetChildren() == #rocks + 2, "Check new shoreline")
	for _, p in lake:GetChildren() do
		assert(p:IsA("MeshPart") and p:GetAttribute("LakesideSource") and #p:GetDescendants() == 1, p.Name)
		visual(p)
	end
	for name, n in counts do
		local group = archive:FindFirstChild(name)
		assert(group and #group:GetChildren() == n, name)
		for _, p in group:GetChildren() do
			visual(p)
		end
	end
	local saved: { [BasePart]: ObjectValue } = {}
	for _, ref in restore:GetChildren() do
		assert(
			ref:IsA("ObjectValue")
				and typeof(ref:GetAttribute("Pose")) == "CFrame"
				and typeof(ref:GetAttribute("Size")) == "Vector3",
			"Check pose"
		)
		local p = ref.Value
		assert(
			p and p:IsA("BasePart") and (p.Parent == slopes or p.Parent == woods) and not saved[p],
			"Missing shoreline prop"
		)
		visual(p)
		saved[p] = ref
	end
	if not REMOVE then
		if revision == 1 then
			installDeparture(restore)
			rig.Exhaust:Destroy()
		elseif revision == 2 then
			-- The west portal and lamp were already installed in revision 2.
			local effects = trainEffects(train, rig)
			rig.BogieLeft:Destroy()
			rig.BogieRight:Destroy()
			for _, anchor in effects do
				anchor.Parent = train
			end
		else
			return "Already installed"
		end
		scene:SetAttribute("LakesideRevision", 3)
		game:GetService("ChangeHistoryService"):SetWaypoint("Install viaduct train effects")
		return "Updated train effects"
	end
	for p, ref in saved do
		p.Size = ref:GetAttribute("Size")
		p.CFrame = ref:GetAttribute("Pose")
	end
	for _, anchor in rig do
		anchor:Destroy()
	end
	lake:Destroy()
	square.Piazza:Destroy()
	water.Inlet:Destroy()
	for name, parent in parents do
		for _, p in assert(archive:FindFirstChild(name)):GetChildren() do
			p.Parent = parent
		end
	end
	archive:Destroy()
	scene:SetAttribute("LakesideRevision", nil)
	game:GetService("ChangeHistoryService"):SetWaypoint("Restore previous winter harbor shore")
	return "Restored"
end
if REMOVE then
	return "Already restored"
end

-- Stage and validate everything before moving any live instance.
local backup = folder(archiveName, nil)
local poses = folder("Poses", backup)
local group = folder("Lakeside", nil)
local stash: { [BasePart]: Folder } = {}
local function collect(parent: Instance, accept: (BasePart) -> boolean)
	local target = folder(parent.Name, backup)
	local n = 0
	for _, p in parent:GetChildren() do
		if p:IsA("BasePart") and accept(p) then
			visual(p)
			stash[p] = target
			n += 1
		end
	end
	assert(n == counts[parent.Name], parent.Name .. " selected " .. n)
end
-- Frost on Lane stays. The other four overlays cover the old yard, ramp, market and ice.
collect(square, function(p)
	return p == plaza or (p.Name == "Frost" and p.Size.X > 140)
end)
collect(water, function(p)
	return p == ice
end)
local function bank(p: BasePart)
	if p.Name == "Drift" then
		return p.Position.Y < -0.5 and p.Position.Z > -100
	end
	if p.Name ~= "Fold" then
		return false
	end
	local v = rail:PointToObjectSpace(p.Position)
	return (math.abs(v.X) < 95 and v.Z < -35)
		or (math.abs(v.X - 96) < 3 and math.abs(v.Z) < 27)
		or (math.abs(v.X + 84.8) < 0.2 and math.abs(v.Z - 75) < 0.2)
		or (math.abs(v.X - 33.9) < 0.2 and math.abs(v.Z - 65.1) < 0.2)
end
collect(slopes, bank)

local flip = CFrame.Angles(0, math.pi, 0)
local function copy(packageName: string, key: string, pose: CFrame, size: Vector3): MeshPart
	local kit = storage:FindFirstChild(packageName)
	local src = kit and kit:FindFirstChild(key, true)
	assert(src and src:IsA("MeshPart") and src.Archivable and #src:GetChildren() == 1, key)
	assert((src.Size / 0.28 - size).Magnitude < 0.01, key)
	pbr(src)
	local p = src:Clone()
	p:SetAttribute("LakesideSource", key)
	-- Compressing the original albedo along the shore caused visible banding.
	if packageName == "SCS Lakeshore" then
		local skin = assert(p:FindFirstChildOfClass("SurfaceAppearance"))
		skin.ColorMap = "rbxassetid://109364537719148"
		local powder = game:GetService("MaterialService"):FindFirstChild("SCS Fresh Powder")
		assert(powder and powder:IsA("MaterialVariant") and powder.NormalMap ~= "", "Check powder grain")
		skin.NormalMap = powder.NormalMap
	end
	p.Color = Color3.new(1, 1, 1)
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.PivotOffset = CFrame.identity
	p.Size = size
	p.CFrame = pose
	return p
end
local tiles = copy("SCS Winter Promenade", "Promenade", plaza.CFrame, plaza.Size)
tiles.Name = "Piazza"
local sheet = copy("SCS Glacier Bay", "Glacier", ice.CFrame, ice.Size)
sheet.Name = "Inlet"
-- In world coordinates from Littoral.json. Only the two visual strips and
-- their rock clusters go into Lakeside. Ice, piers and queue colliders stay put.
copy("SCS Lakeshore", "Narrows", C(-104.544826, 13.490698, -148.732101) * flip, V(440.065339, 39.981396, 518.931234)).Parent =
	group
copy("SCS Lakeshore", "Icefoot", C(-87.5, -1.010132, -8.122199) * flip, V(133, 10.979737, 144.455602)).Parent = group

local moves: { [MeshPart]: { pose: CFrame, size: Vector3 } } = {}
local function move(p: MeshPart, pose: CFrame, size: Vector3)
	visual(p)
	savePose(p, poses)
	moves[p] = { pose = pose, size = size }
end
-- Spread the old solid tree curtain across the two slopes. Give the
-- downstream end of each stand enough root depth to follow the snow.
local groves: { [number]: { number } } = {
	-- Original x => rail x, rail z, root y, width, height, yaw relative to track.
	[9] = { -16, -138, -3, 81, 25, 11 },
	[-13] = { -49, -80, -3.3, 69, 26, 65 },
	[46] = { 44, -74, -2.8, 67, 26, -67 },
	[-77] = { -94, -62, 1.3, 80, 31, 34 },
	[79] = { 78, -56, 2, 63, 34, 35 },
	[-49] = { -63, -27, -3, 42, 24, 79 },
	[-63] = { -66, 58, -1.9, 45, 24, -65 },
}
for _, p in woods:GetChildren() do
	if p.Name ~= "Copse" or not p:IsA("MeshPart") then
		continue
	end
	local v = rail:PointToObjectSpace(p.Position)
	local g = groves[math.round(v.X)]
	if not g or v.Z >= -20 then
		continue
	end
	local pose = rail * C(g[1], g[3] - rail.Position.Y + g[5] * 0.5, g[2]) * flip * CFrame.Angles(0, math.rad(g[6]), 0)
	move(p, pose, V(g[4], g[5], g[5] * 0.74))
end
assert(#poses:GetChildren() == 7, "Check groves")
local stones: { [string]: MeshPart } = {}
for _, p in slopes:GetChildren() do
	if p.Name ~= "Rock" or not p:IsA("MeshPart") then
		continue
	end
	local key = p:GetAttribute("TrimSource")
	assert(typeof(key) == "string", p.Name)
	stones[key] = p
	local v = p.Position
	if v.X > -106 and v.X < -98 and v.Z > -64 and v.Z < 11 then
		local size = p.Size * V(0.9, 0.76, 0.94)
		move(p, p.CFrame + V(-0.4, -0.54, 0), size)
	end
end
assert(#poses:GetChildren() == 23, "Check west bank")
for _, entry in rocks do
	local key = entry.stone
	local p = stones[key]:Clone()
	visual(p)
	pbr(p)
	p.Name = "Outcrop"
	p:SetAttribute("TrimSource", nil)
	p:SetAttribute("LakesideSource", key)
	p.Size = entry.size
	p.CFrame = entry.pose
	p.Parent = group
end

assert(not train:FindFirstChild("Exhaust"), "Unexpected locomotive exhaust")
installDeparture(poses)
backup.Parent = storage
for p, target in stash do
	p.Parent = target
end
for p, t in moves do
	p.Size = t.size
	p.CFrame = t.pose
end
group.Parent = scene
tiles.Parent = square
sheet.Parent = water
scene:SetAttribute("LakesideRevision", 3)
game:GetService("ChangeHistoryService"):SetWaypoint("Winter harbor lakeside")
return "Installed"
