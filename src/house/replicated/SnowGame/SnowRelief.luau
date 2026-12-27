--!strict
-- Локальная форма снежного покрова. Все расстояния в studs, карта сервера остаётся неизменной.
local SnowRelief = {}

-- Наносы вдоль одного направления ветра. Изгиб ломает параллельность гребней.
-- В мировых координатах рисунок совпадает на стыках и не движется при уборке.
function SnowRelief.wind(x: number, z: number): number
	local along, across = 0.88 * x + 0.47 * z, 0.88 * z - 0.47 * x
	local turn = math.noise(x / 14, z / 14, 23.2)
	local drift = math.noise(along / 13, across / 4.7 + turn, 51.3)
	local ripple = math.noise(along / 5.3, across / 2.45 + turn * 2, 0.67)
	return math.clamp(drift * 1.45 + ripple * 0.49, -1, 1)
end

-- Примятый верх снимается лезвием первым. Старая впадина не должна проступать в новом слое.
function SnowRelief.remainingPrint(press: number, old: number, height: number): number
	if height > old then
		return 0
	end
	return math.max(0, press - (old - height))
end

-- Два перекрывающихся пятна от подошвы. Продольная ось идёт по направлению шага.
function SnowRelief.sole(forward: number, side: number): number
	local lateral = side * side
	local toe = (forward - 0.31) ^ 2 / 0.87 ^ 2 + lateral / 0.73 ^ 2
	local heel = (forward + 0.51) ^ 2 / 0.64 ^ 2 + lateral / 0.62 ^ 2
	local t = 1 - math.min(1, toe, heel)
	return t * (1.55 - 0.55 * t)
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
	local crest = wind * (0.17 + 0.065 * math.min(y, 2)) * thickness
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
