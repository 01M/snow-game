--!strict
-- The three adjacent prints are rendered directly from the UI's vector artwork.
-- Four pixels of the neighboring image on either side keep filtered edges clean.
local housePanels = { "rbxassetid://78072205743818", "rbxassetid://97843230953230", "rbxassetid://82214632461672" }
local lobbyPanels = { "rbxassetid://114362384952689", "rbxassetid://138403568128629", "rbxassetid://88526549089986" }
local tileWidth = 1016
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local TweenService = game:GetService("TweenService")
local gold = Color3.fromRGB(255, 207, 123)
local cream = Color3.fromRGB(255, 246, 220)

local function lettering(
	parent: Frame,
	text: string,
	font: Enum.Font,
	color: Color3,
	width: number,
	height: number,
	y: number
)
	local label = Instance.new("TextLabel")
	label.Name = "Lettering"
	label.AutoLocalize = false
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, y)
	label.Size = UDim2.fromScale(width, height)
	label.Font = font
	label.TextColor3 = color
	label.Text = text
	label.TextScaled = true
	label.Parent = parent
end

return function(playerGui: PlayerGui, house: boolean)
	local screen = Instance.new("ScreenGui")
	screen.Name = "Arrival"
	screen.ResetOnSpawn = false
	screen.DisplayOrder = 80
	screen.ScreenInsets = Enum.ScreenInsets.None
	screen.ClipToDeviceSafeArea = false
	screen.AutoLocalize = false

	local sky = Instance.new("Frame")
	sky.Name = "Sky"
	sky.BackgroundColor3 = Color3.new(1, 1, 1)
	sky.BorderSizePixel = 0
	sky.Size = UDim2.fromScale(1, 1)
	sky.Parent = screen
	local tint = Instance.new("UIGradient")
	tint.Rotation = 90
	tint.Color = ColorSequence.new(
		Color3.fromRGB(7, 25, 36),
		if house then Color3.fromRGB(28, 80, 90) else Color3.fromRGB(21, 64, 77)
	)
	tint.Parent = sky

	local panels = if house then housePanels else lobbyPanels
	local tileHeight = if house then 828 else 726
	local landscape = Instance.new("Frame")
	landscape.Name = if house then "Dusk" else "Valley"
	landscape.BackgroundTransparency = 1
	landscape.Parent = sky
	local tiles: { ImageLabel } = {}
	local dismissing = false
	local function loaded(): boolean
		for _, tile in tiles do
			if not tile.IsLoaded then
				return false
			end
		end
		return true
	end
	for index, id in panels do
		local tile = Instance.new("ImageLabel")
		tile.Name = "Panel" .. tostring(index)
		tile.BackgroundTransparency = 1
		tile.Size = UDim2.fromScale(1 / #panels, 1)
		tile.Position = UDim2.fromScale((index - 1) / #panels, 0)
		tile.ImageRectOffset = Vector2.new(4, 0)
		tile.ImageRectSize = Vector2.new(tileWidth, tileHeight)
		-- Fully transparent UI can be skipped by the asset loader. Reveal the
		-- whole horizon together without delaying entry for a late image.
		tile.ImageTransparency = 0.995
		local horizon = Instance.new("UIGradient")
		horizon.Rotation = 90
		horizon.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.13, 0),
			NumberSequenceKeypoint.new(1, 0),
		})
		horizon.Parent = tile
		table.insert(tiles, tile)
		tile.Image = id
		tile.Parent = landscape
	end

	local logo = Instance.new("Frame")
	logo.Name = "Masthead"
	logo.AnchorPoint = Vector2.new(0.5, 0.5)
	logo.Position = UDim2.fromScale(0.5, 0.275)
	logo.BackgroundTransparency = 1
	logo.Parent = sky
	lettering(logo, "Snow Cleaning", Enum.Font.BuilderSansExtraBold, cream, 1, 0.53, 0.35)
	lettering(logo, "S  I  M  U  L  A  T  O  R", Enum.Font.BuilderSansBold, gold, 0.45, 0.15, 0.79)
	for _, x in { 0.18, 0.82 } do
		local line = Instance.new("Frame")
		line.Name = "Rule"
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.Position = UDim2.fromScale(x, 0.79)
		line.Size = UDim2.new(0.13, 0, 0, 1)
		line.BorderSizePixel = 0
		line.BackgroundColor3 = gold
		line.BackgroundTransparency = 0.4
		line.Parent = logo
	end

	local ok, reduced = pcall(function()
		return GuiService.ReducedMotionEnabled
	end)
	for i = -1, 1 do
		local star = Instance.new("Frame")
		star.Name = "Star"
		star.AnchorPoint = Vector2.new(0.5, 0.5)
		star.Position = UDim2.fromScale(0.5 + i * 0.04, 1.15)
		star.SizeConstraint = Enum.SizeConstraint.RelativeXX
		local size = if i == 0 then 0.014 else 0.009
		star.Size = UDim2.fromScale(size, size)
		star.Rotation = 45
		star.BorderSizePixel = 0
		star.BackgroundColor3 = gold
		star.Parent = logo
		if not (ok and reduced) then
			local pulse =
				TweenInfo.new(0.65, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true, (i + 1) * 0.12)
			local glow = TweenService:Create(star, pulse, { BackgroundTransparency = 0.78 })
			screen.Destroying:Once(function()
				glow:Cancel()
				glow:Destroy()
			end)
			glow:Play()
		end
	end

	-- On narrow displays keep the lit windows in frame instead of cropping the
	-- panorama about its geometric centre. The roof stays clear of the type.
	local function fit()
		local view = sky.AbsoluteSize
		local width = math.min(view.X * 0.82, view.Y * 0.89)
		logo.Size = UDim2.fromOffset(width, width * 0.26)
		local aspect = tileWidth * #panels / tileHeight
		local span = math.ceil(math.max(view.X, view.Y * 0.52 * aspect))
		local height = math.ceil(span / aspect)
		local left = math.clamp(view.X * 0.5 - span * (if house then 0.69 else 0.71), view.X - span, 0)
		landscape.Size = UDim2.fromOffset(span, height)
		landscape.Position = UDim2.fromOffset(math.round(left), math.floor(view.Y * 0.48))
	end
	sky:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	screen.Parent = playerGui
	fit()
	-- IsLoaded can change without raising a property notification.
	task.spawn(function()
		while screen.Parent and not dismissing do
			if loaded() then
				for _, tile in tiles do
					tile.ImageTransparency = 0
				end
				return
			end
			RunService.PreRender:Wait()
		end
	end)

	local function dismiss()
		dismissing = true
		if ok and reduced then
			screen:Destroy()
			return
		end
		local fade = TweenInfo.new(0.32, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		for _, item in screen:GetDescendants() do
			if item:IsA("TextLabel") then
				TweenService:Create(item, fade, { TextTransparency = 1 }):Play()
			elseif item:IsA("ImageLabel") then
				TweenService:Create(item, fade, { ImageTransparency = 1 }):Play()
			elseif item:IsA("Frame") and item.BackgroundTransparency < 1 then
				TweenService:Create(item, fade, { BackgroundTransparency = 1 }):Play()
			end
		end
		task.delay(fade.Time, function()
			screen:Destroy()
		end)
	end
	return screen, dismiss
end
