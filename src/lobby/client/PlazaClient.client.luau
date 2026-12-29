--!strict
-- The railway and the two cabins are non-interactive scenery. Only the three anchored
-- render meshes move. Sample an absolute clock so joining or streaming in never restarts a trip.
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")

local TAG = "HarborLine"
local WEST_PORTAL = -112
local bindings: { [Instance]: RBXScriptConnection } = {}

-- The lamps themselves are emissive. Only their bounce on the stone and the
-- loose snow on the first stretch of track need a moving effect.
local function departureEffects(train: MeshPart, mount: CFrame): ((number) -> ())?
	local lamps = train:FindFirstChild("HeadlightSpill")
	local left = train:FindFirstChild("BogieLeft")
	local right = train:FindFirstChild("BogieRight")
	if not (lamps and left and left:IsA("Attachment") and right) then
		return nil -- The base railway also runs without the Lakeside detailing.
	end
	local glow = lamps:FindFirstChildOfClass("PointLight")
	local leftSnow = left:FindFirstChildOfClass("ParticleEmitter")
	local rightSnow = right:FindFirstChildOfClass("ParticleEmitter")
	if not (glow and leftSnow and rightSnow) then
		return nil
	end
	local axle = (mount * left.CFrame).X
	local peak = glow.Brightness
	return function(x: number)
		local travel = x + axle - WEST_PORTAL
		-- The nose clears the lip about five studs before the leading bogie.
		local weight = math.clamp(math.min((travel + 20) / 9, (3 - travel) / 11), 0, 1)
		if weight > 0 then
			glow.Brightness = peak * weight * weight * (3 - 2 * weight)
			glow.Enabled = true
		elseif glow.Enabled then
			glow.Enabled = false
			glow.Brightness = peak
		end
		local spray = travel >= 0 and travel < 16
		if leftSnow.Enabled ~= spray then
			leftSnow.Enabled = spray
			rightSnow.Enabled = spray
		end
	end
end

local function attach(line: Instance)
	if bindings[line] or not line:IsDescendantOf(workspace) then
		return
	end
	local rail = line:GetAttribute("Rail") :: CFrame
	local lift = line:GetAttribute("Lift") :: CFrame
	local train = line:FindFirstChild("Train") :: MeshPart
	local up = line:FindFirstChild("Uphill") :: MeshPart
	local down = line:FindFirstChild("Downhill") :: MeshPart
	local trainMount = train:GetAttribute("Mount") :: CFrame
	local departure = departureEffects(train, trainMount)
	local upMount = up:GetAttribute("Mount") :: CFrame
	local downMount = down:GetAttribute("Mount") :: CFrame

	local guides: { Vector3 } = {}
	local dips: { number } = {}
	local distance = { 0 }
	for i = 1, 6 do
		guides[i] = line:GetAttribute("Guide" .. i) :: Vector3
		if i > 1 then
			dips[i - 1] = line:GetAttribute("Sag" .. (i - 1)) :: number
			distance[i] = distance[i - 1] + (guides[i] - guides[i - 1]).Magnitude
		end
	end
	local length = distance[#distance]
	local function carriage(offset: number, side: number, now: number): CFrame
		local i = 1
		while i < #guides - 1 and offset > distance[i + 1] do
			i += 1
		end
		local t = (offset - distance[i]) / (distance[i + 1] - distance[i])
		local pos = guides[i]:Lerp(guides[i + 1], t) + Vector3.new(0, -4 * dips[i] * t * (1 - t), 5.5 * side)
		local sway = 0.017 * math.sin(1.38 * now + side)
		return lift * CFrame.new(pos) * CFrame.Angles(sway, 0, 0)
	end

	local function update()
		local now = workspace:GetServerTimeNow()
		-- Both ends of the bridge have a full train length of rock cover.
		-- Start eight studs deeper so the light builds before the cab is visible.
		local x = math.min((now % 38) * 12.5 - 179, 171)
		train.CFrame = rail * CFrame.new(x, 0, 0) * trainMount
		if departure then
			departure(x)
		end
		-- A reversible aerial tram. Decelerate into the terminal and pause inside.
		local half = 36
		local elapsed = now % (2 * half)
		local t = math.clamp((math.min(elapsed, 2 * half - elapsed) - 1.5) / (half - 3), 0, 1)
		local d = 0.5 * length * (1 - math.cos(t * math.pi))
		up.CFrame = carriage(d, 1, now) * upMount
		down.CFrame = carriage(length - d, -1, now) * downMount
	end
	update()
	bindings[line] = RunService.PreRender:Connect(update)
end

CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(line)
	local connection = bindings[line]
	if connection then
		connection:Disconnect()
		bindings[line] = nil
	end
end)
CollectionService:GetInstanceAddedSignal(TAG):Connect(attach)
for _, line in CollectionService:GetTagged(TAG) do
	attach(line)
end
