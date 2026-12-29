-- SnowMeshClient: рисует снег каждого этапа (зон, которые открываются вместе) одним гладким EditableMesh по картам высот его полей (ZoneConfig, сервер шлёт их через SnowSync).
-- Вершины и треугольники есть только там, где проходит форма поля.
-- Бюджет памяти EditableMesh общий на всю игру и зависит от устройства, причём даже пустой меш расходует его заметно:
-- поэтому один меш на этап, подробно рисуется только открытый этап, закрытый — редкой сеткой (LOCKED_STRIDE),
-- у очищенного целиком меш удаляется. Смена — по State его зон.
-- Следы: локально продавливает снег под ногами всех персонажей (только визуал, на счёт не влияет).
-- Запасной вариант: если EditableMesh или MeshPart не создать (лимит памяти на слабом телефоне, выключены
-- Mesh / Image APIs), снег этапа рисуется блоками BLOCK_SIZE × BLOCK_SIZE studs (высота — средняя под блоком, без следов).
-- В Studio его можно включить атрибутом workspace DebugSnowBlocks = true до запуска.
local AssetService = game:GetService("AssetService")
local MaterialService = game:GetService("MaterialService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local snowGame = ReplicatedStorage:WaitForChild("SnowGame")
local config = require(snowGame:WaitForChild("Config"))
local zoneConfig = require(snowGame:WaitForChild("ZoneConfig"))
local SnowEdge = require(snowGame:WaitForChild("SnowEdge"))
local SnowRelief = require(snowGame:WaitForChild("SnowRelief"))
local LateDrop = require(snowGame:WaitForChild("LateDrop"))
local Routes = require(snowGame:WaitForChild("Routes"))
local Weather = require(snowGame:WaitForChild("Weather"))
local snowSync = snowGame:WaitForChild("Remotes"):WaitForChild("SnowSync")
local yard = workspace:WaitForChild("SnowYard")

local QUANT = config.SnowHeightQuant
local Y_LIFT = 0.02 -- чтобы пустое место не мерцало с землёй
local SKIRT_BOTTOM = -0.25 -- низ «юбки» по краям поля, ниже уровня земли
local UV_SCALE = 1 / 8
-- Материал и атлас ставятся вместе в House Map. При откате сцены остаются
-- исходные UV и раздельные карты снега над дорожками и выездом.
local WIND_POWDER = "SCS Wind Powder"
local variant = MaterialService:FindFirstChild(WIND_POWDER, true)
local windPowder = variant and variant:IsA("MaterialVariant") and variant.BaseMaterial == Enum.Material.Snow
local POWDER = if windPowder then WIND_POWDER else "SCS Fresh Powder"
local IMPRINTS = "rbxassetid://135596526493852" -- blender/snowline/powder_imprints.py
local DRIVEWAY_TEXTURE = "rbxassetid://113290905895954" -- blender/estate/track.mjs
local PATH_TEXTURE = "rbxassetid://124270257290999" -- blender/estate/surface.py
local PATH_FIELDS = { Yard = true, SideYard = true, Backyard = true }
local MIN_VISIBLE_HEIGHT = 0.12 -- тонкий остаток должен быть заметен над поверхностью
local FROST_HEIGHT = 0.064 -- иней у печки ниже любого собираемого слоя
local HIDDEN_Y = SKIRT_BOTTOM
-- Цвет по толщине: тонкий/примятый снег серо-голубой, свежий белый (иначе при ровном свете глубину не видно)
local COLOR_FRESH = Color3.fromRGB(255, 255, 255)
local COLOR_THIN = Color3.fromRGB(176, 190, 214)
local COLOR_FULL_DEPTH = 0.3
local COLOR_HOLLOW = Color3.fromRGB(211, 226, 245)

-- Впадины холоднее гребней. Доля от местной глубины сохраняет градиент на стыках полей.
local function snowColor(h: number, cap: number): Color3
	local crest = math.clamp((h / math.max(cap, 0.01) - 0.38) * 1.8, 0, 1)
	local fresh = COLOR_HOLLOW:Lerp(COLOR_FRESH, crest)
	return COLOR_THIN:Lerp(fresh, math.clamp(h / COLOR_FULL_DEPTH, 0, 1))
end

local LOCKED_STRIDE = 4 -- шаг сетки закрытой зоны, точек
local ALWAYS_FINE_BELOW = 400 -- поле с меньшим числом точек всегда подробное: редкая сетка его потеряет
local BUILD_CHUNK = 24 -- рядов сетки за кадр при сборке меша, чтобы открытие зоны не давало рывка

-- Следы: каждый шаг приминает снег, повторные проходы топчут тропу глубже
local STEP_LENGTH = 1.72
local FOOT_RADIUS = 1.72 -- включая валик у края подошвы
local FOOT_SIDE = 0.5
local COLOR_TRAMPLED = Color3.fromRGB(150, 166, 198) -- примятый снег темнее, чтобы тропу было видно

local BLOCK_SIZE = 4 -- размер блока запасного снега, studs

-- Срез снега показывается плавно: вершина догоняет высоту с сервера по экспоненте с постоянной времени EASE_TAU, с
-- (сервер шлёт срез 15 раз в секунду, клик Руки — разом). Ближе EASE_EPS к цели — встаёт точно и больше не обновляется
local EASE_TAU = 0.055
local EASE_EPS = 0.002

-- Визуальная толщина (Config.SnowVisualDepth). В Studio варианты сравниваются на ходу атрибутом workspace DebugSnowDepth (число > 0)
local VISUAL_DEPTH = config.SnowVisualDepth
local function readDepthScale(): number
	local v = workspace:GetAttribute("DebugSnowDepth")
	if RunService:IsStudio() and typeof(v) == "number" and v > 0 then
		return v
	end
	return VISUAL_DEPTH
end
local depthScale = readDepthScale()

-- Сугробы растут вместе со снегом и засыпают забор и машину, кроме прямоугольников ZoneConfig KeepDrift
-- (калитки, веранда, навесы). Там выше DRIFT_CAP (× толщину снега в этом месте) — уже сугроб: добавка
-- от depthScale плавно сходит на нет на такой же высоте над ним, поэтому на стыке нет ни ступеньки, ни провала.
-- keep — 0..1, насколько точка внутри KeepDrift (на KEEP_BLEND studs вокруг прямоугольника плавный переход)
local DRIFT_CAP = config.SnowBaseDepth + config.SnowNoiseAmp
local KEEP_BLEND = 4
local function visualHeight(h: number, cap: number, keep: number): number
	local full = h * depthScale
	if keep <= 0 then
		return full
	end
	local extra = (depthScale - 1) * math.min(h, cap)
	if h > cap and cap > 0 then
		extra *= math.max(0, 1 - (h - cap) / cap)
	end
	return full + (h + extra - full) * keep
end

local function keepAt(zc, x: number, z: number): number
	local keep = 0
	for _, r in zc.KeepDrift do
		local dx = math.max(r.X0 - x, 0, x - r.X1)
		local dz = math.max(r.Z0 - z, 0, z - r.Z1)
		keep = math.max(keep, 1 - math.clamp(math.sqrt(dx * dx + dz * dz) / KEEP_BLEND, 0, 1))
	end
	return keep
end

local snowFolder = Instance.new("Folder")
snowFolder.Name = "LocalSnow"
snowFolder.Parent = workspace

local fields = {} -- [fieldIndex] = состояние поля
local event = nil

-- Перекрашиваем только прежнюю и новую цель при переходе, а не весь этап при каждом срезе.
local function highlight(z)
	if z.highlight then
		for i in z.highlight do
			z.dirty[i] = true
		end
		z.highlight = nil
	end
	if event and event.zone == z.zc.Name then
		local c = z.zc.Center
		z.highlight = Weather.points(event, c.X - z.halfX, c.Z - z.halfZ, z.nx, z.nz, z.res)
		for i in z.highlight do
			z.dirty[i] = true
		end
	end
end

local function updateHighlight()
	local e = Weather.read()
	if not e or e.phase ~= "active" or workspace:GetAttribute("MatchState") ~= "playing" then
		e = nil
	end
	if (not e and not event) or (e and event and e.id == event.id and e.step == event.step) then
		return
	end
	event = e
	for _, z in fields do
		highlight(z)
	end
end
workspace:GetAttributeChangedSignal("SnowEvent"):Connect(updateHighlight)
workspace:GetAttributeChangedSignal("MatchState"):Connect(updateHighlight)
updateHighlight()
local fieldStates = {} -- поле → состояние его зоны, в том числе в общем меше стартового этапа
local stages = {} -- [Stage] = общий меш полей этапа
for stageIndex, sc in zoneConfig.Stages do
	local states = {}
	for _, zc in sc.Zones do
		local state = yard:WaitForChild(zc.Name):WaitForChild("State")
		table.insert(states, state)
		for _, field in zc.Fields do
			fieldStates[field] = state
		end
	end
	-- У этапа общий MeshPart. Отдельная карта протектора годится только для этапа с одним полем.
	local texture = ""
	if sc.Name == "Driveway" and #sc.Fields == 1 then
		texture = if windPowder then IMPRINTS else DRIVEWAY_TEXTURE
	elseif PATH_FIELDS[sc.Name] then
		texture = if windPowder then IMPRINTS else PATH_TEXTURE
	end
	stages[stageIndex] = {
		config = sc,
		texture = texture,
		states = states,
		fields = {},
		em = nil,
		part = nil,
		stride = nil, -- шаг сетки нарисованного меша
		blocks = false, -- рисуется запасными блоками
		building = false,
		finished = false,
	}
end

-- Тень у основания и необязательный предел высоты снега в центре пятна. Центры запекаются в Edit, поэтому стриминг
-- декора не меняет цвет уже видимых сугробов. Обходим лишь ближайшие вершины.
local function snowContacts(field, nx: number, nz: number, res: number): ({ [number]: number }, { [number]: number })
	local result: { [number]: number } = {}
	local limits: { [number]: number } = {}
	local data = workspace:GetAttribute("YardSnowContacts")
	if type(data) ~= "string" or field.GroundTopY ~= 1 then
		return result, limits
	end
	local ok, spots = pcall(function()
		return game:GetService("HttpService"):JSONDecode(data)
	end)
	if not ok or type(spots) ~= "table" then
		return result, limits
	end
	for _, spot in spots do
		local x = (spot[1] - field.Center.X + field.SizeX / 2) / res
		local z = (spot[2] - field.Center.Z + field.SizeZ / 2) / res
		local r = spot[3] / res
		for ix = math.max(0, math.ceil(x - r)), math.min(nx - 1, math.floor(x + r)) do
			for iz = math.max(0, math.ceil(z - r)), math.min(nz - 1, math.floor(z + r)) do
				local d = ((ix - x) ^ 2 + (iz - z) ^ 2) / (r * r)
				if d < 1 then
					local i = ix * nz + iz + 1
					result[i] = math.max(result[i] or 0, spot[4] * (1 - d) ^ 2)
					if type(spot[5]) == "number" and spot[5] > 0 then
						-- d уже в квадрате. К краю пятна ограничение исчезает.
						limits[i] = math.min(limits[i] or math.huge, spot[5] / (1 - d * d))
					end
				end
			end
		end
	end
	return result, limits
end

local function shadedSnow(color: Color3, weight: number?, h: number): Color3
	if not weight or h <= 0 then
		return color
	end
	local t = weight * math.min(1, h * 4)
	return Color3.new(color.R * (1 - t), color.G * (1 - 0.84 * t), color.B * (1 - 0.65 * t))
end

local function buildField(fieldIndex: number)
	local zc = zoneConfig.Fields[fieldIndex]
	if not zc then
		return nil
	end
	local res = config.SnowGridRes
	-- Та же сетка, что в SnowField на сервере: nx × nz точек, индекс = ix * nz + iz
	local sx, sz = zc.SizeX, zc.SizeZ
	local nx = math.floor(sx / res + 0.5) + 1
	local nz = math.floor(sz / res + 0.5) + 1
	local halfX, halfZ = sx / 2, sz / 2
	local count = nx * nz

	-- Точки формы поля: вокруг них строится меш
	local inShape = table.create(count, false)
	local cap = table.create(count, 0) -- высота, выше которой снег считается сугробом (visualHeight)
	local keep = table.create(count, 0)
	-- Внутри проталины и на стыке с первой полосой сетки остаётся тонкий белый наст.
	-- Он принадлежит мешу этапа, поэтому исчезнет вместе с ним, не изменяя карту сбора.
	local frost = {}
	local route = Routes.byZone[zc.Name]
	local stage = stages[zc.Stage]
	local driveway = zc.Name == "Driveway"
	local tracks = {}
	local runners = {}
	local wind = table.create(count, 0)
	local frostEdge = 1 + res / math.max(LateDrop.WarmRadius.X, LateDrop.WarmRadius.Y)
	for ix = 0, nx - 1 do
		for iz = 0, nz - 1 do
			local wx, wz = zc.Center.X - halfX + ix * res, zc.Center.Z - halfZ + iz * res
			local depth = zc:depthAt(wx, wz)
			inShape[ix * nz + iz + 1] = depth > 0
			if depth > 0 and zc.GroundTopY == 1 then
				wind[ix * nz + iz + 1] = SnowRelief.wind(wx, wz)
			end
			if route and depth > 0 then
				if zc.Name == "Yard" and route.bend then
					local row = (wz - route.startZ) * route.step
					local groove = SnowRelief.runner(wx - route.center, row, route.bend, route.length)
					if groove > 0 then
						runners[ix * nz + iz + 1] = groove
					end
				end
				local weight = Routes.imprint(route, wx, wz)
				if weight > 0 then
					if driveway then
						-- Рельеф непрерывный. Мелкий рисунок шашек задаёт текстура, не шаг сетки.
						weight = 0.78 + 0.18 * math.noise(wx * 0.21, wz * 0.17)
					elseif stage.texture ~= "" then
						-- Под рисунком камней оставляем неглубокий след вдоль маршрута.
						weight *= 0.2
					end
					tracks[ix * nz + iz + 1] = weight
				end
			end
			cap[ix * nz + iz + 1] = depth * DRIFT_CAP
			keep[ix * nz + iz + 1] = keepAt(zc, wx, wz)
			if zc.Name == "SideYard" and depth > 0 and LateDrop.warmDistance(wx, wz) <= frostEdge then
				frost[ix * nz + iz + 1] = true
			end
		end
	end

	local ground = stage.config.Fields[1]
	local shade, limits = snowContacts(zc, nx, nz, res)
	local z = {
		zc = zc,
		driveway = driveway,
		stage = stage,
		-- Начало координат меша этапа — центр его первого поля на уровне земли
		offset = Vector3.new(
			zc.Center.X - ground.Center.X,
			zc.GroundTopY - ground.GroundTopY,
			zc.Center.Z - ground.Center.Z
		),
		nx = nx,
		nz = nz,
		count = count,
		res = res,
		halfX = halfX,
		halfZ = halfZ,
		inShape = inShape,
		cap = cap,
		keep = keep,
		frost = frost,
		tracks = tracks,
		runners = runners,
		wind = wind,
		refresh = {}, -- изменившиеся вершины и их соседи, без дублей
		shade = shade,
		limits = limits,
		srv = table.create(count, 0), -- высоты с сервера
		shown = table.create(count, 0), -- показанные высоты: плавно догоняют easeTarget (EASE_TAU)
		moving = {}, -- [i] = true: вершины, которые ещё догоняют высоту с сервера
		foot = table.create(count, 0), -- глубина локальных следов, отрицательная на валиках
		dirty = {},
		mesh = nil, -- { em, stride, verts, colors }: вершины этого поля в меше этапа
		part = nil, -- MeshPart этапа или папка запасных блоков поля
		hasFull = false, -- пришла полная карта
		useBlocks = false,
	}

	function z.localXZ(i: number)
		local idx = i - 1
		return (idx // nz) * res - halfX, (idx % nz) * res - halfZ
	end

	highlight(z)
	fields[fieldIndex] = z
	table.insert(stage.fields, z)
	return z
end

-- Номера рядов сетки с шагом stride: первый и последний есть всегда
local function gridSteps(n: number, stride: number): { number }
	local steps = {}
	for k = 0, n - 1, stride do
		table.insert(steps, k)
	end
	if steps[#steps] ~= n - 1 then
		table.insert(steps, n - 1)
	end
	return steps
end

local function fillMesh(z, mesh)
	local em = mesh.em
	local nx, nz, inShape, halfX, halfZ = z.nx, z.nz, z.inShape, z.halfX, z.halfZ
	local verts, colors = mesh.verts, mesh.colors

	-- Вершины поверхности + автонормали + UV
	local uvs = {}
	local normals = {}
	if mesh.first then
		mesh.uvs, mesh.normals = uvs, normals
	end
	local textured = z.stage.texture ~= ""
	local road = z.driveway and Routes.byZone.Driveway
	local function surfaceUV(x: number, zz: number): Vector2
		if not textured then
			return Vector2.new((x + halfX) * UV_SCALE, (zz + halfZ) * UV_SCALE)
		end
		local wx, wz = z.zc.Center.X + x, z.zc.Center.Z + zz
		if road then
			-- На обоих рисунках одно и то же окно 12 × 52 studs.
			local width = (road.tracks[2] - road.tracks[1]) * 3
			local u = 0.5 + (wx - road.center) / width
			local v = ((wz - road.startZ) * road.step + 1) / (road.length + 2)
			if windPowder then
				return SnowRelief.imprintUV(u, v, true)
			end
			return Vector2.new(math.clamp(u, 0, 1), math.clamp(v, 0, 1))
		end
		if PATH_FIELDS[z.zc.Name] then
			-- Единый вид сверху. Север участка соответствует верхнему краю PNG.
			local u, v = (wx + 64) / 128, (wz + 144) / 192
			return if windPowder then SnowRelief.imprintUV(u, v, false) else Vector2.new(u, v)
		end
		return Vector2.new(1 / 64, 1 / 64) -- веранда, ступени и сарай берут чистый угол карты
	end
	local function addVertex(i: number)
		if verts[i] then
			return
		end
		local x, zz = z.localXZ(i)
		verts[i] = em:AddVertex(z.offset + Vector3.new(x, 0, zz))
		normals[i] = em:AddNormal()
		uvs[i] = em:AddUV(surfaceUV(x, zz))
		colors[i] = em:AddColor(COLOR_FRESH, 1)
	end

	local function tri(a: number, b: number, c: number)
		local f = em:AddTriangle(verts[a], verts[b], verts[c])
		em:SetFaceNormals(f, { normals[a], normals[b], normals[c] })
		em:SetFaceUVs(f, { uvs[a], uvs[b], uvs[c] })
		em:SetFaceColors(f, { colors[a], colors[b], colors[c] })
		return f
	end

	-- Клетка рисуется, если хотя бы один её угол в форме: точки вне формы уходят под землю и дают скат у стены
	local xs, zs = gridSteps(nx, mesh.stride), gridSteps(nz, mesh.stride)
	for kx = 1, #xs - 1 do
		for kz = 1, #zs - 1 do
			local a = xs[kx] * nz + zs[kz] + 1
			local b = xs[kx + 1] * nz + zs[kz] + 1
			local c = xs[kx] * nz + zs[kz + 1] + 1
			local d = xs[kx + 1] * nz + zs[kz + 1] + 1
			if inShape[a] or inShape[b] or inShape[c] or inShape[d] then
				addVertex(a)
				addVertex(b)
				addVertex(c)
				addVertex(d)
				local t1, t2 = tri(a, c, b), tri(b, c, d)
				if mesh.first and inShape[a] and inShape[b] and inShape[c] and inShape[d] then
					mesh.first[a], mesh.second[a] = t1, t2
				end
			end
		end
		if kx % BUILD_CHUNK == 0 then
			task.wait()
		end
	end

	-- «Юбка» по периметру сетки там, где есть снег: боковая стенка до земли (двусторонняя, чтобы не думать о порядке обхода)
	local ring = {}
	for _, iz in zs do
		table.insert(ring, iz + 1)
	end -- ix = 0
	for k = 2, #xs do
		table.insert(ring, xs[k] * nz + nz)
	end -- iz = nz-1
	for k = #zs - 1, 1, -1 do
		table.insert(ring, (nx - 1) * nz + zs[k] + 1)
	end -- ix = nx-1
	for k = #xs - 1, 2, -1 do
		table.insert(ring, xs[k] * nz + 1)
	end -- iz = 0
	local bottomV, bottomN, bottomUV = {}, {}, {}
	local function addBottom(k: number)
		if bottomV[k] then
			return
		end
		local x, zz = z.localXZ(ring[k])
		bottomV[k] = em:AddVertex(z.offset + Vector3.new(x, SKIRT_BOTTOM, zz))
		bottomN[k] = em:AddNormal()
		bottomUV[k] = if textured then uvs[ring[k]] else em:AddUV(surfaceUV(x, zz) + Vector2.new(0, 0.1))
	end
	for k = 1, #ring do
		local k2 = k % #ring + 1
		local t1, t2 = ring[k], ring[k2]
		if not (verts[t1] and verts[t2] and inShape[t1] and inShape[t2]) then
			continue
		end
		addBottom(k)
		addBottom(k2)
		local quads = {
			{
				verts[t1],
				bottomV[k],
				verts[t2],
				normals[t1],
				bottomN[k],
				normals[t2],
				uvs[t1],
				bottomUV[k],
				uvs[t2],
			},
			{
				verts[t2],
				bottomV[k],
				bottomV[k2],
				normals[t2],
				bottomN[k],
				bottomN[k2],
				uvs[t2],
				bottomUV[k],
				bottomUV[k2],
			},
		}
		for _, q in quads do
			local f1 = em:AddTriangle(q[1], q[2], q[3])
			em:SetFaceNormals(f1, { q[4], q[5], q[6] })
			em:SetFaceUVs(f1, { q[7], q[8], q[9] })
			local f2 = em:AddTriangle(q[3], q[2], q[1])
			em:SetFaceNormals(f2, { q[6], q[5], q[4] })
			em:SetFaceUVs(f2, { q[9], q[8], q[7] })
		end
	end
end

-- Высота, к которой плавно идёт вершина (z.shown): высота с сервера, а спрятанный снег — ниже нуля,
-- чтобы вершина уходила под землю без скачка (HIDDEN_Y в масштабе карты высот)
local function easeTarget(z, i: number): number
	local srv = z.srv[i]
	return if srv > 0 then srv else HIDDEN_Y / depthScale
end

-- Положение и цвет одной вершины: показанная высота минус следы, цвет по толщине
local function vertexValues(z, i: number): (Vector3, Color3)
	local shown = z.shown[i]
	local foot = z.foot[i]
	local runner = z.runners[i] or 0
	local h = math.max(0, shown - math.max(foot, runner))
	-- Ниже нуля — снег уходит под землю (см. easeTarget)
	local minimum = MIN_VISIBLE_HEIGHT * math.clamp(shown / config.SnowMinHeight, 0, 1)
	local y = if shown < 0 then shown * depthScale else math.max(minimum, visualHeight(h, z.cap[i], z.keep[i]))
	local x, zz = z.localXZ(i)
	if z.frost[i] and y < FROST_HEIGHT then
		return z.offset + Vector3.new(x, FROST_HEIGHT, zz), COLOR_FRESH
	end
	-- В редкой сетке у закрытых зон промежуточные точки ещё не заполнены.
	local nearby, coverage = shown, 1
	if z.mesh.stride == 1 then
		nearby, coverage = SnowRelief.nearby(z.shown, i, z.nz)
	end
	local wind = z.wind[i]
	y = SnowRelief.shape(y, shown, nearby, wind, coverage)
	if shown > 0 then
		y = math.max(minimum, y)
	end
	local color = shadedSnow(snowColor(h, z.cap[i]), z.shade[i], h)
	-- На свежем срезе голубоватая тень отмечает уплотнённый нижний слой.
	-- Гребень оставляем светлым даже при выключенных картах нормалей.
	local cut = (1 - coverage) * (1 - math.clamp(shown, 0, 1))
	local hollow = math.clamp((nearby - shown) * 0.52 - wind * 0.47 + cut * 0.44, 0, 0.55)
	color = color:Lerp(COLOR_TRAMPLED, hollow)
	-- Колеи и примятая дорожка меняют только поверхность. После среза полоса исчезает со снегом.
	local track = z.tracks[i]
	if track and shown > 0 then
		local pressure = track * math.clamp(h / 0.38, 0, 1)
		y = math.max(minimum, y - pressure * 0.23)
		color = color:Lerp(COLOR_TRAMPLED, pressure * (if z.driveway then 0.32 else 0.85))
	end
	if shown > 0 and runner > math.max(foot, 0) then
		color = color:Lerp(COLOR_TRAMPLED, math.min(0.86, runner * 9))
	elseif shown > 0 and foot > 0 then
		color = color:Lerp(COLOR_TRAMPLED, math.clamp(foot / shown * 2.5, 0, 1))
	end
	if shown > 0 and foot < 0 then
		local rim = -foot * coverage
		y += rim * depthScale
		color = color:Lerp(COLOR_FRESH, math.min(rim * 5, 0.3))
	end
	if event and z.highlight and z.highlight[i] and shown > 0 then
		color = color:Lerp(Weather.colors[event.kind], 0.48)
	end
	y = SnowRelief.settle(y, z.limits[i])
	return z.offset + Vector3.new(x, y, zz), color
end

-- Записать в меш вершины из списка ids одним пакетом (BatchSetValues: позиции и цвета — отдельными вызовами)
local function applyVertices(z, ids: { number })
	local mesh = z.mesh
	if not mesh or #ids == 0 then
		return
	end
	local vIds, cIds, positions, colors = {}, {}, {}, {}
	for _, i in ids do
		local v = mesh.verts[i]
		if v then
			local p, c = vertexValues(z, i)
			mesh.height[i] = p.Y - z.offset.Y
			table.insert(vIds, v)
			table.insert(positions, p)
			table.insert(cIds, mesh.colors[i])
			table.insert(colors, c)
		end
	end
	if #vIds == 0 then
		return
	end
	mesh.em:BatchSetValues(vIds, positions)
	mesh.em:BatchSetValues(cIds, colors)
	if mesh.edge then
		mesh.edge(ids, mesh.height)
	end
end

-- ============================================================
-- Запасной снег блоками
-- ============================================================
local function makeBlocks(z)
	local B = math.max(1, math.floor(BLOCK_SIZE / z.res + 0.5)) -- точек карты на сторону блока
	local cnx = math.max(1, math.ceil((z.nx - 1) / B))
	local cnz = math.max(1, math.ceil((z.nz - 1) / B))
	local folder = Instance.new("Folder")
	folder.Name = "Snow_" .. z.zc.Name .. "_Blocks"
	z.B, z.cnx, z.cnz = B, cnx, cnz
	z.cells = {}
	for cx = 0, cnx - 1 do
		for cz = 0, cnz - 1 do
			local ix0, ix1 = cx * B, math.min((cx + 1) * B, z.nx - 1)
			local iz0, iz1 = cz * B, math.min((cz + 1) * B, z.nz - 1)
			local x0, x1 = ix0 * z.res - z.halfX, ix1 * z.res - z.halfX
			local z0, z1 = iz0 * z.res - z.halfZ, iz1 * z.res - z.halfZ
			local inShape = false
			for ix = ix0, ix1 do
				for iz = iz0, iz1 do
					inShape = inShape or z.inShape[ix * z.nz + iz + 1]
				end
			end
			if not inShape then
				continue
			end
			local p = Instance.new("Part")
			p.Name = "Block"
			p.Anchored = true
			p.CanCollide = false
			p.CanTouch = false
			p.CanQuery = false
			p.CastShadow = false
			p.Material = Enum.Material.Snow
			p.MaterialVariant = POWDER
			p.TopSurface = Enum.SurfaceType.Smooth
			p.BottomSurface = Enum.SurfaceType.Smooth
			p.Transparency = 1
			p.Parent = folder
			z.cells[cx * cnz + cz + 1] = {
				part = p,
				frost = z.frost[((ix0 + ix1) // 2) * z.nz + (iz0 + iz1) // 2 + 1],
				ix0 = ix0,
				ix1 = ix1,
				iz0 = iz0,
				iz1 = iz1,
				lx = (x0 + x1) / 2,
				lz = (z0 + z1) / 2,
				w = x1 - x0,
				d = z1 - z0,
			}
		end
	end
	folder.Parent = snowFolder
	z.part = folder
	z.useBlocks = true
	for i = 1, z.count do
		z.dirty[i] = true
	end
end

-- Пересчитать блоки, под которыми поменялись точки карты (точка на границе входит в соседние блоки)
local function updateBlocks(z)
	local B, cnx, cnz, nz = z.B, z.cnx, z.cnz, z.nz
	local touched = {}
	for i in z.dirty do
		local ix, iz = (i - 1) // nz, (i - 1) % nz
		local cx, cz = math.min(ix // B, cnx - 1), math.min(iz // B, cnz - 1)
		local edgeX = ix % B == 0 and cx > 0 and ix // B == cx
		local edgeZ = iz % B == 0 and cz > 0 and iz // B == cz
		touched[cx * cnz + cz + 1] = true
		if edgeX then
			touched[(cx - 1) * cnz + cz + 1] = true
		end
		if edgeZ then
			touched[cx * cnz + cz] = true
		end
		if edgeX and edgeZ then
			touched[(cx - 1) * cnz + cz] = true
		end
	end
	local c = z.zc.Center
	local groundY = z.zc.GroundTopY
	-- У блоков нет подъёма меша. На катке тонкий последний слой должен быть выше льда.
	local minimum = if z.zc.Name == "Backyard" then MIN_VISIBLE_HEIGHT + Y_LIFT else MIN_VISIBLE_HEIGHT
	for k in touched do
		local cell = z.cells[k]
		if not cell then
			continue
		end
		local sum, n = 0, 0
		for ix = cell.ix0, cell.ix1 do
			for iz = cell.iz0, cell.iz1 do
				sum += z.srv[ix * nz + iz + 1]
				n += 1
			end
		end
		local p = cell.part
		if sum <= 0 and not cell.frost then
			p.Transparency = 1
		else
			p.Transparency = 0
			local h = sum / n
			local wx, wz = c.X + cell.lx, c.Z + cell.lz
			local cap = z.zc:depthAt(wx, wz) * DRIFT_CAP
			local vh = if sum <= 0
				then FROST_HEIGHT + Y_LIFT
				else math.max(minimum, visualHeight(h, cap, keepAt(z.zc, wx, wz)))
			local mid = math.floor((cell.ix0 + cell.ix1) / 2) * nz + math.floor((cell.iz0 + cell.iz1) / 2) + 1
			if sum > 0 then
				vh = math.max(minimum, SnowRelief.settle(SnowRelief.shape(vh, h, h, z.wind[mid], 1), z.limits[mid]))
			end
			p.Size = Vector3.new(cell.w, vh, cell.d)
			p.Position = Vector3.new(c.X + cell.lx, groundY + vh / 2, c.Z + cell.lz)
			p.Color = if sum <= 0 then COLOR_FRESH else shadedSnow(snowColor(h, cap), z.shade[mid], h)
			if event and z.highlight and sum > 0 and Weather.distanceSquared(event, wx, wz) <= event.radius ^ 2 then
				p.Color = p.Color:Lerp(Weather.colors[event.kind], 0.48)
			end
		end
	end
end

-- ============================================================
-- Показ этапа: сетка нужной густоты по его состоянию
-- ============================================================
local function destroyDrawing(stage)
	for _, z in stage.fields do
		if z.useBlocks and z.part then
			z.part:Destroy()
		end
		z.part = nil
		z.mesh = nil
		table.clear(z.dirty)
		table.clear(z.moving)
	end
	if stage.part then
		stage.part:Destroy()
		stage.part = nil
	end
	if stage.em then
		stage.em:Destroy()
		stage.em = nil
	end
end

local function showBlocks(stage)
	destroyDrawing(stage)
	stage.blocks = true
	for _, z in stage.fields do
		makeBlocks(z)
	end
end

-- Собрать меш с шагом stride и заменить им прежний. Нет памяти или API — запасные блоки
local function showMesh(stage, stride: number)
	local name = stage.config.Name
	local ok, em = pcall(function()
		return AssetService:CreateEditableMesh()
	end)
	if not ok or not em then
		warn("[SnowMeshClient] EditableMesh недоступен, снег будет блоками:", name, em)
		showBlocks(stage)
		return
	end
	local meshes = {}
	for _, z in stage.fields do
		local mesh =
			{ em = em, stride = z.count >= ALWAYS_FINE_BELOW and stride or 1, verts = {}, colors = {}, height = {} }
		if stride == 1 and z.zc == stage.config.Fields[1] then
			mesh.first, mesh.second = {}, {}
		end
		local filled, err = pcall(fillMesh, z, mesh)
		if not filled then
			warn(
				"[SnowMeshClient] не удалось собрать меш, снег будет блоками:",
				name,
				err
			)
			em:Destroy()
			showBlocks(stage)
			return
		end
		meshes[z] = mesh
	end

	-- Пул общей кромки только на большом поле активного этапа. Без него
	-- сохраняем обычный снег даже на устройствах с малым бюджетом EditableMesh.
	if stride == 1 then
		for main, mesh in meshes do
			if main.zc ~= stage.config.Fields[1] then
				continue
			end
			local okEdge, edge, split = pcall(SnowEdge.new, mesh, main.nx, main.nz, Y_LIFT)
			if okEdge then
				mesh.edge, mesh.split = edge, split
			elseif RunService:IsStudio() then
				warn("[SnowEdge]", name, edge)
			end
		end
	end

	-- Новый меш сразу в нынешней высоте, без догона
	for z, mesh in meshes do
		z.mesh = mesh
		local ids = {}
		for i in mesh.verts do
			z.shown[i] = easeTarget(z, i)
			table.insert(ids, i)
		end
		applyVertices(z, ids)
		table.clear(z.dirty)
		table.clear(z.moving)
	end

	local part
	ok, part = pcall(function()
		return AssetService:CreateMeshPartAsync(Content.fromObject(em), {
			CollisionFidelity = Enum.CollisionFidelity.Box,
		})
	end)
	if not ok or not part then
		warn(
			"[SnowMeshClient] не удалось создать MeshPart, снег будет блоками:",
			name,
			part
		)
		em:Destroy()
		showBlocks(stage)
		return
	end
	part.Name = "Snow_" .. name
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Material = Enum.Material.Snow
	part.Color = Color3.fromRGB(255, 255, 255) -- цвет задают вершины
	part.MaterialVariant = POWDER
	-- Вершины рисуются относительно начала координат меша (а не центра габаритов):
	-- y = 0 в меше — это поверхность земли (проверено в play mode 2026-10-14)
	local ground = stage.config.Fields[1]
	part.Position = Vector3.new(ground.Center.X, ground.GroundTopY + Y_LIFT, ground.Center.Z)
	-- Дёрн намокает у основания среза. Клонируем до добавления Imprints:
	-- один общий EditableMesh, без новой геометрии и обновлений при каждом взмахе.
	local surfaceY = workspace:GetAttribute("ThawSurfaceY")
	local melt
	if stride == 1 and (name == "Yard" or name == "SideYard") and typeof(surfaceY) == "number" then
		local y, scale = SnowRelief.meltline(surfaceY, ground.GroundTopY, HIDDEN_Y)
		melt = part:Clone()
		melt.Name = "Meltline"
		melt.Size = part.Size * Vector3.new(1, scale, 1)
		melt.Position = Vector3.new(ground.Center.X, y, ground.Center.Z)
		melt.MaterialVariant = ""
		melt.Material = Enum.Material.SmoothPlastic
		melt.Color = Color3.fromRGB(24, 52, 65)
		melt.Transparency = 0.7
		melt.CastShadow = false
	end
	-- TextureID заменяет фактуру материала на всей поверхности, даже вне троп.
	-- Рисунок делит EditableMesh со снегом и обновляется при каждом срезе без второй сетки.
	if stage.texture ~= "" and stride == 1 then
		local imprint = part:Clone()
		imprint.Name = "Imprints"
		imprint.MaterialVariant = ""
		imprint.Material = Enum.Material.SmoothPlastic
		imprint.TextureID = stage.texture
		-- Новый атлас прозрачен за пределами рисунка. Белая подложка здесь
		-- гасила фактуру основного материала даже на нетронутом снегу.
		imprint.Transparency = if windPowder then 0.46 elseif name == "Driveway" then 0.51 else 0.6
		imprint.CastShadow = false
		imprint.Position += Vector3.yAxis * 0.009
		imprint.Parent = part
	end
	if melt then
		melt.Parent = part
	end
	part.Parent = snowFolder

	local oldPart, oldEm = stage.part, stage.em
	stage.part, stage.em, stage.stride = part, em, stride
	for _, z in stage.fields do
		z.part = part
	end
	if oldPart then
		oldPart:Destroy()
	end
	if oldEm then
		oldEm:Destroy()
	end
end

-- Зоны этапа открываются вместе: закрыт — если закрыта любая, очищен — если очищены все
local function stageState(stage): string
	local state = "finished"
	for _, s in stage.states do
		if s.Value == "locked" then
			return "locked"
		elseif s.Value ~= "finished" then
			state = "active"
		end
	end
	return state
end

local function refreshStage(stage)
	if stage.finished or stage.building or #stage.fields < #stage.config.Fields then
		return
	end
	for _, z in stage.fields do
		if not z.hasFull then
			return
		end
	end
	local state = stageState(stage)
	if state == "finished" then
		-- Снег этапа убран и обратно не вернётся: память можно отдать следующему
		stage.finished = true
		destroyDrawing(stage)
		return
	end
	if stage.blocks then
		return
	end
	if RunService:IsStudio() and workspace:GetAttribute("DebugSnowBlocks") == true then
		showBlocks(stage)
		return
	end
	local stride = state == "locked" and LOCKED_STRIDE or 1
	if stage.stride == stride then
		return
	end
	stage.building = true
	showMesh(stage, stride)
	stage.building = false
	refreshStage(stage) -- пока собирали, этап мог смениться
end

for _, stage in stages do
	for _, s in stage.states do
		s.Changed:Connect(function()
			refreshStage(stage)
		end)
	end
end

if RunService:IsStudio() then
	workspace:GetAttributeChangedSignal("DebugSnowDepth"):Connect(function()
		depthScale = readDepthScale()
		-- Меш собирается заново: MeshPart вписывает вершины в габариты, посчитанные при его создании,
		-- поэтому одинаковое растяжение всех высот без пересборки не видно (проверено в play mode 2026-11-03)
		for _, stage in stages do
			if stage.blocks then
				for _, z in stage.fields do
					for i = 1, z.count do
						z.dirty[i] = true
					end
				end
			elseif stage.stride then
				stage.stride = nil
				refreshStage(stage)
			end
		end
	end)
end

local function setDepth(z, i: number, height: number)
	local old = z.srv[i]
	if old == height and z.hasFull then
		return
	end
	z.foot[i] = SnowRelief.remainingPrint(z.foot[i], old, height)
	local groove = z.runners[i]
	if groove then
		-- Начальный пакет задаёт высоту под следом. Дальше срез и засыпка
		-- стирают его навсегда, даже при повторной синхронизации поля.
		local left = if z.hasFull
			then SnowRelief.remainingPrint(groove, old, height)
			else math.min(groove, height * 0.3)
		z.runners[i] = if left > 0 then left else nil
	end
	z.srv[i] = height
	z.dirty[i] = true
end

snowSync.OnClientEvent:Connect(function(kind: string, fieldIndex: number, data: buffer)
	if typeof(data) ~= "buffer" then
		return
	end
	local z = fields[fieldIndex]
	if kind == "full" then
		z = z or buildField(fieldIndex)
		if not z then
			return
		end
		local count = math.min(buffer.len(data), z.count)
		for i = 1, count do
			setDepth(z, i, buffer.readu8(data, i - 1) * QUANT)
		end
		z.hasFull = true
		refreshStage(z.stage)
	elseif kind == "delta" then
		-- До полной карты изменения не нужны: она их уже содержит
		if not z or not z.hasFull then
			return
		end
		local total = z.count
		for off = 0, buffer.len(data) - 3, 3 do
			local i = buffer.readu16(data, off) + 1
			if i <= total then
				setDepth(z, i, buffer.readu8(data, off + 2) * QUANT)
			end
		end
	end
end)

-- Запрашиваем полную карту, пока не придёт (на случай, если сервер ещё не готов)
task.spawn(function()
	for _ = 1, 10 do
		local ready = true
		for fi in zoneConfig.Fields do
			if not (fields[fi] and fields[fi].hasFull) then
				ready = false
			end
		end
		if ready then
			return
		end
		snowSync:FireServer("full")
		task.wait(3)
	end
end)

-- ============================================================
-- Следы персонажей
-- ============================================================
local walkers = {} -- [Model] = { last = Vector3, side = 1 }

local function stamp(pos: Vector3, dir: Vector3)
	for _, z in fields do
		-- Следы только на подробной сетке: в закрытую зону не зайти
		if not z.mesh or z.useBlocks or z.mesh.stride ~= 1 then
			continue
		end
		local c = z.zc.Center
		local lx, lz = pos.X - c.X, pos.Z - c.Z
		if math.abs(lx) > z.halfX + FOOT_RADIUS or math.abs(lz) > z.halfZ + FOOT_RADIUS then
			continue
		end
		local res, nz = z.res, z.nz
		local ixMin = math.max(0, math.floor((lx - FOOT_RADIUS + z.halfX) / res))
		local ixMax = math.min(z.nx - 1, math.ceil((lx + FOOT_RADIUS + z.halfX) / res))
		local izMin = math.max(0, math.floor((lz - FOOT_RADIUS + z.halfZ) / res))
		local izMax = math.min(nz - 1, math.ceil((lz + FOOT_RADIUS + z.halfZ) / res))
		for ix = ixMin, ixMax do
			for iz = izMin, izMax do
				local dx = ix * res - z.halfX - lx
				local dz = iz * res - z.halfZ - lz
				local i = ix * nz + iz + 1
				local depth = SnowRelief.press(z.foot[i], z.srv[i], dx * dir.X + dz * dir.Z, dz * dir.X - dx * dir.Z)
				if depth ~= z.foot[i] then
					z.foot[i] = depth
					z.dirty[i] = true
				end
			end
		end
	end
end

local footTimer = 0
RunService.Heartbeat:Connect(function(dt)
	footTimer += dt
	if footTimer >= 0.05 then
		footTimer = 0
		for _, player in Players:GetPlayers() do
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			if not root or not hum or hum.FloorMaterial == Enum.Material.Air then
				continue
			end
			local w = walkers[char]
			local flat = Vector3.new(root.Position.X, 0, root.Position.Z)
			if not w then
				walkers[char] = { last = flat, side = 1 }
				char.Destroying:Once(function()
					walkers[char] = nil
				end)
				continue
			end
			local travel = flat - w.last
			local distance = travel.Magnitude
			if distance > STEP_LENGTH * 4 then
				w.last = flat -- перенос или долгая пауза между кадрами
			elseif distance >= STEP_LENGTH then
				local dir = travel.Unit
				local right = Vector3.new(-dir.Z, 0, dir.X)
				for _ = 1, math.floor(distance / STEP_LENGTH) do
					w.side = -w.side
					w.last += dir * STEP_LENGTH
					stamp(w.last + right * FOOT_SIDE * w.side, dir)
				end
			end
		end
	end

	-- Применить изменения высот к вершинам полей
	-- Меш: изменённая высота с сервера — вершина начинает догонять её (z.moving); след — сразу.
	-- Блоки рисуют высоту с сервера как есть
	local k = 1 - math.exp(-dt / EASE_TAU)
	for _, z in fields do
		if not z.part then
			continue
		end
		if z.useBlocks then
			if next(z.dirty) ~= nil then
				updateBlocks(z)
				table.clear(z.dirty)
			end
			continue
		end
		if next(z.dirty) == nil and next(z.moving) == nil then
			continue
		end
		local refresh = z.refresh
		local moving, shown = z.moving, z.shown
		for i in z.dirty do
			if shown[i] ~= easeTarget(z, i) then
				moving[i] = true
			else
				refresh[i] = true
			end
		end
		table.clear(z.dirty)
		for i in moving do
			local target = easeTarget(z, i)
			local s = shown[i] + (target - shown[i]) * k
			if math.abs(target - s) < EASE_EPS then
				s = target
				moving[i] = nil
			end
			shown[i] = s
			if z.mesh.stride == 1 then
				-- Форма зависит от одного кольца. Собираем его до отрисовки, когда уже известны
				-- новые высоты всех соседей. На неподвижном снегу прохода по карте нет.
				local ix, iz = (i - 1) // z.nz, (i - 1) % z.nz
				for x = math.max(0, ix - 1), math.min(z.nx - 1, ix + 1) do
					for j = math.max(0, iz - 1), math.min(z.nz - 1, iz + 1) do
						refresh[x * z.nz + j + 1] = true
					end
				end
			else
				refresh[i] = true
			end
		end
		local ids = {}
		for i in refresh do
			table.insert(ids, i)
		end
		table.clear(refresh)
		applyVertices(z, ids)
	end
end)

-- Направляющие Снегоуборщика следуют за видимой поверхностью. Меш снега исключён из Raycast.
local function snowSurface(p: Vector3): number?
	for _, z in fields do
		local field = z.zc
		if not z.part or fieldStates[field].Value ~= "active" or field:depthAt(p.X, p.Z) <= 0 then
			continue
		end
		local x = (p.X - field.Center.X + z.halfX) / z.res
		local y = (p.Z - field.Center.Z + z.halfZ) / z.res
		if z.useBlocks then
			local cell = z.cells[math.min(x // z.B, z.cnx - 1) * z.cnz + math.min(y // z.B, z.cnz - 1) + 1]
			if cell and cell.part.Transparency < 1 then
				return cell.part.Position.Y + cell.part.Size.Y / 2
			end
			return field.GroundTopY
		end
		-- Высоты именно нарисованных вершин, включая отпечатки, а не повторный расчёт рельефа.
		local mesh = z.mesh
		if not mesh then
			return field.GroundTopY
		end
		local step, height = mesh.stride, mesh.height
		local ix = math.clamp(math.floor(x / step) * step, 0, ((z.nx - 2) // step) * step)
		local iz = math.clamp(math.floor(y / step) * step, 0, ((z.nz - 2) // step) * step)
		local dx, dz = math.min(step, z.nx - 1 - ix), math.min(step, z.nz - 1 - iz)
		local i = ix * z.nz + iz + 1
		local a, b = height[i], height[i + dx * z.nz]
		local c, d = height[i + dz], height[i + dx * z.nz + dz]
		if not (a and b and c and d) then
			return field.GroundTopY
		end
		local h = SnowRelief.sample(a, b, c, d, (x - ix) / dx, (y - iz) / dz, mesh.split and mesh.split[i])
		return field.GroundTopY + math.max(0, Y_LIFT + h)
	end
	return nil
end

local cutSurface = require(snowGame:WaitForChild("CutSurface"))
cutSurface.bind(snowSurface)
local startPreview = require(snowGame:WaitForChild("StripPreview"))
startPreview(snowSurface)
local startWeatherTarget = require(snowGame:WaitForChild("WeatherTarget"))
startWeatherTarget(snowSurface)
