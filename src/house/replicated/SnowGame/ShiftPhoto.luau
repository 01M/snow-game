--!strict
-- Миниатюра на обороте билета собирается из настоящих моделей один раз, когда открываются итоги.
local Rink = require(script.Parent:WaitForChild("Rink"))
local RinkView = require(script.Parent:WaitForChild("RinkView"))
local ShiftPhoto = {}

local function prepare(name: string): ViewportFrame
	local frame = Instance.new("ViewportFrame")
	frame.Name = name
	frame.Position = UDim2.fromOffset(14, 8)
	frame.Size = UDim2.fromOffset(314, 78)
	frame.BackgroundColor3 = Color3.fromRGB(184, 209, 218)
	frame.BorderSizePixel = 0
	frame.LightDirection = Vector3.new(0.7, -1, 0.45)
	frame.LightColor = Color3.fromRGB(255, 230, 185)
	frame.Ambient = Color3.fromRGB(175, 193, 224)
	return frame
end

local function mount(parent: GuiObject, frame: ViewportFrame, pose: CFrame): boolean
	local camera = Instance.new("Camera")
	camera.FieldOfView = 25
	camera.CFrame = pose
	camera.Parent = frame
	frame.CurrentCamera = camera
	frame.Parent = parent
	return true
end

local function plant(frame: ViewportFrame, x: number, z: number, height: number, floor: number)
	local home = workspace:FindFirstChild("Homestead")
	local trees = home and home:FindFirstChild("Woodland")
	local fir = trees and trees:FindFirstChild("Fir")
	if fir and fir:IsA("MeshPart") then
		local tree = fir:Clone()
		tree.Size *= height / tree.Size.Y
		tree.CFrame = CFrame.new(x, floor + height * 0.5, z) * CFrame.Angles(0, math.rad(z * 20), 0)
		tree.Parent = frame
	end
end

function ShiftPhoto.departure(parent: GuiObject): boolean
	local blockout = workspace:FindFirstChild("Blockout")
	local props = blockout and blockout:FindFirstChild("Props")
	local car = props and props:FindFirstChild("Car")
	if not car or not car:IsA("Model") or not car:FindFirstChild("Paint") or not car:FindFirstChild("WheelFL") then
		return false
	end
	local frame = prepare("DeparturePhoto")
	local pivot = car:GetPivot()
	for _, part in car:GetChildren() do
		if part:IsA("MeshPart") and part.Name ~= "Snow" and part.Transparency < 1 then
			local copy = part:Clone()
			for _, child in copy:GetChildren() do
				if not child:IsA("SurfaceAppearance") then
					child:Destroy()
				end
			end
			copy.CFrame = pivot:ToObjectSpace(part.CFrame)
			copy.Parent = frame
		end
	end
	local snow = Instance.new("Part")
	snow.Size = Vector3.new(72, 1, 72)
	snow.CFrame = CFrame.new(0, -0.5, 0)
	snow.Color = Color3.fromRGB(226, 237, 244)
	snow.Parent = frame
	for _, side in { -1, 1 } do
		local trail = Instance.new("Part")
		trail.Size = Vector3.new(1.05, 0.02, 40)
		trail.CFrame = CFrame.new(2.8 * side, 0, -12)
		trail.Color = Color3.fromRGB(166, 187, 209)
		trail.Parent = frame
	end
	plant(frame, -10, 10, 9, 0)
	plant(frame, -5, 13, 6, 0)
	plant(frame, -11, -5, 10, 0)
	plant(frame, -7, -13, 7, 0)
	plant(frame, -2, -15, 9, 0)
	return mount(parent, frame, CFrame.lookAt(Vector3.new(19, 7.6, 11), Vector3.new(0, 2.7, 0)))
end

-- Крупный план именно этих ворот. При неполной подгрузке мира остаётся исходная марка.
function ShiftPhoto.rink(parent: GuiObject, scored: boolean): boolean
	local estate = workspace:FindFirstChild("AlpineEstate")
	local goal = estate and estate:FindFirstChild("Goal")
	local home = workspace:FindFirstChild("Homestead")
	local rink = home and home:FindFirstChild("Rink")
	local ice = rink and rink:FindFirstChild("PondGlass")
	if not goal or not ice or not ice:IsA("MeshPart") then
		return false
	end
	local frame = prepare("RinkPhoto")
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
	plant(frame, 12.5, -124, 5.2, 1)
	plant(frame, 11.5, -122, 3.4, 1)
	plant(frame, 15.5, -121.5, 4.5, 1)
	plant(frame, 18, -112, 5, 1)
	plant(frame, 17, -110, 3.8, 1)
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
	return mount(parent, frame, CFrame.lookAt(Vector3.new(0, 7.8, -109), Vector3.new(13.5, 2.7, -115)))
end

return ShiftPhoto
