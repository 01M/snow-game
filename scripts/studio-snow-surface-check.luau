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

-- Приминание не увеличивается при срезе, исчезает со снятым верхом и при новой засыпке.
near(relief.remainingPrint(0.35, 0.8, 0.7), 0.25)
near(relief.remainingPrint(0.35, 0.8, 0.2), 0)
near(relief.remainingPrint(0.35, 0.8, 0.9), 0)
assert(relief.sole(-0.5, 0) > relief.sole(-0.5, 0.6))
near(relief.sole(0, 1), 0)
near(relief.sample(1, 0, 0, 1, 0.5, 0.5), 0)
near(relief.sample(1, 0, 0, 0, 0.2, 0.3), 0.5)
near(relief.sample(0, 0, 0, 1, 0.8, 0.7), 0.5)
local h = table.create(9, 0.8)
for i = 1, 9 do
	near(relief.nearby(h, i, 3), 0.8)
end
h[4] = 4
near(relief.nearby(h, 3, 3), 0.8) -- не переходить через край ряда
for _, wind in { -1, 0, 1 } do
	assert(relief.shape(-0.25, -0.16, 1, wind) < 0, "Empty node resurfaced")
	assert(relief.shape(1, 0.8, 0.2, wind) < relief.shape(1, 0.8, 0.8, wind), "Steep bank")
end

local function check(em: EditableMesh)
	local n = 24
	local update = assert(edge.new(em, n, n, 1, 0.02))
	local vertices = em:GetVertices()
	local triangles = #em:GetFaces()
	local ids, cut, height = {}, {}, {}
	for i = 1, n * n do
		ids[i] = i
		height[i] = 1
	end
	local function visible(): number
		local count = 0
		for _, pos in em:BatchGetValues(vertices) do
			assert(pos == pos and pos.Y < 0.1, "Invalid or oversized edge")
			if pos.Y > -0.02 then
				count += 1
			end
		end
		return count
	end
	update(ids, cut, height)
	assert(visible() == 0)
	-- Много поперечных полос тратят больше слотов, чем есть в пуле.
	for step = 0, 3 do
		for i = 1, n * n do
			cut[i] = (i + step) % 3 == 0
			height[i] = if cut[i] then -0.25 else 1
		end
		update(ids, cut, height)
		assert(visible() > 0 and #em:GetVertices() == #vertices and #em:GetFaces() == triangles)
	end
	for i = 1, n * n do
		height[i] = -0.25
	end
	update(ids, cut, height)
	assert(visible() == 0, "Orphaned flakes")
	return ("PASS | prints, contact, slopes, reuse and cleanup | %d vertices, %d triangles"):format(
		#vertices,
		triangles
	)
end
local mesh = assert(game:GetService("AssetService"):CreateEditableMesh())
local ok, result = pcall(check, mesh)
mesh:Destroy()
assert(ok, result)
return result
