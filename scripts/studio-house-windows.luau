--!strict
-- House Edit after Lamplight. Keep both linked source packages in ServerStorage.
local REMOVE = false
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsEdit() and game.PlaceId == 77433112786408, "House Edit only")
local storage = game:GetService("ServerStorage")
local history = game:GetService("ChangeHistoryService") :: any
local home = workspace.Homestead
local lamps = workspace.Lamplight
local day = workspace.ToolShop.Structure.DayWorkshop
local archiveName = "_WindowsRollback"
local saved = storage:FindFirstChild(archiveName)
local revision = lamps:GetAttribute("WindowRevision")
assert((not saved and revision == nil) or (saved and revision == 1), "Check window archive")

local function restore(archive: Instance, partial: boolean)
	local entries = archive:GetChildren()
	if not partial then
		assert(#entries == 16, "Incomplete window archive")
		local seen: { [string]: boolean } = {}
		for _, record in entries do
			local old = record:FindFirstChild(record.Name)
			assert(record:IsA("ObjectValue") and record.Value and old and old:IsA("BasePart"), record.Name)
			assert(
				not seen[record.Name] and #old:GetDescendants() == record:GetAttribute("OriginalChildren"),
				"Check archived " .. record.Name
			)
			seen[record.Name] = true
			local visible = record.Value:FindFirstChild(record.Name)
			if record.Name == "WorkshopGlass" then
				assert(not visible and #record:GetChildren() == 1, "Unexpected workshop mural")
			else
				local new = record:FindFirstChild("Installed")
				assert(
					new and new:IsA("ObjectValue") and new.Value == visible and visible and visible:IsA("MeshPart"),
					record.Name
				)
				assert(
					#record:GetChildren() == 2
						and visible.CFrame:FuzzyEq(record:GetAttribute("Frame"), 0.0002)
						and (visible.Size - record:GetAttribute("Size")).Magnitude < 0.0002,
					"Inspect placement " .. record.Name
				)
				assert(
					visible.MeshId == record:GetAttribute("Mesh")
						and #visible:GetDescendants() == record:GetAttribute("Children"),
					"Inspect " .. record.Name
				)
			end
		end
	end
	for _, record in entries do
		local item = record :: ObjectValue
		local installed = item:FindFirstChild("Installed")
		if installed and installed:IsA("ObjectValue") and installed.Value then
			installed.Value:Destroy()
		end
		local old = item:FindFirstChild(item.Name)
		if old then
			old.Parent = item.Value
		end
	end
	lamps:SetAttribute("WindowRevision", nil)
	archive:Destroy()
end

if REMOVE then
	if not saved then
		return "Already removed"
	end
	restore(saved, false)
	history:SetWaypoint("Restore House before window refit")
	return "Restored Lamplight windows"
end
if saved then
	return "Already installed"
end

local V, RGB = Vector3.new, Color3.fromRGB
local lights = storage["SCS Cedar Window Light"]
local shop = storage["SCS Open Workshop"]
local cedar = assert(home.CedarHouse.Casements:FindFirstChildOfClass("SurfaceAppearance"))
assert(
	cedar.ColorMap == "rbxassetid://122924009476628" and cedar.EmissiveMaskContent.Uri == "rbxassetid://83764242186719",
	"Check Cedar atlas"
)

-- Bounds centres in House studs from WindowLights.json and Workshop.json.
local parts = {
	Casements = { V(13.5, 10.9045, -65.8), V(78.54, 14.849, 33.94) },
	Library = { V(-18, 14.4055, -49.385), V(4.99, 3.611, 0.096) },
	Curtain = { V(-8, 14.4055, -49.385), V(4.99, 3.611, 0.096) },
	Landing = { V(0, 15.4915, -51.785), V(4.19, 2.983, 0.096) },
	Balcony = { V(13, 14.4055, -49.385), V(6.39, 3.611, 0.096) },
	ReadingLamp = { V(-40.35, 6.28, -128.764), V(2.36, 2.38, 0.096) },
	Day_BlueFold = { V(-19.5, 6.76296, -45.74453), V(15.118, 11.40592, 11.15706) },
	Day_BlueSheet = { V(-19.5, 6.801, -45.835), V(14.97, 11.482, 11.19) },
	Day_Cream = { V(-19.48975, 5.8175, -46.36325), V(15.4865, 3.585, 10.2735) },
	Day_Drift = { V(-19.5, 8.541765, -46.27469), V(16.83, 9.35007, 13.35744) },
	Day_Glass = { V(-19.0095, 5.41, -45.307), V(13.951, 2.43, 7.586) },
	Day_Honey = { V(-19.5, 6.77991, -45.96058), V(16.702, 11.48582, 12.53016) },
	Day_Pine = { V(-19.5, 6.7585, -45.8945), V(15.39, 11.517, 11.211) },
	Day_Timber = { V(-19.5, 6.92116, -46.2465), V(16.72, 11.85232, 12.993) },
	WorkshopTrim = { V(-19.38832, 7.77125, -44.50025), V(15.70864, 10.2235, 9.9285) },
}
local rooms = {
	Library = { RGB(70, 112, 164), 0 },
	Curtain = { RGB(255, 235, 214), 0.82 },
	Landing = { RGB(85, 125, 166), 0 },
	Balcony = { RGB(81, 123, 169), 0 },
	ReadingLamp = { RGB(244, 215, 181), 0.44 },
}
local jobs: { { old: BasePart, new: MeshPart? } } = {}
local function swap(old: BasePart, new: MeshPart?)
	assert(not old.CanCollide and not old:FindFirstChildWhichIsA("ProximityPrompt", true), old.Name)
	table.insert(jobs, { old = old, new = new })
end

-- Keep collision, lamp sockets and the pegboard in place. Only the render shell changes.
for name, spec in parts do
	local room = rooms[name]
	local source = if room or name == "Casements" then lights else shop
	local imported = source:FindFirstChild(name, true)
	assert(imported and imported:IsA("MeshPart") and imported.MeshId ~= "", name)
	assert((imported.Size - spec[2] * 0.28).Magnitude < 0.012, "Check import scale " .. name)
	local parent = if room
		then (if name == "ReadingLamp" then lamps.Sauna else lamps.Porch)
		elseif name == "Casements" then home.CedarHouse
		elseif name == "WorkshopTrim" then home.Workshop
		else day
	local old = parent:FindFirstChild(name)
	assert(old and old:IsA("BasePart"), "Missing " .. name)
	local part: MeshPart
	if room then
		assert(old:FindFirstChildOfClass("SurfaceGui"), "Unexpected existing room " .. name)
		part = Instance.new("MeshPart")
		part.Name = name
		local material = cedar:Clone()
		material.Color = room[1] :: Color3
		material.EmissiveStrength = room[2] :: number
		material.Parent = part
		part.Color = RGB(255, 255, 255)
		part.CastShadow = false
	else
		assert(old:IsA("MeshPart"), name)
		part = old:Clone()
	end
	part:ApplyMesh(imported)
	part.Size = spec[2]
	part.CFrame = CFrame.new(spec[1]) * CFrame.Angles(0, math.pi, 0)
	part.PivotOffset = CFrame.identity
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	if name == "Day_Glass" then
		part.Material = Enum.Material.SmoothPlastic
		part.Color = RGB(162, 196, 211)
		part.Transparency = 0.81
		part.Reflectance = 0.075
		part.CastShadow = false
	elseif name == "ReadingLamp" then
		local light = old.PorchLight:Clone()
		light.CFrame = part.CFrame:ToObjectSpace(old.PorchLight.WorldCFrame)
		light.Parent = part
	end
	swap(old, part)
end
swap(home.Workshop.WorkshopGlass, nil)
assert(#jobs == 16)
local archive = Instance.new("Folder")
archive.Name = archiveName
local ok, err = pcall(function()
	archive.Parent = storage
	for _, job in jobs do
		local old, new = job.old, job.new
		local record = Instance.new("ObjectValue")
		record.Name = old.Name
		record.Value = old.Parent
		record:SetAttribute("OriginalChildren", #old:GetDescendants())
		record.Parent = archive
		old.Parent = record
		if new then
			local link = Instance.new("ObjectValue")
			link.Name = "Installed"
			link.Value = new
			link.Parent = record
			record:SetAttribute("Mesh", new.MeshId)
			record:SetAttribute("Frame", new.CFrame)
			record:SetAttribute("Size", new.Size)
			record:SetAttribute("Children", #new:GetDescendants())
			new.Parent = record.Value
		end
	end
	lamps:SetAttribute("WindowRevision", 1)
end)
if not ok then
	restore(archive, true)
	error(tostring(err))
end
history:SetWaypoint("Fit open workshop windows and five Cedar rooms")
return "Installed House windows"
