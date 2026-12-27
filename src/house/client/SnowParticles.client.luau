-- Срез снега виден только после BlowParticles от сервера. Рука подбирает снег короткой дугой,
-- движок перекатывает его к куче, снегоуборщик стягивает полосу в сопло. Комья лопаты в ShovelChunksClient.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local snowGame = ReplicatedStorage:WaitForChild("SnowGame")
local blowParticles = snowGame:WaitForChild("Remotes"):WaitForChild("BlowParticles")
local cutSurface = require(snowGame:WaitForChild("CutSurface"))
local motion = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Ui")).Motion
local lite = require(snowGame:WaitForChild("ToolUse")).isLite()
local rng = Random.new()

-- Эмиттеры выключены. Все частицы летят независимо от последующих перемещений Attachment.
local attachment = Instance.new("Attachment")
attachment.Name = "SnowSuctionFx"
attachment.Parent = workspace.Terrain

local function emitter(name: string, size: NumberSequence, spread: number, gravity: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.Enabled = false
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.EmissionDirection = Enum.NormalId.Front
	e.Color = ColorSequence.new(Color3.fromRGB(205, 224, 242), Color3.fromRGB(252, 254, 255))
	e.LightInfluence = 0.72
	e.Size = size
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-100, 100)
	e.SpreadAngle = Vector2.new(spread, spread)
	e.Acceleration = -Vector3.yAxis * gravity
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.12),
		NumberSequenceKeypoint.new(0.6, 0.28),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Parent = attachment
	return e
end

-- Пыль поднимается у кромки и быстро оседает. Никаких частиц у камеры.
local puff = emitter(
	"Puff",
	NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.3),
		NumberSequenceKeypoint.new(0.48, 1.02),
		NumberSequenceKeypoint.new(1, 1.06),
	}),
	48,
	7
)
puff.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.65),
	NumberSequenceKeypoint.new(0.24, 0.32),
	NumberSequenceKeypoint.new(1, 1),
})
puff.Speed = NumberRange.new(1.4, 2.8)
puff.Lifetime = NumberRange.new(0.32, 0.46)
puff.Drag = 2.5

local gravity = 40
local grain = emitter("Bits", NumberSequence.new(0.32, 0.14), 28, gravity)
local stream = emitter("Intake", NumberSequence.new(0.37, 0.12), 5, 0)
stream.Orientation = Enum.ParticleOrientation.VelocityParallel
stream.Rotation = NumberRange.new(0)
stream.RotSpeed = NumberRange.new(0)
stream.Squash = NumberSequence.new(-0.28, -0.6)

local function aim(start: Vector3, velocity: Vector3)
	-- Для почти вертикального броска мировая ось Y не годится как опора.
	local up = if math.abs(velocity.Unit.Y) > 0.97 then Vector3.xAxis else Vector3.yAxis
	attachment.WorldCFrame = CFrame.lookAlong(start, velocity, up)
end

-- Край трубы и направление из chute() в blender/snowblower.py относительно Handle.
-- Труба едет вместе с машиной, выпущенная струя продолжает полёт самостоятельно.
local outlet = Vector3.new(0.712, -0.045, -2.649)
local tangent = Vector3.new(0.923, 0.309, 0.230)
local port = Instance.new("Attachment")
port.Name = "SnowDischarge"
port.CFrame = CFrame.lookAlong(outlet, tangent)
local powder = emitter(
	"Discharge",
	NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.52),
		NumberSequenceKeypoint.new(0.46, 1.04),
		NumberSequenceKeypoint.new(1, 1.54),
	}),
	8,
	24
)
powder.Parent = port
powder.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(116, 153, 190)),
	ColorSequenceKeypoint.new(0.48, Color3.fromRGB(233, 245, 255)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 255, 255)),
})
powder.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0),
	NumberSequenceKeypoint.new(0.56, 0.23),
	NumberSequenceKeypoint.new(1, 1),
})
powder.Rate = 66
powder.LightInfluence = 0.22
powder.VelocityInheritance = 0.72
powder.Lifetime = NumberRange.new(0.30, 0.46)
powder.Drag = 1.65
powder.Speed = NumberRange.new(12, 15.2)
local spray = emitter("Spray", NumberSequence.new(0.24, 0.1), 16, 30)
spray.Parent = port
spray.Texture = "rbxasset://textures/particles/sparkles_main.dds"
spray.Color = ColorSequence.new(Color3.fromRGB(148, 182, 207), Color3.fromRGB(252, 254, 255))
spray.Rate = 47
spray.VelocityInheritance = 0.72
spray.Lifetime = NumberRange.new(0.32, 0.54)
spray.Speed = NumberRange.new(10, 14.5)

local function discharge(tool: Tool, dense: boolean)
	local handle = tool:FindFirstChild("Handle")
	if not handle or not handle:IsA("BasePart") then
		return
	end
	local jet = handle:FindFirstChild(port.Name)
	if not jet then
		jet = port:Clone()
		jet.Parent = handle
	end
	local mist = jet:FindFirstChild("Discharge") :: ParticleEmitter
	local bits = jet:FindFirstChild("Spray") :: ParticleEmitter
	if not dense then
		mist:Emit(2)
		bits:Emit(1)
		return
	end
	-- Перекрываем зазор между серверными срезами. Одна короткая задача на всю струю.
	jet:SetAttribute("Until", os.clock() + 0.115)
	if mist.Enabled then
		return
	end
	mist.Enabled = true
	bits.Enabled = true
	task.defer(function()
		while jet:IsDescendantOf(workspace) do
			local left = jet:GetAttribute("Until") - os.clock()
			if left <= 0 then
				break
			end
			task.wait(left)
		end
		mist.Enabled = false
		bits.Enabled = false
	end)
end

local function lift(start: Vector3)
	attachment.WorldCFrame = CFrame.new(start) * CFrame.Angles(math.pi / 2, 0, 0)
	puff:Emit(1)
end

local function toss(start: Vector3, goal: Vector3, hand: boolean, count: number)
	local toward = (goal - start) * Vector3.new(1, 0, 1)
	local distance = toward.Magnitude
	local time = if hand then 0.39 else 0.26
	-- Короткий подхват ладонью. У отвала больше горизонтальная скорость и ниже дуга.
	local reach = math.min(distance, if hand then 1.04 else 1.65)
	local v = toward * (reach / math.max(distance, 0.01) / time) + Vector3.yAxis * (gravity * time / 2)
	aim(start, v)
	grain.Speed = NumberRange.new(v.Magnitude * 0.82, v.Magnitude * 1.08)
	grain.Lifetime = NumberRange.new(time * 0.8, time * 1.06)
	grain:Emit(count)
end

local function suction(start: Vector3, intake: Vector3)
	local offset = intake - start
	local distance = offset.Magnitude
	if distance < 0.32 then
		return
	end
	local time = math.clamp(distance / 21, 0.11, 0.38)
	aim(start, offset)
	stream.Speed = NumberRange.new(distance / time * 0.94, distance / time)
	stream.Lifetime = NumberRange.new(time)
	stream:Emit(1)
end

local lastCut: { [Player]: number } = {}
Players.PlayerRemoving:Connect(function(p)
	lastCut[p] = nil
end)

blowParticles.OnClientEvent:Connect(function(blower, nozzlePos, points)
	if
		typeof(blower) ~= "Instance"
		or not blower:IsA("Player")
		or typeof(nozzlePos) ~= "Vector3"
		or type(points) ~= "table"
	then
		return
	end
	local character = blower.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") or #points == 0 then
		return
	end
	local tool = character:FindFirstChildOfClass("Tool")
	local id = if tool then tool:GetAttribute("SnowToolId") else "Hand"
	local old = id == "Shovel" and RunService:IsStudio() and workspace:GetAttribute("DebugShovelFxOld") == true
	if id ~= "Hand" and id ~= "Blower" and id ~= "Vacuum" and not old then
		return
	end
	local own = blower == Players.LocalPlayer
	local reduced = motion.reduced()
	if
		not own
		and (reduced or (workspace.CurrentCamera.CFrame.Position - root.Position).Magnitude > (if lite then 24 else 40))
	then
		return
	end
	local now = os.clock()
	local gap = if reduced
		then 0.22
		elseif not own then 0.145
		elseif id == "Hand" then 0.11
		elseif lite then 0.09
		else 0.045
	if now - (lastCut[blower] or -math.huge) < gap then
		return
	end
	lastCut[blower] = now
	-- Для движка nozzlePos на самом деле координаты кучи. Подмена на локальное сопло тянула снег назад.
	local nozzle = tool and tool:FindFirstChild("Nozzle")
	local intake = if nozzle and nozzle:IsA("BasePart") then nozzle.Position else nozzlePos
	local limit = if reduced or not own then 1 elseif lite then 2 else 4
	for index = 1, math.min(#points, limit) do
		local point = points[index]
		if typeof(point) ~= "Vector3" then
			continue
		end
		local start = cutSurface.contact(point) + Vector3.yAxis * rng:NextNumber(0.09, 0.16)
		if index == 1 and tool and id == "Vacuum" and not reduced then
			discharge(tool, own and not lite)
		end
		if index == 1 or (index == 3 and id == "Hand") then
			lift(start)
		end
		if reduced then
			break
		elseif id == "Vacuum" or old then
			suction(start, intake)
		else
			local hand = id == "Hand"
			toss(start, if hand then root.Position else nozzlePos, hand, if own and hand then 2 else 1)
		end
	end
end)

-- Старое облако из модели шло даже на асфальте, пока была зажата кнопка.
-- Клиент убирает только автоматический поток этих сопел. Серверный Enabled и аудио не трогаем.
local function onAdded(child: Instance)
	if not child:IsA("ParticleEmitter") or child.Name ~= "SuctionDust" then
		return
	end
	local nozzle = child.Parent
	local tool = nozzle and nozzle.Parent
	if nozzle and nozzle.Name == "Nozzle" and tool and tool:IsA("Tool") and tool:GetAttribute("SnowToolId") then
		child.Rate = 0
	end
end

local function watchCharacter(character: Model)
	character.DescendantAdded:Connect(onAdded)
	for _, child in character:GetDescendants() do
		onAdded(child)
	end
end
local function watchPlayer(p: Player)
	p.CharacterAdded:Connect(watchCharacter)
	if p.Character then
		watchCharacter(p.Character)
	end
end
Players.PlayerAdded:Connect(watchPlayer)
for _, p in Players:GetPlayers() do
	watchPlayer(p)
end
