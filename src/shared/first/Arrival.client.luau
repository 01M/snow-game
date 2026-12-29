--!strict
-- Keep the camera and game running behind the print. Nothing on the server
-- (including the match clock) waits for this client.
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local player = game:GetService("Players").LocalPlayer
local playerGui = player:WaitForChild("PlayerGui") :: PlayerGui
local house = game.PlaceId == 77433112786408
local show = require(script.Parent:WaitForChild("Postcard"))
local gui, dismiss = show(playerGui, house)
game:GetService("Debris"):AddItem(gui, 12)
ReplicatedFirst:RemoveDefaultLoadingScreen()

-- Only meshes in the opening view. MaterialVariant and SurfaceAppearance
-- still stream through the renderer. Missing streamed roots never block entry.
local function warm()
	local assets: { Instance } = {}
	local seen: { [string]: boolean } = {}
	local function include(root: Instance?)
		if not root then
			return
		end
		for _, part in root:GetDescendants() do
			if #assets >= 21 then
				return
			end
			if part:IsA("MeshPart") and part.MeshId ~= "" and not seen[part.MeshId] then
				seen[part.MeshId] = true
				table.insert(assets, part)
			end
		end
	end
	-- With streaming enabled the container can precede its meshes.
	local untilTime = os.clock() + 0.65
	repeat
		local root = workspace:FindFirstChild(if house then "Homestead" else "WinterHarbor")
		local focus = root and root:FindFirstChild(if house then "CedarHouse" else "Square")
		if focus and focus:FindFirstChildWhichIsA("MeshPart", true) then
			break
		end
		RunService.PreRender:Wait()
	until os.clock() >= untilTime
	local sky = game:GetService("Lighting"):FindFirstChild("WinterSky")
	if sky then
		table.insert(assets, sky)
	end
	if house then
		local estate = workspace:FindFirstChild("Homestead")
		local yard = workspace:FindFirstChild("SnowYard")
		include(estate and estate:FindFirstChild("CedarHouse"))
		include(estate and estate:FindFirstChild("GardenFirs"))
		include(estate and estate:FindFirstChild("Workshop"))
		include(yard and yard:FindFirstChild("Snowmelter"))
	else
		local harbor = workspace:FindFirstChild("WinterHarbor")
		local blockout = workspace:FindFirstChild("Blockout")
		local pads = blockout and blockout:FindFirstChild("QueuePads")
		include(pads and pads:FindFirstChild("Queue3"))
		include(harbor and harbor:FindFirstChild("Village"))
		include(harbor and harbor:FindFirstChild("Woods"))
		include(harbor and harbor:FindFirstChild("Square"))
	end
	ContentProvider:PreloadAsync(assets)
end

local function ready(): boolean
	local camera = workspace.CurrentCamera
	if not player.Character or not camera or not camera.CameraSubject then
		return false
	end
	if not house then
		return playerGui:FindFirstChild("LobbyHud") ~= nil
	end
	local snow = workspace:FindFirstChild("LocalSnow")
	return snow ~= nil and snow:GetAttribute("InitialReady") == true and playerGui:FindFirstChild("GameHud") ~= nil
end

local deadline = os.clock() + 10
local loadedAt = 0
local warmed = false
local frames, triangles, stableSince = 0, 0, 0
while gui.Parent and os.clock() < deadline do
	local dt = RunService.PreRender:Wait()
	if not game:IsLoaded() then
		continue
	end
	local now = os.clock()
	if loadedAt == 0 then
		loadedAt = now
		deadline = math.min(deadline, now + 3.5)
		task.spawn(function()
			local ok, message = pcall(warm)
			warmed = true
			if not ok then
				warn("[Arrival]", message)
			end
		end)
	end
	if workspace:GetAttribute("MatchState") == "finished" then
		break
	end
	-- During streaming an apparently steady frame can still be missing an
	-- entire hillside. Watch relative changes, never a device-specific budget.
	if ready() then
		local count = Stats.SceneTriangleCount
		if frames == 0 or math.abs(count - triangles) > triangles * 0.08 then
			triangles = count
			stableSince = now
		end
		frames += 1
		local settled = warmed and count > 0 and dt < 0.065 and now - stableSince >= 0.42
		if frames >= 8 and (settled or now - loadedAt > 1.5) then
			break
		end
	else
		frames = 0
	end
end
if gui.Parent then
	dismiss()
end
