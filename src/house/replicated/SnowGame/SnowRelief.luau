--!strict
-- Локальная форма снежного покрова. Все расстояния в studs, карта сервера остаётся неизменной.
local SnowRelief = {}

-- Сплющенная копия того же ската выходит на свет только у среза.
-- В нуле сетки она чуть выше дёрна, а в самой мелкой пустой точке
-- уже на 0.004 ниже основания, даже если на стыке нет верхнего покрытия.
function SnowRelief.meltline(surfaceY: number, groundY: number, hiddenY: number): (number, number)
	local y = surfaceY + 0.021
	return y, (y - groundY + 0.004) / -hiddenY
end

-- Исходная развёртка двора покрывает 128 × 192 studs. Справа от X = 32
-- дорожек нет, здесь в атласе лежит протектор. У обеих частей чистые края.
function SnowRelief.imprintUV(u: number, v: number, driveway: boolean): Vector2
	local x = if driveway then 0.75 + 0.25 * math.clamp(u, 0, 1) else math.clamp(u, 0, 0.75)
	return Vector2.new(x, math.clamp(v, 0, 1))
end

-- Старый след санок от ворот к крыльцу. Плавный изгиб плит из estate/surface.py
-- до округления на серверной сетке. Между полозьями оставляем целую вершину снега.
function SnowRelief.runner(x: number, row: number, bend: number, length: number): number
	if row < 0 or row >= length or math.abs(x) > bend + 2.3 then
		return 0
	end
	local center = bend * math.sin(row * 2 * math.pi / (length - 1)) + 0.18 * math.sin(0.43 * row)
	local side = x - center
	local band = 1 - math.abs(math.abs(side) - 1.18) / 1.04
	if band <= 0 then
		return 0
	end
	-- Перемёты закрывают соседние борозды в чуть разных местах.
	local z = row + math.sign(side) * 0.85
	local strength = math.clamp(
		math.max(
			math.min((z - 0.5) / 3, (18 - z) / 5),
			math.min((z - 22) / 4, (41 - z) / 6),
			math.min((z - 46) / 5, (65 - z) / 5)
		),
		0,
		1
	)
	return 0.1 * band * strength * (0.89 + 0.11 * math.sin(1.05 * z))
end

-- Плавно прижимаем высокий нанос у расставленных в Edit предметов.
-- Тонкий слой сохраняет рельеф. Срез всегда понижает поверхность.
function SnowRelief.settle(height: number, ceiling: number?): number
	if not ceiling or height <= 0 then
		return height
	end
	return height / math.sqrt(math.sqrt(1 + (height / ceiling) ^ 4))
end

-- Наносы вдоль одного направления ветра. Изгиб ломает параллельность гребней.
-- В мировых координатах рисунок совпадает на стыках и не движется при уборке.
function SnowRelief.wind(x: number, z: number): number
	local along, across = 0.88 * x + 0.47 * z, 0.88 * z - 0.47 * x
	local turn = math.noise(x / 14, z / 14, 23.2)
	local drift = math.noise(along / 13, across / 4.7 + turn, 51.3)
	local ripple = math.noise(along / 5.3, across / 2.45 + turn * 2, 0.67)
	-- На наветренной стороне рыхлый верх сглаживает рябь.
	local exposed = math.clamp(0.54 + drift, 0, 1)
	return math.clamp(drift * 1.47 + ripple * (0.36 + 0.32 * exposed), -1, 1)
end

-- Примятый верх снимается лезвием первым. Старая впадина не должна проступать в новом слое.
function SnowRelief.remainingPrint(press: number, old: number, height: number): number
	if height > old then
		return 0
	end
	local removed = old - height
	if press < 0 then
		return math.min(0, press + removed)
	end
	return math.max(0, press - removed)
end

-- Два пятна от подошвы и низкий валик из вытесненного снега по краю.
-- Продольная ось идёт по направлению шага.
function SnowRelief.sole(forward: number, side: number): (number, number)
	local lateral = side * side
	local toe = (forward - 0.31) ^ 2 / 0.87 ^ 2 + lateral / 0.73 ^ 2
	local heel = (forward + 0.51) ^ 2 / 0.64 ^ 2 + lateral / 0.62 ^ 2
	local d = math.min(toe, heel)
	local t = math.max(0, 1 - d)
	local rim = math.max(0, 1 - math.abs(d - 1.72) / 0.72)
	return t * (1.55 - 0.55 * t), rim * rim
end

-- Положительное значение — отпечаток, отрицательное — валик. Следующая
-- подошва может смять прежний валик, но он не засыпает соседний след.
function SnowRelief.press(previous: number, h: number, forward: number, side: number): number
	if h <= 0 then
		return 0
	end
	local sole, rim = SnowRelief.sole(forward, side)
	if sole > 0 then
		return math.min(math.max(previous, 0) + 0.31 * sole, h * 0.56)
	elseif previous <= 0 then
		return math.min(previous, -math.min(0.06, h * 0.09) * rim)
	end
	return previous
end

-- Соседние высоты с весами 2 для сторон и 1 для углов. Вне сетки продолжаем
-- крайнюю строку, чтобы у забора сугроб не проваливался из-за отсутствия соседей.
local function cover(h: number): number
	return math.clamp(h * 6.25, 0, 1)
end

function SnowRelief.nearby(heights: { number }, i: number, nz: number): (number, number)
	local ix, iz = (i - 1) // nz, (i - 1) % nz
	local left = if ix == 0 then i else i - nz
	local right = if i + nz > #heights then i else i + nz
	local back = if iz == 0 then 0 else -1
	local front = if iz == nz - 1 then 0 else 1
	local sides = heights[left] + heights[right] + heights[i + back] + heights[i + front]
	local corners = heights[left + back] + heights[left + front] + heights[right + back] + heights[right + front]
	-- Доля соседей под снегом задаёт форму среза независимо от высоты сугроба.
	local axial = cover(heights[left]) + cover(heights[right]) + cover(heights[i + back]) + cover(heights[i + front])
	local diagonal = cover(heights[left + back])
		+ cover(heights[left + front])
		+ cover(heights[right + back])
		+ cover(heights[right + front])
	return math.max(0, (sides * 2 + corners) / 12), (axial * 2 + diagonal) / 12
end

-- У вершины на краю скола опускаем плечо, у основания оставляем короткий скат.
-- Почти снятый слой не нарастает обратно от соседей. Пустая точка всегда ниже земли.
function SnowRelief.shape(y: number, shown: number, nearby: number, wind: number, coverage: number): number
	if shown <= 0 then
		return y * (1 + 4.4 * (1 - coverage))
	end
	local pressure = math.clamp((shown - nearby) / math.max(shown, 0.25), 0, 1)
	local thickness = math.clamp((shown - 0.12) / 0.65, 0, 1)
	local crest = wind * (0.19 + 0.07 * math.min(y, 2)) * thickness * coverage
	return (y + crest) * (1 - 0.48 * pressure) * (0.32 + 0.68 * coverage)
end

-- На срезе общий центр заменяет диагональ BC. Поправка за центр линейно
-- убывает к каждой стороне квадрата, на общих рёбрах она точно нулевая.
function SnowRelief.sample(a: number, b: number, c: number, d: number, x: number, z: number, split: boolean?): number
	local base = if x + z <= 1 then a + (b - a) * x + (c - a) * z else d + (c - d) * (1 - x) + (b - d) * (1 - z)
	if split then
		return base + (a + d - b - c) * 0.5 * math.min(x, z, 1 - x, 1 - z)
	end
	return base
end

return SnowRelief
