--!strict
-- На границе снега и земли делим квадрат на четыре треугольника с общим центром.
-- Две грани берём из исходной сетки, ещё две из резерва. Соседние клетки по-прежнему
-- делят целую сторону. Никаких отдельных комьев поверх расчищенной земли.
local SnowEdge = {}
local MAX_CELLS = 640
local PARK = Vector3.new(0, -0.25, 0)
type IDs = { [number]: number }
type Grid = {
	em: EditableMesh,
	verts: IDs,
	normals: IDs,
	colors: IDs,
	uvs: IDs,
	first: IDs,
	second: IDs,
}
type Center = { vertex: number, normal: number, color: number, uv: number, left: number, right: number }
type Update = ({ number }, IDs) -> ()

function SnowEdge.new(mesh: Grid, nx: number, nz: number, lift: number, limit: number?): (Update, { [number]: boolean })
	local em = mesh.em
	local verts, normals, colors, uvs = mesh.verts, mesh.normals, mesh.colors, mesh.uvs
	local capacity = math.min(limit or MAX_CELLS, (20000 - #em:GetFaces()) // 2, 60000 - #em:GetVertices() - 2)
	local free: { Center } = {}
	local active: { [number]: Center } = {}
	local split: { [number]: boolean } = {}
	local x0, x1 = em:AddVertex(PARK), em:AddVertex(PARK)
	local function park(slot: Center)
		em:SetPosition(slot.vertex, PARK)
		for _, face in { slot.left, slot.right } do
			em:SetFaceVertices(face, { x0, x1, slot.vertex })
			em:SetFaceNormals(face, { slot.normal, slot.normal, slot.normal })
			em:SetFaceUVs(face, { slot.uv, slot.uv, slot.uv })
			em:SetFaceColors(face, { slot.color, slot.color, slot.color })
		end
		table.insert(free, slot)
	end
	for _ = 1, capacity do
		local vertex = em:AddVertex(PARK)
		park({
			vertex = vertex,
			normal = em:AddNormal(),
			color = em:AddColor(Color3.new(1, 1, 1), 1),
			uv = em:AddUV(Vector2.zero),
			left = em:AddTriangle(x0, x1, vertex),
			right = em:AddTriangle(x0, x1, vertex),
		})
	end

	-- При замене вершин EditableMesh сохраняет атрибуты старых углов.
	-- Переназначаем все три набора, включая общие нормали и координаты тропы.
	local function triangle(face: number, i: number, j: number, v: number, n: number, u: number, c: number)
		em:SetFaceVertices(face, { verts[i], verts[j], v })
		em:SetFaceNormals(face, { normals[i], normals[j], n })
		em:SetFaceUVs(face, { uvs[i], uvs[j], u })
		em:SetFaceColors(face, { colors[i], colors[j], c })
	end
	local function join(face: number, i: number, j: number, k: number)
		triangle(face, i, j, verts[k], normals[k], uvs[k], colors[k])
	end
	local function divide(face: number, i: number, j: number, s: Center)
		triangle(face, i, j, s.vertex, s.normal, s.uv, s.color)
	end

	local pending: { [number]: boolean } = {}
	local function update(changed: { number }, heights: IDs)
		for _, i in changed do
			local ix, iz = (i - 1) // nz, (i - 1) % nz
			for x = math.max(0, ix - 1), math.min(nx - 2, ix) do
				for z = math.max(0, iz - 1), math.min(nz - 2, iz) do
					local k = x * nz + z + 1
					if mesh.first[k] then
						pending[k] = true
					end
				end
			end
		end
		-- Сначала возвращаем центры с прошлого среза. За пределами резерва
		-- остаются две исходные грани, поэтому дыр нет даже на длинной кромке.
		for a in pending do
			local b, c, d = a + nz, a + 1, a + nz + 1
			local ha, hb, hc, hd = heights[a], heights[b], heights[c], heights[d]
			if math.min(ha, hb, hc, hd) > -lift or math.max(ha, hb, hc, hd) <= -lift then
				pending[a] = nil
				local slot = active[a]
				if slot then
					join(mesh.first[a], a, c, b)
					join(mesh.second[a], b, c, d)
					park(slot)
					active[a], split[a] = nil, nil
				end
			end
		end
		for a in pending do
			local b, c, d = a + nz, a + 1, a + nz + 1
			local slot = active[a]
			if not slot then
				local available = table.remove(free)
				if not available then
					continue
				end
				slot = available
				active[a], split[a] = slot, true
				em:SetUV(slot.uv, (assert(em:GetUV(uvs[a])) + assert(em:GetUV(uvs[d]))) * 0.5)
				divide(mesh.first[a], a, c, slot)
				divide(mesh.second[a], b, a, slot)
				divide(slot.left, c, d, slot)
				divide(slot.right, d, b, slot)
			end
			local center = (em:GetPosition(verts[a]) + em:GetPosition(verts[d])) * 0.5
			local h = (heights[a] + heights[b] + heights[c] + heights[d]) * 0.25
			em:SetPosition(slot.vertex, Vector3.new(center.X, h, center.Z))
			local top = assert(em:GetColor(colors[a])):Lerp(assert(em:GetColor(colors[b])), 0.5)
			local bottom = assert(em:GetColor(colors[c])):Lerp(assert(em:GetColor(colors[d])), 0.5)
			em:SetColor(slot.color, top:Lerp(bottom, 0.5))
		end
		table.clear(pending)
	end
	return update, split
end

return SnowEdge
