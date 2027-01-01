--!strict
-- All frames below are relative to HumanoidRootPart. Solve the arms around
-- one rigid tool, so walking, avatar scaling and the default tool animation
-- cannot separate the hands from the grips.
local ToolRig = {}

type Joint = AnimationConstraint | Motor6D
type Arm = {
	shoulder: Joint,
	elbow: Joint,
	wrist: Joint,
	grip: Attachment,
	side: number,
}
export type Rig = {
	root: Joint,
	waist: Joint,
	neck: Joint,
	right: Arm,
	left: Arm,
	base: { [Joint]: CFrame },
}

local function joint(character: Model, name: string): Joint?
	local item = character:FindFirstChild(name, true)
	if item and (item:IsA("AnimationConstraint") or item:IsA("Motor6D")) then
		return item
	end
	return nil
end

local function arm(character: Model, side: string): Arm?
	local shoulder = joint(character, side .. "Shoulder")
	local elbow = joint(character, side .. "Elbow")
	local wrist = joint(character, side .. "Wrist")
	local hand = character:FindFirstChild(side .. "Hand")
	local grip = hand and hand:FindFirstChild(side .. "GripAttachment")
	if shoulder and elbow and wrist and grip and grip:IsA("Attachment") then
		return {
			shoulder = shoulder,
			elbow = elbow,
			wrist = wrist,
			grip = grip,
			side = if side == "Right" then 1 else -1,
		}
	end
	return nil
end

function ToolRig.bind(character: Model): Rig?
	local root, waist, neck = joint(character, "Root"), joint(character, "Waist"), joint(character, "Neck")
	local right, left = arm(character, "Right"), arm(character, "Left")
	if root and waist and neck and right and left then
		return { root = root, waist = waist, neck = neck, right = right, left = left, base = {} }
	end
	return nil
end

function ToolRig.restore(rig: Rig)
	-- Remove our layer before Animator evaluates again, including joints
	-- which this particular walk/idle track didn't key.
	for j, base in rig.base do
		if j.Parent then
			j.Transform = base
		end
	end
	table.clear(rig.base)
end

local function pose(rig: Rig, j: Joint, transform: CFrame, weight: number)
	rig.base[j] = j.Transform
	j.Transform = j.Transform:Lerp(transform, weight)
end

local function child(parent: CFrame, j: Joint): CFrame
	return parent * j.C0 * j.Transform * j.C1:Inverse()
end

-- Two rigid links. The wrist stays in line with the forearm. Use the actual
-- attachment on this avatar, including off-centre hands and asymmetric arms.
local function links(a: Arm): (Vector3, Vector3)
	local upper = a.elbow.C0.Position - a.shoulder.C1.Position
	local wrist = a.wrist.C0 * a.wrist.C1:Inverse()
	local lower = wrist:PointToWorldSpace(a.grip.Position) - a.elbow.C1.Position
	return upper, lower
end

local function unit(v: Vector3, fallback: Vector3): Vector3
	return if v.Magnitude > 1e-4 then v.Unit else fallback
end

local function reach(a: Arm, torso: CFrame, target: Vector3): Vector3
	local upper, lower = links(a)
	local delta = target - (torso * a.shoulder.C0).Position
	local excess = delta.Magnitude - (upper.Magnitude + lower.Magnitude) * 0.985
	return if excess > 0 then -unit(delta, Vector3.zero) * excess else Vector3.zero
end

local function solve(rig: Rig, a: Arm, torso: CFrame, target: Vector3, axis: Vector3, weight: number): CFrame
	local shoulder = torso * a.shoulder.C0
	local upper, lower = links(a)
	local u, v = upper.Magnitude, lower.Magnitude
	local delta = target - shoulder.Position
	local dir = unit(delta, -Vector3.yAxis)
	local d = math.clamp(delta.Magnitude, math.abs(u - v) + 0.001, math.max(u + v - 0.001, math.abs(u - v) + 0.001))
	local along = (u * u - v * v + d * d) / (2 * d)
	-- Elbows fold down, out and back, never in front of the blade.
	local pole = Vector3.new(a.side * 1.35, -1, 0.62)
	local bend = unit(pole - dir * pole:Dot(dir), Vector3.xAxis * a.side)
	local elbow = dir * along + bend * math.sqrt(math.max(0, u * u - along * along))
	local upperRot = CFrame.fromRotationBetweenVectors(upper, elbow)
	local lowerDir = unit(dir * d - elbow, dir)
	local lowerRot = CFrame.fromRotationBetweenVectors(lower, lowerDir)
	-- Roll the forearm around its own axis to wrap the palm around the bar.
	local bar = axis - lowerDir * axis:Dot(lowerDir)
	if bar.Magnitude > 0.01 then
		local forward = lowerRot.LookVector
		-- The shaft has no preferred end. A bounded roll avoids a 180 degree
		-- flip when a short arm points almost parallel to the shaft.
		local twist = lowerDir:Dot(forward:Cross(bar))
		lowerRot = CFrame.fromAxisAngle(lowerDir, twist * 1.05) * lowerRot
	end
	pose(rig, a.shoulder, shoulder.Rotation:Inverse() * upperRot * a.shoulder.C1.Rotation, weight)
	local upperFrame = child(torso, a.shoulder)
	pose(rig, a.elbow, (upperFrame * a.elbow.C0).Rotation:Inverse() * lowerRot * a.elbow.C1.Rotation, weight)
	pose(rig, a.wrist, CFrame.identity, weight)
	return child(child(upperFrame, a.elbow), a.wrist)
end

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- Each stroke starts and ends at rest. The blade bottoms at .32, then
-- rolls out to the character's right just after the .64 release marker.
local function shovel(
	t: number,
	floor: number,
	scale: number,
	amount: number
): (CFrame, Vector3, Vector3, number, number)
	local dig = smooth((t / 0.32) ^ 2) * (1 - smooth((t - 0.32) / 0.26)) * amount
	local lift = smooth((t - 0.35) / 0.33) * (1 - smooth((t - 0.70) / 0.30)) * amount
	local toss = smooth((t - 0.54) / 0.20) * (1 - smooth((t - 0.74) / 0.26)) * amount
	local right = Vector3.new(
		0.55 - 0.13 * dig - 0.22 * toss,
		-0.01 - 0.16 * dig + 0.19 * lift,
		-1.62 - 0.23 * dig - 0.04 * lift
	) * scale
	local height = 0.56 - 0.52 * dig + 0.9 * lift + 0.37 * toss
	-- Measured steel lip in Handle coordinates (+Z on this mesh).
	local pitch = math.asin(math.clamp((right.Y - floor - height) / 5.06, -0.15, 0.9)) + 0.061
	local rot = CFrame.Angles(0, 0.28 - 0.32 * toss, 0)
		* CFrame.Angles(-pitch, math.pi, 0)
		* CFrame.Angles(0, 0, 0.36 * toss)
	return CFrame.new(right) * rot,
		Vector3.zero,
		Vector3.new(0, 0, 1.02),
		0.29 + 0.22 * dig - 0.035 * lift,
		-0.45 + 0.09 * toss
end

local function machine(
	id: string,
	t: number,
	floor: number,
	scale: number,
	work: number
): (CFrame, Vector3, Vector3, number, number)
	if id == "Blower" then
		-- Pivot about the pusher's cutting edge. Its D handle sits above
		-- the model origin, with a second rubber grip down the shaft.
		local push = (0.6 - 0.4 * math.cos(t * 7)) * work
		local pitch = math.clamp((2.33 + floor + 0.36 * scale) / 3.95, -0.22, 0.12) + push * 0.025
		local y = floor + 2.33 * math.cos(pitch) - 3.95 * math.sin(pitch) + 0.035
		local handle = CFrame.new(0.23 * scale, y, -(1.36 + 0.22 * push) * scale)
			* CFrame.Angles(0, 0.06, 0)
			* CFrame.Angles(pitch, 0, 0)
		return handle, Vector3.new(0, 0.35, 0.05), Vector3.new(0, -0.22, -0.58), 0.33 + 0.13 * push, -0.34
	end
	-- Snowblower: both palms on the crossbar, wheels level and a small
	-- engine impulse confined to the chassis.
	local buzz = math.sin(t * 35) * work
	local handle = CFrame.new(0, floor + 2.16 + 0.012 * buzz, -(1.23 + 0.12 * work) * scale)
		* CFrame.Angles(0, 0, 0.006 * buzz)
	return handle, Vector3.new(0.39, 0.3, 0.1), Vector3.new(-0.39, 0.3, 0.1), 0.31 + 0.1 * work, 0
end

function ToolRig.apply(
	rig: Rig,
	id: string,
	floor: number,
	phase: number,
	elapsed: number,
	work: number,
	reduced: boolean,
	weld: Weld?
): CFrame?
	local scale = math.clamp(-floor / 3.35, 0.7, 1.25)
	local amount = if reduced then 0.22 else 1
	local hand = id == "Hand"
	local scoop = smooth(phase / 0.44) * (1 - smooth((phase - 0.44) / 0.56))
	local weight = if hand
		then math.max(work, smooth(phase / 0.35) * (1 - smooth((phase - 0.54) / 0.46))) * amount
		else 1
	local handle, right, left, lean, turn
	if hand then
		handle = CFrame.identity
		-- When holding, stay bent between scoops instead of standing up
		-- twice a second. Return on the same path at the loop boundary.
		local depth = scoop + (1 - scoop) * work * 0.64
		right = Vector3.new(0.62 + 0.23 * math.sin(phase * math.pi * 2), -0.67 - 1.94 * depth, -1.18 - 0.57 * depth)
			* scale
		left = Vector3.zero
		lean, turn = 0.22 + 0.92 * depth, 0.48
	elseif id == "Shovel" then
		handle, right, left, lean, turn = shovel(phase, floor, scale, amount)
	else
		handle, right, left, lean, turn = machine(id, elapsed, floor, scale, work * amount)
	end
	local lower = child(CFrame.identity, rig.root)
	local tilt = if id == "Shovel" then 0.15 elseif id == "Blower" then 0.09 elseif hand then -0.16 * scoop else 0
	local body = CFrame.Angles(-lean, 0, 0) * CFrame.Angles(0, turn, 0) * CFrame.Angles(0, 0, tilt)
	pose(rig, rig.waist, (lower * rig.waist.C0).Rotation:Inverse() * body * rig.waist.C1.Rotation, weight)
	pose(rig, rig.neck, CFrame.Angles(lean * 0.55, -turn * 0.6, 0) * rig.neck.Transform, weight)
	local torso = child(lower, rig.waist)
	if hand then
		solve(rig, rig.right, torso, right, -Vector3.zAxis, weight)
		return nil
	end
	if not weld then
		return nil
	end
	-- Bring the whole tool within reach instead of stretching a shoulder
	-- or letting a short avatar lose contact with the shaft.
	for _ = 1, 2 do
		handle += reach(rig.left, torso, handle * left)
		handle += reach(rig.right, torso, handle * right)
	end
	local support = if id == "Vacuum"
		then Vector3.xAxis
		elseif id == "Shovel" then handle.ZVector
		else -handle.UpVector * 0.41 - handle.ZVector * 0.91
	solve(rig, rig.left, torso, handle * left, support, 1)
	local palm = solve(rig, rig.right, torso, handle * right, -Vector3.xAxis, 1)
	-- RightGrip is the Tool weld, never an avatar joint. Both sides below
	-- use this frame's joint transforms, not last frame's hand position.
	return handle:Inverse() * palm * weld.C0
end

return ToolRig
