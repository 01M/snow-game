--!strict
-- Декоративные створки AlpineEstate. Серверные ворота и замки остаются в Blockout.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Motion = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Ui")).Motion
local YardAudio = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("YardAudio"))
local estate = workspace:WaitForChild("AlpineEstate")
local yard = workspace:WaitForChild("SnowYard")
local score = yard:WaitForChild("Yard"):WaitForChild("Score") :: IntValue
local backyard = yard:WaitForChild("Backyard"):WaitForChild("State") :: StringValue

type Pose = (number) -> ()

-- Петли из blender/estate/gates.py. В Snowline садовая створка уже открыта на 74°.
-- Внутри пролёта только 16 деталей каждой створки, столбы стоят снаружи.
local function leaf(model: Instance, side: number): Pose?
	local garden = side == 0
	local hinge = if garden then CFrame.new(-51.68, 0, -88.32) else CFrame.new(side * 7.68, 0, 26.68)
	local angle = math.rad(if garden then -54 else side * 17.5)
	local rest: { [BasePart]: CFrame } = {}
	local count = 0
	for _, part in model:GetChildren() do
		if not part:IsA("BasePart") or part.CanCollide or not part.Anchored then
			continue
		end
		local p = part.Position
		local moving = if garden
			then p.X > -51.9 and p.X < -40 and p.Z < -88.2
			else p.X * side > 0 and p.X * side < 7.9 and p.Z < 26.8
		if moving then
			rest[part] = part.CFrame
			count += 1
		end
	end
	if count ~= 16 then
		return nil
	end
	return function(amount: number)
		local turn = hinge * CFrame.Angles(0, angle * amount, 0) * hinge:Inverse()
		for part, frame in rest do
			part.CFrame = turn * frame
		end
	end
end

-- Обе модели Atomic. При повторной подгрузке после открытия сразу подходит поза из Edit.
local function watch(name: string, duration: number, awaitOpen: () -> ())
	local poses: { Pose } = {}
	local function set(amount: number)
		for _, pose in poses do
			pose(amount)
		end
	end
	local function mount(model: Instance)
		if model.Name ~= name then
			return
		end
		if name == "ArrivalGate" then
			local left, right = leaf(model, -1), leaf(model, 1)
			if left and right then
				poses = { left, right }
			end
		else
			local gate = leaf(model, 0)
			if gate then
				poses = { gate }
			end
		end
		set(1)
	end
	local added = estate.ChildAdded:Connect(mount)
	local removed = estate.ChildRemoved:Connect(function(model)
		if model.Name == name then
			set(0)
			table.clear(poses)
		end
	end)
	local model = estate:FindFirstChild(name)
	if model then
		mount(model)
	end
	awaitOpen()
	added:Disconnect()
	if #poses > 0 then
		local pos = if name == "ArrivalGate" then Vector3.new(0, 3.5, 26.68) else Vector3.new(-51.68, 3.5, -88.32)
		YardAudio.gate(pos, duration)
	end
	if not Motion.reduced() then
		local elapsed = 0
		while #poses > 0 and elapsed < duration do
			elapsed += RunService.PreRender:Wait()
			local t = math.min(1, elapsed / duration)
			set(1 - t * t * (3 - 2 * t))
		end
	end
	set(0)
	removed:Disconnect()
end

local function entered(): boolean
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		local p = root.Position
		if math.abs(p.X) < 12 and p.Z < 34 and p.Z > 15 then
			return true
		end
	end
	return score.Value > 0
end

if not entered() then
	task.spawn(watch, "ArrivalGate", 0.62, function()
		repeat
			task.wait(0.1)
		until entered()
	end)
end
if backyard.Value == "locked" then
	watch("GardenGate", 0.94, function()
		repeat
			backyard.Changed:Wait()
		until backyard.Value ~= "locked"
	end)
end
