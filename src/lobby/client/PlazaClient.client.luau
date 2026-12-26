--!strict
local storage = game:GetService("ReplicatedStorage")
local run = game:GetService("RunService")
require(storage:WaitForChild("Shared"):WaitForChild("WinterLight")).apply()
local world = workspace:WaitForChild("Blockout"):WaitForChild("World")

-- Трос от фонаря горки к ёлке. Касательные параболы дают одну кривую Безье.
-- Неподвижные лампочки используют ту же кривую и не создают источников света.
local function festoon(host: BasePart)
	local start = Vector3.new(-50.6, 20.65, 21.45)
	local finish = Vector3.new(31, 22, 18)
	local span = finish - start
	local sag = 6.85
	local function pin(t: number): (Attachment, number)
		local a = Instance.new("Attachment")
		a.Name = "Festoon"
		local point = start + t * span - Vector3.yAxis * (4 * sag * t * (1 - t))
		local axis = span - Vector3.yAxis * (4 * sag * (1 - 2 * t))
		a.CFrame = host.CFrame:ToObjectSpace(CFrame.fromMatrix(point, axis.Unit, axis.Unit:Cross(Vector3.zAxis)))
		a.Parent = host
		return a, axis.Magnitude / 3
	end
	local a, f = pin(0)
	local b, g = pin(1)
	local wire = Instance.new("Beam")
	wire.Attachment0 = a
	wire.Attachment1 = b
	wire.CurveSize0 = f
	wire.CurveSize1 = g
	wire.Width0 = 0.061
	wire.Width1 = 0.061
	wire.Segments = 32
	wire.FaceCamera = true
	wire.Transparency = NumberSequence.new(0)
	wire.Color = ColorSequence.new(Color3.fromRGB(46, 46, 60))
	wire.Parent = a
	for i = 1, 31 do
		local hook = pin(i / 32)
		local gui = Instance.new("BillboardGui")
		gui.Name = "Lamp"
		gui.StudsOffsetWorldSpace = Vector3.new(0, 0.16, 0)
		gui.Size = UDim2.fromScale(0.36, 0.43)
		gui.MaxDistance = 98
		gui.LightInfluence = 0
		gui.Brightness = 4.5
		gui.Parent = hook
		local bulb = Instance.new("Frame")
		bulb.BorderSizePixel = 0
		bulb.BackgroundColor3 = if i % 3 == 0 then Color3.fromRGB(255, 156, 60) else Color3.fromRGB(255, 209, 130)
		bulb.Size = UDim2.fromScale(1, 1)
		bulb.Parent = gui
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = bulb
	end
end

-- У нижней кромки камеры рядом со стартом попадаются верхушки ворот.
-- Скрываем только ближнюю створку, когда смотрим через неё на площадь.
local trim: BasePart? = nil
local last = -1
local function attach(obj: Instance)
	local parent = obj.Parent
	if not parent or not obj:IsA("BasePart") then
		return
	end
	if
		obj.Name == "Stone"
		and parent.Name == "Plaza"
		and not workspace:GetAttribute("DayShift")
		and not obj:FindFirstChild("Festoon")
	then
		festoon(obj)
	elseif parent.Name == "GateB" then
		-- Части ворот могут вернуться из стриминга по отдельности при неподвижной камере.
		last = -1
		if obj.Name == "Trim" then
			trim = obj
		end
	end
end
world.DescendantAdded:Connect(attach)
for _, obj in world:GetDescendants() do
	attach(obj)
end

run.PreRender:Connect(function()
	local panel = trim
	local camera = workspace.CurrentCamera
	if not panel or not panel.Parent or not camera then
		return
	end
	local offset = camera.CFrame.Position - panel.Position
	local fade = if math.abs(offset.X) < panel.Size.X / 2 + 1 and camera.CFrame.LookVector.Z < -0.3
		then math.clamp((offset.Z + 0.8) / 1.5, 0, 1) * math.clamp((10 - offset.Z) / 2, 0, 1)
		else 0
	if fade == last then
		return
	end
	last = fade
	for _, part in panel.Parent:GetChildren() do
		if part:IsA("BasePart") then
			part.LocalTransparencyModifier = fade
		end
	end
end)
