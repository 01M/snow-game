--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local gameFolder = ReplicatedStorage:WaitForChild("SnowGame")
local newBird = require(gameFolder:WaitForChild("Bullfinch"))
local toolUse = require(gameFolder:WaitForChild("ToolUse"))
local motion = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Ui")).Motion
local props = workspace:WaitForChild("Blockout"):WaitForChild("Props")
local front = workspace:WaitForChild("SnowYard"):WaitForChild("Yard")
local score = front:WaitForChild("Score") :: IntValue
local total = front:WaitForChild("Total") :: IntValue
local state = front:WaitForChild("State") :: StringValue

-- Положение по реальным снежным крышкам фонарей. При выгрузке опоры птица тоже пропадает.
local posts = { Vector3.new(-9.3, 0, 28.52), Vector3.new(-4.3, 0, 3), Vector3.new(4.65, 0, -22) }
local headings = { -1.34, -1.83, 1.74 }
local caps: { [number]: BasePart } = {}
local bird, pose = newBird()
local index = 0
local generation = 0

local function perch(n: number): CFrame?
	local cap = caps[n]
	if not cap then
		return nil
	end
	-- У середины колпака латунный наконечник, лапки стоят на скате.
	return CFrame.new(cap.Position + Vector3.yAxis * (cap.Size.Y / 2 - 0.095))
		* CFrame.Angles(0, headings[n], 0)
		* CFrame.new(0, 0, -0.285)
end

local function stage(): number
	if
		state.Value == "finished"
		or bit32.btest(tonumber(front:GetAttribute("RouteMask")) or 0, 1)
		or (total.Value > 0 and score.Value >= total.Value * 0.1)
	then
		return 3
	end
	return if score.Value > 0 then 2 else 1
end

local function ease(x: number): number
	local u = math.clamp(x, 0, 1)
	return u * u * (3 - 2 * u)
end

local function fly(from: CFrame, to: CFrame, arc: number, ticket: number)
	local lite = toolUse.isLite()
	local duration = 2.05
	local delta = to.Position - from.Position
	local start = os.clock()
	local nextFrame = 0
	while ticket == generation do
		local elapsed = os.clock() - start
		if elapsed >= duration or motion.reduced() then
			break
		end
		if elapsed >= nextFrame then
			nextFrame = elapsed + (if lite then 1 / 26 else 1 / 60)
			local t = elapsed / duration
			local u = 0.42 * t + 0.58 * ease(t)
			local arch = math.sin(math.pi * u)
			local spread = ease(t / 0.13) * ease((1 - t) / 0.14)
			-- Разгон над снегом, короткое планирование и торможение перед касанием.
			local flap = 1 - 0.85 * ease((t - 0.29) / 0.15) * ease((0.76 - t) / 0.13)
			local beat = 0.24 + 0.93 * flap * math.sin(elapsed * 33)
			-- Проход низко над дорожкой остаётся в поле зрения под верхней полосой HUD.
			local rise = Vector3.new(arc, -1.56, 0)
			local lift = 0.64 * math.sin(3 * math.pi * u) + 0.098 * beat * spread
			local p = from.Position + delta * u + rise * arch + Vector3.yAxis * lift
			local travel = delta
				+ rise * (math.pi * math.cos(math.pi * u))
				+ Vector3.yAxis * (1.92 * math.pi * math.cos(3 * math.pi * u))
			local aim = CFrame.lookAt(Vector3.zero, travel) * CFrame.Angles(-0.41 * spread, 0, -0.065 * arc * arch)
			local turn = from.Rotation:Lerp(aim, ease(t / 0.16)):Lerp(to.Rotation, ease((t - 0.82) / 0.18))
			pose(CFrame.new(p) * turn, spread, beat * spread, 0)
		end
		RunService.PreRender:Wait()
	end
	if ticket == generation then
		pose(to, 0, 0, 0)
		task.wait(0.38)
		local glance = os.clock()
		while ticket == generation and not motion.reduced() do
			local t = math.min((os.clock() - glance) / 0.82, 1)
			pose(to, 0, 0, 0.59 * (ease(t * 5) - ease((t - 0.74) * 4)))
			if t == 1 then
				break
			end
			task.wait(0.04)
		end
	end
end

local function show(n: number, animate: boolean)
	local from = perch(index)
	local to = perch(n)
	index = n
	generation += 1
	if not to then
		bird.Parent = nil
		return
	end
	local camera = workspace.CurrentCamera
	local visible = camera and (camera.CFrame.Position - to.Position).Magnitude < 55
	if animate and visible and from and bird.Parent and not motion.reduced() then
		task.spawn(fly, from, to, if n == 2 then 10.3 else -4.4, generation)
	else
		bird.Parent = workspace
		pose(to, 0, 0, 0)
	end
end

local function track(part: Instance)
	if part.Name ~= "Lantern_Snow" or not part:IsA("BasePart") then
		return
	end
	for n, target in posts do
		if (part.Position * Vector3.new(1, 0, 1) - target).Magnitude < 0.1 then
			caps[n] = part
			if index == n then
				show(n, false)
			end
			return
		end
	end
end
props.DescendantAdded:Connect(track)
props.DescendantRemoving:Connect(function(part)
	if part.Name == "Lantern_Snow" then
		for n, cap in caps do
			if cap == part then
				caps[n] = nil
				if index == n then
					show(n, false)
				end
				break
			end
		end
	end
end)
for _, part in props:GetDescendants() do
	track(part)
end
show(stage(), false)
local function progress()
	local n = stage()
	if n > index then
		show(n, n == index + 1)
	end
end
score.Changed:Connect(progress)
total.Changed:Connect(progress)
state.Changed:Connect(progress)
front:GetAttributeChangedSignal("RouteMask"):Connect(progress)
