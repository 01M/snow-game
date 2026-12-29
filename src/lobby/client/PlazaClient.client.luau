--!strict
-- The railway and the two cabins are non-interactive scenery. Only the three anchored
-- render meshes move. Sample an absolute clock so joining or streaming in never restarts a trip.
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local YardAudio = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("YardAudio"))

local TAG = "HarborLine"
local WEST_PORTAL, EAST_PORTAL = -112, 112
local bindings: { [Instance]: RBXScriptConnection } = {}

-- Sample the same patches of windblown snow on every crossing. A patch
-- tapers on both sides so low frame rates and streaming need no burst timers.
local function drift(x: number, center: number, width: number): number
	local t = math.max(0, 1 - math.abs(x - center) / width)
	return t * t * (3 - 2 * t)
end

local function powderRate(x: number): number
	if x < WEST_PORTAL or x >= EAST_PORTAL then
		return 0
	end
	local exit = math.clamp(1 - (x - WEST_PORTAL - 16) / 9, 0, 1)
	local gust = math.max(0.64 * drift(x, -61, 9), 0.81 * drift(x, -8, 12), 0.56 * drift(x, 68, 8))
	local fade = math.min(1, (EAST_PORTAL - x) / 6)
	return math.round((8.5 + 12.5 * math.max(exit, gust)) * fade)
end

local function trainEffects(train: MeshPart, mount: CFrame): ((number) -> ())?
	local lamps = train:FindFirstChild("HeadlightSpill")
	if not lamps then
		return nil -- The base railway also runs without the Lakeside detailing.
	end
	local glow = lamps:FindFirstChildOfClass("PointLight")
	local front = train:FindFirstChild("BogieLeft")
	if not (glow and front and front:IsA("Attachment")) then
		return nil
	end
	local axle = (mount * front.CFrame).X
	local peak = glow.Brightness
	local powder: { ParticleEmitter } = {}
	local grains: { ParticleEmitter } = {}
	local wake: { ParticleEmitter } = {}
	local tail = 0
	-- Bind once per streamed line. Older rigs have only the leading pair.
	for _, side in { "Left", "Right" } do
		local bogie = train:FindFirstChild("Bogie" .. side)
		local dust = bogie and bogie:FindFirstChild("Powder")
		local flecks = bogie and bogie:FindFirstChild("Grains")
		local rear = train:FindFirstChild("Wake" .. side)
		local swirl = rear and rear:FindFirstChild("Powder")
		if dust and dust:IsA("ParticleEmitter") then
			table.insert(powder, dust)
		end
		if flecks and flecks:IsA("ParticleEmitter") then
			table.insert(grains, flecks)
		end
		if rear and rear:IsA("Attachment") and swirl and swirl:IsA("ParticleEmitter") then
			tail = (mount * rear.CFrame).X
			table.insert(wake, swirl)
		end
	end
	local previousRate = -1
	return function(x: number)
		local lead = x + axle
		local travel = lead - WEST_PORTAL
		-- The nose clears the lip about five studs before the leading bogie.
		local weight = math.clamp(math.min((travel + 20) / 9, (3 - travel) / 11), 0, 1)
		if weight > 0 then
			glow.Brightness = peak * weight * weight * (3 - 2 * weight)
			glow.Enabled = true
		elseif glow.Enabled then
			glow.Enabled = false
			glow.Brightness = peak
		end

		local rate = powderRate(lead)
		if rate ~= previousRate then
			previousRate = rate
			for _, emitter in powder do
				emitter.Rate = rate
				emitter.Enabled = rate > 0
			end
			for _, emitter in grains do
				emitter.Enabled = rate >= 13
			end
		end
		-- The last coach is still on the bridge after the locomotive enters the rock.
		local trailing = x + tail >= WEST_PORTAL and x + tail < EAST_PORTAL
		if wake[1] and wake[1].Enabled ~= trailing then
			for _, emitter in wake do
				emitter.Enabled = trailing
			end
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
	local effects = trainEffects(train, trainMount)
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

	local nextAudio = 0
	local function update()
		local now = workspace:GetServerTimeNow()
		-- Both ends of the bridge have a full train length of rock cover.
		-- Start eight studs deeper so the light builds before the cab is visible.
		local x = math.min((now % 38) * 12.5 - 179, 171)
		train.CFrame = rail * CFrame.new(x, 0, 0) * trainMount
		if now >= nextAudio then
			nextAudio = now + 0.04
			-- The first and last bogies are about 46 studs from the centre.
			local from = x - WEST_PORTAL + 46
			local to = EAST_PORTAL + 46 - x
			local level = math.clamp(math.min(from, to) / 46, 0, 1)
			local pos = rail * Vector3.new(math.clamp(x, WEST_PORTAL, EAST_PORTAL), 1, 0)
			YardAudio.train(pos, from / 12.5, level)
		end
		if effects then
			effects(x)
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
		YardAudio.stopTrain()
		bindings[line] = nil
	end
end)
CollectionService:GetInstanceAddedSignal(TAG):Connect(attach)
for _, line in CollectionService:GetTagged(TAG) do
	attach(line)
end
