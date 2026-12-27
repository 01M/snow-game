--!strict
-- House Map only. Run once in Studio Edit, with undo = true to restore the previous courtyard.
local undo = false
local run = game:GetService("RunService")
assert(run:IsStudio() and not run:IsRunning() and game.PlaceId == 77433112786408, "House Map Edit only")
local storage = game:GetService("ServerStorage")
local key = "_BeforeCrewYard"
local archive = storage:FindFirstChild(key)
local blockout = workspace.Blockout
local stall = blockout.BackpackShop
local supplies = workspace.Thaw.Supplies
local counter = workspace.SnowYard.UpgradeShop
local path = blockout.Decor.FrontPath
local slab = stall.CollisionSlab
local original = workspace:FindFirstChild("PassShowcase")
local destination = CFrame.new(-26.6, 1.31, -25.5) * CFrame.Angles(0, math.pi / 2, 0)
assert(stall:IsA("Model") and supplies:IsA("Model") and counter:IsA("BasePart") and path:IsA("BasePart"))
assert(slab:IsA("BasePart") and slab:GetAttribute("SnowBlock") == true)
local objects: { PVInstance } = { stall, supplies, counter, path }
for _, part in counter:GetDescendants() do
	if part:IsA("BasePart") then
		table.insert(objects, part)
	end
end

if undo then
	assert(archive and not original and archive:FindFirstChild("PassShowcase"), "Expected archived yard")
	local records = archive:GetChildren()
	local pivots: { [PVInstance]: CFrame } = {}
	assert(#records == #objects + 1 and archive:GetAttribute("PathSize") and archive:GetAttribute("PathColor"))
	for _, item in records do
		if item:IsA("ObjectValue") then
			assert(item.Value and table.find(objects, item.Value) and item:GetAttribute("Pivot"), "Changed stall")
			pivots[item.Value :: PVInstance] = item:GetAttribute("Pivot") :: CFrame
		end
	end
	for _, object in objects do
		assert(pivots[object])
	end
	local savedContacts = archive:GetAttribute("YardSnowContacts")
	assert(typeof(savedContacts) == "string")
	workspace:SetAttribute("YardSnowContacts", savedContacts)
	path.Size = archive:GetAttribute("PathSize")
	path.Color = archive:GetAttribute("PathColor")
	-- Restore the anchor first. PivotTo also moves the meshes parented to it.
	for _, object in objects do
		object:PivotTo(pivots[object])
	end
	for _, item in records do
		if item:IsA("ObjectValue") then
			item:Destroy()
		end
	end
	archive.PassShowcase.Parent = workspace
	assert(#archive:GetChildren() == 0)
	archive:Destroy()
	return "Previous yard restored"
end

if archive then
	assert(
		archive:FindFirstChild("PassShowcase")
			and not original
			and (slab.Position - destination.Position).Magnitude < 0.05,
		"Inconsistent crew yard"
	)
	return "Crew yard already installed"
end
assert(original and original:IsA("Folder") and not original:FindFirstChildWhichIsA("LuaSourceContainer", true))
local displays = 0
for _, anchor in game:GetService("CollectionService"):GetTagged("ShopPass") do
	if anchor:IsDescendantOf(workspace) then
		assert(anchor:IsDescendantOf(original))
		displays += 1
	end
end
assert(displays == 4 and counter:FindFirstChildOfClass("ProximityPrompt"))
assert(
	(slab.Position - Vector3.new(-21.5, 1.31, -23)).Magnitude < 0.1 and (counter.Position - slab.Position).Magnitude < 5
)
assert((path.Size - Vector3.new(7, 1, 60)).Magnitude < 0.1 and math.abs(path.Position.Z) < 0.1)
local delta = destination * slab.CFrame:Inverse()
-- Снег приминается у предметов по сохранённой карте контактов, независимо от SnowBlock.
local http = game:GetService("HttpService")
local raw = workspace:GetAttribute("YardSnowContacts")
assert(typeof(raw) == "string")
local contacts = {}
local removed, moved = 0, 0
for _, contact in http:JSONDecode(raw) do
	local x, z, r = contact[1], contact[2], contact[3]
	if r == 3.35 and z <= -28 and z >= -40 and math.abs(x) < 12 then
		removed += 1
		continue
	end
	if r == 3.75 and x < -15 and z >= -24 and z < -18 then
		local at = delta * Vector3.new(x, 0, z)
		contact[1] = math.round(at.X * 100) / 100
		contact[2] = math.round(at.Z * 100) / 100
		moved += 1
	end
	table.insert(contacts, contact)
end
assert(removed == 4 and moved == 7, "Unexpected snow contacts")
local updated = http:JSONEncode(contacts)
local backup = Instance.new("Folder")
backup:SetAttribute("YardSnowContacts", raw)
backup.Name = key
backup:SetAttribute("PathSize", path.Size)
backup:SetAttribute("PathColor", path.Color)
for _, object in objects do
	local record = Instance.new("ObjectValue")
	record.Name = object.Name
	record.Value = object
	record:SetAttribute("Pivot", object:GetPivot())
	record.Parent = backup
end
backup.Parent = storage
original.Parent = backup
workspace:SetAttribute("YardSnowContacts", updated)
-- The plaque is a descendant of counter. Move its parent just once.
for _, object in { stall, supplies, counter } do
	object:PivotTo(delta * object:GetPivot())
end
path.Size += Vector3.new(0, 0, 13)
path.CFrame += Vector3.new(0, 0, -6.5)
path.Color = Color3.fromRGB(130, 100, 85)
return "Crew yard installed"
