--!strict
-- PassShowcaseClient: пропуска в мире (Workspace.PassShowcase) и табличка ×2 Cash у снегоплавилки.
-- Деталь с тегом ShopPass и атрибутом ShopPassKey (ключ в Shop.Passes) несёт PassPrompt; промпт открывает окно покупки Roblox.
-- У витрины ×2 есть эмалевый шильд и отдельная сигнальная линза с подписью.
-- Покупку и атрибут Pass_<Key> обрабатывает ShopServer. Тег, а не обход папки: Workspace подгружается по частям (StreamingEnabled).
local CollectionService = game:GetService("CollectionService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local shared = ReplicatedStorage:WaitForChild("Shared")
local localeModule = shared:WaitForChild("Locale")
local L = require(localeModule).t
local Shop = require(shared:WaitForChild("Shop"))
local ShopGui = require(shared:WaitForChild("Shop"):WaitForChild("Gui"))
local Ui = require(shared:WaitForChild("Ui"))
local WorldUi = require(ReplicatedStorage:WaitForChild("SnowGame"):WaitForChild("WorldUi"))
local StallSigns = require(ReplicatedStorage:WaitForChild("SnowGame"):WaitForChild("UpgradeStallSigns"))

local player = Players.LocalPlayer

local TAG = "ShopPass"
type PassInk = {
	title: TextLabel,
	detail: TextLabel,
	mark: ImageLabel,
	active: TextLabel?,
	lens: MeshPart?,
	detailInk: Color3?,
}
local signs: { [Instance]: PassInk } = {}
local ACTIVE_LENS = Color3.fromRGB(94, 182, 128)
local INACTIVE_LENS = Color3.fromRGB(97, 112, 120)

local function centeredInk(parent: SurfaceGui, name: string, top: number, height: number, maxSize: number): TextLabel
	return Ui.label({
		Name = name,
		Position = UDim2.fromScale(0.05, top),
		Size = UDim2.fromScale(0.90, height),
		Text = "",
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = Ui.Color.text,
		Parent = parent,
	}, { Ui.new("UITextSizeConstraint", { MaxTextSize = maxSize }) })
end

local function findPass(key: unknown): typeof(Shop.Passes[1])?
	for _, pass in Shop.Passes do
		if pass.Key == key then
			return pass
		end
	end
	return nil
end

local function refresh(anchor: Instance)
	local pass = findPass(anchor:GetAttribute("ShopPassKey"))
	if not pass then
		return
	end
	local owned = Shop.hasPass(player, pass.Key)

	local prompt = anchor:FindFirstChild("PassPrompt") :: ProximityPrompt?
	if prompt then
		prompt.Enabled = not owned and pass.Id ~= 0
	end

	local sign = signs[anchor]
	if sign then
		sign.title.Text = L(if sign.active then "World.X2Cash.Title" else "Shop.Pass." .. pass.Key .. ".Name")
		sign.detail.TextColor3 = sign.detailInk or Ui.Color.text
		sign.detail.Text = owned and L("Shop.Owned") or L("Shop.PassOnly")
		if sign.active then
			sign.active.Text = L(if owned then "World.X2Cash.Active" else "World.X2Cash.Inactive")
		end
		if sign.lens then
			sign.lens.Color = if owned then ACTIVE_LENS else INACTIVE_LENS
		end
		Ui.setIcon(sign.mark, owned and "Check" or "Robux")
		-- The enamel is a mesh behind a transparent SurfaceGui. Match the check to the printed ink.
		sign.mark.ImageColor3 = if owned then sign.detail.TextColor3 else Ui.Color.white
		if not owned and pass.Id ~= 0 then
			ShopGui.loadPassPrice(pass, function(price: number)
				if signs[anchor] == sign and anchor.Parent and not Shop.hasPass(player, pass.Key) then
					sign.detail.Text = L("Shop.Price", { price = Ui.number(price) })
				end
			end)
		end
	end

	local surface = anchor:FindFirstChild("SignGui")
	local signStatus = surface and surface:FindFirstChild("Status") :: TextLabel?
	if signStatus then
		signStatus.BackgroundTransparency = 0
		signStatus.BackgroundColor3 = if owned then Ui.Color.gold else Ui.Color.nightRaised
		signStatus.TextColor3 = if owned then Ui.Color.ink else Ui.Color.text
		signStatus.FontFace = Ui.Font.bold
		signStatus.TextStrokeTransparency = 1
		signStatus.Text = L(owned and "Shop.X2Sign.On" or "Shop.X2Sign.Off")
	end
end

local function bindCashDisplay(anchor: BasePart, billboard: BillboardGui, fallback: PassInk)
	local product = WorldUi.surface(anchor, "X2ProductPrint", Enum.NormalId.Front, Vector2.new(316, 118))
	local indicator = WorldUi.surface(anchor, "X2BonusPrint", Enum.NormalId.Front, Vector2.new(153, 50))
	product.LightInfluence = 0.25
	indicator.LightInfluence = 0.4
	local title = centeredInk(product, "Product", 0.02, 0.43, 53)
	local detail = centeredInk(product, "Ownership", 0.43, 0.31, 34)
	detail.FontFace = Ui.Font.bold
	detail.Position = UDim2.fromScale(0.34, 0.43)
	detail.Size = UDim2.fromScale(0.65, 0.34)
	detail.TextXAlignment = Enum.TextXAlignment.Left
	local mark = Ui.icon("Robux", {
		Position = UDim2.fromScale(0.23, 0.49),
		Size = UDim2.fromOffset(26, 26),
		Parent = product,
	})
	local scope = centeredInk(product, "Scope", 0.78, 0.18, 21)
	scope.FontFace = Ui.Font.medium
	scope.TextColor3 = Ui.Color.textSoft
	local active = centeredInk(indicator, "Activation", 0.07, 0.82, 28)
	active.TextColor3 = Ui.Color.ink
	local ink: PassInk = { title = title, detail = detail, mark = mark, active = active }

	local function bind(removing: Instance?)
		local pedestal = anchor:FindFirstChild("CashStandV2")
		local face = pedestal and pedestal:FindFirstChild("Cash_ProductFace")
		local statusFace = pedestal and pedestal:FindFirstChild("Cash_IndicatorFace")
		local lens = pedestal and pedestal:FindFirstChild("Cash_StatusLens")
		local ready = face ~= nil
			and face:IsA("MeshPart")
			and statusFace ~= nil
			and statusFace:IsA("MeshPart")
			and lens ~= nil
			and lens:IsA("MeshPart")
			and removing ~= face
			and removing ~= statusFace
			and removing ~= lens
			and removing ~= pedestal
		ink.lens = if ready then lens :: MeshPart else nil
		product.Adornee = (if ready then face else nil) :: any
		indicator.Adornee = (if ready then statusFace else nil) :: any
		product.Enabled = ready
		indicator.Enabled = ready
		billboard.Enabled = not ready
		local nextInk = if ready then ink else fallback
		if signs[anchor] ~= nextInk then
			signs[anchor] = nextInk
			refresh(anchor)
		end
	end

	local added = anchor.DescendantAdded:Connect(function(inst)
		if inst:IsA("MeshPart") or inst:IsA("Model") then
			bind()
		end
	end)
	local removed = anchor.DescendantRemoving:Connect(function(inst)
		if inst:IsA("MeshPart") or inst:IsA("Model") then
			bind(inst)
		end
	end)
	local localeChanged = localeModule:GetAttributeChangedSignal("ForceLanguage"):Connect(function()
		scope.Text = L("World.X2Cash.Scope")
		refresh(anchor)
	end)
	product.Destroying:Once(function()
		added:Disconnect()
		removed:Disconnect()
		localeChanged:Disconnect()
	end)
	scope.Text = L("World.X2Cash.Scope")
	bind()
end

local function bindPassNameplate(anchor: BasePart, billboard: BillboardGui, fallback: PassInk, key: string)
	local autoSell = key == "AutoSell"
	local modelName = if autoSell then "AutoSellDock" else "VipCrownPlinth"
	local faceName = if autoSell then "Auto_PrintFace" else "Vip_PrintFace"
	local surface = WorldUi.surface(anchor, key .. "NameplatePrint", Enum.NormalId.Front, Vector2.new(360, 118))
	surface.LightInfluence = 0.25
	surface.MaxDistance = 18
	local title = centeredInk(surface, "Product", 0.04, if autoSell then 0.36 else 0.49, 54)
	title.TextColor3 = if autoSell then Ui.Color.text else Ui.Color.ink
	local hint = if autoSell then centeredInk(surface, "Function", 0.40, 0.24, 26) else nil
	if hint then
		hint.FontFace = Ui.Font.medium
		hint.TextColor3 = Ui.Color.textSoft
	end
	local statusTop = if autoSell then 0.66 else 0.54
	local detail = centeredInk(surface, "Ownership", statusTop, 0.31, 32)
	detail.FontFace = Ui.Font.bold
	detail.Position = UDim2.fromScale(0.40, statusTop)
	detail.Size = UDim2.fromScale(0.55, 0.31)
	detail.TextXAlignment = Enum.TextXAlignment.Left
	local mark = Ui.icon("Robux", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.fromScale(0.39, statusTop + 0.155),
		Size = UDim2.fromOffset(26, 26),
		Parent = surface,
	})
	local ink: PassInk = {
		title = title,
		detail = detail,
		mark = mark,
		detailInk = if autoSell then nil else Ui.Color.ink,
	}

	local function bind(removing: Instance?)
		local model = anchor:FindFirstChild(modelName)
		local face = model and model:FindFirstChild(faceName)
		local ready = face ~= nil and face:IsA("MeshPart") and removing ~= model and removing ~= face
		surface.Adornee = (if ready then face else nil) :: any
		surface.Enabled = ready
		billboard.Enabled = not ready
		local nextInk = if ready then ink else fallback
		if signs[anchor] ~= nextInk then
			signs[anchor] = nextInk
			refresh(anchor)
		end
	end

	local function localize()
		if hint then
			hint.Text = L("World.AutoSell.FullBackpack")
		end
		refresh(anchor)
	end

	local added = anchor.DescendantAdded:Connect(function(inst)
		if inst.Name == modelName or inst.Name == faceName then
			bind()
		end
	end)
	local removed = anchor.DescendantRemoving:Connect(function(inst)
		if inst.Name == modelName or inst.Name == faceName then
			bind(inst)
		end
	end)
	local language = localeModule:GetAttributeChangedSignal("ForceLanguage"):Connect(localize)
	surface.Destroying:Once(function()
		added:Disconnect()
		removed:Disconnect()
		language:Disconnect()
	end)
	if hint then
		hint.Text = L("World.AutoSell.FullBackpack")
	end
	bind()
end

local function hook(anchor: Instance)
	local pass = findPass(anchor:GetAttribute("ShopPassKey"))
	local prompt = anchor:WaitForChild("PassPrompt", 5) :: ProximityPrompt?
	local model = anchor.Parent
	if model then
		-- The coin's short x2 inscription is part of the showcase too.
		for _, label in model:GetDescendants() do
			if label:IsA("TextLabel") and label:FindFirstAncestorWhichIsA("SurfaceGui") then
				label.FontFace = Ui.Font.heavy
				label.TextStrokeColor3 = Ui.Color.outline
				for _, child in label:GetChildren() do
					if child:IsA("UIStroke") then
						child.Color = Ui.Color.outline
					end
				end
			end
		end
	end
	local billboard = (
		if anchor.Name == "PassAnchor"
			then anchor:WaitForChild("PassBillboard", 5)
			else anchor:FindFirstChild("PassBillboard")
	) :: BillboardGui?
	if pass and pass.Key == "BigBackpack" and anchor:IsA("BasePart") then
		if billboard then
			billboard.Enabled = false
		end
		local tag = StallSigns.productTag(anchor)
		signs[anchor] = { title = tag.title, detail = tag.detail, mark = tag.mark, detailInk = Ui.Color.ink }
		localeModule:GetAttributeChangedSignal("ForceLanguage"):Connect(function()
			if anchor.Parent then
				refresh(anchor)
			end
		end)
	elseif pass and billboard then
		WorldUi.billboard(billboard, Vector2.new(2.8, 0.95), Vector3.new(0, 1.1, 0), 14)
		local sign = WorldUi.sign(billboard, "", "")
		sign.title.Size = UDim2.fromScale(0.9, 0.42)
		sign.detail.Position = UDim2.fromScale(0.25, 0.53)
		sign.detail.Size = UDim2.fromScale(0.67, 0.37)
		sign.mark.Position = UDim2.fromScale(0.08, 0.56)
		sign.mark.Size = UDim2.fromScale(0.14, 0.3)
		sign.status.Visible = false
		local ink: PassInk = { title = sign.title, detail = sign.detail, mark = sign.mark }
		signs[anchor] = ink
		if pass.Key == "X2Cash" and anchor.Name == "PassAnchor" and anchor:IsA("BasePart") then
			bindCashDisplay(anchor, billboard, ink)
		elseif (pass.Key == "AutoSell" or pass.Key == "VIP") and anchor:IsA("BasePart") then
			bindPassNameplate(anchor, billboard, ink, pass.Key)
		end
	end
	local surface = anchor:FindFirstChild("SignGui") :: SurfaceGui?
	if surface then
		surface.LightInfluence = 0
		surface.CanvasSize = Vector2.new(540, 150)
		local label = surface:FindFirstChild("Status") :: TextLabel?
		if label then
			for _, child in label:GetChildren() do
				if child:IsA("UIStroke") then
					child:Destroy()
				end
			end
			Ui.border(Ui.Stroke.chip).Parent = label
		end
	end
	if pass and prompt then
		-- Some placed prompts have locale attributes but were missing the Localized tag.
		WorldUi.prompt(prompt)
		prompt.Triggered:Connect(function()
			MarketplaceService:PromptGamePassPurchase(player, pass.Id)
		end)
		player:GetAttributeChangedSignal("Pass_" .. pass.Key):Connect(function()
			if anchor.Parent then
				refresh(anchor)
			end
		end)
	end
	refresh(anchor)
end

CollectionService:GetInstanceAddedSignal(TAG):Connect(hook)
CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(anchor)
	signs[anchor] = nil
end)
for _, anchor in CollectionService:GetTagged(TAG) do
	task.spawn(hook, anchor)
end
