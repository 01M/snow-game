--!strict
-- Фары показывают начало выезда, после расчистки остаются включёнными вместе с подсветкой гаража.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Motion = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Ui")).Motion
local driveway = workspace:WaitForChild("SnowYard"):WaitForChild("Driveway")
local state = driveway:WaitForChild("State") :: StringValue
local blockout = workspace:WaitForChild("Blockout")
local props = blockout:WaitForChild("Props")
local house = blockout:WaitForChild("HouseModel")
local warm = Color3.fromRGB(255, 211, 128)

-- В модели world_kit обе фары и номерные знаки объединены в Lens. Подсвечиваем только передние кромки.
local function headlight(lens: BasePart, side: number): Attachment
	local a = Instance.new("Attachment")
	a.Name = "Headlight" .. side
	a.CFrame = CFrame.new(side * 2.34, 0.68, -7.69) * CFrame.Angles(math.rad(-17), 0, 0)
	local b = Instance.new("Attachment")
	b.Name = "LampEdge"
	b.Position = Vector3.new(side * 3.01, 0.59, -7.37)
	b.Parent = lens
	local edge = Instance.new("Beam")
	edge.Attachment0 = a
	edge.Attachment1 = b
	edge.FaceCamera = true
	edge.Segments = 1
	edge.Width0 = 0.21
	edge.Width1 = 0.28
	edge.Transparency = NumberSequence.new(0)
	edge.Color = ColorSequence.new(Color3.fromRGB(255, 245, 193))
	edge.LightInfluence = 0
	edge.Enabled = false
	edge.Parent = a
	local light = Instance.new("SpotLight")
	light.Color = warm
	light.Range = 18
	light.Angle = 58
	light.Brightness = 3
	light.Enabled = false
	light.Parent = a
	a.Parent = lens
	return a
end

local function lightGarage(part: BasePart)
	-- Два фонаря по краям ворот заданы в blender/house.py.
	for _, side in { -1, 1 } do
		local name = "GarageLantern" .. side
		if part:FindFirstChild(name) then
			continue
		end
		local anchor = Instance.new("Attachment")
		anchor.Name = name
		anchor.Position = part.CFrame:PointToObjectSpace(Vector3.new(40 + side * 9.6, 8, -50.5))
		anchor.Parent = part
		local light = Instance.new("PointLight")
		light.Color = warm
		light.Brightness = 0
		light.Range = 13
		light.Parent = anchor
		Motion.tween(light, 0.5, { Brightness = 2 })
	end
end

local signal = false
local function refresh()
	local cleared = driveway:GetAttribute("RouteMask") == 7
	if cleared then
		local part = house:FindFirstChild("House_Light")
		if part and part:IsA("BasePart") then
			lightGarage(part)
		end
	end
	local car = props:FindFirstChild("Car")
	local lens = car and car:FindFirstChild("Lens")
	if not lens or not lens:IsA("BasePart") then
		return
	end
	local enabled = cleared or (state.Value == "active" and signal)
	for _, side in { -1, 1 } do
		local anchor = lens:FindFirstChild("Headlight" .. side)
		if enabled or anchor then
			local lamp = anchor or headlight(lens, side)
			for _, child in lamp:GetChildren() do
				if child:IsA("Beam") or child:IsA("SpotLight") then
					child.Enabled = enabled
				end
			end
		end
	end
end

-- Подгрузка возвращает текущее состояние без повторного сигнала.
props.DescendantAdded:Connect(function(child)
	if child.Name == "Lens" then
		refresh()
	end
end)
house.ChildAdded:Connect(function(child)
	if child.Name == "House_Light" then
		refresh()
	end
end)
driveway:GetAttributeChangedSignal("RouteMask"):Connect(refresh)
state.Changed:Connect(function(value)
	if value ~= "active" then
		refresh()
		return
	end
	signal = true
	refresh()
	if Motion.reduced() then
		return
	end
	for _, delay in { 0.35, 0.24, 0.45 } do
		task.wait(delay)
		signal = not signal
		refresh()
	end
end)
refresh()
