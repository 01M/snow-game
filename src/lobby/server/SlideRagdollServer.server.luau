--!strict
-- Горка в лобби: на старте жёлоба (деталь с тегом SlideStart) персонаж падает и кувыркается вниз, внизу встаёт.
-- Сервер решает, когда начать и закончить, и выключает суставы анимации, а конечности держат шарниры.
-- Атрибут персонажа Ragdoll передаёт это клиенту (SlideRagdollClient), который сам управляет состоянием Humanoid.
-- Работает и на R6, и на R15: суставы берутся из самого персонажа, корневой сустав не трогаем.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local CHECK_INTERVAL = 0.1
local MIN_TIME = 1 -- сек, раньше не встаём
local MAX_TIME = 6 -- сек, позже встаём в любом случае: застрять в рэгдолле нельзя
local REST_SPEED = 5 -- studs/с, медленнее считается «докатился»
local REST_TIME = 0.5 -- сек так медленно, и встаём

type Ride = {
	started: number,
	slowSince: number?,
	humanoid: Humanoid,
	breakJointsOnDeath: boolean,
	joints: { Motor6D | AnimationConstraint },
	sockets: { Instance },
	collide: { [BasePart]: boolean },
}

local rides: { [Model]: Ride } = {}

-- Для старого рига: шарнир на месте Motor6D. Новому свой не нужен.
local function addSocket(motor: Motor6D, created: { Instance })
	if not motor.Part0 or not motor.Part1 then
		return
	end
	local a0 = Instance.new("Attachment")
	a0.CFrame = motor.C0
	a0.Parent = motor.Part0
	local a1 = Instance.new("Attachment")
	a1.CFrame = motor.C1
	a1.Parent = motor.Part1
	local socket = Instance.new("BallSocketConstraint")
	socket.Attachment0 = a0
	socket.Attachment1 = a1
	socket.LimitsEnabled = true
	socket.UpperAngle = 50
	socket.TwistLimitsEnabled = true
	socket.TwistLowerAngle = -40
	socket.TwistUpperAngle = 40
	socket.Parent = motor.Part1
	table.insert(created, socket)
	table.insert(created, a0)
	table.insert(created, a1)
end

local function startRide(character: Model, humanoid: Humanoid)
	local ride: Ride = {
		started = os.clock(),
		humanoid = humanoid,
		breakJointsOnDeath = humanoid.BreakJointsOnDeath,
		joints = {},
		sockets = {},
		collide = {},
	}
	rides[character] = ride
	humanoid.BreakJointsOnDeath = false
	for _, joint in character:GetDescendants() do
		if
			(joint:IsA("Motor6D") or joint:IsA("AnimationConstraint"))
			and joint.Name ~= "Root"
			and joint.Name ~= "RootJoint"
			and joint.Enabled
		then
			if joint:IsA("Motor6D") then
				addSocket(joint, ride.sockets)
			end
			table.insert(ride.joints, joint)
			joint.Enabled = false
		end
	end
	-- На время спуска конечности должны сталкиваться с жёлобом.
	for _, part in character:GetChildren() do
		if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
			ride.collide[part] = part.CanCollide
			part.CanCollide = true
		end
	end
	character:SetAttribute("Ragdoll", true)
end

local function endRide(character: Model, ride: Ride)
	rides[character] = nil
	for part, value in ride.collide do
		if part.Parent == character then
			part.CanCollide = value
		end
	end
	for _, object in ride.sockets do
		object:Destroy()
	end
	for _, joint in ride.joints do
		if joint:IsDescendantOf(character) then
			joint.Enabled = true
		end
	end
	if ride.humanoid.Parent == character then
		ride.humanoid.BreakJointsOnDeath = ride.breakJointsOnDeath
	end
	character:SetAttribute("Ragdoll", false)
end

local function inPart(part: BasePart, position: Vector3): boolean
	local rel = part.CFrame:PointToObjectSpace(position)
	local half = part.Size / 2
	return math.abs(rel.X) <= half.X and math.abs(rel.Y) <= half.Y and math.abs(rel.Z) <= half.Z
end

local acc = 0
RunService.Heartbeat:Connect(function(dt: number)
	acc += dt
	if acc < CHECK_INTERVAL then
		return
	end
	acc = 0
	local now = os.clock()
	local starts = CollectionService:GetTagged("SlideStart")

	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if
			character
			and root
			and root:IsA("BasePart")
			and humanoid
			and humanoid.Health > 0
			and not rides[character]
		then
			for _, start in starts do
				if start:IsA("BasePart") and inPart(start, root.Position) then
					startRide(character, humanoid)
					break
				end
			end
		end
	end

	for character, ride in rides do
		local root = character:FindFirstChild("HumanoidRootPart")
		if
			not character.Parent
			or not root
			or not root:IsA("BasePart")
			or ride.humanoid.Parent ~= character
			or ride.humanoid.Health <= 0
		then
			endRide(character, ride)
		else
			local elapsed = now - ride.started
			if root.AssemblyLinearVelocity.Magnitude < REST_SPEED then
				ride.slowSince = ride.slowSince or now
			else
				ride.slowSince = nil
			end
			local rested = ride.slowSince ~= nil and now - ride.slowSince >= REST_TIME
			if elapsed >= MAX_TIME or (elapsed >= MIN_TIME and rested) then
				endRide(character, ride)
			end
		end
	end
end)
