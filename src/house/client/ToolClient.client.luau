-- ToolClient: ввод для всех инструментов уборки (Tool с атрибутом SnowToolId).
-- Удержание: зажал — BlowState(true, направление взгляда) и повтор каждые BlowAimInterval (это же keepalive),
-- отпустил — BlowState(false). Клик (Mode "click"): каждое нажатие — ToolClick(направление), не чаще Cooldown.
-- Рука (Config.BareTool) — не предмет: работает, когда в руках ничего нет, нажатия ловит UserInputService.
-- ToolMotion ведёт позы всей бригады и местную поправку у препятствий.
-- Всё остальное (куплен ли инструмент, конус, рюкзак) проверяет сервер.
-- На сенсорных экранах есть своя кнопка «Убирать» (PlayerGui.ToolTouchGui) с иконкой инструмента в руках или Руки:
-- тап по экрану там ещё и крутит камеру. В Studio её можно показать атрибутом workspace DebugTouchButton = true.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

local snowGame = ReplicatedStorage:WaitForChild("SnowGame")
local config = require(snowGame:WaitForChild("Config"))
local Guidance = require(snowGame:WaitForChild("Guidance"))
local remotes = snowGame:WaitForChild("Remotes")
local blowState = remotes:WaitForChild("BlowState")
local toolClick = remotes:WaitForChild("ToolClick")
-- Что держим сейчас — для звука инструментов (ToolSfxClient)
local toolUse = require(snowGame:WaitForChild("ToolUse"))
local toolMotion = require(snowGame:WaitForChild("ToolMotion"))

local Ui = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Ui"))
local player = Players.LocalPlayer
local L = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Locale")).t
local Toasts = require(snowGame:WaitForChild("Toasts"))

-- tool = nil — пустые руки, то есть Рука
local function toolCfgOf(tool: Tool?)
	if not tool then
		return config.BareTool
	end
	return config.getTool(tool:GetAttribute("SnowToolId"))
end

-- Уровни апгрейдов инструмента из атрибута ToolUpgrades (JSON, ставит ToolServer)
local HttpService = game:GetService("HttpService")
local function levelsOf(toolId: string)
	local ok, all = pcall(HttpService.JSONDecode, HttpService, player:GetAttribute("ToolUpgrades") or "{}")
	return ok and type(all) == "table" and type(all[toolId]) == "table" and all[toolId] or {}
end

-- Режим клика (сервер сам проверяет то же самое): click-инструмент без апгрейда «Удержание»
local function isClickMode(tool: Tool?): boolean
	local cfg = toolCfgOf(tool)
	return cfg ~= nil and not config.getToolStats(cfg, levelsOf(cfg.Id)).Hold
end

toolMotion.start()

local blowing = false
local blowGen = 0 -- чтобы при быстром вкл/выкл не запускалось два цикла

local function aimDirection(): Vector3
	return workspace.CurrentCamera.CFrame.LookVector
end

local function setBlowing(isOn: boolean)
	if blowing == isOn then
		return
	end
	blowing = isOn
	blowState:FireServer(isOn, aimDirection())
	if not isOn then
		toolUse.setHeld(nil)
	end
	if isOn then
		blowGen += 1
		local gen = blowGen
		task.spawn(function()
			while blowing and gen == blowGen do
				task.wait(config.BlowAimInterval)
				if blowing and gen == blowGen then
					blowState:FireServer(true, aimDirection())
					toolUse.keepAlive()
				end
			end
		end)
	end
end

local hooked: { [Tool]: boolean } = {}
local lastClick: { [string]: number } = {}

local function blocked(): boolean
	return Ui.hasOpenWindow() or workspace:GetAttribute("MatchState") == "finished"
end

local emptyTaps = 0
local nudged = false
local function checkFirstTap()
	if nudged or player:GetAttribute("OnboardingStep") ~= 0 then
		return
	end
	local before = player:GetAttribute("SnowCollected") or 0
	local carry = player:GetAttribute("BackpackCarry") or 0
	task.delay(0.65, function()
		if nudged or blocked() or player:GetAttribute("OnboardingStep") ~= 0 then
			return
		end
		-- Несколько тонких срезов могут ещё не составить целую порцию.
		if
			(player:GetAttribute("SnowCollected") or 0) ~= before
			or (player:GetAttribute("BackpackCarry") or 0) ~= carry
		then
			emptyTaps = 0
			return
		end
		emptyTaps += 1
		if emptyTaps >= 3 then
			nudged = true
			Toasts.get().show(L("Hud.FreshSnow"), "info", "Map")
		end
	end)
end

-- Нажали инструмент (мышь или кнопка «Убирать»; tool = nil — Рука): клик-режим — один срез не чаще Cooldown, иначе удержание
local function press(tool: Tool?)
	if blocked() then
		return
	end
	if isClickMode(tool) then
		local cfg = toolCfgOf(tool)
		local now = os.clock()
		if now - (lastClick[cfg.Id] or -math.huge) < cfg.Cooldown then
			return
		end
		lastClick[cfg.Id] = now
		toolClick:FireServer(aimDirection())
		if not tool then
			checkFirstTap()
		end
		toolMotion.press(tool)
		return
	end
	setBlowing(true)
	toolUse.setHeld(toolCfgOf(tool).Id)
	toolMotion.press(tool)
end

local function release()
	setBlowing(false)
end

local function hookTool(tool: Instance)
	if not tool:IsA("Tool") or hooked[tool] or not tool:GetAttribute("SnowToolId") then
		return
	end
	hooked[tool] = true
	tool.Activated:Connect(function()
		press(tool)
	end)
	tool.Deactivated:Connect(release)
	tool.Unequipped:Connect(release)
	tool.Destroying:Connect(function()
		hooked[tool] = nil
	end)
end

local function watch(container: Instance)
	for _, c in container:GetChildren() do
		hookTool(c)
	end
	container.ChildAdded:Connect(hookTool)
end

player.CharacterAdded:Connect(function(character)
	setBlowing(false)
	watch(character)
	watch(player:WaitForChild("Backpack"))
end)
player.CharacterRemoving:Connect(release)
if player.Character then
	watch(player.Character)
end
local bp = player:FindFirstChildOfClass("Backpack")
if bp then
	watch(bp)
end

-- ============================================================
-- Кнопка «Убирать» для сенсорных экранов: над кнопкой прыжка, иконка — TextureId инструмента в руках или Рука
-- ============================================================
-- Чем можно убирать сейчас: true и Tool (nil — пустые руки, Рука); false — нет персонажа или в руках чужой Tool
local function currentUse(): (boolean, Tool?)
	local character = player.Character
	if not character then
		return false, nil
	end
	local tool = character:FindFirstChildOfClass("Tool")
	if tool and not tool:GetAttribute("SnowToolId") then
		return false, nil
	end
	return true, tool
end

-- Общая цель для рисунка и подписи. Под медальоном остаётся место для прыжка Roblox.

local touchGui = Instance.new("ScreenGui")
touchGui.Name = "ToolTouchGui"
touchGui.ResetOnSpawn = false
touchGui.Enabled = false
touchGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
touchGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
touchGui.Parent = player:WaitForChild("PlayerGui")

local useGroup = Ui.new("Frame", {
	Name = "UseGroup",
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -24, 1, -128),
	Size = UDim2.fromOffset(120, 128),
	BackgroundTransparency = 1,
	Parent = touchGui,
})
Ui.autoScale(useGroup, 0.75, 1.12)
local function placeUseButton()
	local h = touchGui.AbsoluteSize.Y
	local jump = math.clamp(math.floor(h * 0.31), 105, 168)
	useGroup.Position = UDim2.new(1, if h < 500 then -16 else -32, 1, -jump)
end
touchGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeUseButton)
placeUseButton()

local useButton = Ui.new("ImageButton", {
	Name = "UseTool",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	AutoButtonColor = false,
	Image = "",
	Parent = useGroup,
})
local useScale = Ui.new("UIScale", { Parent = useButton })
local enamel = Ui.new("Frame", {
	Name = "Enamel",
	Position = UDim2.fromOffset(5, 2),
	Size = UDim2.fromOffset(110, 110),
	BackgroundColor3 = Ui.Color.night,
	Parent = useButton,
}, { Ui.corner("full"), Ui.border(2, Ui.Color.woodLight) })
local picture = Ui.new("Frame", {
	Name = "Tool",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(96, 96),
	BackgroundColor3 = Ui.Color.goldLight,
	Parent = enamel,
}, {
	Ui.corner("full"),
	Ui.border(2, Ui.Color.goldDark),
	Ui.new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Ui.Color.white, Color3.fromHex("F3E5DA")) }),
})
local illustration = Ui.new("ImageLabel", {
	Name = "Illustration",
	BackgroundTransparency = 1,
	Position = UDim2.fromOffset(9, 4),
	Size = UDim2.fromOffset(78, 78),
	ScaleType = Enum.ScaleType.Fit,
	Parent = picture,
})
local useLabel = Ui.label({
	Name = "Label",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.fromScale(0.5, 1),
	Size = UDim2.fromOffset(108, 34),
	BackgroundTransparency = 0,
	BackgroundColor3 = Ui.Color.night,
	Text = "",
	TextSize = 20,
	TextXAlignment = Enum.TextXAlignment.Center,
	Parent = useButton,
}, { Ui.corner(Ui.Radius.tag), Ui.border(2, Ui.Color.woodLight) })
local function refreshTouchButton()
	local usable, tool = currentUse()
	touchGui.Enabled = Guidance.inputMode() == Enum.PreferredInput.Touch and usable and not blocked()
	illustration.Image = if tool and tool.TextureId ~= "" then tool.TextureId else config.BareTool.Icon
	useLabel.Text = L(isClickMode(tool) and "Hud.Use.Tap" or "Hud.Use.Hold")
end

-- Палец может соскользнуть с кнопки, поэтому отпускание ловим по самому нажатию в UserInputService
local heldInput: InputObject? = nil
local heldTool: Tool? = nil

local function releaseHeld()
	if heldInput then
		release()
	end
	useLabel.BackgroundColor3 = Ui.Color.night
	picture.BackgroundColor3 = Ui.Color.goldLight
	Ui.Motion.press(useScale, false)
	heldInput = nil
	heldTool = nil
end

local function stopUse()
	releaseHeld()
	-- Tool.Activated от мыши не устанавливает heldInput.
	setBlowing(false)
end

local function updateAvailability()
	refreshTouchButton()
	if blocked() then
		stopUse()
	end
end
Ui.windowChanged:Connect(updateAvailability)
workspace:GetAttributeChangedSignal("MatchState"):Connect(updateAvailability)
useButton.InputBegan:Connect(function(input)
	if input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then
		return
	end
	local usable, tool = currentUse()
	if usable and not heldInput then
		heldInput = input
		heldTool = tool
		useLabel.BackgroundColor3 = Ui.Color.green
		picture.BackgroundColor3 = Ui.Color.paper
		Ui.Motion.press(useScale, true)
		press(tool)
	end
end)

-- Рука на ПК и геймпаде: у инструмента нажатия приходят через Tool.Activated, у пустых рук Tool нет
UserInputService.InputBegan:Connect(function(input, processed)
	if processed or heldInput or blocked() then
		return
	end
	if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.KeyCode ~= Enum.KeyCode.ButtonR2 then
		return
	end
	local usable, tool = currentUse()
	if usable and not tool then
		heldInput = input
		heldTool = nil
		press(nil)
	end
end)
UserInputService.InputEnded:Connect(function(input)
	-- У мыши и геймпада объект нажатия и отпускания может отличаться, сверяем ещё и саму кнопку
	if
		input == heldInput
		or (
			heldInput
			and heldInput.UserInputType ~= Enum.UserInputType.Touch
			and heldInput.UserInputType == input.UserInputType
			and heldInput.KeyCode == input.KeyCode
		)
	then
		releaseHeld()
	end
end)

local function watchCharacterTools(character: Model)
	releaseHeld()
	character.ChildAdded:Connect(function(child)
		if child:IsA("Tool") then
			-- Взял инструмент, не отпустив Руку: иначе удержание перешло бы на него без нажатия
			if heldInput and not heldTool then
				releaseHeld()
			end
			refreshTouchButton()
		end
	end)
	character.ChildRemoved:Connect(function(child)
		if child:IsA("Tool") then
			if child:GetAttribute("VacuumTrial") == true then
				-- При истечении времени сервер удаляет Tool даже на зажатом курке.
				stopUse()
			elseif child == heldTool then
				releaseHeld()
			end
			refreshTouchButton()
		end
	end)
	refreshTouchButton()
end
player.CharacterAdded:Connect(watchCharacterTools)
if player.Character then
	watchCharacterTools(player.Character)
end
Guidance.watchInput(function()
	refreshTouchButton()
	if heldInput and heldInput.UserInputType == Enum.UserInputType.Touch and not touchGui.Enabled then
		releaseHeld()
	end
end)
player:GetAttributeChangedSignal("ToolUpgrades"):Connect(refreshTouchButton) -- апгрейд «Удержание» меняет подпись

-- Deactivated не приходит, если кнопку отпустили в меню Roblox или в другом окне
UserInputService.WindowFocusReleased:Connect(stopUse)
GuiService.MenuOpened:Connect(stopUse)
