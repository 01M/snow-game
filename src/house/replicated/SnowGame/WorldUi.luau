--!strict
-- Personal price plaques stay with the prompt anchor when their enamel mesh streams out.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Ui = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Ui"))
local WorldUi = {}

function WorldUi.plaque(
	anchor: BasePart,
	root: Instance,
	name: string,
	modelName: string,
	faceName: string,
	canvas: Vector2
): SurfaceGui
	local gui = Ui.new("SurfaceGui", {
		Name = name,
		Face = Enum.NormalId.Front,
		SizingMode = Enum.SurfaceGuiSizingMode.FixedSize,
		CanvasSize = canvas,
		AlwaysOnTop = false,
		LightInfluence = 0.5,
		Brightness = 1,
		MaxDistance = 40,
		Enabled = false,
		Parent = anchor,
	})
	local function bind(inst: Instance)
		local model = inst.Parent
		if
			inst:IsA("BasePart")
			and inst.Name == faceName
			and model
			and model.Name == modelName
			and model.Parent == root
		then
			gui.Adornee = inst
			gui.Enabled = true
		end
	end
	local added = root.DescendantAdded:Connect(bind)
	local removing = root.DescendantRemoving:Connect(function(inst: Instance)
		if gui.Adornee == inst then
			gui.Enabled = false
			gui.Adornee = nil :: any -- The runtime accepts nil; the engine type declares a non-nullable Instance.
		end
	end)
	gui.Destroying:Once(function()
		added:Disconnect()
		removing:Disconnect()
	end)
	for _, inst in root:GetDescendants() do
		bind(inst)
	end
	return gui
end

function WorldUi.warning(parent: Instance, top: number): Frame
	local glyph = Ui.new("Frame", {
		Name = "Warning",
		Position = UDim2.fromOffset(0, top),
		Size = UDim2.fromOffset(56, 64),
		BackgroundTransparency = 1,
		Parent = parent,
	})
	local points = { Vector2.new(28, 8), Vector2.new(4, 54), Vector2.new(52, 54) }
	for i, a in points do
		local b = points[i % #points + 1]
		local delta = b - a
		Ui.new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset((a.X + b.X) / 2, (a.Y + b.Y) / 2),
			Size = UDim2.fromOffset(delta.Magnitude, 4.5),
			Rotation = math.deg(math.atan2(delta.Y, delta.X)),
			BackgroundColor3 = Ui.Color.ink,
			BorderSizePixel = 0,
			Parent = glyph,
		}, { Ui.corner("full") })
	end
	for _, bar in { { 26, 24, 4, 16 }, { 26, 45, 4, 4 } } do
		Ui.new("Frame", {
			Position = UDim2.fromOffset(bar[1], bar[2]),
			Size = UDim2.fromOffset(bar[3], bar[4]),
			BackgroundColor3 = Ui.Color.ink,
			BorderSizePixel = 0,
			Parent = glyph,
		}, { Ui.corner("full") })
	end
	return glyph
end

return WorldUi
