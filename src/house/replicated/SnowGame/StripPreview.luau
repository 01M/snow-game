--!strict
-- Только клиент. Первый показ при выборе Снегоуборщика и ещё один после улучшения.
local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local config = require(script.Parent:WaitForChild("Config"))
local cutAim = require(script.Parent:WaitForChild("CutAim"))

local player = Players.LocalPlayer
-- Таблица Config.Tools разнородна. Здесь нужен только инструмент с прямоугольным срезом.
local vacuum: any = assert(config.getTool("Vacuum"), "Missing Vacuum in Config.Tools")
local DURATION = 4
local STEPS = 6
local RAIL = ColorSequence.new(Color3.fromRGB(26, 112, 224))
local TIP = ColorSequence.new(Color3.fromRGB(12, 181, 235))
local BINDING = "SnowStripPreview"

local function rail()
	local points: { Attachment } = {}
	local beams: { Beam } = {}
	for i = 1, STEPS + 2 do
		local point = Instance.new("Attachment")
		point.Name = "StripGuide"
		-- Камера от первого лица скрывает и Beam внутри персонажа. Точки живут только на этом клиенте.
		point.Parent = workspace.Terrain
		points[i] = point
		if i > 1 then
			local beam = Instance.new("Beam")
			beam.Name = "StripEdge"
			beam.Enabled = false
			beam.Attachment0 = points[i - 1]
			beam.Attachment1 = point
			beam.Segments = 1
			beam.FaceCamera = true
			beam.Color = if i > STEPS + 1 then TIP else RAIL
			beam.Transparency = NumberSequence.new(0.12)
			beam.LightInfluence = 0
			beam.Parent = point
			beams[i - 1] = beam
		end
	end
	return { points = points, beams = beams }
end

local function windowOpen(name: string): boolean
	local gui = player.PlayerGui:FindFirstChild(name)
	return gui ~= nil and gui:IsA("ScreenGui") and gui.Enabled
end

return function(surface: (Vector3) -> number?)
	local stats = config.getToolStats(vacuum)
	local remaining = DURATION
	local running = false

	local function tryShow()
		local character = player.Character
		if running or remaining <= 0 or not character then
			return
		end
		local tool = character:FindFirstChildOfClass("Tool")
		local root = character:FindFirstChild("HumanoidRootPart")
		if not tool or tool:GetAttribute("SnowToolId") ~= "Vacuum" or not root or not root:IsA("BasePart") then
			return
		end
		running = true
		local rails = { rail(), rail() }
		local retryAt = 0
		RunService:BindToRenderStep(BINDING, Enum.RenderPriority.Camera.Value + 2, function(dt)
			local state = workspace:GetAttribute("MatchState")
			if tool.Parent ~= character or player.Character ~= character or remaining <= 0 or state == "finished" then
				RunService:UnbindFromRenderStep(BINDING)
				for _, edge in rails do
					for _, point in edge.points do
						point:Destroy()
					end
				end
				running = false
				return
			end
			-- За пределами открытых зон не опрашиваем карту высот каждый кадр.
			if os.clock() < retryAt then
				return
			end
			local camera = workspace.CurrentCamera
			if
				not camera
				or state ~= "playing"
				or GuiService.MenuIsOpen
				or windowOpen("JournalGui")
				or windowOpen("ShopGui")
			then
				for _, edge in rails do
					for _, beam in edge.beams do
						beam.Enabled = false
					end
				end
				retryAt = os.clock() + 0.1
				return
			end
			local look, reach, apex = cutAim(root.CFrame, camera.CFrame.LookVector, stats.Range, vacuum)
			if not look then
				return
			end
			local right = Vector3.new(-look.Z, 0, look.X)
			local far = root.Position + look * reach
			local size = math.min(1, remaining / 0.55, (DURATION - remaining) / 0.18)
			local visible = false
			for index, edge in rails do
				local side = if index == 1 then -right else right
				local previous = false
				for i, point in edge.points do
					local tip = i > STEPS + 1
					local center = if tip then far else apex:Lerp(far, (i - 1) / STEPS)
					local pos = center + side * (stats.StripWidth / 2 - (if tip then 0.7 else 0))
					local height = surface(pos)
					if height then
						point.WorldPosition = Vector3.new(pos.X, height + 0.11, pos.Z)
					end
					if i > 1 then
						local beam = edge.beams[i - 1]
						beam.Enabled = previous and height ~= nil
						beam.Width0 = size * (if tip then 0.13 else 0.075)
						beam.Width1 = if tip then 0.035 * size else beam.Width0
						visible = visible or beam.Enabled
					end
					previous = height ~= nil
				end
			end
			if visible then
				remaining -= dt
			else
				retryAt = os.clock() + 0.1
			end
		end)
	end

	local function upgradesChanged()
		local raw = player:GetAttribute("ToolUpgrades")
		local ok, all = pcall(HttpService.JSONDecode, HttpService, if typeof(raw) == "string" then raw else "{}")
		local levels = if ok and type(all) == "table" then all.Vacuum else nil
		local nextStats = config.getToolStats(vacuum, levels)
		if
			nextStats.Range > stats.Range
			or nextStats.StripWidth > stats.StripWidth
			or nextStats.Speed > stats.Speed
		then
			remaining = DURATION
		end
		stats = nextStats
		tryShow()
	end

	local function watch(character: Model)
		character.ChildAdded:Connect(tryShow)
		tryShow()
	end
	player:GetAttributeChangedSignal("ToolUpgrades"):Connect(upgradesChanged)
	upgradesChanged()
	player.CharacterAdded:Connect(watch)
	if player.Character then
		watch(player.Character)
	end
end
