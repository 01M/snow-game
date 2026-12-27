--!strict
-- Оформление статичных моделей до их стриминга. Огни за уборку зон остаются у RewardLightsClient.
local rgb = Color3.fromRGB
local root = workspace:WaitForChild("Blockout")
local yard = workspace:WaitForChild("SnowYard")
local sage = rgb(116, 121, 106) -- газон после заморозков

local function paint(group: Instance?, name: string, color: Color3): BasePart?
	local part = group and group:FindFirstChild(name)
	if part and part:IsA("BasePart") then
		part.Color = color
		return part
	end
	return nil
end

local zones = root:FindFirstChild("Zones")
paint(yard, "YardPlatform", sage)
paint(zones, "Zone3_SideYard", sage)
local garden = zones and zones:FindFirstChild("Zone4_Backyard")
if garden and garden:IsA("BasePart") and garden.Material == Enum.Material.Grass then
	garden.Color = sage
end
paint(root, "LawnBase", rgb(96, 111, 94))
paint(root:FindFirstChild("Decor"), "FrontPath", rgb(152, 99, 81))
local drive = paint(zones, "Zone2_Driveway", rgb(59, 64, 73))
if drive then
	drive.Reflectance = 0.025
end

local function tune(group: string, visit: (Instance) -> ())
	local folder = root:FindFirstChild(group)
	if folder then
		for _, obj in folder:GetDescendants() do
			visit(obj)
		end
	end
end

tune("ZoneLawnFill", function(obj)
	if obj:IsA("BasePart") and obj.Material == Enum.Material.Grass then
		obj.Color = sage
	end
end)
tune("Neighborhood", function(obj)
	if obj.Name == "Light" and obj:IsA("BasePart") then
		obj.Color = rgb(134, 95, 66)
	end
end)
tune("StreetLamps", function(obj)
	if obj:IsA("PointLight") then
		obj.Brightness = 0.4
		obj.Color = rgb(255, 190, 124)
	end
end)
tune("BackpackShop", function(obj)
	if obj:IsA("PointLight") then
		obj.Brightness = if obj.Range > 10 then 0.54 else 0.37
	end
end)

-- У дневного шале уже есть палитра и светильники на фасаде.
local house = if workspace:GetAttribute("DayShift") then nil else root:FindFirstChild("HouseModel")
paint(house, "House_Siding", rgb(206, 161, 111))
paint(house, "House_SidingShade", rgb(141, 89, 62))
paint(house, "House_Shutter", rgb(43, 98, 105))
paint(house, "House_Door", rgb(176, 52, 43))
local windows = paint(house, "House_Light", rgb(186, 119, 68))

-- Окна объединены в один меш, выносим тёплый свет к фасаду и фонарю над входом.
local function spill(host: BasePart, name: string, offset: Vector3, range: number, brightness: number)
	local anchor = Instance.new("Attachment")
	anchor.Name = name
	anchor.Position = host.CFrame:VectorToObjectSpace(offset)
	local light = Instance.new("PointLight")
	light.Range = range
	light.Brightness = brightness
	light.Color = rgb(255, 178, 90)
	light.Parent = anchor
	anchor.Parent = host
end

if windows then
	spill(windows, "Porch", Vector3.new(-9.62, -8.35, 15.18), 13, 0.94)
	spill(windows, "WindowWest", Vector3.new(-24.67, -1.15, 18.08), 14, 0.48)
	spill(windows, "WindowEast", Vector3.new(-0.47, -1.15, 18.08), 12, 0.52)
end

local melter = yard:FindFirstChild("Snowmelter")
local fire = melter and melter:FindFirstChild("Melter_Fire")
if fire and fire:IsA("BasePart") then
	spill(fire, "FireSpill", Vector3.new(-1.5, 1, 2.4), 9, 0.45)
end
