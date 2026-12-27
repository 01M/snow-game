--!strict
-- Рыхлая кромка в том же EditableMesh, только на основном поле открытого этапа.
-- Участок привязан к линии пересечения ската с землёй. Когда за ним больше нет
-- снега, возвращаем вершины в запас. Сервер, коллизии и ввод об этом слое не знают.
local SnowEdge = {}
local TRIANGLES = 13 -- одна полоса с шестью гранями и два осколка с четырьмя и тремя
local LIMIT = 160
local BELOW = Vector3.new(0, -0.22, 0)
local UP = Vector3.yAxis
local LOBES = { 6, 4, 3 }

type Slot = { number }
type Heights = { number }
type Update = ({ number }, { [number]: boolean }, Heights) -> ()

local function geometry(em: EditableMesh, count: number): { Slot }
	local slots: { Slot } = {}
	local normal = em:AddNormal(UP)
	local light = em:AddColor(Color3.fromRGB(228, 238, 248), 1)
	local shadow = em:AddColor(Color3.fromRGB(150, 171, 196), 1)
	local uv = em:AddUV(Vector2.new(0.01, 0.01))
	for _ = 1, count do
		local slot: Slot = {}
		for _, sides in LOBES do
			local center = em:AddVertex(BELOW)
			table.insert(slot, center)
			local base = #slot + 1
			for _ = 1, sides do
				table.insert(slot, em:AddVertex(BELOW))
			end
			for k = 0, sides - 1 do
				local face = em:AddTriangle(center, slot[base + k], slot[base + (k + 1) % sides])
				em:SetFaceNormals(face, { normal, normal, normal })
				em:SetFaceColors(face, { light, shadow, shadow })
				em:SetFaceUVs(face, { uv, uv, uv })
			end
		end
		table.insert(slots, slot)
	end
	return slots
end

-- Центр отрезка на уровне грунта в единичной ячейке. Два противоположных
-- островка без общей стороны пропускаем, чтобы ничем не перекрыть просвет.
local function edge(a: number, b: number, c: number, d: number): (Vector3?, Vector3?)
	local x, z = 0, 0
	local dx, dz = 0, 0
	if (a > 0) ~= (b > 0) then
		x += a / (a - b)
		dx += math.sign(b - a)
	end
	if (c > 0) ~= (d > 0) then
		x += c / (c - d)
		z += 1
		dx += math.sign(d - c)
	end
	if (a > 0) ~= (c > 0) then
		z += a / (a - c)
		dz += math.sign(c - a)
	end
	if (b > 0) ~= (d > 0) then
		x += 1
		z += b / (b - d)
		dz += math.sign(d - b)
	end
	if dx == 0 and dz == 0 then
		return nil, nil
	end
	return Vector3.new(x * 0.5, 0, z * 0.5), Vector3.new(dx, 0, dz).Unit
end

local function scatter(out: { Vector3 }, center: Vector3, inward: Vector3, key: number)
	local side = Vector3.new(-inward.Z, 0, inward.X)
	local jitter = math.noise(key * 0.429, 7.5)
	local scale = math.clamp(0.78 + jitter, 0.35, 1.18)
	local u, v = side * (0.67 * scale), inward * (0.36 * scale)
	-- Кромка частично входит в толщу снега. Максимальный выступ ниже
	-- минимальной высоты собираемого слоя. Отдельные крошки лежат на земле.
	local p = center + side * (jitter * 0.25) + inward * 0.065
	table.insert(out, p + UP * (0.082 * scale))
	table.insert(out, p + u)
	table.insert(out, p + 0.37 * u + v)
	table.insert(out, p - 0.55 * u + v)
	table.insert(out, p - u - 0.15 * v)
	table.insert(out, p - 0.32 * u - 0.88 * v)
	table.insert(out, p + 0.52 * u - (0.74 + jitter) * v)
	-- Осколки мельче полосы, отклоняются от касательной и иногда почти утоплены в скате.
	local twist = math.noise(key * 0.31, 4.77)
	local chip = math.clamp(0.58 + 1.15 * math.noise(key * 0.78, 0.62), 0.18, 0.95)
	local q = center + u * (1.45 * twist) - v * (0.78 + 1.04 * jitter)
	local a, b = (u + v * (2 * twist)) * chip, (v - u * twist) * chip
	table.insert(out, q + UP * (0.052 * scale * chip))
	table.insert(out, q + a * 0.25 - b * 0.1)
	table.insert(out, q + a * 0.08 + b * 0.23)
	table.insert(out, q - a * 0.31 + b * 0.13)
	table.insert(out, q - a * 0.14 - b * (0.32 + twist * 0.21))
	local r = center - (0.52 - twist) * u - v * (1.18 + math.noise(key / 13, 0.43))
	table.insert(out, r + UP * (0.025 * chip))
	table.insert(out, r + u * 0.085)
	table.insert(out, r + v * (0.17 + twist * 0.1))
	table.insert(out, r - u * 0.08 - v * 0.08)
end

function SnowEdge.new(em: EditableMesh, nx: number, nz: number, res: number, lift: number): Update?
	local count = math.min(LIMIT, (20000 - #em:GetFaces()) // TRIANGLES)
	if count < 1 then
		return nil
	end
	local slots = geometry(em, count)
	local free = table.create(count) :: { number }
	for i = 1, count do
		free[i] = i
	end
	local active: { [number]: number } = {}
	local owners: { [number]: number } = {}
	local writes: { [number]: number } = {}
	local oldest = count
	local cells: { [number]: boolean } = {}
	local ids: { number } = {}
	local points: { Vector3 } = {}
	local positions: { Vector3 } = {}
	local function update(i: number, height: Heights)
		local a, b, c, d = height[i], height[i + nz], height[i + 1], height[i + nz + 1]
		local contact, inward
		if a and b and c and d and math.max(a, b, c, d) >= 0.17 and math.min(a, b, c, d) < -lift then
			contact, inward = edge(a + lift, b + lift, c + lift, d + lift)
		end
		local index = active[i]
		if contact and inward then
			if not index then
				local available = table.remove(free)
				if available then
					index = available
				else
					-- При длинном проходе отдаём старые участки свежему срезу.
					index = oldest
					oldest = if oldest == 1 then count else oldest - 1
					active[owners[index]] = nil
				end
				active[i], owners[index] = index, i
			end
			writes[index] = #points + 1
			local x = (i - 1) // nz - (nx - 1) * 0.5
			local z = (i - 1) % nz - (nz - 1) * 0.5
			local center = (Vector3.new(x, 0, z) + contact) * res - UP * (lift - 0.009)
			scatter(points, center, inward, i)
		elseif index then
			active[i], owners[index] = nil, nil
			table.insert(free, index)
			writes[index] = 0
		end
	end

	return function(changed: { number }, cut: { [number]: boolean }, height: Heights)
		for _, i in changed do
			local ix, iz = (i - 1) // nz, (i - 1) % nz
			for x = math.max(0, ix - 1), math.min(nx - 2, ix) do
				for z = math.max(0, iz - 1), math.min(nz - 2, iz) do
					local k = x * nz + z + 1
					if active[k] or cut[k] or cut[k + 1] or cut[k + nz] or cut[k + nz + 1] then
						cells[k] = true
					end
				end
			end
		end
		for i in cells do
			update(i, height)
		end
		-- Один слот может освободиться и сразу понадобиться новому участку в том же кадре.
		for index, start in writes do
			for j, id in slots[index] do
				table.insert(ids, id)
				table.insert(positions, if start == 0 then BELOW else points[start + j - 1])
			end
		end
		if #ids > 0 then
			em:BatchSetValues(ids, positions)
		end
		table.clear(writes)
		table.clear(positions)
		table.clear(ids)
		table.clear(points)
		table.clear(cells)
	end
end

return SnowEdge
