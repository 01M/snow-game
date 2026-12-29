--!strict
-- The six distant faces include the same ridgeline as Summit. Only the
-- foreground filaments move. They sit above the peaks, clear of the rock.
local ContentProvider = game:GetService("ContentProvider")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local Motion = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Ui")).Motion
local SkyBlend = require(script.Parent:WaitForChild("SkyBlend"))
local ToolUse = require(script.Parent:WaitForChild("ToolUse"))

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

-- Azimuth, altitude, azimuth, altitude, curve depth, drift time. The
-- receiving plane of the texture is vertical even when the path doubles back.
local paths = {
	{ -52, 46, -5, 37, 40, 13 },
	{ 8, 30, 55, 45, -49, 17 },
	{ 44, 37, 84, 31, 56, 12 },
	{ 84, 37, 144, 43, -38, 19 },
	{ 127, 40, 179, 36, 44, 16 },
	{ 183, 41, 234, 40, -36, 12 },
	{ -140, 38, -92, 40, 52, 15 },
	{ -109, 46, -56, 39, -31, 18 },
}

local function makeVeil(parent: Attachment, path: { number }, index: number, lite: boolean): Beam
	local function endpoint(angle: number, height: number, offset: number)
		local bearing = CFrame.Angles(0, -math.rad(angle), 0)
		local pos = bearing.LookVector * 180 + Vector3.yAxis * (180 * math.tan(math.rad(height)))
		local point = Instance.new("Attachment")
		-- Flip the transverse axis so the green rim points down towards the peaks.
		point.CFrame = CFrame.new(pos) * bearing * CFrame.Angles(0, math.rad(offset), 0) * CFrame.Angles(math.pi, 0, 0)
		point.Parent = parent
		return point
	end
	local beam = Instance.new("Beam")
	beam.Name = "PolarSilk"
	beam.Attachment0 = endpoint(path[1], path[2], path[5])
	beam.Attachment1 = endpoint(path[3], path[4], -path[5])
	beam.CurveSize0, beam.CurveSize1 = 90, 110
	beam.Width0, beam.Width1 = 122, 103
	beam.Segments = if lite then 14 else 32
	beam.Texture = veil
	beam.TextureMode = Enum.TextureMode.Stretch
	beam.TextureSpeed = (if index % 2 == 0 then -1 else 1) / path[6] * 0.39
	local key = NumberSequenceKeypoint.new
	beam.Transparency = NumberSequence.new({ key(0, 1), key(0.23, 0.28), key(0.59, 0.02), key(0.8, 0.29), key(1, 1) })
	beam.LightInfluence, beam.LightEmission = 0, 1
	beam.Brightness = 0
	beam.Parent = parent
	return beam
end

local AuroraSky = { duration = SkyBlend.duration }

function AuroraSky.new(anchor: BasePart)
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
	local group: Attachment? = nil
	local ribbons: { Beam } = {}
	local motion: { Tween } = {}

	local function illuminate(level: number)
		for index, beam in ribbons do
			local strength = (if index % 2 == 0 then 0.29 else 0.38) * level
			Motion.tween(beam, 1.4, { Brightness = strength }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		end
	end

	local function release()
		for _, tween in motion do
			tween:Cancel()
			tween:Destroy()
		end
		table.clear(motion)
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
		local lite = ToolUse.isLite()
		local root = Instance.new("Attachment")
		root.Name = "AuroraLayer"
		root.Position = -Vector3.yAxis * 30 -- SnowfallAnchor rides above the camera.
		root.Parent = anchor
		group = root
		for i, path in paths do
			local layer = Instance.new("Attachment")
			layer.Parent = root
			table.insert(ribbons, makeVeil(layer, path, i, lite))
			local sway = TweenService:Create(
				layer,
				TweenInfo.new(path[6], Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
				{
					CFrame = CFrame.new(0, if i % 2 == 0 then 7 else -6, 0)
						* CFrame.Angles(0, math.rad(if i % 2 == 0 then -5 else 4), 0),
				}
			)
			sway:Play()
			table.insert(motion, sway)
		end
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
		if enabled then
			-- Start the actual beam textures at zero brightness during twilight.
			-- An ImageLabel can be ready before the renderer has the beam variant.
			unfurl()
		end
		if sky.SkyboxFt == night.SkyboxFt then
			illuminate(if enabled then step else 0)
		elseif not enabled then
			release()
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
				local texture = Instance.new("Beam")
				texture.Texture = veil
				threadsReady = preload(texture)
				texture:Destroy()
				if threadsReady and active and not group then
					unfurl()
					if sky.SkyboxFt == night.SkyboxFt then
						illuminate(step)
					end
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
