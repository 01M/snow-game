--!strict
-- Lobby Edit only. Set REMOVE to restore the previous slopes and zoom limit.
local REMOVE = false
local MAX_ZOOM = 22
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsEdit() and game.PlaceId == 91608833946402, "Lobby Edit only")
local scene = workspace.WinterHarbor
local slopes = scene.Slopes
local storage = game:GetService("ServerStorage")
local starter = game:GetService("StarterPlayer")
assert(scene:GetAttribute("Revision") == 6 and scene:GetAttribute("TrimRevision") == 1, "Check harbor trim")
assert(scene:GetAttribute("AlpineRevision") == 1 and scene:GetAttribute("SkyRevision") == 1, "Check village and sky")
local revision = scene:GetAttribute("ValleyRevision")
if REMOVE then
	assert(scene:GetAttribute("LakesideRevision") == nil, "Remove Lakeside first")
end
assert(revision == nil or revision == 1, "Unknown valley revision")
local installed = revision == 1
local archiveName = "_ValleyRollback"
local archive = storage:FindFirstChild(archiveName)
assert(if installed then archive and archive:IsA("Folder") else not archive, "Check valley backup")
assert(starter.CameraMinZoomDistance <= MAX_ZOOM, "Check minimum zoom")

-- Only the first row along the fence and behind the slide stops the
-- default camera. Move the rear row clear of the stairway and its rails.
local function edgeOffset(pos: Vector3): Vector3?
	local x, z = pos.X, pos.Z
	if z >= 83 and z < 86 and math.abs(x) < 64 then
		return Vector3.new(0, 0, 4)
	elseif z >= 26 and z < 83 and math.abs(x) >= 56 and math.abs(x) < 63 then
		local shift = if x < 0 then -4 elseif z < 70 then 2 else 0
		return Vector3.new(shift, 0, 0)
	elseif x > 63 and x < 72 and z >= -68 and z < 26 then
		return Vector3.zero
	end
	return nil
end
local border: { [MeshPart]: Vector3 } = {}
local count = 0
for _, p in scene.Woods:GetChildren() do
	if not p:IsA("MeshPart") or p.Name ~= "Pine" then
		continue
	end
	local home = p:GetAttribute("ValleyOrigin")
	assert(home == nil or (installed and typeof(home) == "Vector3"), "Check pine origin")
	local originPosition = home or p.Position
	local offset = edgeOffset(originPosition)
	if offset then
		assert(p.CanCollide == installed and p.CanQuery == installed and not p.CanTouch, "Check pine collision")
		if installed then
			assert(home and (p.Position - home - offset).Magnitude < 0.01, "Inspect moved pine")
		end
		border[p] = if installed then originPosition else originPosition + offset
		count += 1
	else
		assert(home == nil, "Unrecognized perimeter pine")
	end
end
assert(count == 24, "Check harbor tree layout")

local previous = {
	Moraine = "rbxassetid://82516114234259",
	Divide = "rbxassetid://84716678670373",
}
-- Per-mesh centers from HighValley.json, before the importer's .28 scale and half-turn.
local centers = {
	Foothill = Vector3.new(16.27343, 30.69119, -7.54367),
	Larches = Vector3.new(12.95426, 55.72142, -5.9477),
	Saddle = Vector3.new(-7.07602, 52.77043, -5.81494),
	Treeline = Vector3.new(-7.64084, 82.75305, -6.90083),
	Thicket = Vector3.new(-9.74525, 76.62669, -6.16376),
}
local originals: { MeshPart } = {}
for key, id in previous do
	local p = (archive or slopes):FindFirstChild(key)
	assert(p and p:IsA("MeshPart") and p.MeshId == id and p:GetAttribute("AlpineSource") == key, key)
	assert(not installed or not slopes:FindFirstChild(key), "Duplicate " .. key)
	table.insert(originals, p)
end
local copies: { MeshPart } = {}
local flip = CFrame.Angles(0, math.pi, 0)
local kit = storage:FindFirstChild("SCS High Valley")
local origin = Vector3.zero
if not installed and not REMOVE then
	local saddle = kit and kit:FindFirstChild("Saddle", true)
	assert(saddle and saddle:IsA("MeshPart") and math.abs(saddle.Size.X / 0.28 - 1205.926) < 0.02, "Scale")
	origin = saddle.Position - flip:VectorToWorldSpace(centers.Saddle) * 0.28
end
for key, center in centers do
	local part = slopes:FindFirstChild(key)
	local pose = CFrame.new(center) * flip
	if installed then
		assert(part and part:IsA("MeshPart") and part:GetAttribute("AlpineSource") == key, key)
		assert(part.CFrame:FuzzyEq(pose, 0.001) and #part:GetChildren() == 0, "Inspect modified " .. key)
		table.insert(copies, part)
	else
		assert(not part, "Name collision " .. key)
		if REMOVE then
			continue
		end
		local source = kit and kit:FindFirstChild(key, true)
		assert(source and source:IsA("MeshPart") and source.Archivable, key)
		assert(source.TextureID == "rbxassetid://107455003650613" and #source:GetChildren() == 0, key)
		local commonOrigin = source.Position - flip:VectorToWorldSpace(center) * 0.28
		assert((commonOrigin - origin).Magnitude < 0.02, key)
		local p = source:Clone()
		p:SetAttribute("AlpineSource", key)
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = false
		p.Color = Color3.new(1, 1, 1)
		p.Size = source.Size / 0.28
		p.PivotOffset = CFrame.identity
		p.CFrame = pose
		table.insert(copies, p)
	end
end

if archive then
	local originalMax = archive:GetAttribute("CameraMaxZoomDistance")
	assert(typeof(originalMax) == "number" and originalMax >= starter.CameraMinZoomDistance, "Check saved zoom")
	assert(starter.CameraMaxZoomDistance == MAX_ZOOM and #archive:GetChildren() == #originals, "Check valley changes")
	if not REMOVE then
		return "Already installed"
	end
	for _, p in copies do
		p:Destroy()
	end
	for _, p in originals do
		p.Parent = slopes
	end
	starter.CameraMaxZoomDistance = originalMax
	archive:Destroy()
else
	if REMOVE then
		return "Already restored"
	end
	local backup = Instance.new("Folder")
	backup.Name = archiveName
	backup:SetAttribute("CameraMaxZoomDistance", starter.CameraMaxZoomDistance)
	backup.Parent = storage
	for _, p in originals do
		p.Parent = backup
	end
	for _, p in copies do
		p.Parent = slopes
	end
	starter.CameraMaxZoomDistance = MAX_ZOOM
end
for p, position in border do
	p:SetAttribute("ValleyOrigin", if REMOVE then nil else p.Position)
	p.Position = position
	p.CanCollide = not REMOVE
	p.CanQuery = not REMOVE
end
scene:SetAttribute("ValleyRevision", if REMOVE then nil else 1)
game:GetService("ChangeHistoryService"):SetWaypoint(if REMOVE then "Restore harbor slopes" else "Install high valley")
return if REMOVE then "Restored" else "Installed"
