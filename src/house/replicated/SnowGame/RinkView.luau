--!strict
-- Шайба в игре и на открытке. Одна и та же геометрия без коллизий и серверной физики.
local Rink = require(script.Parent:WaitForChild("Rink"))
local RinkView = {}
local rubber = Color3.fromRGB(28, 33, 40)

function RinkView.puck(parent: Instance): Model
	local model = Instance.new("Model")
	model.Name = "RinkPuck"
	local function disc(name: string, width: number, height: number, y: number, color: Color3)
		local part = Instance.new("Part")
		part.Name = name
		part.Shape = Enum.PartType.Cylinder
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
		part.Material = Enum.Material.SmoothPlastic
		part.Color = color
		part.Size = Vector3.new(height, width, width)
		part.CFrame = CFrame.new(Rink.Start + Vector3.yAxis * y) * CFrame.Angles(0, 0, math.pi / 2)
		part.Parent = model
	end
	disc("Rubber", 1.18, 0.32, 0, rubber)
	disc("Rim", 0.87, 0.05, 0.146, Color3.fromRGB(208, 187, 139))
	disc("Face", 0.74, 0.05, 0.153, Color3.fromRGB(46, 49, 54))
	model.WorldPivot = CFrame.new(Rink.Start)
	model.Parent = parent
	return model
end

-- Крупный план именно этих ворот. При неполной подгрузке мира остаётся исходная марка.
function RinkView.photo(parent: GuiObject, scored: boolean): boolean
	local estate = workspace:FindFirstChild("AlpineEstate")
	local goal = estate and estate:FindFirstChild("Goal")
	local home = workspace:FindFirstChild("Homestead")
	local rink = home and home:FindFirstChild("Rink")
	local ice = rink and rink:FindFirstChild("PondGlass")
	if not goal or not ice or not ice:IsA("MeshPart") then
		return false
	end
	local frame = Instance.new("ViewportFrame")
	frame.Name = "RinkPhoto"
	frame.Position = UDim2.fromOffset(14, 8)
	frame.Size = UDim2.fromOffset(314, 78)
	frame.BackgroundColor3 = Color3.fromRGB(184, 209, 218)
	frame.BorderSizePixel = 0
	frame.LightDirection = Vector3.new(0.7, -1, 0.45)
	frame.LightColor = Color3.fromRGB(255, 230, 185)
	frame.Ambient = Color3.fromRGB(175, 193, 224)
	local iceCopy = ice:Clone()
	iceCopy.Transparency = 0
	iceCopy.Color = Color3.fromRGB(143, 196, 217)
	for _, item in iceCopy:GetChildren() do
		if not item:IsA("SurfaceAppearance") then
			item:Destroy()
		end
	end
	iceCopy.Parent = frame
	-- Снежная кромка и миниатюрные ели обрамляют настоящие ворота на узком поле открытки.
	local pond = estate and estate:FindFirstChild("Pond")
	local bank = pond and pond:FindFirstChild("Floe")
	if bank and bank:IsA("MeshPart") then
		bank:Clone().Parent = frame
	end
	local trees = home and home:FindFirstChild("Woodland")
	local fir = trees and trees:FindFirstChild("Fir")
	if fir and fir:IsA("MeshPart") then
		local function plant(x: number, z: number, height: number)
			local tree = fir:Clone()
			tree.Size *= height / tree.Size.Y
			tree.CFrame = CFrame.new(x, 1 + height * 0.5, z) * CFrame.Angles(0, math.rad(z * 20), 0)
			tree.Parent = frame
		end
		plant(12.5, -124, 5.2)
		plant(11.5, -122, 3.4)
		plant(15.5, -121.5, 4.5)
		plant(18, -112, 5)
		plant(17, -110, 3.8)
	end
	local count = 0
	for _, part in goal:GetChildren() do
		if part:IsA("BasePart") then
			local copy = part:Clone()
			copy:ClearAllChildren()
			copy.Parent = frame
			if part.Name == "red" then
				count += 1
			end
		end
	end
	if count < 6 then
		frame:Destroy()
		return false
	end
	if scored then
		RinkView.puck(frame):PivotTo(CFrame.new(Rink.Rest))
	end
	local camera = Instance.new("Camera")
	camera.FieldOfView = 25
	camera.CFrame = CFrame.lookAt(Vector3.new(0, 7.8, -109), Vector3.new(13.5, 2.7, -115))
	camera.Parent = frame
	frame.CurrentCamera = camera
	frame.Parent = parent
	return true
end

return RinkView
