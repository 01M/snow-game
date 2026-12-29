--!strict
-- A physical sale opens one drain. There is no running animation in the idle state.
local run = game:GetService("RunService")
local storage = game:GetService("ReplicatedStorage")
local snow = storage:WaitForChild("SnowGame")
local yard = workspace:WaitForChild("SnowYard")
local batch = snow:WaitForChild("Remotes"):WaitForChild("MelterBatch") :: RemoteEvent
local flight = require(snow:WaitForChild("Config")).MelterTossTime
local lite = require(snow:WaitForChild("ToolUse")).isLite()
local Ui = require(storage:WaitForChild("Shared"):WaitForChild("Ui"))
local YardAudio = require(storage:WaitForChild("Shared"):WaitForChild("YardAudio"))

-- Times relative to snow arriving, then to the valve closing.
local OPEN = 0.17
local HIT = OPEN + 0.235
local FLOW_START = HIT - 0.035 -- Lead in just before the water reaches the pan.
local FLOW_END = 0.255
local DRIP = 0.19
local LAST_DRIP = 0.66
local GATHER = 0.155
local FALL = 0.245
local FIRST_HIT = DRIP + GATHER + FALL
local LAST_HIT = LAST_DRIP + GATHER + FALL

local function smooth(t: number): number
	local x = math.clamp(t, 0, 1)
	return x * x * (3 - 2 * x)
end

-- Reuse a few real beads. Their short arcs start at the foot of the jet and
-- end on the grate. Sampling by age also keeps the splash bounded at low FPS.
local function spray(bead: MeshPart, surface: CFrame, scale: number)
	local pool = Instance.new("Folder")
	pool.Name = "Splash"
	pool.Parent = bead.Parent
	local beads: { MeshPart } = {}
	for i = 1, if lite then 2 else 7 do
		local piece = bead:Clone()
		piece.Size *= 0.29 + 0.13 * (i % 3) / 2
		piece.Color = Color3.fromRGB(182, 222, 238)
		piece.Parent = pool
		table.insert(beads, piece)
	end
	local function draw(age: number, tail: number, pressure: number)
		for i, piece in beads do
			local period = 0.22 + 0.013 * i
			local phase = age - HIT - 0.025 * (i - 1)
			local cycle = math.floor(phase / period)
			local t = phase % period
			local strength = pressure
			if tail >= FIRST_HIT then
				t = tail - (if tail >= LAST_HIT then LAST_HIT else FIRST_HIT)
				strength = if tail >= LAST_HIT then 0.27 else 0.45
			elseif phase < 0 or tail - t > 0.18 then
				piece.Transparency = 1
				continue
			end
			local u = t / period
			if u >= 1 or (tail >= FIRST_HIT and i > 3) then
				piece.Transparency = 1
				continue
			end
			local angle = i * 2.4 + (if tail >= FIRST_HIT then 0 else cycle * 1.72)
			local height = 4 * u * (1 - u) * (0.19 + 0.067 * (i % 4)) * strength
			local radius = 0.09 + u * (0.38 + 0.14 * math.cos(i * 3.1)) * math.sqrt(strength)
			piece.CFrame = surface
				* CFrame.Angles(0, angle, 0)
				* CFrame.new(0, height * scale, radius * scale)
				* CFrame.Angles(0.36 + u * 2.48, 0, 0)
			piece.Transparency = 0.19 + 0.81 * smooth((u - 0.61) / 0.39)
		end
	end
	return pool, draw
end

local function plumbing(kit: Model, primary: boolean)
	local wheel = kit:FindFirstChild("Handwheel") :: MeshPart
	local pool = kit:FindFirstChild("Pool") :: MeshPart
	local water = kit:FindFirstChild("Water") :: MeshPart
	local crest = kit:FindFirstChild("Crest") :: MeshPart
	local ring = kit:FindFirstChild("Ripple") :: MeshPart
	local bead = kit:FindFirstChild("Drop") :: MeshPart
	local closed = wheel.CFrame
	local jet, glint, ripple, drop = water.Size, crest.Size, ring.Size, bead.Size
	local parkedWater, parkedCrest, parkedDrop = water.CFrame, crest.CFrame, bead.CFrame
	local scale = kit:GetScale()
	local surface = pool.CFrame + Vector3.yAxis * (pool.Size.Y / 2)
	local splashes, splash = spray(bead, surface, scale)
	local mouth = surface + Vector3.yAxis * jet.Y

	local function draw(age: number, tail: number, pressure: number, reduced: boolean)
		-- tail is negative until shutoff. Keep the wheel open for overlapping loads.
		local lift = smooth(age / 0.45) * (1 - smooth((tail + 0.35) / 0.42))
		if not reduced then
			wheel.CFrame = closed * CFrame.Angles(0, 0, math.rad(153) * lift)
		end
		local head = math.clamp((age - OPEN) / 0.235, 0, 1) ^ 2
		local cut = math.clamp(tail / FLOW_END, 0, 1) ^ 2
		local length = head - cut
		if length > 0.025 then
			local flow = math.min(smooth((age - 0.13) / 0.24), 1 - smooth((tail + 0.21) / 0.52))
			local width = (0.42 + 0.58 * pressure) * (0.27 + 0.73 * flow)
			if not reduced then
				width *= 1 + 0.067 * math.sin(26 * age) + 0.048 * math.sin(41 * age)
			end
			local stretch = Vector3.new(width, length, width)
			local cf = mouth * CFrame.new(0, -jet.Y * (head + cut) / 2, 0)
			local twist = if reduced then 0 else 0.26 * math.sin(13 * age) + 0.17 * math.sin(19 * age)
			water.Size = jet * stretch
			water.CFrame = cf * CFrame.Angles(0, twist, 0)
			water.Transparency = 0.52
			if not lite and not reduced then
				-- Advect the broken highlights down the taper. Fade at both ends
				-- so the next set can enter from the lip without a visible reset.
				local phase = (age - OPEN) / 0.32
				local u = phase % 1
				local h = 0.46 + 0.15 * u
				local radius = width * (1.015 - 0.195 * u)
				local fall = (0.5 - (0.32 * u + 0.68 * u * u)) * (1 - h)
				crest.Size = glint * Vector3.new(radius, length * h, radius)
				crest.CFrame = cf
					* CFrame.new(0, fall * length * jet.Y, 0)
					* CFrame.Angles(0, twist + math.floor(phase) * 1.8, 0)
				crest.Transparency = 1 - 0.63 * smooth(u * 5) * smooth((1 - u) * 5)
			end
		else
			water.Transparency = 1
			crest.Transparency = 1
		end
		if reduced then
			return
		end
		splash(age, tail, pressure)

		-- Two beads gather at the lip, break away and fall. Ripple timing follows
		-- the actual contact of each bead, even if a frame was skipped.
		local last = tail >= LAST_DRIP
		local t = tail - (if last then LAST_DRIP else DRIP)
		local falling = math.clamp((t - GATHER) / FALL, 0, 1)
		if t >= 0 and falling < 1 then
			local size = (0.3 + 0.7 * smooth(t / GATHER)) * (if last then 0.62 else 1)
			bead.Size = drop * size
			bead.CFrame = mouth * CFrame.new(0, -bead.Size.Y * 0.38 - falling ^ 2 * (jet.Y - bead.Size.Y * 0.71), 0)
			bead.Transparency = 0.29
		else
			bead.Transparency = 1
		end
		local u = if tail >= LAST_HIT
			then (tail - LAST_HIT) / 0.41
			elseif tail >= FIRST_HIT then (tail - FIRST_HIT) / 0.45
			elseif age >= HIT then ((age - HIT) % 0.37) / 0.37
			else 1
		if u < 1 and (tail < 0.38 or tail >= FIRST_HIT) then
			local radius = 0.12 + 1.23 * (1 - (1 - u) ^ 1.55)
			ring.Size = ripple * Vector3.new(radius, 1, radius)
			ring.Transparency = 0.34 + 0.66 * smooth(u)
		else
			ring.Transparency = 1
		end
	end
	local function reset()
		wheel.CFrame = closed
		water.CFrame, crest.CFrame, bead.CFrame = parkedWater, parkedCrest, parkedDrop
		for _, piece in { water, crest, ring, bead } do
			piece.Transparency = 1
		end
		water.Size, crest.Size, ring.Size, bead.Size = jet, glint, ripple, drop
		for _, piece in splashes:GetChildren() do
			(piece :: MeshPart).Transparency = 1
		end
	end
	local rim = kit:FindFirstChild("Ice") :: BasePart
	return draw, reset, splashes, YardAudio.melter(primary, rim.Position, wheel.Position, surface.Position)
end

local mounted: { [Model]: boolean } = {}
local function mount(model: Model, zone: BasePart, primary: boolean)
	if mounted[model] or not model:IsDescendantOf(yard) then
		return
	end
	local kit = model:FindFirstChild("DrainWorks")
	if not kit or not kit:IsA("Model") then
		return
	end
	mounted[model] = true
	local base = model:FindFirstChild("Melter_Concrete") :: BasePart
	local dial = model:FindFirstChild("Melter_Dial") :: BasePart
	local needle = model:FindFirstChild("Melter_Needle") :: BasePart
	local vent = if primary then model:FindFirstChild("SteamVent") else zone:FindFirstChild("Flue")
	local stack = vent and vent:FindFirstChildOfClass("ParticleEmitter")
	local bowl = primary and model:FindFirstChild("HopperVent")
	local steam = bowl and bowl:FindFirstChildOfClass("ParticleEmitter")
	local axis = ((dial.Position - base.Position) * Vector3.new(1, 0, 1)).Unit
	local home = needle.CFrame
	local pivot = CFrame.new(dial.Position)
	local rest = pivot:ToObjectSpace(home)
	local function gauge(heat: number)
		needle.CFrame = pivot * CFrame.fromAxisAngle(axis, math.rad(118 - 132 * heat)) * rest
	end
	gauge(0)
	local draw, reset, splashes, sounds = plumbing(kit, primary)
	local started, shut, pressure, last = 0, 0, 0, -1
	local previousAge, previousTail = 0, -math.huge
	local reduced = false
	local active: RBXScriptConnection? = nil
	local live = true
	local function stop()
		if active then
			active:Disconnect()
			active = nil
		end
		sounds.stop()
		reset()
		gauge(0)
	end
	local function update()
		local now = os.clock()
		local age, tail = now - started, now - shut
		if tail >= LAST_HIT + 0.42 or workspace:GetAttribute("MatchState") ~= "playing" then
			stop()
			return
		end
		local kick = if reduced then 0 else math.sin(age * 22) * math.exp(-age * 4) * 0.21
		gauge(pressure * smooth(age / 0.29) * (1 - smooth((tail + 0.32) / 1.07)) * (1 - kick))
		draw(age, tail, pressure, reduced)
		-- Use the same clock as the jet. Another delivery can move shutoff
		-- backwards in this timeline without restarting the running water.
		if age >= FLOW_START and tail < FLOW_END then
			local gain = pressure * (0.16 + 0.84 * smooth((age - FLOW_START) / 0.065))
			sounds.flow(previousAge < FLOW_START, gain * (1 - smooth((tail + 0.11) / (FLOW_END + 0.11))))
		elseif tail >= FLOW_END and previousTail < FLOW_END then
			sounds.flow(false, 0)
		end
		if previousTail < -0.32 and tail >= -0.32 and tail < 0.05 then
			sounds.valve(false)
		end
		if not reduced then
			if previousTail < FIRST_HIT and tail >= FIRST_HIT and tail < FIRST_HIT + 0.15 then
				sounds.drop(false)
			elseif previousTail < LAST_HIT and tail >= LAST_HIT and tail < LAST_HIT + 0.15 then
				sounds.drop(true)
			end
		end
		previousAge, previousTail = age, tail
	end
	local function receive(target: BasePart?, _origin: Vector3, amount: number)
		if target ~= zone then
			return
		end
		local calm = Ui.Motion.reduced()
		if primary and not calm then
			task.wait(flight)
		end
		if not live or not model:IsDescendantOf(yard) or workspace:GetAttribute("MatchState") ~= "playing" then
			return
		end
		local now = os.clock()
		local load = math.min(1, amount / 60)
		if not active or now >= shut then
			stop()
			started = now
			previousAge, previousTail = 0, -math.huge
			reduced = calm
			pressure = 0.49 + 0.51 * load
			sounds.valve(true)
			active = run.Heartbeat:Connect(update)
		else
			pressure = math.min(1, pressure + 0.12 + 0.25 * load)
		end
		shut = math.max(shut, now + 0.91 + 0.87 * load)
		if now - last > 0.28 then
			last = now
			sounds.load(pressure)
			if not reduced and steam then
				steam:Emit(if lite then 3 else 8)
			end
			if not reduced and stack then
				stack:Emit(if lite then 2 else 5)
			end
		end
	end
	local connection = batch.OnClientEvent:Connect(receive)
	local ancestry: RBXScriptConnection
	ancestry = model.AncestryChanged:Connect(function()
		if model:IsDescendantOf(yard) then
			return
		end
		live = false
		mounted[model] = nil
		ancestry:Disconnect()
		connection:Disconnect()
		stop()
		sounds.destroy()
		needle.CFrame = home
		splashes:Destroy()
	end)
end

local function added(child: Instance)
	if child.Name == "Snowmelter" and child:IsA("Model") then
		mount(child, child:FindFirstChild("SellZone") :: BasePart, true)
	elseif child.Name == "LateSnowDrop" and child:IsA("BasePart") then
		local model = child:WaitForChild("LateDropModel", 8)
		if model and model:IsA("Model") then
			child:WaitForChild("Flue", 5)
			mount(model, child, false)
		end
	end
end
yard.ChildAdded:Connect(added)
for _, child in yard:GetChildren() do
	task.spawn(added, child)
end
