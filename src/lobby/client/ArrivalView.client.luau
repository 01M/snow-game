--!strict
-- Frame the summit once, with the avatar in the gap beside bay 03.
local player = game:GetService("Players").LocalPlayer
local RunService = game:GetService("RunService")
local VRService = game:GetService("VRService")

local BINDING = "HarborArrival"
local START_LOOK = CFrame.Angles(math.rad(-15), 0, 0).LookVector
-- Direction of the summit in WinterSky after the skybox rotation.
local SUMMIT = Vector3.new(-0.478, 0.389, -0.787)
local character = player.Character or player.CharacterAdded:Wait()
local deadline = os.clock() + 2

RunService:BindToRenderStep(BINDING, Enum.RenderPriority.Camera.Value + 1, function()
	local camera = workspace.CurrentCamera
	if
		os.clock() > deadline
		or player.Character ~= character
		or VRService.VREnabled
		or player.CameraMode ~= Enum.CameraMode.Classic
		or (camera and camera.CameraType == Enum.CameraType.Scriptable)
	then
		RunService:UnbindFromRenderStep(BINDING)
		return
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = humanoid and humanoid.RootPart
	if not camera or camera.CameraType ~= Enum.CameraType.Custom or not root or camera.CameraSubject ~= humanoid then
		return
	end
	local pivot = camera.Focus.Position
	if camera.ViewportSize.Y <= 1 or (pivot - root.Position).Magnitude > 5 then
		return
	end
	RunService:UnbindFromRenderStep(BINDING)

	-- Leave first person and any camera the player has already turned alone.
	local distance = (camera.CFrame.Position - pivot).Magnitude
	if
		distance < 1
		or (pivot - Vector3.new(0, 11, 34)).Magnitude > 12
		or camera.CFrame.LookVector:Dot(START_LOOK) < 0.99995
	then
		return
	end
	-- Pick the nearer gap across the twelve-stud spawn. Favor the left gap
	-- on narrow screens so the train stays clear of the menu.
	local wide = camera.ViewportSize.X >= 1.7 * camera.ViewportSize.Y
	local gap = if wide and pivot.X >= 0 then 10 else -10
	local heading = CFrame.lookAt(pivot, Vector3.new(gap, pivot.Y, -28))
	local peak = heading:VectorToObjectSpace(SUMMIT)
	local elevation = math.atan2(peak.Y, -peak.Z)
	local pitch = math.clamp(elevation - math.rad(camera.FieldOfView / 2 - 3.5), math.rad(-5), 0)
	camera.CFrame = heading * CFrame.Angles(pitch, 0, 0) * CFrame.new(0, 0, distance)
end)
