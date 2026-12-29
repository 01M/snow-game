--!strict
-- Edit after Harbor / Homestead. Insert Model 115506531961292 into ServerStorage
-- in each place as "SCS Alpine Service". Also insert 112280896734856 in House
-- as "SCS Canvas Workshop". Keep both packages unchanged.
local undo = false
local lobby = game.PlaceId == 91608833946402
assert(game:GetService("RunService"):IsEdit() and (lobby or game.PlaceId == 77433112786408), "Unknown Edit place")
local storage = game:GetService("ServerStorage")
local history: any = game:GetService("ChangeHistoryService")
local saved = storage:FindFirstChild("_BeforeService")
local atlas = if lobby then "rbxassetid://99197699825543" else "rbxassetid://131691541221732"
local function path(root: Instance, key: string): Instance
	for _, name in key:split(".") do
		root = assert(root:FindFirstChild(name), root:GetFullName() .. "." .. name)
	end
	return root
end
local v = Vector3.new
local cf = CFrame.new
local facing = CFrame.Angles(0, math.pi / 2, 0)
local garden = {
	Erratics = { -33.5818, 121.5256, "81575529030534" },
	RockCaps = { -33.6947, 120.8874, "122210487481863" },
	Willow = { -34.1833, 120.1146, "111908400642083" },
	Rush = { -34.6616, 120.9440, "134234655999995" },
}
local square = if lobby then path(workspace, "WinterHarbor.Square") else nil
local spot = if square then path(square, "Lodge.DailySpot") else nil
local thaw = if not lobby then path(workspace, "Thaw") else nil
local bed = if not lobby then path(workspace, "AlpineEstate.Garden") else nil
if saved then
	assert(saved:GetAttribute("SourceId") == "115506531961292", "Check existing rollback")
	local live = if square then path(square, "CalendarPost") else path(assert(thaw), "Supplies")
	assert(live:GetAttribute("SourceId") == saved:GetAttribute("SourceId"), "Unrecognized assembly")
	if square then
		assert(
			path(live, "Pennant"):HasTag("DailyMarker") and not path(saved, "DailyMarker.Gift"):HasTag("DailyMarker")
		)
		assert(spot and not spot:FindFirstChild("DailyMarker"))
	else
		path(saved, "Supplies")
		local shop = path(live, "Saddlery")
		assert(shop:IsA("MeshPart") and shop.TextureID == atlas, "Check the canvas workshop")
		for name, spec in garden do
			local p = path(assert(bed), name)
			assert(p:IsA("MeshPart") and p.MeshId == "rbxassetid://" .. tostring(spec[3]))
			path(saved, name)
		end
	end
	if not undo then
		return "Service already installed"
	end
	history:SetWaypoint("Before restoring service")
	live:Destroy()
	if spot then
		local gui = path(saved, "DailyMarker")
		path(gui, "Gift"):AddTag("DailyMarker")
		gui.Parent = spot
	else
		for name in garden do
			path(assert(bed), name):Destroy()
			path(saved, name).Parent = bed
		end
		path(saved, "Supplies").Parent = thaw
	end
	saved:Destroy()
	history:SetWaypoint("Restore previous service")
	return "Restored"
end
assert(not undo, "No service installation to undo")
local source = path(storage, "SCS Alpine Service")
local function mesh(name: string, id: string, size: Vector3, pose: CFrame, textured: boolean): MeshPart
	local packageRoot = if name == "Saddlery" then path(storage, "SCS Canvas Workshop") else source
	local original = packageRoot:FindFirstChild(name, true)
	assert(original and original:IsA("MeshPart") and original.MeshId == "rbxassetid://" .. id, name)
	assert(original.TextureID == (if textured then atlas else "") and #original:GetChildren() == 0, name)
	local p = original:Clone()
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.Size, p.CFrame = size, pose * CFrame.Angles(0, math.pi, 0)
	p.Color = Color3.new(1, 1, 1)
	p.Material = Enum.Material.SmoothPlastic
	return p
end
local backup = Instance.new("Folder")
backup.Name = "_BeforeService"
backup:SetAttribute("SourceId", "115506531961292")
local assembly = Instance.new("Model")
assembly:SetAttribute("SourceId", "115506531961292")
assembly.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
if square and spot then
	assert(not square:FindFirstChild("CalendarPost") and path(spot, "DailyPrompt"):HasTag("DailyPrompt"))
	local gui = path(spot, "DailyMarker")
	local gift = path(gui, "Gift")
	assert(gui:IsA("BillboardGui") and gift:HasTag("DailyMarker"))
	assembly.Name = "CalendarPost"
	local base = cf(-31.9, 6.42, 50.98) * facing
	local box = mesh("Parcels", "90167178250629", v(2.818, 4.56, 1.98), base * cf(0, 2.28, 0), true)
	box.Parent = assembly
	local joint = base * cf(-1.12, 3.88, 1.02)
	local flag = mesh("Pennant", "110268174497383", v(0.95958, 1.95, 0.24226), joint * cf(0.36421, 0.975, 0), true)
	flag:AddTag("DailyMarker")
	flag.Parent = assembly
	history:SetWaypoint("Before calendar post")
	gift:RemoveTag("DailyMarker")
	gui.Parent = backup
	assembly.Parent = square
elseif bed and thaw then
	local old = path(thaw, "Supplies")
	assert(old:IsA("Model") and old:FindFirstChild("Ochre") and old:FindFirstChild("North"))
	for _, p in old:GetDescendants() do
		assert(not p:IsA("BasePart") or not p.CanCollide, p.Name)
	end
	path(workspace, "SnowYard.UpgradeShop.CounterPlaque")
	assembly.Name = "Supplies"
	local base = cf(-26.9, 1.62, -25.5) * facing
	local shop = mesh("Saddlery", "114074386988012", v(14.094, 9.76101, 8.61187), base * cf(0, 4.88051, 0.00891), true)
	-- The packed albedo covers wood and canvas. Keep specular off the rolls and packs.
	shop.Material = Enum.Material.Fabric
	shop.Parent = assembly
	local lamp = Instance.new("Attachment")
	lamp.Name = "Lantern"
	lamp.Position = shop.CFrame:PointToObjectSpace(base * v(0, 5.28, 2.46))
	lamp.Parent = shop
	local bulb = Instance.new("PointLight")
	bulb.Color, bulb.Range, bulb.Brightness = Color3.fromRGB(255, 209, 152), 6, 0.64
	bulb.Parent = lamp
	local plants = {}
	for name, spec in garden do
		local part = path(bed, name)
		assert(part:IsA("MeshPart") and not part.CanCollide and part.CFrame.LookVector.Z > 0.999)
		-- Five beds share each mesh. Keep the existing vertical compression / ground datum.
		local size = v(part.Size.X, part.Size.Y, spec[2] :: number)
		local pose = cf(part.Position.X, part.Position.Y, spec[1] :: number)
		local p = mesh(name, spec[3] :: string, size, pose, false)
		p.Color, p.Material, p.MaterialVariant, p.CastShadow =
			part.Color, part.Material, part.MaterialVariant, part.CastShadow
		plants[part] = p
	end
	history:SetWaypoint("Before saddlery and gate")
	for part, plant in plants do
		part.Parent = backup
		plant.Parent = bed
	end
	old.Parent = backup
	assembly.Parent = thaw
else
	error("Unexpected scene")
end
backup.Parent = storage
history:SetWaypoint("Install alpine service")
return assembly:GetFullName()
