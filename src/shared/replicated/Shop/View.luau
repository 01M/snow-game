--!strict
-- Shop-only composition. Ui.window still owns fit, modality, motion and close/gamepad B.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local Ui = require(ReplicatedStorage.Shared.Ui)
local L = require(ReplicatedStorage.Shared.Locale).t
local Shop = require(script.Parent)

local View = {}
export type Entry = {
	item: any,
	isPass: boolean,
	card: GuiObject,
	illustration: ImageLabel,
	stamp: Frame,
	title: TextLabel,
	desc: TextLabel,
	meta: TextLabel,
	priceButton: Ui.PriceButton,
	priceText: TextLabel,
	priceIcon: ImageLabel,
	action: TextLabel,
	price: number?,
	priceState: string,
	state: string,
	row: number,
	col: number,
}
export type ShopView = {
	window: Ui.Window,
	entries: { Entry },
	layout: () -> (),
	render: (Entry, string, number?, boolean) -> (),
	setPreview: (boolean) -> (),
	setStatus: (string, string, string) -> (),
	activeTab: () -> string,
}

local GAP, GUTTER, SIDE = 12, 8, 16
local SPREAD_GAP = 24
local BUTTON_W = 174
local CASH_LEFT = 114
local INK = Color3.fromHex("542F1D")
local BODY_INK = Color3.fromHex("694D39")
local STAMP_INK = Color3.fromHex("256148")
-- The desktop canvas reserves comfortable margins around a content-sized panel. Its Size/UIScale
-- are never overwritten after Ui.window.fit; there is no second UIScale on the visible panel.
type Profile = {
	width: number,
	maxH: number,
	header: number,
	nav: number,
	footer: number,
	row: number,
	icon: number,
	left: number,
	descTop: number,
	button: number,
}
local PROFILE: { [string]: Profile } = {
	normal = {
		width = 1016,
		maxH = 626,
		header = 80,
		nav = 72,
		footer = 64,
		row = 176,
		icon = 134,
		left = 160,
		descTop = 46,
		button = 54,
	},
	compact = {
		width = 964,
		maxH = 472,
		header = 62,
		nav = 64,
		footer = 54,
		row = 136,
		icon = 108,
		left = 132,
		descTop = 36,
		button = 57,
	},
	portrait = {
		width = 418,
		maxH = 778,
		header = 70,
		nav = 72,
		footer = 74,
		row = 174,
		icon = 92,
		left = 116,
		descTop = 46,
		button = 55,
	},
	narrow = {
		width = 784,
		maxH = 440,
		header = 62,
		nav = 64,
		footer = 54,
		row = 113,
		icon = 88,
		left = 118,
		descTop = 42,
		button = 56,
	},
}

local function metadata(item: any, isPass: boolean): string
	if isPass then
		return L("Shop.Permanent")
	end
	if item.BlizzardMinutes then
		return L("Shop.UpToMinutes", { n = item.BlizzardMinutes })
	end
	if item.BoostMinutes then
		return L("Shop.Minutes", { n = item.BoostMinutes })
	end
	return L("Shop.ThisMatch")
end

local function makeEntry(parent: Instance, item: any, isPass: boolean, order: number, onBuy: (Entry) -> ()): Entry
	local prefix = if isPass then "Shop.Pass." else "Shop.Product."
	local card: Frame = Ui.new("Frame", {
		Name = item.Key,
		LayoutOrder = order,
		BackgroundTransparency = 1,
		Parent = parent,
	})
	Ui.art("Etching", {
		Name = "Etching",
		Size = UDim2.fromScale(1, 1),
		ScaleType = Enum.ScaleType.Stretch,
		ImageTransparency = 0.14,
		Parent = card,
	})
	local illustration = Ui.icon(item.Icon .. "Art", {
		Name = "Icon",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 14, 0.5, 0),
		Parent = card,
	})
	local title = Ui.label({
		Name = "Title",
		Text = L(prefix .. item.Key .. ".Name"),
		TextColor3 = INK,
		TextScaled = true,
		Parent = card,
	}, { Ui.new("UITextSizeConstraint", { MinTextSize = 16, MaxTextSize = 24 }) })
	local desc = Ui.label({
		Name = "Description",
		Text = L(prefix .. item.Key .. ".Desc"),
		TextSize = 18,
		FontFace = Ui.Font.medium,
		TextColor3 = BODY_INK,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		Parent = card,
	})
	local meta = Ui.label({
		Name = "Term",
		Text = metadata(item, isPass),
		TextSize = 17,
		TextColor3 = Ui.Color.goldDark,
		AnchorPoint = Vector2.new(0, 0.5),
		Size = UDim2.fromOffset(84, 24),
		Parent = card,
	})
	-- The double impression sits behind the live control, outside its price list layout.
	local stamp: Frame = Ui.new("Frame", {
		Name = "OwnedStamp",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Rotation = -4,
		Visible = false,
		Parent = card,
	}, { Ui.corner(5), Ui.border(2, STAMP_INK) })
	Ui.new("Frame", {
		Name = "InnerRule",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(4, 4),
		Size = UDim2.new(1, -8, 1, -8),
		Parent = stamp,
	}, { Ui.corner(2), Ui.border(1, STAMP_INK) })
	local priceButton = Ui.priceButton("Robux", {
		Name = "Buy",
		Text = L("Shop.Loading"),
		Kind = "primary",
		TextSize = 24,
		IconSize = 26,
		Size = UDim2.fromOffset(BUTTON_W, PROFILE.normal.button),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Parent = card,
	})
	local button = priceButton.button
	local priceIcon = button:FindFirstChild("Icon") :: ImageLabel
	local priceText = button:FindFirstChild("Text") :: TextLabel
	priceIcon.AnchorPoint = Vector2.zero
	priceIcon.LayoutOrder = 2
	priceText.LayoutOrder = 3
	priceText.AnchorPoint = Vector2.zero
	priceText.TextWrapped = false
	local action = Ui.label({
		Name = "Action",
		Text = L("Shop.Buy"),
		TextSize = 18,
		TextColor3 = Ui.Color.white,
		Size = UDim2.fromOffset(0, 32),
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = 1,
		Parent = button,
	})
	Ui.new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 6),
		Parent = button,
	})
	Ui.new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), Parent = button })
	local entry: Entry = {
		item = item,
		isPass = isPass,
		card = card,
		illustration = illustration,
		stamp = stamp,
		title = title,
		desc = desc,
		meta = meta,
		priceButton = priceButton,
		priceText = priceText,
		priceIcon = priceIcon,
		action = action,
		price = nil,
		priceState = "loading",
		state = "loading",
		row = 0,
		col = 0,
	}
	button.Activated:Connect(function()
		onBuy(entry)
	end)
	return entry
end

local function makeScroll(parent: Instance, name: string): ScrollingFrame
	local scroll: ScrollingFrame = Ui.new("ScrollingFrame", {
		Name = name,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Visible = false,
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = Ui.Color.inkSoft,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		ClipsDescendants = true,
		Parent = parent,
	})
	Ui.new("UIPadding", {
		PaddingLeft = UDim.new(0, GUTTER + 8),
		PaddingRight = UDim.new(0, GUTTER),
		PaddingTop = UDim.new(0, GUTTER),
		PaddingBottom = UDim.new(0, GUTTER),
		Parent = scroll,
	})
	Ui.new("UIListLayout", { Padding = UDim.new(0, GAP), SortOrder = Enum.SortOrder.LayoutOrder, Parent = scroll })
	return scroll
end

function View.new(isMatch: boolean, onBuy: (Entry) -> (), onOpen: () -> ()): ShopView
	local layout = function() end
	local window = Ui.window({
		Name = "ShopGui",
		Title = L("Shop.Title"),
		Icon = "Shop",
		Size = Vector2.new(1280, 768),
		Compact = Vector2.new(1000, 472),
		Narrow = Vector2.new(820, 448),
		Portrait = Vector2.new(432, 780),
		OnLayout = function()
			layout()
		end,
		OnOpen = function()
			layout()
			onOpen()
		end,
	})
	local root = window.root
	local header = root:FindFirstChild("Header") :: Frame

	local body = window.body
	local panel: Frame = Ui.new("Frame", {
		Name = "Panel",
		BackgroundColor3 = root.BackgroundColor3,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(1000, 540),
		ClipsDescendants = false,
		SelectionGroup = true,
		SelectionBehaviorUp = Enum.SelectionBehavior.Stop,
		SelectionBehaviorDown = Enum.SelectionBehavior.Stop,
		SelectionBehaviorLeft = Enum.SelectionBehavior.Stop,
		SelectionBehaviorRight = Enum.SelectionBehavior.Stop,
	})
	-- Move the existing chrome, corner and stroke, preserving the shared window's look and references.
	for _, child in root:GetChildren() do
		if not child:IsA("UIScale") then
			child.Parent = panel
		end
	end
	root.BackgroundTransparency = 1
	panel.Parent = root

	local headerTitle = header:FindFirstChild("Title") :: TextLabel
	headerTitle.AnchorPoint = Vector2.new(0.5, 0.5)
	headerTitle.Position = UDim2.new(0.5, 0, 0.5, 4)
	headerTitle.TextColor3 = INK
	headerTitle.TextXAlignment = Enum.TextXAlignment.Center
	local ornaments = {}
	for _, side in { -1, 1 } do
		ornaments[side] = Ui.art("Flourish", {
			Name = "Flourish",
			AnchorPoint = Vector2.new(if side < 0 then 1 else 0, 0.5),
			Parent = header,
		})
	end
	local previewTag = Ui.label({
		Name = "Preview",
		Text = L("Shop.PreviewShort"),
		TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = Ui.Color.ink,
		BackgroundTransparency = 0,
		BackgroundColor3 = Ui.Color.goldLight,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -84, 0.5, 0),
		Size = UDim2.fromOffset(186, 26),
		Visible = false,
		ZIndex = 7,
		Parent = header,
	}, { Ui.corner(Ui.Radius.tag) })
	local crease: Frame = Ui.new("Frame", {
		Name = "Binding",
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = INK,
		BorderSizePixel = 0,
		Visible = false,
		Parent = body,
	}, {
		Ui.new("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.37, 0.91),
				NumberSequenceKeypoint.new(0.5, 0.61),
				NumberSequenceKeypoint.new(0.54, 0.9),
				NumberSequenceKeypoint.new(1, 1),
			}),
		}),
	})
	local passes, products = makeScroll(body, "Passes"), makeScroll(body, "Products")
	local entries: { Entry } = {}
	for i, item in Shop.Passes do
		if item.Id ~= 0 then
			table.insert(entries, makeEntry(passes, item, true, i, onBuy))
		end
	end
	for i, item in Shop.Products do
		if Shop.isOffered(item, isMatch) then
			table.insert(entries, makeEntry(products, item, false, i, onBuy))
		end
	end
	local hint = Ui.label({
		Name = "Category",
		FontFace = Ui.Font.medium,
		TextColor3 = BODY_INK,
		TextWrapped = true,
		Parent = body,
	})
	-- A clipped catalogue can present exactly two whole items. The page edge
	-- shows the visible range even while the native scroll bar has faded.
	local pageRange = Ui.label({
		Name = "PageRange",
		AnchorPoint = Vector2.new(1, 0.5),
		Text = "",
		TextSize = 18,
		FontFace = Ui.Font.numbers,
		TextColor3 = Ui.Color.woodDark,
		TextXAlignment = Enum.TextXAlignment.Right,
		Size = UDim2.fromOffset(102, 34),
		Visible = false,
		Parent = body,
	})
	local active = "Passes"
	local tabs = Ui.tabs(body, {
		{ Id = "Passes", Text = L("Shop.Section.Passes"), Icon = "VipArt" },
		{ Id = "Products", Text = L("Shop.Section.Products"), Icon = "ShopArt" },
	}, function(id)
		local turn = active ~= id
		active = id
		layout()
		if turn then
			local sizing = PROFILE[window.layout()]
			Ui.Motion.turnPage(body, id == "Products", sizing.nav, sizing.footer)
		end
		onOpen()
	end)
	tabs.setMode("row")
	tabs.select(active)
	local message = Ui.pill({ Name = "Status", BackgroundTransparency = 1, Parent = body })
	local messageBorder = message:FindFirstChildOfClass("UIStroke") :: UIStroke
	messageBorder.Enabled = false
	local messageIcon = Ui.icon("Robux", {
		Name = "Icon",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 12, 0.5, 0),
		Size = UDim2.fromOffset(30, 30),
		Parent = message,
	})
	local messageIconScale: UIScale = Ui.new("UIScale", { Parent = messageIcon })
	local messageText = Ui.label({
		Name = "Text",
		Position = UDim2.fromOffset(52, 0),
		Size = UDim2.new(1, -64, 1, 0),
		TextSize = 20,
		FontFace = Ui.Font.bold,
		TextColor3 = Ui.Color.ink,
		TextWrapped = true,
		Parent = message,
	})
	local rows: { Frame } = {}
	local visible: { Entry } = {}
	local function updatePage()
		if not pageRange.Visible then
			return
		end
		local scroll = if active == "Passes" then passes else products
		local top = scroll.AbsolutePosition.Y
		local bottom = top + scroll.AbsoluteWindowSize.Y
		local first, last = #visible, 0
		for i, entry in visible do
			local y = entry.card.AbsolutePosition.Y
			local h = entry.card.AbsoluteSize.Y
			if y + h * 0.65 > top and y + h * 0.35 < bottom then
				first = math.min(first, i)
				last = i
			end
		end
		pageRange.Text = if last == 0
			then ""
			elseif first == last then string.format("%d / %d", first, #visible)
			else string.format("%d–%d / %d", first, last, #visible)
	end
	for _, scroll in { passes, products } do
		scroll:GetPropertyChangedSignal("CanvasPosition"):Connect(updatePage)
		scroll:GetPropertyChangedSignal("AbsoluteWindowSize"):Connect(updatePage)
	end
	local geometry = ""
	local isPreview = false
	local textHeights: { [string]: number } = {}
	local descriptionHeights: { [Entry]: number } = {}
	local function textHeight(entry: Entry, width: number): number
		local key = entry.desc.Text .. "|" .. tostring(entry.desc.TextSize) .. "|" .. tostring(width)
		if textHeights[key] then
			return textHeights[key]
		end
		local params = Instance.new("GetTextBoundsParams")
		params.Font, params.Size, params.Text, params.Width =
			entry.desc.FontFace, entry.desc.TextSize, entry.desc.Text, width
		local ok, bounds = pcall(TextService.GetTextBoundsAsync, TextService, params)
		params:Destroy()
		local height = if ok then math.ceil(bounds.Y) else 60
		textHeights[key] = height
		return height
	end

	local function scrollToSelection()
		local selected = GuiService.SelectedObject
		local scroll = if active == "Passes" then passes else products
		if not window.isOpen() or not selected or not selected:IsDescendantOf(scroll) then
			return
		end
		local margin = 8 * (root:FindFirstChildOfClass("UIScale") :: UIScale).Scale
		local bounds: GuiObject = selected
		for _, entry in visible do
			if selected:IsDescendantOf(entry.card) then
				bounds = entry.card
				break
			end
		end
		local top = bounds.AbsolutePosition.Y - scroll.AbsolutePosition.Y
		local bottom = top + bounds.AbsoluteSize.Y
		local delta = if top < margin
			then top - margin
			elseif bottom > scroll.AbsoluteWindowSize.Y - margin then bottom - scroll.AbsoluteWindowSize.Y + margin
			else 0
		if delta ~= 0 then
			scroll.CanvasPosition += Vector2.new(0, delta)
		end
	end

	local function navigate()
		local tab = tabs.buttons[active]
		window.setDefaultSelection(tab)
		window.closeButton.NextSelectionDown = tab
		window.closeButton.NextSelectionLeft = tab
		window.closeButton.NextSelectionUp = tab
		window.closeButton.NextSelectionRight = tab
		for id, button in tabs.buttons do
			local other = tabs.buttons[if id == "Passes" then "Products" else "Passes"]
			button.NextSelectionUp = window.closeButton
			button.NextSelectionDown = if visible[1] then visible[1].priceButton.button else window.closeButton
			button.NextSelectionLeft = other
			button.NextSelectionRight = other
		end
		for _, entry in visible do
			local button = entry.priceButton.button
			local above: Entry? = nil
			local below: Entry? = nil
			local left: Entry? = nil
			local right: Entry? = nil
			for _, candidate in visible do
				if
					candidate.row == entry.row - 1
					and (not above or math.abs(candidate.col - entry.col) < math.abs(above.col - entry.col))
				then
					above = candidate
				end
				if
					candidate.row == entry.row + 1
					and (not below or math.abs(candidate.col - entry.col) < math.abs(below.col - entry.col))
				then
					below = candidate
				end
				if candidate.row == entry.row and candidate.col == entry.col - 1 then
					left = candidate
				end
				if candidate.row == entry.row and candidate.col == entry.col + 1 then
					right = candidate
				end
			end
			button.NextSelectionUp = if above then above.priceButton.button else tab
			button.NextSelectionDown = if below then below.priceButton.button else window.closeButton
			button.NextSelectionLeft = if left then left.priceButton.button else tab
			button.NextSelectionRight = if right then right.priceButton.button else window.closeButton
		end
		local selected = GuiService.SelectedObject
		if
			selected
			and selected:IsDescendantOf(panel)
			and not selected:IsDescendantOf(header)
			and not selected:IsDescendantOf(tabs.frame)
		then
			local scroll = if active == "Passes" then passes else products
			if not selected:IsDescendantOf(scroll) and selected ~= window.closeButton then
				GuiService.SelectedObject = tab
			end
		end
	end

	local function cardGeometry(entry: Entry, cash: boolean, mode: string)
		local p = PROFILE[mode]
		local desktop, narrow = mode == "normal", mode == "narrow"
		local portrait = mode == "portrait"
		local illustrationSize = if cash then 90 else p.icon
		local left = if cash then CASH_LEFT else p.left
		local right = if narrow then BUTTON_W + 40 else 20
		entry.illustration.Size = UDim2.fromOffset(illustrationSize, illustrationSize)
		entry.title.Position = UDim2.fromOffset(left, if portrait then 16 elseif desktop or narrow then 12 else 8)
		entry.title.Size = UDim2.new(1, -left - right, 0, if desktop then 30 else 26)
		local titleLimit = entry.title:FindFirstChildOfClass("UITextSizeConstraint") :: UITextSizeConstraint
		titleLimit.MaxTextSize = if desktop then 24 else 21
		entry.desc.Position = UDim2.fromOffset(left, p.descTop)
		entry.desc.Size = UDim2.new(1, -left - right, 0, descriptionHeights[entry] or 44)
		local footerY = -p.button / 2 - (if portrait then 19 elseif desktop then 16 else 12)
		entry.meta.Visible = not entry.isPass and not cash and not (portrait and entry.item.Cash ~= nil)
		entry.meta.TextXAlignment = if portrait then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left
		entry.meta.Position = if portrait
			then UDim2.new(0, 18, 1, -28)
			elseif narrow then UDim2.new(0, left, 1, -22)
			else UDim2.new(0, left + BUTTON_W + 12, 1, footerY)
		local button = entry.priceButton.button
		button.Position = if narrow
			then UDim2.new(1, -20 - BUTTON_W / 2, 0.5, 0)
			else UDim2.new(0, left + BUTTON_W / 2, 1, footerY)
		button.Size = UDim2.fromOffset(BUTTON_W, p.button)
		entry.stamp.Position = button.Position
		entry.stamp.Size = UDim2.fromOffset(148, if desktop then 42 else 38)
	end

	layout = function()
		local mode = window.layout()
		local p = PROFILE[mode]
		local desktop = mode == "normal"
		local portrait = mode == "portrait"

		local selected: { Entry } = {}
		for _, entry in entries do
			if
				entry.isPass == (active == "Passes")
				and not (entry.item.BlizzardMinutes and workspace:GetAttribute("BlizzardOfferClosed"))
			then
				table.insert(selected, entry)
			end
		end
		local single = #selected == 1
		local width = if desktop and single then 680 else p.width
		local headerH, navH = p.header, p.nav
		local key = mode .. active .. tostring(width) .. "/" .. tostring(#selected)
		local heights: { number } = {}
		local groups: { { Entry } } = {}
		if desktop and active == "Products" and #selected == 5 then
			groups = { { selected[1], selected[2], selected[3] }, { selected[4], selected[5] } }
		else
			local columns = if mode == "narrow" or portrait or single then 1 else 2
			for i = 1, #selected, columns do
				local group: { Entry } = {}
				for j = i, math.min(i + columns - 1, #selected) do
					table.insert(group, selected[j])
				end
				table.insert(groups, group)
			end
		end
		-- A crease belongs only between two continuous pages. The cash trio
		-- in a match, a lone lobby item and phones use a single sheet.
		local spread = #groups > 0
		for _, group in groups do
			if #group ~= 2 then
				spread = false
				break
			end
		end
		local columnGap = if spread then SPREAD_GAP else GAP
		for _, group in groups do
			local height: number = p.row
			local cardW = (width - SIDE * 2 - GUTTER * 2 - 16 - columnGap * (#group - 1)) / #group
			local left = if desktop and #group == 3 then CASH_LEFT else p.left
			local available = math.floor(cardW) - left - (if mode == "narrow" then BUTTON_W + 40 else 20)
			local reserve = if mode == "narrow" then 36 else p.button + (if desktop or portrait then 26 else 18)
			for _, entry in group do
				entry.desc.TextSize = if desktop then 18 else 16
				local textH = textHeight(entry, available)
				descriptionHeights[entry] = textH
				height = math.max(height, p.descTop + textH + reserve)
			end
			table.insert(heights, height)
		end
		local contentH = GUTTER * 2 + math.max(0, #groups - 1) * GAP
		for _, height in heights do
			contentH += height
		end
		local panelH = math.min(p.maxH, headerH + navH + contentH + p.footer)
		panel.Size = UDim2.fromOffset(width, panelH)
		header.Size = UDim2.new(1, 0, 0, headerH)
		local titleWidth = if desktop then 212 else 180
		headerTitle.Size = UDim2.fromOffset(titleWidth, headerH - 12)
		local headerLimit = headerTitle:FindFirstChildOfClass("UITextSizeConstraint") :: UITextSizeConstraint
		headerLimit.MaxTextSize = if desktop then 40 else 32
		for side, ornament in ornaments do
			ornament.Visible = not isPreview and not portrait
			ornament.Position = UDim2.new(0.5, side * (titleWidth / 2 + 8), 0.5, 4)
			ornament.Size = if desktop and not single then UDim2.fromOffset(156, 40) else UDim2.fromOffset(110, 28)
		end
		headerTitle.Visible = not (isPreview and portrait)
		previewTag.Visible = isPreview
		previewTag.Position = if portrait
			then UDim2.new(0.5, if single then 72 else 88, 0.5, 4)
			else UDim2.new(1, -80, 0.5, 4)
		previewTag.Size = UDim2.fromOffset(if single then 144 else 176, 36)
		previewTag.TextWrapped = true
		window.closeButton.Position = UDim2.new(1, -44, 0, headerH / 2 + 4)
		body.Position = UDim2.fromOffset(0, headerH)
		body.Size = UDim2.new(1, 0, 1, -headerH)
		crease.Visible = spread
		crease.Position = UDim2.new(0.5, 0, 0, navH)
		crease.Size = UDim2.new(0, SPREAD_GAP, 1, -navH - p.footer)
		for _, scroll in { passes, products } do
			scroll.Position = UDim2.fromOffset(SIDE, navH)
			scroll.Size = UDim2.new(1, -SIDE * 2, 1, -navH - p.footer)
			scroll.Visible = (scroll == passes) == (active == "Passes")
			if scroll.Visible then
				local overflow = contentH > panelH - headerH - navH - p.footer + 0.5
				scroll.ScrollingEnabled = overflow
				pageRange.Visible = overflow and not desktop
				pageRange.Position = if portrait
					then UDim2.fromOffset(104, -headerH / 2 + 4)
					else UDim2.new(1, -34, 0, navH / 2)
				scroll.ScrollBarThickness = if overflow then 8 else 0
				scroll.ScrollBarImageTransparency = if overflow then 0 else 1
				if not overflow then
					scroll.CanvasPosition = Vector2.zero
				end
			end
		end
		local tabH = if desktop then 60 else 59
		tabs.frame.Position = UDim2.fromOffset(if portrait then (width - 364) / 2 else 32, (navH - tabH) / 2)
		tabs.frame.Size = UDim2.fromOffset(364, tabH)
		local list = tabs.frame:FindFirstChildOfClass("UIListLayout") :: UIListLayout
		list.Padding = UDim.new(0, 12)
		for id, button in tabs.buttons do
			button.Size = UDim2.fromOffset(176, if id == active then tabH else tabH - 3)
			local icon = button:FindFirstChild("Icon") :: ImageLabel
			local size = if desktop then 40 else 34
			icon.Size = UDim2.fromOffset(size, size)
			icon.Position = UDim2.new(0, 12, 0.5, 0)
			local label = button:FindFirstChild("Label") :: TextLabel
			label.Position = UDim2.new(0, size + 20, 0, 0)
			label.Size = UDim2.new(1, -size - 30, 1, 0)
		end
		hint.Visible = not portrait
		hint.TextSize = 18
		hint.Position = UDim2.fromOffset(418, 0)
		hint.Size = UDim2.new(1, if pageRange.Visible then -562 else -450, 0, navH)
		hint.Text = L(
			if active == "Passes" then "Shop.PassesShort" elseif isMatch then "Shop.ProductsShort" else "Shop.BoostShort"
		)
		message.AnchorPoint = Vector2.new(0, 1)
		message.Position = UDim2.new(0, 24, 1, -10)
		message.Size = UDim2.new(1, -48, 0, p.footer - 12)
		messageText.TextSize = if desktop then 18 else 17
		if key ~= geometry then
			geometry = key
			for _, entry in entries do
				entry.card.Parent = if entry.isPass then passes else products
				entry.card.Visible = false
			end
			for _, row in rows do
				row:Destroy()
			end
			table.clear(rows)
			visible = selected
			local scroll = if active == "Passes" then passes else products
			for i, group in groups do
				local row: Frame = Ui.new("Frame", {
					Name = "Row" .. i,
					Size = UDim2.new(1, -8, 0, heights[i]),
					BackgroundTransparency = 1,
					LayoutOrder = i,
					Parent = scroll,
				})
				Ui.new("UIListLayout", {
					FillDirection = Enum.FillDirection.Horizontal,
					Padding = UDim.new(0, columnGap),
					SortOrder = Enum.SortOrder.LayoutOrder,
					Parent = row,
				})
				table.insert(rows, row)
				for j, entry in group do
					entry.row, entry.col = i, j
					entry.card.Parent = row
					entry.card.Visible = true
					entry.card.Size = UDim2.new(1 / #group, -columnGap * (#group - 1) / #group, 1, 0)
					cardGeometry(entry, desktop and #group == 3, mode)
				end
			end
		end
		for i, row in rows do
			row.Size = UDim2.new(1, -8, 0, heights[i])
		end
		navigate()
		task.defer(scrollToSelection)
		task.defer(updatePage)
	end

	local function render(entry: Entry, state: string, price: number?, busy: boolean)
		entry.state = state
		local button, text = entry.priceButton.button, entry.priceText
		entry.action.Visible = state == "ready"
		text.AutomaticSize = if state == "ready" or state == "owned"
			then Enum.AutomaticSize.X
			else Enum.AutomaticSize.None
		text.Size = if state == "ready" or state == "owned" then UDim2.fromOffset(0, 32) else UDim2.fromOffset(116, 46)
		text.TextWrapped = state ~= "ready" and state ~= "owned"
		text.TextSize = if state == "ready" then 22 elseif state == "owned" then 20 else 17
		local owned = state == "owned"
		entry.stamp.Visible = owned
		button.Rotation = if owned then entry.stamp.Rotation else 0
		button.BackgroundTransparency = if owned then 1 else 0
		local edge = button:FindFirstChildOfClass("UIStroke")
		if edge then
			edge.Enabled = not owned
		end
		if owned then
			entry.priceButton.set("owned", L("Shop.Owned"))
			entry.priceIcon.ImageColor3 = STAMP_INK
			text.TextColor3 = STAMP_INK
		elseif state == "ready" then
			entry.priceButton.set("buy", Ui.number(price or 0))
		elseif state == "error" then
			entry.priceButton.set("need", L("Shop.RetryPrice"))
			Ui.setKind(button, "secondary")
		else
			entry.priceButton.set(
				"locked",
				L(
					if state == "pending"
						then "Shop.Pending"
						elseif state == "unavailable" then "Shop.Unavailable"
						else "Shop.Loading"
				)
			)
			Ui.setIcon(entry.priceIcon, if state == "unavailable" then "Lock" else "ClockArt")
		end
		if busy and state == "ready" then
			Ui.setKind(button, "disabled")
		end
		entry.action.TextColor3 = text.TextColor3

		-- Owned/unavailable states remain focusable so controller users can read and scroll every card.
		-- The Shop controller guards every activation; a disabled state never issues a payment request.
		button.Selectable = true
	end

	local lastMessage = ""
	local function setStatus(text: string, kind: string, icon: string)
		messageText.Text = text
		Ui.setIcon(messageIcon, if icon == "Clock" or icon == "Vip" or icon == "Shop" then icon .. "Art" else icon)
		message.BackgroundTransparency = if kind == "idle" then 1 else 0
		messageBorder.Enabled = kind ~= "idle"
		message.BackgroundColor3 = if kind == "error"
			then Ui.Color.red
			elseif kind == "reward" then Ui.Color.gold
			else Ui.Color.nightRaised
		messageText.TextColor3 = if kind == "idle" or kind == "reward" then Ui.Color.ink else Ui.Color.white
		if messageIcon.Image == Ui.ATLAS then
			messageIcon.ImageColor3 = messageText.TextColor3
		end
		if text ~= lastMessage then
			lastMessage = text
			if kind ~= "idle" then
				Ui.Motion.pop(messageIconScale)
			end
		end
	end
	if isMatch then
		workspace:GetAttributeChangedSignal("BlizzardOfferClosed"):Connect(layout)
	end
	GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(scrollToSelection)
	passes:GetPropertyChangedSignal("AbsoluteWindowSize"):Connect(scrollToSelection)
	products:GetPropertyChangedSignal("AbsoluteWindowSize"):Connect(scrollToSelection)
	layout()
	return {
		window = window,
		entries = entries,
		layout = layout,
		render = render,
		activeTab = function()
			return active
		end,
		setPreview = function(value: boolean)
			isPreview = value
			layout()
		end,
		setStatus = setStatus,
	}
end

return View
