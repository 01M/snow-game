--!strict
local run = game:GetService("RunService")
local world = workspace:WaitForChild("Blockout"):WaitForChild("World")

-- У нижней кромки камеры рядом со стартом попадаются верхушки ворот.
-- Скрываем только ближнюю створку, когда смотрим через неё на площадь.
local trim: BasePart? = nil
local last = -1
local function attach(obj: Instance)
	local parent = obj.Parent
	if not parent or not obj:IsA("BasePart") then
		return
	end
	if parent.Name == "GateB" then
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
