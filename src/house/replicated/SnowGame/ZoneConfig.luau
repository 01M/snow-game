-- Zone definitions for the snow clearing game.
-- Зона — набор полей снега (Fields), у каждого поля своя карта высот (SnowField) и свой меш (SnowMeshClient).
-- Поле лежит на одной высоте GroundTopY. Его форма — объединение прямоугольников Areas минус Cuts, края включены,
-- поэтому снег доходит до стен и заборов, а веранда и ступени — отдельные поля на своей высоте.
-- Depth — толщина снега в прямоугольнике относительно Config.SnowBaseDepth, Drift — сила сугробов у краёв формы.
-- Profile — местный множитель толщины. SnowField сглаживает переходы на 3 studs до добавления шума и сугробов.
-- Первое поле зоны — самое большое. Соседние поля делят общую линию под забором или воротами.
-- Stage — этап: зоны этапа открываются вместе и рисуются одним мешем (SnowMeshClient), поэтому веранда и сарай
-- не тратят бюджет мешей. Первый этап открыт сразу, следующий — когда очищены все зоны предыдущего.
-- KeepDrift — прямоугольники, где сугробы рисуются в исходном размере, а не растут вместе со снегом (SnowMeshClient):
-- у прилавка рюкзаков и веранды, чтобы их не засыпало. Только вид, сервер их не читает.
-- Gate — имя ворот в Workspace.Blockout.Fences (и их снега <Gate>_Snow в Blockout.SnowCaps), которые исчезают, когда зона открывается.
-- Число порций зоны = весь снег зоны / Config.SnowPortionVolume, BlowServer кладёт его в IntValue Total зоны.

local Routes = require(script.Parent:WaitForChild("Routes"))
local config = require(script.Parent:WaitForChild("Config"))

local function inRect(r, x: number, z: number): boolean
	return x >= r.X0 and x <= r.X1 and z >= r.Z0 and z <= r.Z1
end

-- Толщина снега в точке поля, 0 — вне его формы
local function depthAt(field, x: number, z: number): number
	for _, cut in field.Cuts do
		if inRect(cut, x, z) then
			return 0
		end
	end
	local depth = 0
	for _, area in field.Areas do
		if area.Depth > depth and inRect(area, x, z) then
			depth = area.Depth
		end
	end
	if depth > 0 and field.Profile then
		return depth * field.Profile(x, z)
	end
	return depth
end

local function rect(x0: number, x1: number, z0: number, z1: number, depth: number?)
	return { X0 = x0, X1 = x1, Z0 = z0, Z1 = z1, Depth = depth or 1 }
end

local function makeField(name: string, groundY: number, areas, options)
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for _, a in areas do
		x0, x1 = math.min(x0, a.X0), math.max(x1, a.X1)
		z0, z1 = math.min(z0, a.Z0), math.max(z1, a.Z1)
	end
	return {
		Name = name,
		GroundTopY = groundY,
		Areas = areas,
		Cuts = options and options.Cuts or {},
		Profile = options and options.Profile,
		HeightLimit = options and options.HeightLimit,
		KeepDrift = options and options.KeepDrift or {},
		Drift = options and options.Drift or 1,
		-- Прямоугольник, в который вписана форма: по нему строится сетка точек
		Center = Vector3.new((x0 + x1) / 2, 0, (z0 + z1) / 2),
		SizeX = x1 - x0,
		SizeZ = z1 - z0,
		depthAt = depthAt,
	}
end

-- От тротуара к ступеням. Валики по сторонам лужайки не заходят под крыльцо и на задний проход.
local function yardProfile(x: number, z: number): number
	local side = math.abs(x)
	if x <= -25 and z < -52 then
		return 0.86
	end
	if z >= -43 and z <= 31 and math.abs(x - Routes.offset(Routes.byZone.Yard, z)) <= 3 then
		return 0.66
	end
	return if side >= 15 and side <= 24 and z >= -27 and z <= 26 then 1.1 else 1
end

-- Обе колеи Routes.Driveway лежат внутри полосы. У ворот гаража и на выезде валы сходят на нет.
local function drivewayProfile(x: number, z: number): number
	if x <= 36 and z >= -43 and z <= -35 then
		return 0.57 -- калитка у гаража
	end
	if x >= 38 and x <= 47 then
		return 0.79
	end
	return if x >= 33 and x <= 51 and z >= -39 and z <= 26 then 1.16 else 1
end

-- По обе стороны садовой калитки снег плавно сходит к порогу. Основной вход на Z=-85,
-- короткий проход за домом на Z=-83. Ограничиваем высоту после добавления краевого сугроба.
local function gardenThreshold(x: number, z: number): number
	local gate = math.abs(z + 85) + math.max(0, x + 32)
	local shortcut = math.abs(z + 83) + math.max(0, -32 - x, x + 25)
	return 0.2 + math.min(gate, shortcut) * (0.18 + 0.05 * math.noise(x / 4, z / 5))
end

-- Тропа шириной 9 studs проходит через люк у дровяника. Ближе к дальней печи обочины ниже.
local function sideProfile(x: number, z: number): number
	if x >= -37 and z >= -68 and z <= -60 then
		return 0.52 -- дорожка к проходу за мастерскую
	end
	local center = -46 + 2.6 * math.sin((z + 24) / 10.75)
	local side = math.abs(x - center)
	if side <= 4.5 then
		return 0.7
	end
	return if side <= 13 and z >= -73 and z <= 24 then 1.22 else 1
end

-- На льду остаётся снег для уборки. Два наноса смещены друг относительно друга вдоль бортов.
local function backyardProfile(x: number, z: number): number
	if x >= -32 and x <= -25 and z >= -89 then
		return 0.56 -- примыкание к проходу вдоль дома
	end
	if x >= -24 and x <= 16 and z >= -126 and z <= -104 then
		return 0.7
	end
	local west = x >= -46 and x < -24 and z >= -125 and z <= -96
	local east = x > 16 and x <= 45 and z >= -132 and z <= -100
	return if west or east then 1.23 else 1
end

-- Верх пола: земля 1.0, веранда 2.4, ступени 1.93 и 1.47, пол сарая 1.4, заднее крыльцо 2.1
local ZoneConfig = {
	Zones = {
		{
			Name = "Yard",
			Stage = 1,
			DisplayName = "Двор",
			Gate = nil,
			Fields = {
				makeField("Yard", 1.0, {
					rect(-32, 32, -30, 31), -- лужайка
					rect(-32, 32, 31, 43, 0.5), -- бордюр и тротуар до снежного вала у дороги
					rect(-32, 32, -52, -30, 0.6), -- площадка у дома
					rect(-32, -25, -83, -52, 0.7), -- проход между домом и забором
				}, {
					Profile = yardProfile,
					Cuts = {
						rect(-11, 11, -52, -45), -- веранда
						rect(-4, 4, -45, -43), -- ступени
						rect(-27, -12, -52, -42), -- сарай и зазор до стены дома
						rect(-32, -31, -30, -21), -- шов прилавка рюкзаков с западным забором
					},
					KeepDrift = {
						rect(-12, 12, -52, -41),
						rect(-32, -19, -33, -18),
						rect(-32, -25, -83, -52),
					},
				}),
			},
		},
		{
			Name = "Veranda", -- вместе со ступенями; заднее крыльцо стоит за домом и остаётся в зоне Backyard
			Stage = 1,
			DisplayName = "Веранда",
			Gate = nil,
			Fields = {
				makeField("Veranda", 2.4, {
					rect(-10, 10, -52, -46, 0.5),
					rect(-4, 4, -46, -45, 0.5),
				}, { Drift = 0.3 }),
				makeField("StepUpper", 1.93, { rect(-4, 4, -45, -44, 0.4) }, { Drift = 0 }),
				makeField("StepLower", 1.47, { rect(-4, 4, -44, -43, 0.4) }, { Drift = 0 }),
			},
		},
		{
			Name = "Shed",
			Stage = 1,
			DisplayName = "Сарай",
			Gate = nil,
			Fields = {
				makeField("Shed", 1.4, { rect(-26, -13, -51, -42, 0.4) }, { Drift = 0.3 }),
			},
		},
		{
			Name = "Driveway", -- Blockout.Zones.Zone2_Driveway
			Stage = 2,
			DisplayName = "Подъездная дорожка",
			Gate = "Gate_Driveway",
			Fields = {
				makeField("Driveway", 1.0, { rect(32, 52, -52, 31) }, {
					Profile = drivewayProfile,
					KeepDrift = { rect(32, 36, -44, -34) },
				}),
			},
		},
		{
			Name = "SideYard", -- Blockout.Zones.Zone3_SideYard
			Stage = 3,
			DisplayName = "Боковой двор",
			Gate = "Gate_SideYard",
			Fields = {
				makeField("SideYard", 1.0, { rect(-60, -32, -85, 31) }, {
					Profile = sideProfile,
					HeightLimit = gardenThreshold,
					Cuts = { rect(-60, -53, -29, -12) }, -- дровяник
					KeepDrift = { rect(-60, -51, -31, -10), rect(-37, -32, -69, -59) },
				}),
			},
		},
		{
			Name = "Backyard", -- Blockout.Zones.Zone4_Backyard
			Stage = 4,
			DisplayName = "Задний двор",
			Gate = "Gate_Backyard",
			Fields = {
				makeField("Backyard", 1.0, {
					rect(-60, 60, -140, -85),
					rect(-32, -25, -85, -83), -- до забора, закрывающего проход у дома
					rect(-25, 52, -85, -82), -- до задней стены дома и гаража
				}, {
					Profile = backyardProfile,
					HeightLimit = gardenThreshold,
					Cuts = {
						rect(-3, 3, -85, -82), -- заднее крыльцо
						rect(-47, -31, -140, -129), -- баня
					},
					KeepDrift = { rect(-49, -29, -140, -127), rect(-32, -25, -90, -83) },
				}),
				makeField("BackStoop", 2.1, { rect(-3, 3, -85, -82, 0.4) }, { Drift = 0 }),
			},
		},
	},
	Fields = {}, -- все поля подряд: индекс в этом списке — номер поля в SnowSync
	Stages = {}, -- [Stage] = { Name, Zones, Fields }: Name и первое поле — от первой зоны этапа
}

for _, zone in ZoneConfig.Zones do
	local stage = ZoneConfig.Stages[zone.Stage]
	if not stage then
		stage = { Name = zone.Name, Zones = {}, Fields = {} }
		ZoneConfig.Stages[zone.Stage] = stage
	end
	table.insert(stage.Zones, zone)
	for _, field in zone.Fields do
		field.Stage = zone.Stage
		table.insert(ZoneConfig.Fields, field)
		table.insert(stage.Fields, field)
	end
end

-- Основание кучи и траектории комьев следуют полу, даже когда снег уже убран.
-- На общей границе полей используем верхнюю ступень.
function ZoneConfig.groundAt(x: number, z: number): number
	local height = config.GroundTopY
	for _, field in ZoneConfig.Fields do
		if field.GroundTopY > height and field:depthAt(x, z) > 0 then
			height = field.GroundTopY
		end
	end
	return height
end

-- Зона, чьей формы касается точка; nil — между зонами (под стеной, за участком)
function ZoneConfig.zoneAt(x: number, z: number)
	for _, zone in ZoneConfig.Zones do
		for _, field in zone.Fields do
			if field:depthAt(x, z) > 0 then
				return zone
			end
		end
	end
	return nil
end

return ZoneConfig
