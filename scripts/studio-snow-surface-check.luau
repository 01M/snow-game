--!strict
-- House Studio. Проверяем поверхность и перераспределение запаса геометрии вне Workspace.
local run = game:GetService("RunService")
assert(run:IsStudio() and game.PlaceId == 77433112786408, "House Map only")
assert(not run:IsRunning() or (run:IsServer() and workspace:GetAttribute("TestSave") == true), "TestSave server only")
local shared = game:GetService("ReplicatedStorage"):WaitForChild("SnowGame")
local relief = require(shared:WaitForChild("SnowRelief"):Clone())
local edge = require(shared:WaitForChild("SnowEdge"):Clone())

local function near(a: number, b: number)
	assert(math.abs(a - b) < 0.0001, ("%g ~= %g"):format(a, b))
end

-- Глубокий снег оставляет видимыми светильники и сиденья санок.
near(relief.settle(-0.1, 2.5), -0.1)
near(relief.settle(1.1, nil), 1.1)
for _, limit in { 0.69, 2.52 } do
	local previous = 0
	for k = 1, 80 do
		local nextHeight = relief.settle(k / 10, limit)
		assert(nextHeight > previous and nextHeight <= math.min(k / 10, limit), "Non-monotone drift")
		previous = nextHeight
	end
end

-- Приминание не увеличивается при срезе, исчезает со снятым верхом и при новой засыпке.
near(relief.remainingPrint(0.35, 0.8, 0.7), 0.25)
near(relief.remainingPrint(0.35, 0.8, 0.2), 0)
near(relief.remainingPrint(0.35, 0.8, 0.9), 0)
assert(relief.sole(-0.5, 0) > relief.sole(-0.5, 0.6), "Heel must compress the centre")
near(relief.sole(0, 1), 0)
near(relief.press(0, 0, 0, 0), 0)
local rim = relief.press(0, 0.8, 0.31, 0.96)
assert(rim < 0 and rim >= -0.06, "Displaced powder height")
near(relief.press(rim, 0.8, 0.31, 0.96), rim)
near(relief.remainingPrint(rim, 0.8, 0.79), rim + 0.01)
near(relief.remainingPrint(rim, 0.8, 0.6), 0)
near(relief.remainingPrint(rim, 0.8, 0.82), 0)
local toe = relief.press(rim, 0.8, 0.31, 0)
near(toe, 0.31)
near(relief.press(toe, 0.8, 0.31, 0.96), toe)
near(relief.press(toe, 0.8, 0.31, 0), 0.8 * 0.56)
near(relief.press(0, 0.04, 0.31, 0), 0.04 * 0.56)

-- На изгибах плит верхний след остаётся парным. Между тремя
-- участками перемёты закрывают обе борозды. На срезе восстанавливать их нельзя.
local yard = require(shared:WaitForChild("Routes")).byZone.Yard
local function runner(x: number, z: number): number
	return relief.runner(x - yard.center, (z - yard.startZ) * yard.step, yard.bend, yard.length)
end
for _, point in { { 1, 26 }, { 2, 18 }, { 1, -2 }, { 0, -6 }, { -2, -30 } } do
	local x, z = point[1], point[2]
	for _, side in { -1, 1 } do
		local groove = runner(x + side, z)
		assert(groove > 0.05 and groove <= 0.1 and groove > runner(x, z), "Sled runner missing")
		near(relief.remainingPrint(groove, 0.55, 0.45), 0)
		near(relief.remainingPrint(groove, 0.55, 0.56), 0)
	end
end
for _, z in { 31, 10, -13, -42 } do
	for x = -5, 5 do
		near(runner(x, z), 0)
	end
end

-- 768 px двора, 256 px колеи. Узлы за пределами дорожек не цепляют соседнюю часть.
assert(relief.imprintUV(0.5, 0.25, false) == Vector2.new(0.5, 0.25), "Path UV offset")
assert(relief.imprintUV(0.92, 1.4, false) == Vector2.new(0.75, 1), "Path UV overflow")
assert(relief.imprintUV(0.5, 0.5, true) == Vector2.new(0.875, 0.5), "Tread centre UV")
assert(relief.imprintUV(-1, -1, true) == Vector2.new(0.75, 0), "Tread UV overflow")
near(relief.sample(1, 0, 0, 1, 0.5, 0.5), 0)
near(relief.sample(1, 0, 0, 0, 0.2, 0.3), 0.5)
near(relief.sample(0, 0, 0, 1, 0.8, 0.7), 0.5)
-- На разделённой клетке четыре ската сходятся в среднем по углам.
near(relief.sample(1, 0, 0, 1, 0.5, 0.5, true), 0.5)
for _, point in { { 0.5, 0.25, 1 }, { 0.25, 0.5, 3 }, { 0.75, 0.5, 7 }, { 0.5, 0.75, 9 } } do
	-- Полпути от середины стороны до центра, углы 0, 1, 3, 6.
	near(relief.sample(0, 1, 3, 6, point[1], point[2], true), (point[3] + 5) / 4)
end
local h = table.create(9, 0.8)
for i = 1, 9 do
	local avg, coverage = relief.nearby(h, i, 3)
	near(avg, 0.8)
	near(coverage, 1)
end
h[4] = 4
near(relief.nearby(h, 3, 3), 0.8) -- не переходить через край ряда
local bare = table.create(9, -0.25)
local _, empty = relief.nearby(bare, 5, 3)
near(empty, 0)
bare[2] = 0.8
local _, mixed = relief.nearby(bare, 5, 3)
assert(mixed > 0 and mixed < 1, "Partial snow coverage")
for _, wind in { -1, 0, 1 } do
	assert(relief.shape(-0.25, -0.16, 1, wind, mixed) < 0, "Empty node resurfaced")
	assert(relief.shape(1, 0.8, 0.2, wind, mixed) < relief.shape(1, 0.8, 0.8, wind, 1), "Steep bank")
end

-- Мокрый кант между грунтом и снегом. Проверяем смену диагонали при
-- дроблении клетки и крайние положения при уборке и засыпке.
local soil, turf, hidden, liftY = 1, 1.017, -0.25, 0.02
local filmY, scale = relief.meltline(turf, soil, hidden)
local function wet(height: number): boolean
	local y = filmY + scale * height
	return y > turf and y > soil + liftY + height
end
for _, coverage in { 0, 0.5, 1 } do
	local cut = relief.shape(hidden, hidden, 1, 0, coverage)
	assert(filmY + scale * cut < soil, "Film exposed on bare ground")
end
assert(wet(-liftY) and not wet(0.064) and not wet(0.12) and not wet(3), "Film outside cut")
for _, split in { false, true } do
	local center = relief.sample(-0.6, 0.5, 0.5, -0.6, 0.5, 0.5, split)
	assert(wet(center) == split, "Film lost split centre")
	local width = 0
	for k = 0, 100 do
		local x = k / 100
		if wet(relief.sample(-0.75, 0.55, -0.75, 0.55, x, 0.4, split)) then
			width += 1
		end
		assert(not wet(relief.sample(0.12, 1, 0.12, 0.8, x, 0.4, split)), "Film survived refill")
	end
	assert(width >= 8 and width <= 16, "Unexpected wet strip width")
end

local function check(em: EditableMesh)
	local n, lift, limit = 4, 0.02, 4
	local mesh = { em = em, verts = {}, normals = {}, colors = {}, uvs = {}, first = {}, second = {} }
	local ids: { number } = {}
	local height: { number } = {}
	local function position(i: number): Vector3
		return Vector3.new((i - 1) // n - 1.5, height[i], (i - 1) % n - 1.5)
	end
	local function uv(p: Vector3): Vector2
		return Vector2.new((p.X + 1.5) / 3, (p.Z + 1.5) / 3)
	end
	for i = 1, n * n do
		ids[i], height[i] = i, 1
		mesh.verts[i] = em:AddVertex(position(i))
		mesh.normals[i] = em:AddNormal()
		mesh.colors[i] = em:AddColor(Color3.new(1, 1, 1), 1)
		mesh.uvs[i] = em:AddUV(uv(position(i)))
	end
	local function tri(a: number, b: number, c: number): number
		local f = em:AddTriangle(mesh.verts[a], mesh.verts[b], mesh.verts[c])
		em:SetFaceNormals(f, { mesh.normals[a], mesh.normals[b], mesh.normals[c] })
		em:SetFaceColors(f, { mesh.colors[a], mesh.colors[b], mesh.colors[c] })
		em:SetFaceUVs(f, { mesh.uvs[a], mesh.uvs[b], mesh.uvs[c] })
		return f
	end
	for x = 0, n - 2 do
		for z = 0, n - 2 do
			local i = x * n + z + 1
			mesh.first[i] = tri(i, i + 1, i + n)
			mesh.second[i] = tri(i + n, i + 1, i + n + 1)
		end
	end

	local baseFaces = #em:GetFaces()
	local update, split = edge.new(mesh, n, n, lift, limit)
	assert(update and split, "Edge pool allocation")
	-- Две общие вершины удерживают неиспользуемые грани под землёй.
	local vertices = #em:GetVertices()
	assert(vertices <= n * n + limit + 2, "Edge vertex budget")
	local function verify(changed: { number }, expected: number)
		for _, i in changed do
			em:SetPosition(mesh.verts[i], position(i))
		end
		update(changed, height)
		assert(#em:GetVertices() == vertices and #em:GetFaces() == baseFaces + 2 * limit, "Pool overflow")
		for i, v in mesh.verts do
			near((em:GetPosition(v) - position(i)).Magnitude, 0)
		end
		local count = 0
		local function restored(f: number, corners: { number })
			local vs, tex = em:GetFaceVertices(f), em:GetFaceUVs(f)
			for k, i in corners do
				assert(vs[k] == mesh.verts[i] and tex[k] == mesh.uvs[i], "Stale face after reuse")
				near((assert(em:GetUV(tex[k])) - uv(position(i))).Magnitude, 0)
			end
		end
		for i, f in mesh.first do
			local a, b, c, d = height[i], height[i + n], height[i + 1], height[i + n + 1]
			if split[i] then
				assert(math.min(a, b, c, d) <= -lift and math.max(a, b, c, d) > -lift, "Split away from cut")
				count += 1
			else
				restored(f, { i, i + 1, i + n })
				restored(mesh.second[i], { i + n, i + 1, i + n + 1 })
			end
		end
		assert(count == expected, "Unexpected split count")
		-- Сверяем поверхность каждой грани с высотой для частиц, включая резерв на границе пула.
		local live = 0
		for _, f in em:GetFaces() do
			local vs = em:GetFaceVertices(f)
			local a, b, c = em:GetPosition(vs[1]), em:GetPosition(vs[2]), em:GetPosition(vs[3])
			local cross = (b - a):Cross(c - a)
			if cross.Magnitude < 0.00001 or math.max(a.Y, b.Y, c.Y) <= -lift then
				continue
			end
			assert(cross.Y > 0, "Backwards or vertical face")
			for k, tex in em:GetFaceUVs(f) do
				near((assert(em:GetUV(tex)) - uv(em:GetPosition(vs[k]))).Magnitude, 0)
			end
			local p = (a + b + c) / 3
			local x, z = p.X + 1.5, p.Z + 1.5
			local i = math.floor(x) * n + math.floor(z) + 1
			near(p.Y, relief.sample(height[i], height[i + n], height[i + 1], height[i + n + 1], x % 1, z % 1, split[i]))
			live += 1
		end
		local allBare = expected == 0 and height[1] <= -lift
		assert(live == (if allBare then 0 else baseFaces + 2 * expected), "Missing or orphaned faces")
	end

	verify(ids, 0)
	for _, i in { 6, 11, 7, 10, 6 } do
		height[i] = -lift
		verify({ i }, limit)
		height[i] = -0.5
		verify({ i }, limit)
		height[i] = 1
		verify({ i }, 0)
	end
	-- Все девять клеток пересекают грунт, но центров только четыре.
	for _, i in ids do
		height[i] = if ((i - 1) // n + (i - 1) % n) % 2 == 0 then -0.25 else 1
	end
	verify(ids, limit)
	for _, i in ids do
		height[i] = -0.25
	end
	verify(ids, 0)
	return ("PASS | prints, runners, rims, atlas, contact, meltline, slopes, split, UV and reuse | %d vertices, %d triangles"):format(
		#em:GetVertices(),
		#em:GetFaces()
	)
end
local mesh = assert(game:GetService("AssetService"):CreateEditableMesh())
local ok, result = pcall(check, mesh)
mesh:Destroy()
assert(ok, result)
return result
