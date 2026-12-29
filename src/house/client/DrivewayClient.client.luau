--!strict
-- Фары показывают начало выезда, после расчистки остаются включёнными вместе с подсветкой гаража.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local DrivePath = require(ReplicatedStorage:WaitForChild("SnowGame"):WaitForChild("DrivePath"))
local Motion = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Ui")).Motion
local YardAudio = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("YardAudio"))
local driveway = workspace:WaitForChild("SnowYard"):WaitForChild("Driveway")
local state = driveway:WaitForChild("State") :: StringValue
local blockout = workspace:WaitForChild("Blockout")
local props = blockout:WaitForChild("Props")
local house = blockout:WaitForChild("HouseModel")
local warm = Color3.fromRGB(255, 211, 128)

-- У универсала передние линзы и задние габариты заданы в осях машины в blender/snowline/wagon.py.
local function lamp(lens: BasePart, mount: CFrame?, name: string, side: number, rear: boolean): Attachment
	local a = Instance.new("Attachment")
	a.Name = name
	local b = Instance.new("Attachment")
	b.Name = "LampEdge"
	local tilt = CFrame.Angles(math.rad(-17), 0, 0)
	if mount and rear then
		a.CFrame = mount * CFrame.new(side * 2.42, 2.611, -7.64)
		b.Position = mount * Vector3.new(side * 2.92, 2.611, -7.64)
	elseif mount then
		a.CFrame = mount * CFrame.new(side * 1.41, 2.415, 7.55) * CFrame.Angles(0, math.pi, 0) * tilt
		b.Position = mount * Vector3.new(side * 2.62, 2.415, 7.55)
	else
		-- Исходная модель world_kit с координатами относительно Lens.
		a.CFrame = CFrame.new(side * 2.34, 0.68, -7.69) * tilt
		b.Position = Vector3.new(side * 3.01, 0.59, -7.37)
	end
	b.Parent = lens
	local edge = Instance.new("Beam")
	edge.Attachment0 = a
	edge.Attachment1 = b
	edge.FaceCamera = true
	edge.Segments = 1
	edge.Width0 = if rear then 0.16 elseif mount then 0.39 else 0.21
	edge.Width1 = if rear then 0.16 elseif mount then 0.39 else 0.28
	edge.Transparency = NumberSequence.new(if rear then 0.32 else 0)
	edge.Color = ColorSequence.new(if rear then Color3.fromRGB(255, 61, 32) else Color3.fromRGB(255, 245, 193))
	edge.LightInfluence = 0
	edge.Enabled = false
	edge.Parent = a
	if not rear then
		local light = Instance.new("SpotLight")
		light.Color = warm
		light.Range = 18
		light.Angle = 58
		light.Brightness = 3
		light.Enabled = false
		light.Parent = a
	end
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
	if not car or not car:IsA("Model") then
		return
	end
	local lens = car:FindFirstChild("Lens")
	if not lens or not lens:IsA("BasePart") then
		return
	end
	local leaving = typeof(driveway:GetAttribute("DepartureAt")) == "number"
	local mount = if car:GetAttribute("AlpineTouring") then lens.CFrame:ToObjectSpace(car:GetPivot()) else nil
	for _, rear in { false, true } do
		if rear and not mount then
			continue
		end
		local enabled = if rear then leaving else leaving or cleared or (state.Value == "active" and signal)
		for _, side in { -1, 1 } do
			local name = (if rear then "Taillight" else "Headlight") .. side
			local anchor = lens:FindFirstChild(name)
			if enabled or anchor then
				local light = anchor or lamp(lens, mount, name, side, rear)
				for _, child in light:GetChildren() do
					if child:IsA("Beam") or child:IsA("SpotLight") then
						child.Enabled = enabled
					end
				end
			end
		end
	end
end

-- Модель целиком приходит по streaming. Сервер даёт одно время старта для всех клиентов.
-- Если игрок вошёл или вернулся в радиус видимости на повороте, продолжаем с текущей точки.
local motion: RBXScriptConnection? = nil
local function drive()
	local departure = driveway:GetAttribute("DepartureAt")
	local car = props:FindFirstChild("Car")
	if typeof(departure) ~= "number" or not car or not car:IsA("Model") then
		return
	end
	if motion then
		motion:Disconnect()
	end
	local vehicle: Model = car
	refresh()
	local parts: { BasePart } = {}
	local wheels: { [BasePart]: CFrame } = {}
	local lights: { Beam | SpotLight } = {}
	for _, item in vehicle:GetChildren() do
		if item:IsA("BasePart") and item.Transparency < 1 then
			table.insert(parts, item)
			local rest = item:GetAttribute("Rest")
			if typeof(rest) == "CFrame" and item.Name:sub(1, 5) == "Wheel" then
				wheels[item] = rest
			end
		end
		if item.Name == "Lens" then
			for _, light in item:GetDescendants() do
				if light:IsA("Beam") or light:IsA("SpotLight") then
					table.insert(lights, light)
				end
			end
		end
	end
	local faded = false
	local nextAudio = -math.huge
	local function move()
		if not vehicle.Parent then
			YardAudio.stopDrive()
			if motion then
				motion:Disconnect()
			end
			return
		end
		local age = workspace:GetServerTimeNow() - departure
		local frame, distance, angle, steering = DrivePath.pose(age)
		if age >= nextAudio then
			nextAudio = age + 0.04
			YardAudio.drive(frame, age, DrivePath.duration, DrivePath.warning)
		end
		if age < 0 then
			return
		end
		vehicle:PivotTo(frame)
		for wheel, rest in wheels do
			wheel.CFrame = frame * DrivePath.wheelPose(rest, distance, angle, steering)
		end
		-- На узкой дорожке кузов не должен закрывать обзор изнутри.
		local camera = workspace.CurrentCamera
		local pos = if camera then frame:PointToObjectSpace(camera.CFrame.Position) else Vector3.zero
		local obscure = math.abs(pos.X) < 5 and math.abs(pos.Z) < 10 and pos.Y < 7
		if obscure ~= faded or age > DrivePath.duration - 1 then
			faded = obscure
			local opacity = math.max(if faded then 0.9 else 0, math.clamp(age - DrivePath.duration + 1, 0, 1))
			for _, part in parts do
				part.LocalTransparencyModifier = opacity
			end
			for _, light in lights do
				if light:IsA("Beam") then
					light.LocalTransparencyModifier = opacity
				else
					light.Brightness = 3 * (1 - opacity)
				end
			end
		end
		if age >= DrivePath.duration and motion then
			YardAudio.stopDrive()
			motion:Disconnect()
		end
	end
	motion = RunService.Heartbeat:Connect(move)
	move()
end

driveway:GetAttributeChangedSignal("DepartureAt"):Connect(function()
	local departure = driveway:GetAttribute("DepartureAt")
	if typeof(departure) == "number" and departure - workspace:GetServerTimeNow() > DrivePath.warning - 0.5 then
		for _, gate in CollectionService:GetTagged("DrivewayGate") do
			if gate:IsA("Model") and gate:IsDescendantOf(blockout) then
				YardAudio.gate(gate:GetPivot().Position, 1.1)
				break
			end
		end
	end
	drive()
end)
props.ChildAdded:Connect(function(child)
	if child.Name == "Car" then
		drive()
	end
end)
drive()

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
