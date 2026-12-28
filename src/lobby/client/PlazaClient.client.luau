--!strict
-- The railway and the two cabins are non-interactive scenery. Only the three anchored
-- render meshes move. Sample an absolute clock so joining or streaming in never restarts a trip.
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")

local TAG = "HarborLine"
local bindings: { [Instance]: RBXScriptConnection } = {}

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
	-- The vent is on the leading car. Older scenes can still run the line without it.
	local vent = train:FindFirstChild("Exhaust")
	local plume = vent and vent:FindFirstChildOfClass("ParticleEmitter")
	local outletX = if vent and vent:IsA("Attachment") then (trainMount * vent.CFrame).X else 0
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
		local x = math.min((now % 38) * 12.5 - 171, 171)
		train.CFrame = rail * CFrame.new(x, 0, 0) * trainMount
		if plume then
			-- Leave the last puffs outside the portals as the train enters the rock.
			local outside = math.abs(x + outletX) < 106
			if plume.Enabled ~= outside then
				plume.Enabled = outside
			end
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
