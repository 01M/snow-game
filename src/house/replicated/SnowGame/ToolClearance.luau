--!strict
-- Local pose only. Probe the unmodified grip so the previous correction
-- cannot shorten the next frame's cast and make the tool bounce.
local VRService = game:GetService("VRService")
local Rink = require(script.Parent:WaitForChild("Rink"))
local ToolClearance = {}

-- Full blade widths from shovel.py, snow_pusher.py and snowblower.py.
local widths: { [string]: number } = { Shovel = 1.75, Blower = 3.6, Vacuum = 2.6 }
local FLAT = Vector3.new(1, 0, 1)
local GAP = 0.14
local LEAD = 0.85
local RETURN = 0.085

local params = RaycastParams.new()
params.IgnoreWater = true
params.RespectCanCollide = true

local goal: Model? = nil
local goalFrame = CFrame.identity
local half = Vector3.zero

local function slab(p: number, d: number, radius: number): (number, number)
	if math.abs(d) < 1e-5 then
		return if math.abs(p) > radius then math.huge else -math.huge, math.huge
	end
	local a, b = (-radius - p) / d, (radius - p) / d
	return math.min(a, b), math.max(a, b)
end

-- AlpineEstate.Goal is decorative (CanQuery and CanCollide off). Sweep the
-- blade segment against the streamed model box, including oblique approaches.
local function netDistance(origin: Vector3, direction: Vector3, radius: number): number
	if (origin - Rink.Net).Magnitude > 15 then
		return math.huge
	end
	local estate = workspace:FindFirstChild("AlpineEstate")
	local model = estate and estate:FindFirstChild("Goal")
	if not model or not model:IsA("Model") then
		goal = nil
		return math.huge
	end
	if model ~= goal then
		local frame, size = model:GetBoundingBox()
		if math.min(size.X, size.Y, size.Z) < 2 then
			return math.huge
		end
		goal, goalFrame, half = model, frame, size / 2
	end
	local p = goalFrame:PointToObjectSpace(origin)
	local d = goalFrame:VectorToObjectSpace(direction)
	local side = Vector3.new(-d.Z, 0, d.X)
	if math.abs(p.Y) > half.Y + 0.35 or math.abs(p:Dot(side)) > half:Dot(side:Abs()) + radius then
		return math.huge
	end
	local x0, x1 = slab(p.X, d.X, half.X + radius * math.abs(side.X))
	local z0, z1 = slab(p.Z, d.Z, half.Z + radius * math.abs(side.Z))
	local front = -p:Dot(d)
	local depth = half:Dot(d:Abs())
	local enter = math.max(0, x0, z0, front - depth)
	return if enter <= math.min(x1, z1, front + depth) then enter else math.huge
end

local active: Weld? = nil
local activeHandle: BasePart? = nil
local original = CFrame.identity
local tip = Vector3.zero
local size = Vector3.zero
local pull = 0

function ToolClearance.reset()
	local weld = active
	if weld then
		if weld.Parent and weld.Part1 == activeHandle then
			weld.C1 = original
		end
		active = nil
		activeHandle = nil
		pull = 0
		params.ExcludeInstances = {}
	end
end

local function wallDistance(start: Vector3, forward: Vector3, reach: number): (number, Vector3)
	-- A wide blade can already overlap a diagonal wall at the avatar.
	-- Blockcast ignores initial overlaps, so start one blade width earlier.
	local back = size.X
	local frame = CFrame.lookAlong(start, forward)
	local hit = workspace:Blockcast(frame - forward * back, size, forward * (reach + back), params)
	if not hit then
		return math.huge, Vector3.zero
	end
	local distance = hit.Distance - back
	if distance >= GAP then
		return distance, Vector3.zero
	end
	if distance < 0 then
		-- A fence behind us can catch the extra stretch. Confirm the contact
		-- at the same blade corner just ahead of the body, even at grazing angles.
		local corner = hit.Position - start + forward * (GAP - distance)
		local ahead = workspace:Raycast(start, corner, params)
		if not ahead or ahead.Instance ~= hit.Instance then
			local front = workspace:Blockcast(frame, size, forward * reach, params)
			return if front then front.Distance else math.huge, Vector3.zero
		end
	end
	-- Pulling to the body alone still leaves the leading corner in the wall.
	local normal = hit.Normal * FLAT
	return 0, normal * ((GAP - distance) * math.max(0, -normal:Dot(forward)))
end

local function corrected(character: Model, joint: CFrame, pose: CFrame, dt: number, id: string): CFrame
	local camera = workspace.CurrentCamera
	local root = character:FindFirstChild("HumanoidRootPart")
	if
		not camera
		or camera.CameraType == Enum.CameraType.Scriptable
		or VRService.VREnabled
		or not root
		or not root:IsA("BasePart")
		or (camera.CFrame.Position - root.Position).Magnitude > 3.5
	then
		pull = 0
		return pose
	end
	-- Handle * C1 == hand * C0. Cast horizontally to avoid the floor, snow
	-- and stairs even when the shovel is scraping downwards.
	local handle = joint * pose:Inverse()
	-- Roblox hides the arms in first person. Frame the shaft from the
	-- bottom right instead of leaving a floating D grip over the cut.
	local head = character:FindFirstChild("Head")
	if head and head:IsA("BasePart") and head.LocalTransparencyModifier > 0.95 then
		local relative = root.CFrame:ToObjectSpace(handle)
		if id == "Shovel" then
			relative = CFrame.new(relative.Position + Vector3.new(1.12, 0.08, 1.8))
				* CFrame.Angles(0.09, -0.12, 0)
				* relative.Rotation
		else
			relative += Vector3.new(0, 0, 0.8)
		end
		handle = root.CFrame * relative
		pose = handle:Inverse() * joint
	end
	local reach = (handle:PointToWorldSpace(tip) - root.Position) * FLAT
	local length = reach.Magnitude
	if length < 0.2 or length > 10 then
		pull = 0
		return pose
	end
	local forward = reach / length
	-- The held blade is angled relative to the avatar. Its leading corner
	-- can reach the net a few tenths of a stud before the central nozzle.
	length += math.abs(handle.RightVector:Dot(forward)) * size.X / 2
	local start = root.Position - Vector3.yAxis * 0.95
	local wall, nudge = wallDistance(start, forward, length + GAP + LEAD)
	local free = math.min(wall, netDistance(start, forward, size.X / 2))
	-- Ease in over the last fraction of a stud. Never ease through the wall.
	-- On release, use time rather than frame count so mobile gives the same return.
	local overlap = length + GAP - free
	local target = if overlap >= LEAD then overlap else math.max(0, overlap + LEAD) ^ 2 / (4 * LEAD)
	pull = math.max(target, target + (pull - target) * math.exp(-dt / RETURN))
	if pull < 0.003 then
		pull = 0
		return pose
	end
	local withdrawn = handle - forward * math.min(length, pull) + nudge
	local offset = withdrawn:ToObjectSpace(joint)
	return offset
end

function ToolClearance.apply(character: Model, tool: Tool, weld: Weld, animated: CFrame?, dt: number)
	local hand, handle = weld.Part0, weld.Part1
	if not hand or not handle or handle.Parent ~= tool then
		ToolClearance.reset()
		return
	end
	if weld ~= active or handle ~= activeHandle then
		ToolClearance.reset()
		local nozzle = tool:FindFirstChild("Nozzle")
		local id = tool:GetAttribute("SnowToolId")
		local width = if typeof(id) == "string" then widths[id] else nil
		if not width or not nozzle or not nozzle:IsA("BasePart") then
			return
		end
		active, activeHandle, original = weld, handle, weld.C1
		tip = handle.CFrame:PointToObjectSpace(nozzle.Position)
		size = Vector3.new(width, 0.7, 0.08)
		params.ExcludeInstances = { character }
	end
	local pose =
		corrected(character, hand.CFrame * weld.C0, animated or original, dt, tool:GetAttribute("SnowToolId") :: string)
	if weld.C1 ~= pose then
		weld.C1 = pose
	end
end

return ToolClearance
