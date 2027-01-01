--!strict
-- PileClient: плавный вид куч снега Движка. Только клиент, сервер (PileServer) остаётся источником правды.
-- Серверный шар в Workspace.SnowYard.Piles скрыт локально (LocalTransparencyModifier); вместо него свой Part,
-- который каждый кадр догоняет позицию и размер сервера экспоненциальным сглаживанием (не зависит от FPS).
-- Свою кучу (держу Движок, куча перед игроком) ставим по своему персонажу той же формулой, что PileServer.push:
-- сервер видит персонажа на пинг позже, без предсказания куча отстаёт от скребка и догоняет рывками.
-- Исчезновение: слияние — куча съезжает в соседнюю, люк — тонет в крышке, иначе быстро тает; новая куча вырастает.
-- Сугроб под нажимом скребка оседает и расходится в стороны. Шаблон SnowGame.PileMound (MeshPart из
-- blender/snow_pile.py + SurfaceAppearance с картами по UV: растяжение и поворот без швов; встроенный материал
-- Snow на меше проецируется по осям Part и даёт швы). Без шаблона — один warn, и кучи остаются серверными шарами.
-- Из-под переднего края вылетает снег. Один ParticleEmitter на кучу, вложение смещаем перед каждым Emit.
-- След на ширину кучи примерно равен радиусу сервера, чтобы Рука/Лопата (PileServer.take)
-- и слияние куч совпадали с тем, что видно.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local snowGame = ReplicatedStorage:WaitForChild("SnowGame")
local config = require(snowGame:WaitForChild("Config")) :: any
local toolUse = require(snowGame:WaitForChild("ToolUse")) :: any
local path = require(snowGame:WaitForChild("PilePath")).watch()
local cutSurface = require(snowGame:WaitForChild("CutSurface"))
local motion = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Ui")).Motion

local localPlayer = Players.LocalPlayer
local yard = workspace:WaitForChild("SnowYard")
local pileFolder = yard:WaitForChild("Piles")
local manholeFolder = yard:FindFirstChild("Manholes")

local POS_K = 12 -- скорость догона позиции сервера (1/с)
local PREDICT_POS_K = 40 -- своя куча при предсказании: почти без отставания от скребка
local SIZE_K = 8 -- скорость догона радиуса
local BLEND_K = 6 -- переход между предсказанием и сервером
local DRIFT_MAX = 3 -- предсказание дальше этого от сервера — верим серверу
local DIE_K = 14 -- скорость таяния при исчезновении (~0.25 с)
local DIE_MAX_TIME = 0.6
local MERGE_SLACK = 1.5 -- к порогу слияния сервера (×0.7 суммы радиусов), чтобы найти, куда съехала куча
local MANHOLE_SINK = 0.6 -- насколько тонет в люке (доля радиуса)

-- Меш из шаблона (дно плоское): в долях радиуса сервера r; низ чуть в земле, высота не меньше MESH_MIN_HEIGHT,
-- чтобы маленькая куча не тонула в снегу (видимый снег ≈ SnowBaseDepth × SnowVisualDepth над землёй)
local MESH_HALF_WIDTH = 1.03
local MESH_HALF_LENGTH = 1.11
local MESH_HEIGHT = 1.2
local MESH_MIN_HEIGHT = 1.7
local MESH_BURY = 0.15
-- Облачка снега у краёв, пока куча едет
local PUFF_MIN_SPEED = 1.2 -- studs/с: медленнее — не пылит
local PUFF_PER_STUD = 1.65 -- облачков на stud пути
local PUFF_MAX_RATE = 20 -- облачков в секунду на кучу
local PUFF_COLOR = Color3.fromRGB(214, 226, 246) -- голубовато-белый, виден на ярком снегу
local YAW_K = 6 -- скорость поворота сугроба к направлению толкания
local YAW_MIN_SPEED = 0.6 -- studs/с: медленнее — направление не меняем

local groundAt = require(snowGame:WaitForChild("ZoneConfig")).groundAt

type Vis = {
	server: BasePart,
	part: MeshPart,
	puffAt: Attachment,
	puff: ParticleEmitter,
	puffCarry: number, -- дробный остаток облачков
	puffSide: number,
	pos: Vector3, -- плоская (Y = 0)
	yaw: number, -- продольная ось вдоль толкания
	radius: number,
	pressure: number,
	blend: number, -- 0 — сервер, 1 — предсказание
	dying: boolean,
	diedAt: number,
	goal: Vector3?, -- куда съезжает при исчезновении
	sink: number, -- насколько опускается (studs) при исчезновении
}

local visuals: { [BasePart]: Vis } = {}
local dyingList: { Vis } = {}

local template = snowGame:FindFirstChild("PileMound")
if not (template and template:IsA("MeshPart") and template:FindFirstChildOfClass("SurfaceAppearance")) then
	warn(
		"[PileClient] нет шаблона SnowGame.PileMound с SurfaceAppearance — кучи показываются серверными шарами"
	)
	return
end

local visualFolder = Instance.new("Folder")
visualFolder.Name = "PileVisuals"
visualFolder.Parent = workspace

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function ease(k: number, dt: number): number
	return 1 - math.exp(-k * dt)
end

local function serverRadius(server: BasePart): number
	return server.Size.X / 2
end

local rng = Random.new()
local lite: boolean = toolUse.isLite()
local puffRate = if lite then 0.5 else 1
local puffDistance = if lite then 28 else config.ParticleRenderDistance

local function newPuff(parent: BasePart): (Attachment, ParticleEmitter)
	local at = Instance.new("Attachment")
	at.Name = "PuffAt"
	local e = Instance.new("ParticleEmitter")
	e.Name = "Puff"
	e.Enabled = false
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.EmissionDirection = Enum.NormalId.Front
	e.Color = ColorSequence.new(PUFF_COLOR)
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.32),
		NumberSequenceKeypoint.new(1, 1.08),
	})
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.52),
		NumberSequenceKeypoint.new(0.25, 0.4),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Lifetime = NumberRange.new(0.25, 0.46)
	e.Speed = NumberRange.new(2.5, 4.5)
	e.SpreadAngle = Vector2.new(14, 19)
	e.Acceleration = Vector3.new(0, -11, 0)
	e.Drag = 2
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-40, 40)
	e.LightInfluence = 1
	e.Parent = at
	at.Parent = parent
	return at, e
end

-- Пыль выталкивается попеременно с двух боков на стыке кучи и видимого снега.
local function emitPuffs(vis: Vis, move: Vector3, speed: number, dt: number)
	local camera = workspace.CurrentCamera
	if
		speed < PUFF_MIN_SPEED
		or not camera
		or (camera.CFrame.Position - vis.part.Position).Magnitude > puffDistance
	then
		vis.puffCarry = 0
		return
	end
	-- После просадки FPS нельзя выпускать накопившуюся за паузу пыль одним залпом.
	vis.puffCarry += math.min(speed * PUFF_PER_STUD, PUFF_MAX_RATE) * puffRate * math.min(dt, 0.1)
	if vis.puffCarry < 1 then
		return
	end
	local forward = move.Unit
	local right = forward:Cross(Vector3.yAxis)
	local size = vis.part.Size
	while vis.puffCarry >= 1 do
		vis.puffCarry -= 1
		vis.puffSide = -vis.puffSide
		local out = (right * vis.puffSide + forward * rng:NextNumber(0.25, 0.95)).Unit
		local edge = vis.pos + out * (size.X * 0.47)
		local floor = groundAt(edge.X, edge.Z)
		local y = math.max(floor, cutSurface.height(edge) or floor)
		if y > vis.part.Position.Y + size.Y / 2 then
			continue -- сугроб впереди пока выше самой кучи
		end
		edge += Vector3.yAxis * (y + 0.1)
		vis.puffAt.WorldCFrame = CFrame.lookAt(edge, edge + out + Vector3.yAxis * 0.78)
		vis.puff:Emit(1)
	end
end

local function render(vis: Vis, sink: number)
	local r = math.max(vis.radius, 0.01)
	-- Минимальную высоту растим вместе с кучей, чтобы новая куча не появлялась сразу высокой
	local press = vis.pressure
	local h = math.max(r * MESH_HEIGHT, math.min(MESH_MIN_HEIGHT, r * 2)) * (1 - 0.07 * press)
	local width = MESH_HALF_WIDTH * (1 + 0.12 * press)
	local length = MESH_HALF_LENGTH * (1 - 0.09 * press)
	vis.part.Size = Vector3.new(width * 2 * r, h, length * 2 * r)
	local groundY = groundAt(vis.pos.X, vis.pos.Z)
	vis.part.CFrame = CFrame.new(vis.pos.X, groundY - MESH_BURY + h / 2 - sink, vis.pos.Z)
		* CFrame.Angles(0, vis.yaw, 0)
end

local function addPile(server: Instance)
	if not server:IsA("BasePart") or visuals[server] then
		return
	end
	server.LocalTransparencyModifier = 1
	local part = (template :: MeshPart):Clone()
	part.Name = "SnowPileVisual"
	local puffAt, puff = newPuff(part)
	local pos = flat(server.Position)
	local vis: Vis = {
		server = server,
		part = part,
		puffAt = puffAt,
		puff = puff,
		puffCarry = 0,
		puffSide = 1,
		pos = pos,
		yaw = rng:NextNumber(0, math.pi),
		radius = 0, -- вырастает из нуля
		pressure = 0,
		blend = 0,
		dying = false,
		diedAt = 0,
		goal = nil,
		sink = 0,
	}
	render(vis, 0)
	part.Parent = visualFolder
	visuals[server] = vis
end

local function manholeNear(pos: Vector3, r: number): Vector3?
	if not manholeFolder then
		return nil
	end
	for _, m in manholeFolder:GetChildren() do
		local lid = m:IsA("Model") and m.PrimaryPart
		if lid then
			local lidPos = flat(lid.Position)
			if (pos - lidPos).Magnitude < lid.Size.Y / 2 + r * 0.5 + 1 then
				return lidPos
			end
		end
	end
	return nil
end

local function removePile(server: Instance)
	if not server:IsA("BasePart") then
		return
	end
	local vis = visuals[server]
	if not vis then
		return
	end
	visuals[server] = nil
	vis.dying = true
	vis.diedAt = os.clock()
	-- Слияние: ближайшая оставшаяся куча, в которую эта въехала
	local best, bestDist = nil, math.huge
	for _, other in visuals do
		local d = (other.pos - vis.pos).Magnitude
		if d < (vis.radius + other.radius) * 0.7 + MERGE_SLACK and d < bestDist and path.clear(vis.pos, other.pos) then
			best, bestDist = other, d
		end
	end
	if best then
		vis.goal = best.pos
	else
		local lid = manholeNear(vis.pos, vis.radius)
		if lid and path.clear(vis.pos, lid) then
			vis.goal = lid
			vis.sink = vis.radius * MANHOLE_SINK
		end
	end
	table.insert(dyingList, vis)
end

-- Куча, которую сейчас толкает свой игрок (как ToolSfxClient.findMyPile и PileServer.push)
local function myPileAndFront(): (BasePart?, Vector3?, Vector3?)
	if toolUse.held() ~= "Blower" then
		return nil, nil, nil
	end
	local character = localPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return nil, nil, nil
	end
	local rootLook = flat(root.CFrame.LookVector)
	if rootLook.Magnitude < 0.05 then
		return nil, nil, nil
	end
	rootLook = rootLook.Unit
	-- Сервер: взгляд, если он не дальше 90° от корпуса, иначе корпус
	local look = rootLook
	local camera = workspace.CurrentCamera
	local aim = if camera then flat(camera.CFrame.LookVector) else rootLook
	if aim.Magnitude > 0.05 and aim:Dot(rootLook) >= 0 then
		look = aim.Unit
	end
	local rootPos = flat(root.Position)
	for server in visuals do
		if server:GetAttribute("PusherId") == localPlayer.UserId then
			return server, rootPos, look
		end
	end
	return nil, nil, nil
end

RunService.Heartbeat:Connect(function(dt: number)
	if dt <= 0 or (not next(visuals) and #dyingList == 0) then
		return
	end
	local mine, rootPos, look = myPileAndFront()
	local reduced = motion.reduced()

	for server, vis in visuals do
		local serverPos = flat(server.Position)
		local r = serverRadius(server)
		-- Предсказание своей кучи: толкаем, но не тянем (как в PileServer.push)
		local predicted: Vector3? = nil
		if server == mine and rootPos and look then
			local p = path.push(serverPos, path.outside(rootPos), look, r + config.PilePushGap, r)
			if (p - serverPos).Magnitude <= DRIFT_MAX then
				predicted = p
			end
		end
		vis.blend += ((if predicted then 1 else 0) - vis.blend) * ease(BLEND_K, dt)
		local target = if predicted then serverPos:Lerp(predicted, vis.blend) else serverPos
		-- Отпущенные кучи могут лежать всю игру. Не переписываем Size и CFrame после оседания.
		if vis.pressure < 0.001 and math.abs(r - vis.radius) < 0.001 and (target - vis.pos).Magnitude < 0.001 then
			-- Даже доля миллиметра на краю ступени может оставить меш на другом уровне.
			if target == serverPos and (vis.pos ~= serverPos or vis.radius ~= r or vis.pressure ~= 0) then
				vis.pos, vis.radius, vis.pressure = serverPos, r, 0
				render(vis, 0)
			end
			continue
		end
		local k = POS_K + (PREDICT_POS_K - POS_K) * vis.blend
		local before = vis.pos
		-- При пропуске сетевого кадра хорда между снимками может срезать угол.
		-- Коррекция по серверу не даёт застрять на другой стороне перегородки.
		if (target - vis.pos).Magnitude > 0.01 and not path.clear(vis.pos, target) then
			vis.pos = serverPos
			before = serverPos
		else
			vis.pos += (target - vis.pos) * ease(k, dt)
		end
		local growth = math.max(r - vis.radius, 0) / r
		vis.radius += (r - vis.radius) * ease(SIZE_K, dt)
		local move = vis.pos - before
		local speed = move.Magnitude / dt
		-- Вес прибывающего снега и ход скребка расплющивают кучу быстрее, чем она оседает после остановки.
		-- Только форма: основание не отрывается от земли, позиция не выходит за пределы предсказания.
		local load = math.min(1, speed / 18 + growth * 1.7)
		local response = if load > vis.pressure then 13 else 5
		vis.pressure = if reduced then 0 else vis.pressure + (load - vis.pressure) * ease(response, dt)
		if not reduced and speed > YAW_MIN_SPEED then
			local want = math.atan2(-move.X, -move.Z)
			local diff = (want - vis.yaw + math.pi / 2) % math.pi - math.pi / 2
			vis.yaw += diff * ease(YAW_K, dt)
		end
		render(vis, 0)
		if not reduced then
			emitPuffs(vis, move, speed, dt)
		end
	end

	local now = os.clock()
	for i = #dyingList, 1, -1 do
		local vis = dyingList[i]
		local a = ease(DIE_K, dt)
		if vis.goal then
			vis.pos += (vis.goal - vis.pos) * a
		end
		vis.radius -= vis.radius * a
		local t = math.clamp((now - vis.diedAt) * DIE_K / 4, 0, 1)
		render(vis, vis.sink * t)
		if vis.radius < 0.05 or now - vis.diedAt > DIE_MAX_TIME then
			vis.part:Destroy()
			table.remove(dyingList, i)
		end
	end
end)

pileFolder.ChildAdded:Connect(addPile)
pileFolder.ChildRemoved:Connect(removePile)
for _, child in pileFolder:GetChildren() do
	addPile(child)
end
