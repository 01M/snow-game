--!strict
-- House Edit. Detached avatars only. Verify the result from the solved
-- joints and Tool weld, independently of the solver's target positions.
local run = game:GetService("RunService")
assert(run:IsStudio() and not run:IsRunning() and game.PlaceId == 77433112786408, "House Edit only")
local players = game:GetService("Players")
local shared = game:GetService("ReplicatedStorage"):WaitForChild("SnowGame")
-- A fresh module avoids reusing an older cached version after a Rojo sync.
local loadRig: (ModuleScript) -> typeof(require(shared:WaitForChild("ToolRig"))) = require
local rigCode = shared:WaitForChild("ToolRig"):Clone()
local motion = loadRig(rigCode)
rigCode:Destroy()

local function child(parent: CFrame, joint: AnimationConstraint | Motor6D): CFrame
	return parent * joint.C0 * joint.Transform * joint.C1:Inverse()
end

type Joint = AnimationConstraint | Motor6D
local function palm(torso: CFrame, arm: { shoulder: Joint, elbow: Joint, wrist: Joint, grip: Attachment }): CFrame
	return child(child(child(torso, arm.shoulder), arm.elbow), arm.wrist) * arm.grip.CFrame
end

local cases = {
	{ id = "Shovel", right = Vector3.zero, left = Vector3.new(0, 0, 1.02), lip = Vector3.new(0, 0.31, 5.05) },
	{
		id = "Blower",
		right = Vector3.new(0, 0.35, 0.05),
		left = Vector3.new(0, -0.22, -0.58),
		lip = Vector3.new(0, -2.33, -3.95),
	},
	{
		id = "Vacuum",
		right = Vector3.new(0.39, 0.3, 0.1),
		left = Vector3.new(-0.39, 0.3, 0.1),
		lip = Vector3.new(0, -2.15, -1.4),
	},
}

local frames, gap, twist = 0, 0, 0
for _, height in { 0.83, 1, 1.18 } do
	local description = Instance.new("HumanoidDescription")
	description.HeightScale = height
	local avatar = players:CreateHumanoidModelFromDescriptionAsync(description, Enum.HumanoidRigType.R15)
	description:Destroy()
	local rig = assert(motion.bind(avatar))
	local weld = Instance.new("Weld")
	weld.C0 = rig.right.grip.CFrame
	local floor = -(avatar:FindFirstChildOfClass("Humanoid") :: Humanoid).HipHeight
		- (avatar:FindFirstChild("HumanoidRootPart") :: BasePart).Size.Y / 2
	for _, case in cases do
		local previous: { [Joint]: CFrame } = {}
		local low = math.huge
		local high = -math.huge
		for i = 0, 100 do
			local t = i / 100
			local grip = assert(motion.apply(rig, case.id, floor, t, t, 1, false, weld))
			local torso = child(child(CFrame.identity, rig.root), rig.waist)
			local right, left = palm(torso, rig.right), palm(torso, rig.left)
			local handle = right * grip:Inverse()
			gap = math.max(
				gap,
				(handle * case.left - left.Position).Magnitude,
				(handle * case.right - right.Position).Magnitude
			)
			local y = (handle * case.lip).Y - floor
			low = math.min(low, y)
			high = math.max(high, y)
			for joint in rig.base do
				local last = previous[joint]
				if last then
					local _, angle = (last:Inverse() * joint.Transform):ToAxisAngle()
					twist = math.max(twist, math.abs(math.deg(angle)))
				end
				previous[joint] = joint.Transform
			end
			motion.restore(rig)
			frames += 1
		end
		local travel = high - low
		assert(low > -0.1 and low < 0.3, case.id .. " missed floor")
		assert(if case.id == "Shovel" then travel > 1 else travel < 0.15, case.id .. " travel")
	end
	weld:Destroy()
	avatar:Destroy()
end
assert(gap < 0.002, "Lost grip")
assert(twist < 10, "Joint flipped between samples")
return { frames = frames, maxGripGap = gap, maxJointStepDegrees = twist }
