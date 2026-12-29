--!strict
-- House Edit after Snowline. Keep imported GLBs in ServerStorage with the names below.
local REMOVE = false
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsEdit() and game.PlaceId == 77433112786408, "House Edit only")
local history = game:GetService("ChangeHistoryService") :: any
local storage = game:GetService("ServerStorage")
local light = game:GetService("Lighting")
local h = workspace.Homestead
local name = "_ThawRollback"
local saved = storage:FindFirstChild(name)
local live = workspace:FindFirstChild("SpringThaw")
local surface = workspace:GetAttribute("ThawSurfaceY")
local height = 1.017
assert(h:GetAttribute("SnowlineRevision") == 1, "Install Snowline before SpringThaw")
assert((not saved and not live and surface == nil) or (saved and live and surface == height), "Check thaw state")

local function restore(archive: Instance, layer: Instance, partial: boolean)
	local changes = archive:GetChildren()
	if not partial then
		assert(
			#changes == archive:GetAttribute("Count") and #layer:GetDescendants() == archive:GetAttribute("SceneSize"),
			"Check thaw records"
		)
		for _, ref in changes do
			assert(ref:IsA("ObjectValue") and ref.Value and ref:GetAttribute("Old") ~= nil, "Missing thaw reference")
			local target: any = ref.Value
			local key = ref:GetAttribute("Property")
			local current, expected = target[key], ref:GetAttribute("Installed")
			assert(
				current == expected or (typeof(current) == "number" and math.abs(current - expected) < 0.0001),
				"Changed " .. target.Name .. "." .. key
			)
		end
	end
	for _, value in changes do
		local ref: any = value
		ref.Value[ref:GetAttribute("Property")] = ref:GetAttribute("Old")
	end
	workspace:SetAttribute("ThawSurfaceY", nil)
	layer:Destroy()
	archive:Destroy()
end
if REMOVE then
	assert(
		not workspace:FindFirstChild("Lamplight") and not storage:FindFirstChild("_LamplightRollback"),
		"Remove Lamplight first"
	)
	if not saved or not live then
		return "Already removed"
	end
	restore(saved, live, false)
	history:SetWaypoint("Restore Snowline ground and light")
	return "Restored Snowline"
end
if saved then
	return "Already installed"
end

local ground = Instance.new("Model")
ground.Name = "SpringThaw"
ground.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
local V = Vector3.new
local function kit(label: string, specs: { [string]: { Vector3 } })
	local source = assert(storage:FindFirstChild(label), "Missing " .. label)
	for key, dims in specs do
		local raw = source:FindFirstChild(key, true)
		assert(raw and raw:IsA("MeshPart") and (raw.Size - dims[2] * 0.28).Magnitude < 0.01, "Inspect " .. key)
		local p = raw:Clone()
		local s = p:FindFirstChildOfClass("SurfaceAppearance")
		assert(
			s and s.ColorMap ~= "" and s.NormalMap ~= "" and s.RoughnessMap ~= "" and #p:GetChildren() == 1,
			"Check " .. key .. " finish"
		)
		p.PivotOffset = CFrame.identity
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = key == "CourtFlags" or key == "WestFlags" or key == "DrainCollars"
		if not p.CastShadow then
			s.Color = Color3.fromRGB(255, 248, 233)
		end
		p.Color = Color3.new(1, 1, 1)
		p.Size = dims[2]
		p.CFrame = CFrame.new(dims[1]) * CFrame.Angles(0, math.pi, 0)
		p.Parent = ground
	end
end
kit("SCS Valais Flagstones", {
	CourtFlags = { V(-7.873171, 0.999509, -5.62581), V(24.804349, 0.215018, 73.713045) },
	WestFlags = { V(-17.582669, 1, -33.84029), V(65.871644, 0.216, 123.474009) },
	DrainCollars = { V(-17.617348, 1.001984, -7.60001), V(62.703806, 0.219969, 37.477524) },
})
kit("SCS First Thaw Meadow", {
	YardSoil = { V(0, 0.9975, -26), V(64, 0.161, 114) },
	SideSoil = { V(-46, 0.9975, -27), V(28, 0.161, 116) },
})
kit("SCS Courtyard Runoff", {
	Rills = { V(-14.899491, 0.9315, -18.314097), V(68.204435, 0.191, 90.510551) },
})

local paving = workspace.AlpineEstate.Paving
local old = { h.FirstThaw.YardThaw, h.FirstThaw.SideThaw, paving.PathGranite, paving.PathSandstone, paving.PathShale }
for i, center in { V(-14, 1.09, 8), V(11, 1.09, -12), V(-46, 1.09, -24) } do
	local drain = workspace.SnowYard.Manholes["Manhole" .. i]
	assert((drain.Lid.Position - center).Magnitude < 0.01 and drain.PrimaryPart == drain.Lid, "Check " .. drain.Name)
	table.insert(old, drain.WetRing)
end
for _, p in old do
	assert(p:IsA("BasePart") and not p.CanCollide and not p.CanQuery and p.Transparency == 0, "Inspect " .. p.Name)
end
local morning: { [string]: any } = {
	ClockTime = 8.15,
	GeographicLatitude = 71,
	Brightness = 3.74,
	ColorShift_Top = Color3.fromRGB(117, 74, 32),
	Ambient = Color3.fromRGB(69, 75, 91),
	OutdoorAmbient = Color3.fromRGB(102, 139, 198),
	ExposureCompensation = -0.116,
	ShadowSoftness = 0.23,
	EnvironmentDiffuseScale = 0.41,
	EnvironmentSpecularScale = 0.94,
}
local backup = Instance.new("Folder")
backup.Name = name
local function change(target: any, key: string, value: any)
	local ref = Instance.new("ObjectValue")
	ref.Name = target.Name .. "_" .. key
	ref.Value = target
	ref:SetAttribute("Property", key)
	ref:SetAttribute("Old", target[key])
	ref.Parent = backup
	target[key] = value
	ref:SetAttribute("Installed", target[key])
end
local ok, message = pcall(function()
	backup.Parent = storage
	for _, p in old do
		change(p, "Transparency", 1)
	end
	for k, v in morning do
		change(light, k, v)
	end
	backup:SetAttribute("Count", #backup:GetChildren())
	backup:SetAttribute("SceneSize", #ground:GetDescendants())
	ground.Parent = workspace
	workspace:SetAttribute("ThawSurfaceY", height)
end)
if not ok then
	restore(backup, ground, true)
	error(tostring(message))
end
history:SetWaypoint("Lay the courtyard and set winter light")
return "SpringThaw installed"
