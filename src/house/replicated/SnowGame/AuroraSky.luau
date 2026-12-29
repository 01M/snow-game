--!strict
-- The six distant faces include the same ridgeline as Summit. Only the
-- foreground filaments move. They sit above the peaks, clear of the rock.
local ContentProvider = game:GetService("ContentProvider")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local Motion = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Ui")).Motion
local SkyBlend = require(script.Parent:WaitForChild("SkyBlend"))

local night = Instance.new("Sky")
night.SkyboxFt = "rbxassetid://97770601030833"
night.SkyboxBk = "rbxassetid://72664863756720"
night.SkyboxLf = "rbxassetid://82627269483071"
night.SkyboxRt = "rbxassetid://83518105044614"
night.SkyboxUp = "rbxassetid://137447964745183"
night.SkyboxDn = "rbxassetid://80171046406053"
local veil = "rbxassetid://115579687511672"

local function preload(asset: Instance): boolean
	local failed = false
	local ok = pcall(function()
		ContentProvider:PreloadAsync({ asset }, function(_, status)
			if status ~= Enum.AssetFetchStatus.Success then
				failed = true
			end
		end)
	end)
	return ok and not failed
end

local function copyFaces(target: Sky, source: Sky)
	target.SkyboxFt, target.SkyboxBk = source.SkyboxFt, source.SkyboxBk
	target.SkyboxLf, target.SkyboxRt = source.SkyboxLf, source.SkyboxRt
	target.SkyboxUp, target.SkyboxDn = source.SkyboxUp, source.SkyboxDn
end

-- Bearings and elevations of the two ends of each fold, then its drift period.
local paths = {
	{ -52, 46, -5, 37, 13 },
	{ 10, 33, 56, 38, 17 },
	{ 44, 37, 84, 31, 12 },
	{ 84, 37, 144, 43, 19 },
	{ 127, 40, 179, 36, 16 },
	{ 183, 41, 234, 40, 12 },
	{ -140, 38, -92, 40, 15 },
	{ -109, 46, -56, 39, 18 },
}

local function endpoint(angle: number, height: number): Vector3
	return (CFrame.Angles(0, -math.rad(angle), 0).LookVector + Vector3.yAxis * math.tan(math.rad(height))) * 180
end

-- The Beam renderer can miss the texture representation and briefly draw white
-- strips. Draw the original RGBA image through the same UI path as SkyBlend.
type Ribbon = { plane: Part, image: ImageLabel, rest: CFrame, rate: number }
local function makeVeil(parent: Model, path: { number }): Ribbon
	local a, b = endpoint(path[1], path[2]), endpoint(path[3], path[4])
	local along = (b - a).Unit
	local across = (Vector3.yAxis - along * along.Y).Unit
	local plane = Instance.new("Part")
	plane.Name = "PolarSilk"
	plane.Anchored = true
	plane.CanCollide, plane.CanQuery, plane.CanTouch, plane.CastShadow = false, false, false, false
	plane.Transparency = 1
	plane.Size = Vector3.new(105, (b - a).Magnitude * 1.23, 0.08)
	plane.Parent = parent

	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(512, 1024)
	gui.LightInfluence = 0
	gui.Brightness = 2.55
	gui.Parent = plane
	local image = Instance.new("ImageLabel")
	image.Size = UDim2.fromScale(1, 1)
	image.BackgroundTransparency = 1
	image.ImageTransparency = 1
	image.Image = veil
	image.Parent = gui
	local edge = Instance.new("UIGradient")
	edge.Rotation = 90
	local key = NumberSequenceKeypoint.new
	edge.Transparency =
		NumberSequence.new({ key(0, 1), key(0.19, 0.62), key(0.46, 0.02), key(0.59, 0), key(0.8, 0.48), key(1, 1) })
	edge.Parent = image
	return {
		plane = plane,
		image = image,
		-- The green rim of Threads is on the left edge of the source image.
		rest = CFrame.fromMatrix((a + b) * 0.5, across, -along),
		rate = 2 * math.pi / path[5],
	}
end

local AuroraSky = { duration = SkyBlend.duration }

function AuroraSky.new()
	local sky = Lighting:WaitForChild("WinterSky") :: Sky
	local air = Lighting:WaitForChild("Atmosphere") :: Atmosphere
	local day = sky:Clone()
	local clear = { Haze = air.Haze, Glare = air.Glare, Color = air.Color, Decay = air.Decay }
	local polar = {
		Haze = 0.24,
		Glare = 0,
		Color = Color3.fromRGB(135, 183, 206),
		Decay = Color3.fromRGB(74, 105, 168),
	}
	local active, loading = false, false
	local threadsReady = false
	local step = 0
	local group: Model? = nil
	local ribbons: { Ribbon } = {}
	local motion: RBXScriptConnection? = nil

	local function illuminate(level: number)
		for index, ribbon in ribbons do
			local strength = (if index % 2 == 0 then 0.13 else 0.17) * math.min(level, 3)
			Motion.tween(
				ribbon.image,
				1.4,
				{ ImageTransparency = 1 - strength },
				Enum.EasingStyle.Sine,
				Enum.EasingDirection.InOut
			)
		end
	end

	local function release()
		if motion then
			motion:Disconnect()
			motion = nil
		end
		table.clear(ribbons)
		if group then
			group:Destroy()
			group = nil
		end
	end

	local function unfurl()
		if not threadsReady or Motion.reduced() or group then
			return
		end
		local root = Instance.new("Model")
		root.Name = "AuroraLayer"
		group = root
		for i, path in paths do
			ribbons[i] = makeVeil(root, path)
		end
		local start = os.clock()
		local function drift()
			local camera = workspace.CurrentCamera
			if not camera then
				return
			end
			local t = os.clock() - start
			local origin = CFrame.new(camera.CFrame.Position)
			for i, ribbon in ribbons do
				local phase = t * ribbon.rate + i * 1.7
				local sway = CFrame.Angles(0, math.rad(6) * math.sin(phase), 0)
				local rise = CFrame.new(0, 5 * math.cos(phase * 0.7), 0)
				ribbon.plane.CFrame = origin * rise * sway * ribbon.rest
			end
		end
		drift()
		root.Parent = workspace
		motion = RunService.PreRender:Connect(drift)
	end

	local function switch(isNight: boolean)
		copyFaces(sky, if isNight then night else day)
		if isNight then
			unfurl()
			illuminate(step)
		else
			release()
		end
	end
	local blend: ((boolean, boolean) -> ())? = nil
	local blendReady = false
	local function change(enabled: boolean)
		local play = blend
		if not play then
			return
		end
		if sky.SkyboxFt == night.SkyboxFt then
			illuminate(if enabled then step else 0)
		end
		play(enabled, Motion.reduced() or not blendReady)
		Motion.tween(
			air,
			SkyBlend.duration,
			if enabled then polar else clear,
			Enum.EasingStyle.Sine,
			Enum.EasingDirection.InOut
		)
	end

	local function prepare()
		if loading or blend then
			return
		end
		loading = true
		task.spawn(function()
			if not preload(night) then
				loading = false
				return
			end
			local layer, play = SkyBlend.new(sky, night, air, 0.197, switch)
			blendReady = not Motion.reduced() and preload(layer)
			blend = play
			loading = false
			if active then
				change(true)
			end
			-- A missing filament must never suppress the six background faces.
			if not Motion.reduced() then
				local texture = Instance.new("ImageLabel")
				texture.Image = veil
				threadsReady = preload(texture)
				texture:Destroy()
				if threadsReady and active and not group and sky.SkyboxFt == night.SkyboxFt then
					unfurl()
					illuminate(step)
				end
			end
		end)
	end

	-- Only download the event sky when a team reaches the final yard.
	local state = workspace:WaitForChild("SnowYard"):WaitForChild("Backyard"):WaitForChild("State") :: StringValue
	local function warm()
		if state.Value == "active" then
			prepare()
		end
	end
	state.Changed:Connect(warm)
	warm()

	return function(level: number)
		if level == step then
			return
		end
		step = level
		if active == (level > 0) then
			if sky.SkyboxFt == night.SkyboxFt then
				illuminate(level)
			end
			return
		end
		active = level > 0
		if blend then
			change(active)
		elseif active then
			prepare()
		end
	end
end

return AuroraSky
