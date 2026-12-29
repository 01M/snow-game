--!strict
-- Run in Lobby Edit after Lakeside 3. Undo this layer before removing Lakeside.
local REMOVE = false
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsEdit() and game.PlaceId == 91608833946402, "Lobby Edit only")
local function child(parent: Instance, name: string): Instance
	return assert(parent:FindFirstChild(name), parent:GetFullName() .. "." .. name)
end
local function part(parent: Instance, name: string): BasePart
	local p = child(parent, name)
	assert(p:IsA("BasePart"), p:GetFullName())
	return p
end
local harbor = child(workspace, "WinterHarbor")
local walk = child(harbor, "Walkable")
local slopes = child(harbor, "Slopes")
local pads = child(child(workspace, "Blockout"), "QueuePads")
local storage = game:GetService("ServerStorage")
-- Plugin-only calls are absent from the game script definitions.
local history = game:GetService("ChangeHistoryService") :: ChangeHistoryService & {
	IsRecordingInProgress: (ChangeHistoryService) -> boolean,
	TryBeginRecording: (ChangeHistoryService, string) -> string?,
	FinishRecording: (ChangeHistoryService, string, Enum.FinishRecordingOperation) -> (),
}
-- Studio's assistant can already own the outer undo recording.
local function record(label: string): string?
	if history:IsRecordingInProgress() then
		return nil
	end
	return assert(history:TryBeginRecording(label), "Could not begin undo recording")
end
local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local layer = "HarborCollisions"
local backupName = "_HarborCollisionsRollback"
local existing = walk:FindFirstChild(layer)
local saved = storage:FindFirstChild(backupName)
assert(harbor:GetAttribute("LakesideRevision") == 3, "Expected Lakeside 3")
assert((saved ~= nil) == (existing ~= nil), "Check collision backup")

local garage = C(51, 0, -73) * A(0, math.rad(-19), 0)
local function remember(archive: Instance, p: BasePart)
	local entry = Instance.new("ObjectValue")
	entry.Name = p.Name
	entry.Value = p
	if p.Name ~= "Drift" then
		entry:SetAttribute("Size", p.Size)
		entry:SetAttribute("Pose", p.CFrame)
	end
	entry.Parent = archive
end

-- Resolve the exact background pieces before modifying a revision 1 scene.
local function original(parent: Instance, name: string, pos: Vector3, id: string?): BasePart
	local found: BasePart? = nil
	for _, p in parent:GetChildren() do
		if p.Name == name and p:IsA("BasePart") and (p.Position - pos).Magnitude < 0.05 then
			assert(not found and p.Anchored, "Changed workshop " .. name)
			if id then
				assert(p:IsA("MeshPart") and p.MeshId == "rbxassetid://" .. id, "Changed mesh " .. name)
			end
			found = p
		end
	end
	return assert(found, "Missing workshop " .. name)
end
local function clearWorkshop(group: Instance, archive: Instance)
	local terrace = original(slopes, "Terrace", V(87, 2.4, -90), "103312883157733")
	local rock = original(slopes, "Rock", V(65.366, 3.988, -66.493), "90480048965013")
	local hull = original(group, "Outcrop", rock.Position, "90480048965013")
	local drift = original(slopes, "Drift", V(45.582, -0.142, -57.936), "73640362276198")
	local lamp = original(child(harbor, "Square"), "Lamp", V(40, 4.654, -59), "127696825536310")
	local post = original(walk, "Post", V(40, 4.3, -59), nil)
	assert(post.CanCollide and post.Transparency == 1, "Lamp collision mismatch")
	assert(
		(terrace.Size - V(77, 22, 60)).Magnitude < 0.01 and math.abs(terrace.Orientation.Y + 153) < 0.01,
		"Inspect hillside"
	)
	assert(
		hull.CanCollide and hull.CFrame:FuzzyEq(rock.CFrame) and (hull.Size - rock.Size).Magnitude < 0.01,
		"Rock collision mismatch"
	)
	local snowRecord: ObjectValue? = nil
	for _, item in archive:GetChildren() do
		if item:IsA("ObjectValue") and item.Value == drift then
			snowRecord = item
		end
	end
	assert(snowRecord and drift.CanCollide and drift.CanQuery, "Missing threshold drift")
	remember(archive, terrace)
	remember(archive, rock)
	remember(archive, lamp)
	remember(archive, post)
	snowRecord:SetAttribute("Pose", drift.CFrame)
	-- Shorten the slope on the workshop side only. Its far edge supports the village.
	terrace.Size -= V(5.7, 0, 0)
	terrace.CFrame *= C(-2.85, 0, 0)
	rock.CFrame += garage.RightVector * 4.6
	hull.CFrame = rock.CFrame
	drift.CFrame = garage * C(11.1, drift.Position.Y, 18.6) * A(0, math.rad(161), 0)
	local shift = garage * V(-10.4, 0, 18.4) - V(40, 0, -59)
	lamp.CFrame += shift
	post.CFrame += shift
	archive:SetAttribute("Count", #archive:GetChildren())
	group:SetAttribute("Revision", 2)
end

-- Store references, not copies of the scene. Only restore properties touched here.
local function restore(archive: Instance, group: Instance)
	for _, item in archive:GetChildren() do
		local p = if item:IsA("ObjectValue") then item.Value else nil
		assert(p and p:IsA("BasePart") and p:IsDescendantOf(workspace) and p.Name == item.Name, "Missing original")
		if item.Name ~= "Drift" then
			assert(
				typeof(item:GetAttribute("Size")) == "Vector3" and typeof(item:GetAttribute("Pose")) == "CFrame",
				"Missing original dimensions"
			)
		end
	end
	for _, item in archive:GetChildren() do
		local p = (item :: ObjectValue).Value :: BasePart
		if item.Name == "Drift" then
			p.CanCollide = false
			p.CanQuery = false
			local pose = item:GetAttribute("Pose")
			if typeof(pose) == "CFrame" then
				p.CFrame = pose
			end
		else
			p.Size = item:GetAttribute("Size") :: Vector3
			p.CFrame = item:GetAttribute("Pose") :: CFrame
		end
	end
	group:Destroy()
	archive:Destroy()
end
if existing and saved then
	local revision = existing:GetAttribute("Revision")
	assert((revision == 1 or revision == 2) and saved:GetAttribute("Count") == #saved:GetChildren(), "Check revision")
	assert(saved:GetAttribute("Added") == #existing:GetChildren(), "Inspect manual edits to collision layer")
	if not REMOVE then
		if revision == 1 then
			local update = record("Clear workshop interior")
			local success, reason = pcall(clearWorkshop, existing, saved)
			if update then
				history:FinishRecording(
					update,
					if success then Enum.FinishRecordingOperation.Commit else Enum.FinishRecordingOperation.Cancel
				)
			end
			if not success then
				error(reason)
			end
			return "Updated workshop clearance"
		end
		return "Already installed"
	end
	local undo = record("Remove harbor collisions")
	restore(saved, existing)
	if undo then
		history:FinishRecording(undo, Enum.FinishRecordingOperation.Commit)
	end
	return "Restored Lakeside 3 collisions"
end
if REMOVE then
	return "Not installed"
end

local group = Instance.new("Folder")
group.Name = layer
group:SetAttribute("Revision", 1)
local archive = Instance.new("Folder")
archive.Name = backupName
local function fit(p: BasePart, cf: CFrame, size: Vector3)
	assert(p.Anchored and p.CanCollide and p.Transparency == 1, p:GetFullName())
	remember(archive, p)
	p.Size = size
	p.CFrame = cf
end
local function solid(name: string, cf: CFrame, size: Vector3)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanTouch = false
	p.Transparency = 1
	p.CastShadow = false
	p.Size = size
	p.CFrame = cf
	p.Parent = group
	return p
end

-- The original hull bridges the ice channel. Bake from the existing asset and
-- recess the collision surface so the eight original chute segments stay on top.
local bank = part(child(harbor, "Square"), "Bank")
assert(
	bank:IsA("MeshPart") and bank.MeshId == "rbxassetid://73406694997676" and not bank.CanCollide,
	"Check slide bank"
)
local snow = game:GetService("AssetService"):CreateMeshPartAsync(bank.MeshContent, {
	CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition,
})
assert(snow.CollisionFidelity == Enum.CollisionFidelity.PreciseConvexDecomposition, "Check snow collision fidelity")
snow.Name = "SlideBank"
snow.Material = Enum.Material.Snow
snow.Anchored = true
snow.CanTouch = false
snow.CanCollide = true
snow.Transparency = 1
snow.CastShadow = false
snow.Size = bank.Size
snow.CFrame = bank.CFrame - V(0, 0.22, 0)
snow.Parent = group
for _, side in { -1, 1 } do
	solid("GateFrame", C(-46.5, 25.35, 68 + side * 5.236), V(4.05, 10.3, 1.05))
end
solid("GateLintel", C(-46.5, 30.18, 68), V(4.05, 0.76, 10.5))

-- In the playable area only. The fir mesh includes a wide skirt of branches.
local treeCount = 0
local drifts = {}
for _, p in child(harbor, "Woods"):GetChildren() do
	if not p:IsA("MeshPart") then
		continue
	end
	if p.Name == "Pine" and math.abs(p.Position.X) < 55 and p.Position.Z > 26 and p.Position.Z < 65 then
		local x, z = math.round(p.Position.X), math.round(p.Position.Z)
		-- One fir is set back slightly to clear the lodge.
		if x == -34 then
			z = 56.2
		end
		local diameter = p.Size.X * 0.082
		local height = p.Size.Y * 0.64
		solid("FirTrunk", C(x, 6.1 + height / 2, z) * A(0, 0, math.pi / 2), V(height, diameter, diameter)).Shape =
			Enum.PartType.Cylinder
		treeCount += 1
	end
end
for _, p in slopes:GetChildren() do
	if not p:IsA("MeshPart") then
		continue
	end
	local v = p.Position
	if p.Name == "Drift" and math.abs(v.X) < 68 and v.Z > -70 and v.Z < 85 then
		assert(p.Anchored and not p.CanCollide and not p.CanQuery and not p.CanTouch, "Check drift flags")
		table.insert(drifts, p)
	end
end
assert(treeCount == 6 and #drifts == 44, "Inspect trees and snowbanks")

-- Door leaves follow the splayed panels, with their backs overlapping the jambs.
for _, side in { -1, 1 } do
	local hinge = garage * C(side * 8.92, 5.42, 14.5) * A(0, math.rad(-side * 19), 0)
	solid("GarageDoor", hinge * C(side * 4.2, 0, -1.3), V(8.5, 10.35, 3.4))
end
solid("GarageHeader", garage * C(0, 11.72, 14.05), V(17.6, 2.12, 0.96))
-- The ends of the two rock formations occupy the alleys either side of the workshop.
for _, target in { V(20.29, 4.53, -78.09), V(65.37, 3.99, -66.49) } do
	local found = false
	for _, p in slopes:GetChildren() do
		if p:IsA("MeshPart") and p.Name == "Rock" and (p.Position - target).Magnitude < 0.1 then
			local rock = p:Clone()
			rock:ClearAllChildren()
			rock:SetAttribute("TrimSource", nil)
			rock.Name = "Outcrop"
			rock.Transparency = 1
			rock.CastShadow = false
			rock.CanQuery = true
			rock.CanCollide = true
			rock.Parent = group
			found = true
		end
	end
	assert(found, "Workshop outcrop missing")
end

-- Follow the visible steps to the cottage. The street beyond its facade stays closed.
local runLength, rise = 18.72, 8.62
local pitch = math.atan(rise / runLength)
solid(
	"VillageSteps",
	C(-14, rise / 2, -78.06) * A(pitch, 0, 0) * C(0, -0.4, 0),
	V(10, 0.8, runLength / math.cos(pitch))
)
solid("UpperLanding", C(-14, 8.06, -93), V(10, 1, 11.4))
solid("Cottage", C(-14, 21, -97.2) * A(0, math.rad(11), 0), V(13, 52, 1))
solid("ChaletSide", C(-8.8, 21, -84), V(0.75, 52, 29.2))
solid("StepFoot", C(-17.5, -0.51, -66.5), V(3.1, 1, 5.1))

-- Pilings leave gaps for skating and jumping back onto either pier.
for _, pier in
	{
		{ pose = C(-63.6, 0.04, -22) * A(0, -math.pi / 2, 0), scale = 1 },
		{ pose = C(-47.5, -0.05, -65) * A(0, math.pi, 0), scale = 0.86 },
	}
do
	for _, side in { -1, 1 } do
		for _, offset in { 1.35, 8.2, 15.6, 21.9 } do
			local s = pier.scale
			local cf = pier.pose * C(V(side * 4.86, 0, offset) * s)
			local height = 2.55 + 1.92 * s
			solid("Bollard", cf * C(0, height / 2 - 2.55, 0) * A(0, 0, math.pi / 2), V(height, 0.8 * s, 0.8 * s)).Shape =
				Enum.PartType.Cylinder
		end
	end
end

local function install()
	for _, p in drifts do
		remember(archive, p)
		p.CanQuery = true
		p.CanCollide = true
	end
	fit(part(walk, "Quayside"), C(-19, 21, -80), V(0.65, 52, 34.6))
	fit(part(walk, "North"), C(27.5, 21, -82), V(73, 52, 1))
	local seats, chains, limits = 0, 0, 0
	for _, p in walk:GetChildren() do
		if not p:IsA("BasePart") then
			continue
		end
		if p.Name == "Limit" and p.Position.Z == -63 then
			fit(p, C(-25.5, 21, -63), V(13, 52, 1))
			limits += 1
		elseif p.Name == "Seat" then
			local floor = p.CFrame * C(0, -1.15, 0)
			fit(p, floor * C(0, 0.79, 0), V(7.5, 1.58, 2.2))
			solid("SeatBack", floor * C(0, 2.55, -1.14) * A(math.rad(-12), 0, 0), V(7.5, 2.11, 0.33))
			seats += 1
		elseif p.Name == "Chain" then
			-- Close the submerged face of the quay, keep the two pier mouths clear.
			fit(p, p.CFrame - V(0, 1.35, 0), p.Size + V(0, 2.7, 0))
			chains += 1
		end
	end
	assert(seats == 5 and chains == 8 and limits == 1, "Changed waterfront")
	for i = 1, 5 do
		local queue = child(pads, "Queue" .. i)
		local pad = part(queue, "Pad")
		local body = child(queue, "TruckCollision")
		local cf = pad.CFrame * C(0, -pad.Position.Y, 0)
		assert(pad:GetAttribute("QueueIndex") == i and pad.CanCollide and part(body, "Ramp").CanCollide, queue.Name)
		local rails = 0
		for _, p in body:GetChildren() do
			if p.Name == "Rail" then
				assert(p:IsA("BasePart") and math.abs(p.Size.Y - 4) < 0.01, "Check rail height")
				-- At the visible height (2.5) Humanoid auto-steps over the side
				-- and silently leaves the queue. Keep a small step-up margin.
				fit(p, p.CFrame - V(0, 0.35, 0), V(0.5, 3.3, 12.7))
				rails += 1
			end
		end
		assert(rails == 2, "Expected two bed rails")
		-- The roll and tool chest project into the bed in front of the sign.
		fit(part(body, "Headboard"), cf * C(0, 4.15, -5.52), V(11.7, 3.1, 2.02))
		solid("FleetPlate", cf * C(0, 12.42, -6.17), V(3.8, 2.32, 0.34))
	end
	clearWorkshop(group, archive)
	archive:SetAttribute("Added", #group:GetChildren())
	archive.Parent = storage
	group.Parent = walk
end

local recording = record("Fit harbor collisions")
local ok, err = pcall(install)
if not ok then
	restore(archive, group)
	if recording then
		history:FinishRecording(recording, Enum.FinishRecordingOperation.Cancel)
	end
	error(err)
end
if recording then
	history:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end
return ("Harbor collisions: %d added, %d adjusted"):format(#group:GetChildren(), #archive:GetChildren())
