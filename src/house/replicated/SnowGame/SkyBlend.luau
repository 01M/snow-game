--!strict
-- Sky has no opacity. Cover the native face change with the same panorama
-- behind the playable valley. Only the six unlit images are blended.
local RunService = game:GetService("RunService")

local SkyBlend = { duration = 6 }
local RADIUS = 984
-- Leave just under half a second on either side for the native sky to resolve.
local COVER_START, COVER_END = 0.68, 0.84
local HANDOFF = (COVER_START + COVER_END) / 2

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

function SkyBlend.new(sky: Sky, night: Sky, air: Atmosphere, polarDensity: number, switch: (boolean) -> ())
	local dayDensity = air.Density
	local layer = Instance.new("Model")
	layer.Name = "PolarHorizon"
	layer.WorldPivot = CFrame.identity
	local images: { ImageLabel } = {}
	local angles = sky.SkyboxOrientation
	local rotation = CFrame.Angles(math.rad(angles.X), math.rad(angles.Y), math.rad(angles.Z))

	local function face(normal: Vector3, up: Vector3, texture: string)
		local plane = Instance.new("Part")
		plane.Anchored = true
		plane.CanCollide, plane.CanQuery, plane.CanTouch, plane.CastShadow = false, false, false, false
		plane.Transparency = 1
		-- Back faces the viewer. Small overdraw closes subpixel cracks along the edges.
		plane.Size = Vector3.new(2 * RADIUS + 0.12, 2 * RADIUS + 0.12, 0.08)
		plane.CFrame = rotation * CFrame.lookAt(normal * (RADIUS + 0.04), normal * (RADIUS + 1), up)
		plane.Parent = layer
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Back
		gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		gui.CanvasSize = Vector2.new(1536, 1536)
		gui.LightInfluence = 0
		gui.Parent = plane
		local image = Instance.new("ImageLabel")
		image.Size = UDim2.fromScale(1, 1)
		image.BackgroundTransparency = 1
		image.ImageTransparency = 1
		image.Image = texture
		image.Parent = gui
		table.insert(images, image)
	end
	local x, y, z = Vector3.xAxis, Vector3.yAxis, Vector3.zAxis
	face(-z, y, night.SkyboxFt)
	face(z, y, night.SkyboxBk)
	face(x, y, night.SkyboxLf)
	face(-x, y, night.SkyboxRt)
	face(y, x, night.SkyboxUp)
	face(-y, -x, night.SkyboxDn)

	local phase, target = 0, 0
	local nativeNight = false
	local connection: RBXScriptConnection? = nil
	local function render(dt: number)
		local delta = math.min(dt, 0.1) / SkyBlend.duration
		phase += math.clamp(target - phase, -delta, delta)
		-- Scattered light otherwise leaks the underlying sky through even an
		-- opaque face. Clear that contribution gradually while both skies line up.
		local density = dayDensity + (polarDensity - dayDensity) * smooth(phase)
		local clear = smooth(phase / (COVER_START - 0.02)) * smooth((1 - phase) / (1 - COVER_END - 0.02))
		air.Density = density * (1 - clear)
		local camera = workspace.CurrentCamera
		if phase ~= target and camera then
			layer:PivotTo(CFrame.new(camera.CFrame.Position))
			local alpha = smooth(phase / COVER_START) * smooth((1 - phase) / (1 - COVER_END))
			for _, image in images do
				image.ImageTransparency = 1 - alpha
			end
			if not layer.Parent then
				layer.Parent = workspace
			end
		end
		local isNight = phase >= HANDOFF
		if nativeNight ~= isNight then
			nativeNight = isNight
			switch(nativeNight)
		end
		if phase == target then
			layer.Parent = nil
			if connection then
				connection:Disconnect()
				connection = nil
			end
		end
	end

	-- Reversals continue from the current opacity. No delayed swap survives a cancellation.
	local function play(enabled: boolean, instant: boolean)
		target = if enabled then 1 else 0
		if instant then
			phase = target
			render(0)
		elseif not connection and phase ~= target then
			connection = RunService.PreRender:Connect(render)
		end
	end
	return layer, play
end

return SkyBlend
