--!strict
-- ShovelChunksClient: отдача лопаты «Тяжёлые комья» (только визуал на клиенте, направление выбрал Олег 2026-11-04).
-- Слушает тот же BlowParticles, что SnowParticles. Для лопаты (SnowToolId = "Shovel") раз за взмах с точек среза
-- вылетают объёмные неровные комья снега: дуга, вращение, лёгкое сплющивание при падении, потом оседают в снег.
-- Пыль и крошка только в момент удара. У своего игрока ещё слабый толчок камеры. Звук — слои вход лезвия, шорох,
-- хруст (тяжёлый взмах) и падение комьев, на тех же событиях (раздел «Звук»).
-- Пул комьев создаётся один раз при старте (POOL_SIZE, на слабых устройствах POOL_SIZE_LITE), во время игры
-- новых деталей нет: если свободного кома нет, лишний просто не вылетает.
-- Комья — клоны готовых MeshPart из модели workspace.ShovelChunkTemplates (5 форм из Blender, Persistent при
-- стриминге). EditableMesh не используется: его бюджет памяти общий со снегом SnowMeshClient. Нет шаблонов — шары.
-- В Studio, на ходу: атрибут workspace DebugShovelFxOld = true — старый эффект (клубы SnowParticles),
-- DebugShovelShake — сила толчка камеры в градусах (0 — выключен), DebugShovelLite = true до Play — облегчённый режим.
-- Все лопаты следуют своему циклу ShovelSwing. На ударе лезвия слышен вход в снег, на броске — шорох комьев.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local ContentProvider = game:GetService("ContentProvider")

local snowGame = ReplicatedStorage:WaitForChild("SnowGame")
local config = require(snowGame:WaitForChild("Config")) :: any
local zoneConfig = require(snowGame:WaitForChild("ZoneConfig")) :: any
local blowParticles = snowGame:WaitForChild("Remotes"):WaitForChild("BlowParticles") :: RemoteEvent
local shovelSwing = require(snowGame:WaitForChild("ShovelSwing")) :: any

local cutSurface = require(snowGame:WaitForChild("CutSurface"))
local cutFeedback = require(snowGame:WaitForChild("CutFeedback"))
local motion = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Ui")).Motion
local localPlayer = Players.LocalPlayer

local SHOVEL_ID = "Shovel"
local POOL_SIZE = 24 -- разрешённый максимум (Олег)
local POOL_SIZE_LITE = 12
local TEMPLATES_NAME = "ShovelChunkTemplates" -- модель в Workspace с MeshPart-формами комьев (импорт из blender/exports/snow_chunks)

local GRAVITY = 55 -- studs/с², сильнее обычного: комья тяжёлые и падают быстро
local ARC_HEIGHT = NumberRange.new(1.0, 1.5)
local SPEED_H = NumberRange.new(3, 5) -- studs/с по горизонтали
local SPIN = NumberRange.new(5, 11) -- рад/с
local SIZE = NumberRange.new(0.38, 0.55) -- studs, у тяжёлого взмаха до SIZE_MAX
local SIZE_MAX = 0.7
local MAX_FLIGHT = 1.2
local SQUASH_TIME = 0.12
local SQUASH_Y = 0.3 -- насколько ниже при ударе
local SQUASH_XZ = 0.15 -- и насколько шире
local SINK_TIME = 0.45
local SETTLE_Y = 0.85 -- после удара ком остаётся чуть приплюснутым
local SINK_SHRINK = 0.6 -- и, оседая, рассыпается до этой доли размера
local LAND_CRUMBS = 3
local LAND_CRUMBS_LITE = 2
local OTHER_DISTANCE = 40 -- комья чужих лопат дальше от камеры не показываем
local MAX_SAMPLES = 8 -- последние две полные выборки среза, чтобы бросок не отставал от игрока

local SHAKE_DEGREES = 0.25 -- минимальная сила для первой оценки, меняется атрибутом в Studio
local SHAKE_TIME = 0.15

local PARK = CFrame.new(0, -200, 0) -- выше FallenPartsDestroyHeight

local CHUNK_COLOR = Color3.fromRGB(255, 255, 255) -- как свежий снег SnowMeshClient

local function studio(name: string): any
	if RunService:IsStudio() then
		return workspace:GetAttribute(name)
	end
	return nil
end

local function useOldFx(): boolean
	return studio("DebugShovelFxOld") == true
end

local function shakeDegrees(): number
	if motion.reduced() then
		return 0
	end
	local v = studio("DebugShovelShake")
	if typeof(v) == "number" and v >= 0 then
		return v
	end
	return SHAKE_DEGREES
end

-- Слабое устройство (телефон без клавиатуры, качество графики 1–3, в Studio DebugShovelLite) — общий признак ToolUse
local lite = (require(snowGame:WaitForChild("ToolUse")) :: any).isLite()
local rng = Random.new()

local function setupPart(p: BasePart)
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = not lite
	p.Material = Enum.Material.Snow
	p.Color = CHUNK_COLOR
	p.Transparency = 0
	p.CFrame = PARK
end

local folder = Instance.new("Folder")
folder.Name = "LocalShovelChunks"
folder.Parent = workspace

type Chunk = {
	part: BasePart,
	owner: Player?, -- чья лопата бросила ком (для звука падения)
	shape: Vector3, -- пропорции формы (самая длинная сторона = 1): так у каждой формы свой силуэт
	busy: boolean,
	phase: string, -- "fly" | "squash" | "sink" | "hopper"
	t: number,
	pos: Vector3,
	vel: Vector3,
	loft: Vector3,
	rot: CFrame,
	axis: Vector3,
	spin: number,
	size: Vector3,
	landY: number,
	checkLanding: boolean,
	landRot: CFrame,
	crumbled: boolean,
}

local pool: { Chunk } = {}

local function addToPool(p: BasePart)
	local s = p.Size
	local shape = s / math.max(s.X, s.Y, s.Z, 1e-3)
	setupPart(p)
	p.Parent = folder
	table.insert(pool, {
		part = p,
		owner = nil,
		shape = shape,
		busy = false,
		phase = "fly",
		t = 0,
		pos = Vector3.zero,
		vel = Vector3.zero,
		loft = Vector3.zero,
		rot = CFrame.identity,
		axis = Vector3.yAxis,
		spin = 0,
		size = shape,
		landY = 0,
		checkLanding = false,
		landRot = CFrame.identity,
		crumbled = false,
	})
end

-- Пул: клоны шаблонов по кругу, один раз при старте. Шаблонов нет — запасные шары
task.spawn(function()
	local count = if lite then POOL_SIZE_LITE else POOL_SIZE
	local templates: { BasePart } = {}
	local holder = workspace:WaitForChild(TEMPLATES_NAME, 30)
	if holder then
		for _, t in holder:GetChildren() do
			if t:IsA("MeshPart") then
				table.insert(templates, t)
			end
		end
		table.sort(templates, function(a: BasePart, b: BasePart)
			return a.Name < b.Name
		end)
	end
	if #templates == 0 then
		warn(
			"[ShovelChunksClient] нет шаблонов комьев в workspace."
				.. TEMPLATES_NAME
				.. ", будут шары"
		)
	end
	for i = 1, count do
		local part: BasePart
		if #templates > 0 then
			part = templates[(i - 1) % #templates + 1]:Clone()
		else
			local p = Instance.new("Part")
			p.Shape = Enum.PartType.Ball
			p.Size = Vector3.new(1, 0.85, 0.95)
			p.TopSurface = Enum.SurfaceType.Smooth
			p.BottomSurface = Enum.SurfaceType.Smooth
			part = p
		end
		addToPool(part)
	end
end)

local function takeChunk(): Chunk?
	for _, c in pool do
		if not c.busy then
			return c
		end
	end
	return nil
end

-- ============================================================
-- Пыль и крошка: один Attachment с эмиттерами, Emit() в нужной точке (как в SnowParticles)
-- ============================================================
local fxAttachment = Instance.new("Attachment")
fxAttachment.Name = "ShovelChunkFx"
fxAttachment.Parent = workspace.Terrain

local dust = Instance.new("ParticleEmitter")
dust.Name = "Dust"
dust.Texture = "rbxasset://textures/particles/smoke_main.dds"
dust.Color = ColorSequence.new(Color3.fromRGB(224, 238, 250), Color3.fromRGB(252, 254, 255))
dust.Size = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.28),
	NumberSequenceKeypoint.new(0.38, 0.64),
	NumberSequenceKeypoint.new(1, 0.94),
})
dust.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.60),
	NumberSequenceKeypoint.new(0.23, 0.43),
	NumberSequenceKeypoint.new(1, 1),
})
dust.Lifetime = NumberRange.new(0.23, 0.34)
dust.Speed = NumberRange.new(1.3, 2.4)
dust.SpreadAngle = Vector2.new(70, 70)
dust.Drag = 3
dust.Acceleration = Vector3.new(0, -12, 0)
dust.Rotation = NumberRange.new(0, 360)
dust.LightInfluence = 0.8
dust.Enabled = false
dust.Parent = fxAttachment

local crumbs = Instance.new("ParticleEmitter")
crumbs.Name = "Crumbs"
crumbs.Texture = "rbxasset://textures/particles/smoke_main.dds"
crumbs.Color = ColorSequence.new(Color3.fromRGB(250, 252, 255))
crumbs.Size = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.14),
	NumberSequenceKeypoint.new(1, 0.08),
})
crumbs.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0),
	NumberSequenceKeypoint.new(0.7, 0),
	NumberSequenceKeypoint.new(1, 1),
})
crumbs.Lifetime = NumberRange.new(0.16, 0.24)
crumbs.Speed = NumberRange.new(3, 5.8)
crumbs.SpreadAngle = Vector2.new(60, 60)
crumbs.Acceleration = Vector3.new(0, -GRAVITY, 0)
crumbs.LightInfluence = 1
crumbs.Enabled = false
crumbs.Parent = fxAttachment

local function burst(at: Vector3, dustCount: number, crumbCount: number)
	if motion.reduced() then
		return
	end
	-- Ось +Y аттачмента вверх: частицы разлетаются конусом над точкой удара
	fxAttachment.WorldCFrame = CFrame.new(at)
	if dustCount > 0 then
		dust:Emit(dustCount)
	end
	if crumbCount > 0 then
		crumbs:Emit(crumbCount)
	end
end

-- ============================================================
-- Толчок камеры своего игрока: короткий кивок вниз после работы CameraModule (не накапливается)
-- ============================================================
local shakeStart = -math.huge
local shakeAmp = 0
local shakeApplied = 0 -- уже добавленный наклон, рад

-- В первом лице CameraModule берёт направление следующего кадра из текущего Camera.CFrame, поэтому
-- добавляем только разницу с прошлым кадром: за весь кивок она в сумме ноль и взгляд не уезжает вниз
RunService:BindToRenderStep("ShovelChunksShake", Enum.RenderPriority.Camera.Value + 1, function()
	local k = (os.clock() - shakeStart) / SHAKE_TIME
	local off = 0
	if k >= 0 and k < 1 and shakeAmp > 0 then
		off = -math.rad(shakeAmp) * math.sin(k * math.pi)
	end
	if off ~= shakeApplied then
		local camera = workspace.CurrentCamera
		camera.CFrame *= CFrame.Angles(off - shakeApplied, 0, 0)
		shakeApplied = off
	end
end)

-- ============================================================
-- Звук (выбран Олегом 2026-11-05, Pro Sound Effects из Creator Store): на взмах — вход лезвия + шорох,
-- на тяжёлом взмахе ещё хруст, на падение кома — мягкий шлепок. VOICES голосов создаются один раз при старте:
-- каждый — Sound в своём Attachment (3D из точки лезвия или падения). Свободного голоса нет — занимаем
-- самый неважный из играющих, если новый важнее; иначе звук пропускаем.
-- ============================================================
type Layer = {
	ids: { string },
	volume: NumberRange,
	maxLen: number, -- секунд: длинные записи играют только началом
	priority: number,
	last: number, -- индекс прошлой записи, чтобы не повторять её подряд
}

local LAYERS: { [string]: Layer } = {
	-- 1Б: Wood Paddle, Canoe, Impacts Into Icy Snow, Digging 17/18/20/21
	blade = {
		ids = { "9126274119", "9126274134", "9126274372", "9126274367" },
		volume = NumberRange.new(0.35, 0.45),
		maxLen = 0.45,
		priority = 3,
		last = 0,
	},
	-- 2А: Snow Scrape, Multiple Short Slides, Crispy 1/2/3/4/5/11
	scrape = {
		ids = { "9119316826", "9119316983", "9119316977", "9119316982", "9119317219", "9119317644" },
		volume = NumberRange.new(0.2, 0.3),
		maxLen = 0.4,
		priority = 2,
		last = 0,
	},
	-- 3А: Snow Impact, Big Hits, Semi-Deep, Stomping 1/2 — только тяжёлый взмах
	crunch = {
		ids = { "9125965053", "9125965109" },
		volume = NumberRange.new(0.3, 0.4),
		maxLen = 0.6,
		priority = 2,
		last = 0,
	},
	-- 4А: Snowball, Hits and Lands, Semi-Deep Snow 1/2/3/4/5/8
	land = {
		ids = { "9119310338", "9119310356", "9119310368", "9119310655", "9119310633", "9119310905" },
		volume = NumberRange.new(0.12, 0.2),
		maxLen = 0.5,
		priority = 1,
		last = 0,
	},
}
local VOICES = 8
local PITCH = NumberRange.new(0.92, 1.08)
local VOLUME_JITTER = 0.15
local OTHER_VOLUME = 0.6 -- чужие лопаты тише
local CRUNCH_DELAY = NumberRange.new(0.03, 0.08)
local LAND_GAP = 0.15 -- не чаще одного шлепка на игрока
local FADE_TIME = 0.06 -- короткое затухание в конце куска, чтобы не щёлкало
local ROLLOFF_MIN, ROLLOFF_MAX = 5, OTHER_DISTANCE

local soundGroup = Instance.new("SoundGroup")
soundGroup.Name = "ShovelSfx"
soundGroup.Volume = 1
soundGroup.Parent = SoundService

type Voice = { att: Attachment, sound: Sound, busyUntil: number, priority: number, baseVolume: number }
local voices: { Voice } = {}
for i = 1, VOICES do
	local att = Instance.new("Attachment")
	att.Name = "ShovelSfx" .. i
	att.Parent = workspace.Terrain
	local s = Instance.new("Sound")
	s.SoundGroup = soundGroup
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = ROLLOFF_MIN
	s.RollOffMaxDistance = ROLLOFF_MAX
	s.Parent = att
	table.insert(voices, { att = att, sound = s, busyUntil = 0, priority = 0, baseVolume = 0 })
end

-- Заранее загружаем все записи: первый взмах не должен ждать сеть
task.spawn(function()
	local preload = {}
	for _, layer in LAYERS do
		for _, id in layer.ids do
			local s = Instance.new("Sound")
			s.SoundId = "rbxassetid://" .. id
			table.insert(preload, s)
		end
	end
	pcall(function()
		ContentProvider:PreloadAsync(preload)
	end)
	for _, s in preload do
		s:Destroy()
	end
end)

local function playLayer(name: string, at: Vector3, own: boolean, pressure: number?)
	local layer = LAYERS[name]
	local now = os.clock()
	local priority = layer.priority + (if own then 10 else 0)
	local voice: Voice? = nil
	for _, v in voices do
		if v.busyUntil <= now then
			voice = v
			break
		end
		if v.priority < priority and (not voice or v.priority < voice.priority) then
			voice = v
		end
	end
	if not voice then
		return
	end
	-- Случайная запись, но не та же, что в прошлый раз
	local n = #layer.ids
	local index = rng:NextInteger(1, n)
	if n > 1 and index == layer.last then
		index = index % n + 1
	end
	layer.last = index
	local volume = rng:NextNumber(layer.volume.Min, layer.volume.Max)
		* rng:NextNumber(1 - VOLUME_JITTER, 1 + VOLUME_JITTER)
		* (if own then 1 else OTHER_VOLUME)
	local s = voice.sound
	s:Stop()
	s.SoundId = "rbxassetid://" .. layer.ids[index]
	-- У входа лезвия толщина слоя задаёт тон в прежнем диапазоне.
	-- У остальных слоёв сохраняем полный случайный разброс.
	local pitch = rng:NextNumber(PITCH.Min, PITCH.Max)
	if pressure then
		local target = PITCH.Max - (PITCH.Max - PITCH.Min) * pressure
		pitch += (target - pitch) * 0.7
	end
	s.PlaybackSpeed = pitch
	s.Volume = volume
	s.TimePosition = 0
	voice.att.WorldPosition = at
	voice.busyUntil = now + layer.maxLen / s.PlaybackSpeed
	voice.priority = priority
	voice.baseVolume = volume
	s:Play()
end

-- Обрезка и затухание кусков: голос освобождается к busyUntil
RunService.Heartbeat:Connect(function()
	local now = os.clock()
	for _, v in voices do
		if not v.sound.IsPlaying then
			continue
		end
		local left = v.busyUntil - now
		if left <= 0 then
			v.sound:Stop()
		elseif left < FADE_TIME then
			v.sound.Volume = v.baseVolume * left / FADE_TIME
		end
	end
end)

local lastLand: { [Player]: number } = {}

local function landSound(owner: Player?, at: Vector3)
	if useOldFx() then
		return
	end
	local now = os.clock()
	local key = owner or localPlayer
	if now - (lastLand[key] or 0) < LAND_GAP then
		return
	end
	lastLand[key] = now
	playLayer("land", at, owner == localPlayer)
end

-- ============================================================
-- Бросок: раз за взмах из накопленных точек среза
-- ============================================================
local groundAt = zoneConfig.groundAt

local function equippedShovel(player: Player): Tool?
	local character = player.Character
	local tool = character and character:FindFirstChildOfClass("Tool")
	return if tool and tool:GetAttribute("SnowToolId") == SHOVEL_ID then tool else nil
end

type Swing = { tool: Tool, points: { Vector3 }, fresh: number, pressure: number, heavy: boolean, impactHeavy: boolean? }
local swings: { [Player]: Swing } = {}

Players.PlayerRemoving:Connect(function(p)
	swings[p] = nil
	lastLand[p] = nil
end)

local function throw(blower: Player, root: BasePart, points: { Vector3 }, heavy: boolean)
	local own = blower == localPlayer

	local reduced = motion.reduced()
	local count = if reduced then 1 elseif heavy then 4 else 2
	if not own then
		count = math.ceil(count / 2)
	end
	if lite then
		count = math.min(count, 2)
	end
	count = math.min(count, #points)

	local bladeAt = points[#points]
	local away = Vector3.new(bladeAt.X - root.Position.X, 0, bladeAt.Z - root.Position.Z)
	if away.Magnitude < 0.1 then
		away = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	end
	away = if away.Magnitude > 0.01 then away.Unit else -Vector3.zAxis
	local side = Vector3.new(-away.Z, 0, away.X)

	for index = 1, count do
		local c = takeChunk()
		if not c then
			break
		end
		-- Разные участки среза без повторного выбора одного образца.
		local p = points[math.ceil(index * #points / count)]
		local cutY = cutSurface.contact(p).Y
		local s = rng:NextNumber(SIZE.Min, SIZE.Max)
		if heavy then
			s = math.min(s + 0.15, SIZE_MAX)
		end
		-- Пропорции формы сохраняются, небольшой разброс — чтобы одна форма не повторялась одинаковой
		local size = c.shape
			* s
			* Vector3.new(rng:NextNumber(0.92, 1.08), rng:NextNumber(0.9, 1.05), rng:NextNumber(0.92, 1.08))
		local h = if reduced then 0.27 else rng:NextNumber(ARC_HEIGHT.Min, ARC_HEIGHT.Max)
		-- В позе броска ковш раскрывается вправо. Комья сходят с того же края.
		local dir = (away + side * rng:NextNumber(0.1, 0.76)).Unit
		c.busy = true
		c.owner = blower
		c.phase = "fly"
		c.t = 0
		c.pos = Vector3.new(p.X, cutY + s * 0.5, p.Z)
		local speed = if reduced then 1.8 else rng:NextNumber(SPEED_H.Min, SPEED_H.Max)
		c.vel = dir * speed + Vector3.new(0, math.sqrt(2 * GRAVITY * h), 0)
		c.rot = CFrame.Angles(rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28))
		c.axis = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 1)).Unit
		c.spin = if reduced then 1 else rng:NextNumber(SPIN.Min, SPIN.Max)
		c.size = size
		-- На слабом устройстве достаточно одного прогноза по дуге.
		local landing = c.pos + dir * (speed * 2 * c.vel.Y / GRAVITY)
		local surface = cutSurface.height(landing) or groundAt(landing.X, landing.Z)
		c.landY = math.min(cutY + h, surface) + size.Y * 0.3
		c.checkLanding = own and not lite and not reduced
		c.part.Size = size
	end

	-- Пыль у лезвия в момент взмаха, немного
	burst(
		cutSurface.contact(bladeAt) + Vector3.yAxis * 0.1,
		if heavy and not lite then 2 else 1,
		if heavy and not lite then 3 else 1
	)

	-- Вход лезвия звучит на Impact. На броске слышен шорох, а в глубоком снегу ещё и хруст.
	playLayer("scrape", bladeAt, own)
	if heavy then
		task.delay(rng:NextNumber(CRUNCH_DELAY.Min, CRUNCH_DELAY.Max), playLayer, "crunch", bladeAt, own, nil)
	end
end

local FRESH_TIME = 0.6 -- точки среза старше этого уже не свои: лопата не в снегу

-- Оба маркера требуют свежего серверного среза именно этой лопатой.
local function freshSwing(owner: Player): (Swing?, BasePart?)
	local swing = swings[owner]
	if not swing or #swing.points == 0 then
		return nil, nil
	end
	local character = owner.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local camera = workspace.CurrentCamera
	if
		os.clock() - swing.fresh >= FRESH_TIME
		or useOldFx()
		or workspace:GetAttribute("MatchState") == "finished"
		or equippedShovel(owner) ~= swing.tool
		or not humanoid
		or humanoid.Health <= 0
		or not root
		or not root:IsA("BasePart")
		or (
			owner ~= localPlayer
			and (
				not camera
				or (camera.CFrame.Position - root.Position).Magnitude > (if lite then 24 else OTHER_DISTANCE)
			)
		)
	then
		table.clear(swing.points)
		swing.impactHeavy = nil
		return nil, nil
	end
	return swing, root
end

shovelSwing.Impact:Connect(function(owner: Player)
	local swing = freshSwing(owner)
	if not swing then
		return
	end
	local at = swing.points[#swing.points]
	-- Между ударом и броском успевает прийти следующий пакет срезов.
	swing.impactHeavy = swing.heavy
	local own = owner == localPlayer
	burst(cutSurface.contact(at) + Vector3.yAxis * 0.12, 1, if lite then 1 else 3)
	playLayer("blade", at, own, swing.pressure)
	if own then
		shakeAmp = shakeDegrees() * (if swing.heavy then 1 else 0.6)
		shakeStart = os.clock()
	end
end)

shovelSwing.Throw:Connect(function(owner: Player)
	local swing, root = freshSwing(owner)
	if swing and root then
		throw(owner, root, swing.points, if swing.impactHeavy ~= nil then swing.impactHeavy else swing.heavy)
		swing.impactHeavy = nil
		table.clear(swing.points)
	end
end)

blowParticles.OnClientEvent:Connect(function(blower: unknown, _: unknown, points: { unknown }, peakDepth: unknown)
	if useOldFx() or typeof(blower) ~= "Instance" or not blower:IsA("Player") or type(points) ~= "table" then
		return
	end
	local tool = equippedShovel(blower)
	if not tool then
		return
	end
	local pressure, heavy = cutFeedback.measure(points, peakDepth)
	if pressure == 0 then
		return
	end
	local swing = swings[blower]
	if not swing or swing.tool ~= tool then
		local created: Swing = { tool = tool, points = {}, fresh = -math.huge, pressure = 0, heavy = false }
		swing = created
		swings[blower] = created
		-- Даже быстрое снятие и повторное надевание той же лопаты прерывает взмах.
		tool:GetPropertyChangedSignal("Parent"):Once(function()
			if swings[blower] == created then
				swings[blower] = nil
			end
		end)
	end
	local now = os.clock()
	if now - swing.fresh >= FRESH_TIME then
		table.clear(swing.points)
		swing.impactHeavy = nil
	end
	-- На ударе берём последний подтверждённый контакт. Точки старее него
	-- нужны лишь для распределения комьев вдоль траектории лезвия.
	swing.pressure, swing.heavy = pressure, heavy
	for _, p in points do
		if typeof(p) == "Vector3" then
			if #swing.points == MAX_SAMPLES then
				table.remove(swing.points, 1)
			end
			table.insert(swing.points, p)
			swing.fresh = now
		end
	end
end)

-- ============================================================
-- Полёт, удар, оседание: все комья одним BulkMoveTo за кадр
-- ============================================================
local HOP_TIME = config.MelterTossTime
local moveParts: { BasePart } = {}
local moveCFrames: { CFrame } = {}

RunService.RenderStepped:Connect(function(dt: number)
	local elapsed = dt
	dt = math.min(dt, 1 / 20)
	table.clear(moveParts)
	table.clear(moveCFrames)
	for _, c in pool do
		if not c.busy then
			continue
		end
		c.t += if c.phase == "hopper" then elapsed else dt
		local cf: CFrame
		if c.phase == "hopper" then
			-- Отдельная дуга до воронки. Не проверяем землю и не запускаем звук удара лопаты.
			local u = c.t / HOP_TIME
			if u >= 1 then
				c.busy = false
				cf = PARK
			elseif u < 0 then
				cf = PARK
			else
				local p = c.pos + c.vel * c.t + c.loft * (4 * u * (1 - u))
				local camera = workspace.CurrentCamera
				local clearance = if camera then (p - camera.CFrame.Position).Magnitude else 0
				local scale = math.clamp(math.min((1 - u) * 9, (clearance - 1.4) * 1.6), 0, 1)
				if scale > 0 then
					c.part.Size = c.size * scale
					cf = CFrame.new(p) * CFrame.fromAxisAngle(c.axis, c.spin * c.t) * c.rot
				else
					cf = PARK
				end
			end
		elseif c.phase == "fly" then
			local delta = Vector3.new(0, GRAVITY * dt, 0)
			c.pos += (c.vel - delta * 0.5) * dt
			c.vel -= delta
			c.rot = CFrame.fromAxisAngle(c.axis, c.spin * dt) * c.rot
			-- За время полёта лопата может убрать снег под комом. Уточняем поверхность
			-- один раз перед ударом, чтобы пыль и звук не остались висеть над срезом.
			if c.checkLanding and c.vel.Y < 0 and c.pos.Y <= c.landY + 0.2 then
				c.checkLanding = false
				local surface = cutSurface.height(c.pos) or groundAt(c.pos.X, c.pos.Z)
				c.landY = math.min(c.landY, surface + c.size.Y * 0.3)
			end
			if (c.vel.Y < 0 and c.pos.Y <= c.landY) or c.t > MAX_FLIGHT then
				c.pos = Vector3.new(c.pos.X, c.landY, c.pos.Z)
				c.phase = "squash"
				c.t = 0
				c.landRot = c.rot
				-- Удар: ком отламывает крошки, немного пыли
				burst(c.pos, 1, if lite then LAND_CRUMBS_LITE else LAND_CRUMBS)
				landSound(c.owner, c.pos)
			end
			cf = CFrame.new(c.pos) * c.rot
		elseif c.phase == "squash" then
			-- Удар: ком приплющивается и не до конца выправляется (SETTLE_Y), вращение плавно гаснет до поворота
			-- вокруг вертикали — без рывка в конце полёта
			local u = math.clamp(c.t / SQUASH_TIME, 0, 1)
			local k = math.sin(u * math.pi)
			local settle = 1 - (1 - SETTLE_Y) * u
			local ySize = c.size.Y * settle * (1 - SQUASH_Y * k)
			c.part.Size = Vector3.new(c.size.X * (1 + SQUASH_XZ * k), ySize, c.size.Z * (1 + SQUASH_XZ * k))
			local _, yaw, _ = c.landRot:ToEulerAnglesYXZ()
			c.rot = c.landRot:Lerp(CFrame.Angles(0, yaw, 0), u * u * (3 - 2 * u))
			cf = CFrame.new(c.pos - Vector3.new(0, (c.size.Y - ySize) * 0.5, 0)) * c.rot
			if u >= 1 then
				c.phase = "sink"
				c.t = 0
				c.crumbled = false
			end
		else
			-- Оседает в снег и рассыпается: становится меньше, на полпути отваливается ещё немного крошки
			local k = math.clamp(c.t / SINK_TIME, 0, 1)
			local shrink = 1 - (1 - SINK_SHRINK) * k
			local ySize = c.size.Y * SETTLE_Y * shrink
			c.part.Size = Vector3.new(c.size.X * shrink, ySize, c.size.Z * shrink)
			if not c.crumbled and k >= 0.4 then
				c.crumbled = true
				burst(c.pos, 0, if lite then 1 else 2)
			end
			cf = CFrame.new(c.pos - Vector3.new(0, (c.size.Y - ySize) * 0.5 + c.size.Y * 0.9 * k * k, 0)) * c.rot
			if k >= 1 then
				c.part.Size = c.size
				c.busy = false
				cf = PARK
			end
		end
		table.insert(moveParts, c.part)
		table.insert(moveCFrames, cf)
	end
	if #moveParts > 0 then
		workspace:BulkMoveTo(moveParts, moveCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)

-- Только живая сдача в большую печь. При стриминге не храним ссылки на зону.
local batch = snowGame:WaitForChild("Remotes"):WaitForChild("MelterBatch") :: RemoteEvent
batch.OnClientEvent:Connect(function(zone: BasePart?, origin: Vector3, amount: number)
	local yard = workspace:FindFirstChild("SnowYard")
	local main = yard and yard:FindFirstChild("Snowmelter")
	if not zone or not main or main:FindFirstChild("SellZone") ~= zone or motion.reduced() then
		return
	end
	local camera = workspace.CurrentCamera
	if not camera or (camera.CFrame.Position - origin).Magnitude > (if lite then 32 else 65) then
		return
	end
	local target = zone.Position + Vector3.yAxis * 6.1
	local offset = (origin - target) * Vector3.new(1, 0, 1)
	local away = if offset.Magnitude > 0.1 then offset.Unit else Vector3.zAxis
	local side = Vector3.new(away.Z, 0, -away.X)
	-- Бросок с плеча, дальнего от трубы (+X, -Z). Вблизи сначала выносим ком над бортиком.
	if side.X > side.Z then
		side = -side
	end
	local reach = math.max(5.3, offset.Magnitude)
	local bend = away * math.max(0, 7.3 - reach) * 0.7
	if away.X - away.Z > 1.25 then
		bend += side * 1.15
	end
	local count = if lite then 2 else math.clamp(2 + math.floor(amount / 15), 2, 5)
	for i = 1, count do
		local c = takeChunk()
		if not c then
			break
		end
		c.busy = true
		c.owner = nil
		c.phase = "hopper"
		c.t = -(i - 1) * 0.045
		c.pos = origin + away * (reach - offset.Magnitude) + side * rng:NextNumber(1.18, 1.55) + Vector3.yAxis * 1.7
		c.vel = (target + side * rng:NextNumber(-0.7, 0.7) - c.pos) / HOP_TIME
		c.loft = Vector3.yAxis * rng:NextNumber(6.7, 8.2) + bend
		c.axis = side
		c.spin = rng:NextNumber(SPIN.Min, SPIN.Max)
		c.rot = CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
		c.size = c.shape * rng:NextNumber(0.48, 0.76)
	end
end)
