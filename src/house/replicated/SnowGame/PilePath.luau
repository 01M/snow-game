--!strict
-- Плоские препятствия для куч. Сервер помечает основания один раз, клиент получает
-- те же детали с обычной репликацией и учитывает их при предсказании.
local CollectionService = game:GetService("CollectionService")
local PilePath = { tag = "SnowPileBarrier" }

local function interval(origin: number, delta: number, half: number): (number, number)
	if math.abs(delta) < 1e-6 then
		return if math.abs(origin) >= half then math.huge else -math.huge, math.huge
	end
	local a, b = (-half - origin) / delta, (half - origin) / delta
	return math.min(a, b), math.max(a, b)
end

-- Вычисляем первое касание, а не только попадание конечной точки. Растущий
-- у стены сугроб может скользить вдоль неё или отойти, но не проникнуть глубже.
local function contact(part: BasePart, a: Vector3, b: Vector3, radius: number): number
	local cf, size = part.CFrame, part.Size
	if part:IsA("Part") and part.Shape == Enum.PartType.Cylinder then
		local origin = a - Vector3.new(cf.X, 0, cf.Z)
		local delta = b - a
		local r = math.max(size.Y, size.Z) / 2
		local limit = math.max(r, math.min(r + radius, origin.Magnitude - 0.001))
		local along = origin:Dot(delta)
		local length2 = delta:Dot(delta)
		local discriminant = along * along - length2 * (origin:Dot(origin) - limit * limit)
		if along >= 0 or discriminant <= 0 then
			return 1
		end
		return math.max(0, (-along - math.sqrt(discriminant)) / length2)
	end
	local p = cf:PointToObjectSpace(Vector3.new(a.X, cf.Y, a.Z))
	local d = cf:VectorToObjectSpace(b - a)
	local hx, hz = size.X / 2, size.Z / 2
	local gap = math.max(math.abs(p.X) - hx, math.abs(p.Z) - hz)
	local extra = math.clamp(gap - 0.001, 0, radius)
	local x0, x1 = interval(p.X, d.X, hx + extra)
	local z0, z1 = interval(p.Z, d.Z, hz + extra)
	local enter, leave = math.max(x0, z0), math.min(x1, z1)
	if enter >= leave or leave <= 0 then
		return 1
	end
	return math.max(0, enter)
end

function PilePath.new()
	local blocks: { [BasePart]: number } = {}
	local path = {}

	function path.add(part: BasePart)
		blocks[part] = part.Size.Magnitude / 2
	end
	function path.remove(part: BasePart)
		blocks[part] = nil
	end

	-- Игрок может стоять на самом основании (например, на припаркованной машине).
	-- Центр новой кучи должен начинать движение с ближайшего свободного края.
	function path.outside(pos: Vector3): Vector3
		for _ = 1, 4 do
			local before = pos
			for part, bound in blocks do
				local cf = part.CFrame
				if math.abs(pos.X - cf.X) > bound or math.abs(pos.Z - cf.Z) > bound then
					continue
				end
				if not part.CanCollide and not part:GetAttribute("SnowBlock") then
					continue
				end
				local size = part.Size
				if part:IsA("Part") and part.Shape == Enum.PartType.Cylinder then
					local center = Vector3.new(cf.X, 0, cf.Z)
					local delta = pos - center
					local r = math.max(size.Y, size.Z) / 2
					if delta.Magnitude <= r then
						pos = center + (if delta.Magnitude > 0 then delta.Unit else Vector3.xAxis) * (r + 0.25)
					end
				else
					local p = cf:PointToObjectSpace(Vector3.new(pos.X, cf.Y, pos.Z))
					local dx, dz = size.X / 2 - math.abs(p.X), size.Z / 2 - math.abs(p.Z)
					if dx >= 0 and dz >= 0 then
						local shift = if dx < dz
							then cf.RightVector * (if p.X < 0 then -1 else 1) * (dx + 0.25)
							else cf.ZVector * (if p.Z < 0 then -1 else 1) * (dz + 0.25)
						pos += Vector3.new(shift.X, 0, shift.Z)
					end
				end
			end
			if before == pos then
				break
			end
		end
		return pos
	end

	function path.clip(a: Vector3, b: Vector3, radius: number): Vector3
		local delta = b - a
		local length = delta.Magnitude
		if length < 1e-5 then
			return a
		end
		local t = 1
		local mid = (a + b) / 2
		for part, bound in blocks do
			local p = part.Position
			local reach = bound + length / 2 + radius * 1.42
			if math.abs(mid.X - p.X) > reach or math.abs(mid.Z - p.Z) > reach then
				continue
			end
			if part.CanCollide or part:GetAttribute("SnowBlock") then
				t = math.min(t, contact(part, a, b, radius))
			end
		end
		if t < 1 then
			return a + delta * math.max(0, t - 0.025 / length)
		end
		return b
	end

	function path.clear(a: Vector3, b: Vector3): boolean
		return (path.clip(a, b, 0) - b).Magnitude < 0.001
	end

	-- Общая для симуляции и предсказания точка. Не тянем кучу назад при отходе.
	-- Если она подросла у стенки, даём ей отступить на прирост радиуса.
	function path.push(pos: Vector3, root: Vector3, look: Vector3, distance: number, radius: number): Vector3
		local front = path.clip(root, root + look * distance, radius)
		local reach = (front - root).Magnitude
		if reach >= distance - 0.01 and (pos - root):Dot(look) > reach + 0.3 then
			return pos
		end
		return path.clip(pos, front, radius)
	end

	return path
end

-- The mound predictor and the help marker read the same streamed barriers on this client.
local watched: typeof(PilePath.new())? = nil
function PilePath.watch()
	if watched then
		return watched
	end
	local path = PilePath.new()
	local function add(obj: Instance)
		if obj:IsA("BasePart") then
			path.add(obj)
		end
	end
	CollectionService:GetInstanceAddedSignal(PilePath.tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(PilePath.tag):Connect(function(obj)
		if obj:IsA("BasePart") then
			path.remove(obj)
		end
	end)
	for _, obj in CollectionService:GetTagged(PilePath.tag) do
		add(obj)
	end
	watched = path
	return path
end

return PilePath
