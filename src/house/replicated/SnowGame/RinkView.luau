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

return RinkView
