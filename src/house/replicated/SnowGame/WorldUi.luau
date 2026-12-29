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
		LightInfluence = 0.23,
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

-- The cut corners, enamel ground and brass lip belong to the mesh. Keep the ink
-- clear of the lip even when the longest translated name has to scale down.
local parchment = Color3.fromRGB(255, 242, 207)
local gold = Color3.fromRGB(255, 211, 132)
local sage = Color3.fromRGB(169, 236, 191)

function WorldUi.pricePrint(gui: SurfaceGui): (string, number?, string?, boolean) -> ()
	local width = gui.CanvasSize.X
	local function lettering(name: string, size: number, colour: Color3)
		return Ui.label({
			Name = name,
			Text = "",
			FontFace = Ui.Font.heavy,
			TextScaled = true,
			TextColor3 = colour,
			TextXAlignment = Enum.TextXAlignment.Center,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Parent = gui,
		}, { Ui.new("UITextSizeConstraint", { MaxTextSize = size }) })
	end

	local title = lettering("Title", 64, parchment)
	title.Size = UDim2.fromOffset(width - 86, 73)
	title.Position = UDim2.new(0.5, 0, 0, 40)
	local coin = Ui.icon("CashArt", {
		Name = "Coin",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(63, 63),
		Parent = gui,
	})
	local price = lettering("Price", 65, gold)
	local status = lettering("Status", 47, sage)
	local ornaments = {}
	for _, side in { -1, 1 } do
		table.insert(
			ornaments,
			Ui.icon("Flourish", {
				Name = "Scroll",
				Position = UDim2.new(0.5, side * width * 0.294, 0, 108),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Size = UDim2.fromOffset(width * 0.205, 48),
				Parent = gui,
			})
		)
	end

	return function(name: string, amount: number?, note: string?, owned: boolean)
		title.Text = name
		local both = amount ~= nil and note ~= nil
		local digits = amount and Ui.number(amount) or ""
		local span = math.clamp(#digits * 39, 68, 174)
		local x = if both then width * 0.274 else width / 2
		coin.Position = UDim2.fromOffset(x - span / 2 - 3, 108)
		price.Position = UDim2.fromOffset(x + 33, 108)
		price.Size = UDim2.fromOffset(span + 4, 70)
		price.Text = digits
		coin.Visible = amount ~= nil
		price.Visible = amount ~= nil
		price.TextColor3 = if owned then parchment else gold
		status.Position = UDim2.new(if both then 0.716 else 0.5, 0, 0, 108)
		status.Size = UDim2.fromOffset(if both then width * 0.429 else width - 190, 62)
		status.Text = note or ""
		status.Visible = note ~= nil
		status.TextColor3 = if owned then gold else sage
		for _, ornament in ornaments do
			ornament.Visible = not note and span <= width * 0.38 - 75
		end
	end
end

return WorldUi
