--!strict
-- House Map, Edit. Carry over the daylight yard and the unobstructed car exit from the former startup scripts.
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsEdit() and game.PlaceId == 77433112786408, "House Map Edit only")
-- Studio's SetWaypoint is omitted from the runtime API definitions.
local history = game:GetService("ChangeHistoryService") :: ChangeHistoryService & {
	SetWaypoint: (ChangeHistoryService, string) -> (),
}
local tags = game:GetService("CollectionService")

local function child(parent: Instance, name: string): Instance
	local result = parent:FindFirstChild(name)
	assert(result, parent:GetFullName() .. "." .. name)
	return result
end

local function part(parent: Instance, name: string): BasePart
	local p = child(parent, name)
	assert(p:IsA("BasePart"), p:GetFullName())
	return p
end

assert(child(workspace, "AlpineEstate"):GetAttribute("LayoutVersion") == 9, "Expected AlpineEstate 9")
local block = child(workspace, "Blockout")
local yard = child(workspace, "SnowYard")
local zones = child(block, "Zones")
local props = child(block, "Props")
local fence = child(block, "FenceModel")
local banks = child(block, "Snowbanks")
local lamps = child(block, "StreetLamps")
local car = child(props, "Car")
assert(car:IsA("Model") and (car:GetPivot().Position - Vector3.new(42.5, 1, -28)).Magnitude < 0.01, "Check DrivePath")
assert(part(car, "Collision").CanCollide, "The parked car needs a collider")

-- Resolve every target before the first write. The original and the finished positions are both valid.
local changes: { () -> () } = {}
local moved = 0
local function street(group: Instance, name: string, key: string, x: number, z: number, shift: number): Model
	local match: Model? = nil
	for _, model in group:GetChildren() do
		if model.Name ~= name or not model:IsA("Model") then
			continue
		end
		local marker = model:FindFirstChild(key)
		if not marker or not marker:IsA("BasePart") or math.abs(marker.Position.Z - z) > 0.03 then
			continue
		end
		local offset = marker.Position.X - x
		if math.abs(offset) > 0.03 and math.abs(offset - shift) > 0.03 then
			continue
		end
		assert(not match, "Ambiguous " .. name .. " near " .. x)
		match = model
		if shift ~= 0 and math.abs(offset) <= 0.03 then
			for _, p in model:GetDescendants() do
				assert(not p:GetAttribute("SnowBlock"), "Would move a snow mask: " .. p:GetFullName())
			end
			local destination = model:GetPivot() + Vector3.new(shift, 0, 0)
			table.insert(changes, function()
				model:PivotTo(destination)
			end)
			moved += 1
		end
	end
	assert(match, "Missing " .. name .. " near " .. x)
	return match
end

local gate = street(fence, "Picket", "Trim", 42.253, 31.5, 0)
street(fence, "Picket", "Trim", 35.253, 31.5, -1.55)
street(fence, "Picket", "Trim", 49.253, 31.5, 1.55)
street(lamps, "StreetLamp", "Iron", 45, 33, 9)
street(props, "Bush", "Collision", 47.845, 22, 2.55)
street(banks, "RoadBank", "Snow", 28.248, 45.308, -4)
street(banks, "SideBank", "Snow", 34.617, 37.135, -5)
street(banks, "Snowbank", "Snow", 42.73, 33.802, 18)
local bank = part(street(banks, "RoadBank", "Snow", 48.636, 45.296, 0), "Snow")
assert(not bank.CanCollide and not bank:GetAttribute("SnowBlock"), "The road bank must be decorative")
if bank.Transparency ~= 1 then
	table.insert(changes, function()
		bank.Transparency = 1
	end)
end
for _, tagged in tags:GetTagged("DrivewayGate") do
	assert(tagged == gate or not tagged:IsDescendantOf(block), "Duplicate DrivewayGate")
end
if not gate:HasTag("DrivewayGate") then
	table.insert(changes, function()
		gate:AddTag("DrivewayGate")
	end)
end
if car.ModelStreamingMode ~= Enum.ModelStreamingMode.Atomic then
	table.insert(changes, function()
		car.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	end)
end

-- Keep the wave order. Two lights mark individual tire-track sections, two need the whole route.
local masks = { 2, 1, 7, 7 }
local seen: { [number]: boolean } = {}
for _, light in tags:GetTagged("RewardLight") do
	if light:IsDescendantOf(workspace) and light:GetAttribute("Zone") == "Driveway" then
		local order = light:GetAttribute("Order")
		assert(
			light:IsA("BasePart") and type(order) == "number" and masks[order] and not seen[order],
			"Driveway lights"
		)
		seen[order] = true
		local mask = masks[order]
		if light:GetAttribute("RequiredRouteMask") ~= mask then
			table.insert(changes, function()
				light:SetAttribute("RequiredRouteMask", mask)
			end)
		end
	end
end
for i in masks do
	assert(seen[i], "Missing driveway light " .. i)
end

local function paint(p: BasePart, color: Color3)
	if p.Color:ToHex() ~= color:ToHex() then
		table.insert(changes, function()
			p.Color = color
		end)
	end
end

local sage = Color3.fromRGB(116, 121, 106)
paint(part(yard, "YardPlatform"), sage)
paint(part(zones, "Zone3_SideYard"), sage)
paint(part(block, "LawnBase"), Color3.fromRGB(96, 111, 94))
paint(part(child(block, "Decor"), "FrontPath"), Color3.fromRGB(152, 99, 81))
local drive = part(zones, "Zone2_Driveway")
paint(drive, Color3.fromRGB(59, 64, 73))
if math.abs(drive.Reflectance - 0.025) > 0.00001 then
	table.insert(changes, function()
		drive.Reflectance = 0.025
	end)
end
-- Do not recolor the permanent frost on Zone4_Backyard or its matching filler tiles.
for _, p in child(block, "ZoneLawnFill"):GetDescendants() do
	if p:IsA("BasePart") and p.Material == Enum.Material.Grass then
		paint(p, sage)
	end
end
for _, p in child(block, "Neighborhood"):GetDescendants() do
	if p:IsA("BasePart") and p.Name == "Light" then
		paint(p, Color3.fromRGB(134, 95, 66))
	end
end

for _, group in { lamps, child(block, "BackpackShop") } do
	for _, light in group:GetDescendants() do
		if light:IsA("PointLight") then
			local color = if group == lamps then Color3.fromRGB(255, 190, 124) else light.Color
			local level = if group == lamps then 0.4 elseif light.Range > 10 then 0.54 else 0.37
			if light.Color:ToHex() ~= color:ToHex() or math.abs(light.Brightness - level) > 0.00001 then
				table.insert(changes, function()
					light.Color = color
					light.Brightness = level
				end)
			end
		end
	end
end

local fire = part(child(yard, "Snowmelter"), "Melter_Fire")
local spill = fire:FindFirstChild("FireSpill")
if spill then
	assert(spill:IsA("Attachment") and spill:FindFirstChildOfClass("PointLight"), "Unexpected FireSpill")
else
	table.insert(changes, function()
		local anchor = Instance.new("Attachment")
		anchor.Name = "FireSpill"
		anchor.Position = fire.CFrame:VectorToObjectSpace(Vector3.new(-1.5, 1, 2.4))
		local light = Instance.new("PointLight")
		light.Range = 9
		light.Brightness = 0.45
		light.Color = Color3.fromRGB(255, 178, 90)
		light.Parent = anchor
		anchor.Parent = fire
	end)
end

if #changes == 0 then
	return "House yard already installed, no changes"
end
history:SetWaypoint("Before House yard")
for _, apply in changes do
	apply()
end
history:SetWaypoint("House yard and driveway")
return ("House yard: %d changes, %d models moved, 1 DrivewayGate and 4 route lights"):format(#changes, moved)
