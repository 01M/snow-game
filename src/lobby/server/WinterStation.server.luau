--!strict
-- Статичное оформление площади. Цвет машины и шапки табло привязан к номеру очереди.
local rgb = Color3.fromRGB
local root = workspace:WaitForChild("Blockout")
local world = root:WaitForChild("World")
local paint = { rgb(48, 136, 144), rgb(207, 75, 56), rgb(240, 138, 50), rgb(207, 75, 56), rgb(48, 136, 144) }

local function numberGlass(glass: BasePart, index: number)
	local plate = glass.Name == "FleetPlate"
	local gui = Instance.new("SurfaceGui")
	gui.Active = false
	gui.Name = "Fleet"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = if plate then Vector2.new(190, 107) else Vector2.new(720, 200)
	gui.LightInfluence = 0.35
	gui.MaxDistance = 120
	local mark = Instance.new("TextLabel")
	mark.AnchorPoint = Vector2.new(0.5, 0.5)
	mark.Position = UDim2.fromScale(0.5, 0.485)
	mark.Size = if plate then UDim2.fromScale(0.84, 0.82) else UDim2.fromScale(0.32, 0.78)
	mark.BackgroundTransparency = 1
	mark.Text = string.format("%02d", index)
	mark.TextScaled = true
	mark.Font = Enum.Font.GothamBlack
	mark.TextColor3 = if plate then rgb(231, 234, 229) else rgb(255, 240, 201)
	mark.Parent = gui
	if plate then
		gui.Parent = glass
		return
	end
	for _, side in { -1, 1 } do
		for j = 0, 1 do
			local stripe = Instance.new("Frame")
			stripe.BorderSizePixel = 0
			stripe.AnchorPoint = Vector2.new(0.5, 0.5)
			stripe.Position = UDim2.fromScale(0.5 + side * (0.225 - 0.014 * j), 0.43 + j * 0.13)
			stripe.BackgroundColor3 = mark.TextColor3
			stripe.Size = UDim2.fromScale(0.114 - 0.028 * j, 0.055)
			stripe.Parent = gui
		end
	end
	gui.Parent = glass
end

local function styleTruck(queue: Instance)
	local pad = queue:FindFirstChild("Pad")
	local truck = queue:FindFirstChild("Truck")
	local index = pad and pad:GetAttribute("QueueIndex")
	if not truck or type(index) ~= "number" or not paint[index] then
		return
	end
	local plate = truck:FindFirstChild("FleetPlate", true)
	if plate and plate:IsA("BasePart") then
		numberGlass(plate, index)
	else
		for _, obj in truck:GetChildren() do
			if not obj:IsA("BasePart") then
				continue
			end
			if obj.Name == "Body" then
				obj.Color = paint[index]
			elseif obj.Name == "Glass" then
				obj.Color = rgb(66, 93, 118)
				numberGlass(obj, index)
			elseif obj.Name == "RampEdge" then
				obj.Color = rgb(218, 159, 72)
			elseif obj.Name == "Yellow" then
				obj.Color = rgb(232, 159, 64)
			end
		end
	end
	local sign = queue:FindFirstChild("Sign")
	if not sign or not sign:IsA("BasePart") then
		return
	end
	local gui = sign:FindFirstChild("BoardGui")
	local board = gui and gui:FindFirstChild("Board")
	local strip = board and board:FindFirstChild("Strip")
	if board and board:IsA("Frame") and strip and strip:IsA("Frame") then
		board.BackgroundColor3 = rgb(29, 47, 72)
		strip.BackgroundColor3 = paint[index]
	end
	if plate then
		return
	end
	-- Подсвечиваем кузов, не меняя сигнальные маячки LobbyTruckClient.
	local anchor = Instance.new("Attachment")
	anchor.Name = "RampGlow"
	anchor.Position = Vector3.new(0, -4, 11)
	local light = Instance.new("PointLight")
	light.Range = 16
	light.Brightness = 0.6
	light.Color = rgb(255, 200, 138)
	light.Parent = anchor
	anchor.Parent = sign
end
for _, queue in root:WaitForChild("QueuePads"):GetChildren() do
	styleTruck(queue)
end

if workspace:GetAttribute("DayShift") then
	return
end

for _, group in world:GetChildren() do
	local name = group.Name
	if name ~= "Lamps" and name ~= "GardenLamps" and name ~= "BigTree" and name ~= "Plaza" and name ~= "Houses" then
		continue
	end
	for _, obj in group:GetDescendants() do
		if obj:IsA("PointLight") then
			if name == "BigTree" then
				obj.Brightness = 0.285
				obj.Range = 24
				obj.Color = rgb(255, 190, 106)
			elseif name == "Lamps" then
				obj.Brightness = 0.44
				obj.Range = 21
				obj.Color = rgb(255, 183, 103)
			end
		elseif obj:IsA("BasePart") then
			if name == "Plaza" and obj.Name == "Snow" then
				obj.Color = rgb(224, 232, 244)
			elseif obj.Name == "Light" then
				if name == "Houses" then
					obj.Color = rgb(134, 95, 66)
				elseif name == "GardenLamps" or name == "Lamps" then
					obj.Color = rgb(224, 154, 96)
				elseif name == "Plaza" then
					obj.Color = rgb(172, 133, 78)
					obj.Material = Enum.Material.Metal
				end
			end
		end
	end
end

-- Снеговик у горки смотрит на стартовый круг. Модель собрана в Folder.
local decor = root:FindFirstChild("Decor")
local snowman = decor and decor:FindFirstChild("Snowman")
local head = snowman and snowman:FindFirstChild("Head")
local nose = snowman and snowman:FindFirstChild("Nose")
local spawnPoint = workspace:FindFirstChildOfClass("SpawnLocation")
if snowman and head and head:IsA("BasePart") and nose and nose:IsA("BasePart") and spawnPoint then
	local center = head.Position
	local forward = nose.Position - center
	local toward = spawnPoint.Position - center
	local yaw = math.atan2(toward.X, toward.Z) - math.atan2(forward.X, forward.Z)
	local turn = CFrame.new(center) * CFrame.Angles(0, yaw, 0) * CFrame.new(-center)
	for _, obj in snowman:GetChildren() do
		if obj:IsA("BasePart") and obj.Anchored and not obj.CanCollide then
			obj.CFrame = turn * obj.CFrame
		end
	end
end
