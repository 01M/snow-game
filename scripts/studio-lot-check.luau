--!strict
-- Read-only. House Map Edit or the Studio server at the beginning of a TestSave match.
-- Conservative 1-stud walk grid, no jumps. Bounds checks include invisible colliders,
-- not decoration. This is a geometry check, not a Humanoid or network simulation.
local run = game:GetService("RunService")
assert(run:IsStudio() and game.PlaceId == 77433112786408, "House Map Studio only")
assert(not run:IsRunning() or (run:IsServer() and workspace:GetAttribute("TestSave") == true), "TestSave server only")
local shared = game:GetService("ReplicatedStorage"):WaitForChild("SnowGame")
local server = game:GetService("ServerScriptService"):WaitForChild("SnowGame")
local config = require(shared:WaitForChild("Config")) :: any
-- Studio Edit may retain a previous require result after Rojo updates the two layout modules.
-- Keep fresh copies together off-tree so ZoneConfig uses the same Routes as the checks.
local layout: Instance = shared
if not run:IsRunning() then
	layout = Instance.new("Folder")
	for _, module in { "Routes", "ZoneConfig" } do
		shared:WaitForChild(module):Clone().Parent = layout
	end
end
local zones = require(layout:WaitForChild("ZoneConfig")) :: any
local late = require(shared:WaitForChild("LateDrop")) :: any
local routes = require(layout:WaitForChild("Routes")) :: any
if layout ~= shared then
	layout:Destroy()
end
local finds = require(shared:WaitForChild("Finds"):Clone()) :: any
local snowModule = server:WaitForChild("SnowField")
local SnowField = require(if run:IsRunning() then snowModule else snowModule:Clone()) :: any
local yard = workspace:WaitForChild("SnowYard")
local block = workspace:WaitForChild("Blockout")
local spawnPoint = workspace:WaitForChild("SpawnLocation") :: BasePart
local function flat(p: Vector3): Vector3
	return Vector3.new(math.round(p.X), 0, math.round(p.Z))
end
local function xy(p: Vector3): string
	return ("%.1f,%.1f"):format(p.X, p.Z)
end
local issues: { string } = {}
local report: { string } = {}
local function problem(message: string)
	table.insert(issues, message)
end
-- Rojo can be current while Studio still contains a previous layout.
local estate = workspace:FindFirstChild("AlpineEstate")
if not estate or estate:GetAttribute("LayoutVersion") ~= 9 then
	problem("Install AlpineEstate 9 in House Map before publishing")
else
	for _, name in { "Pond", "Garden", "Paving" } do
		local group = estate:FindFirstChild(name)
		local count = 0
		if group then
			for _, surface in group:GetChildren() do
				if surface:IsA("MeshPart") then
					count += 1
					if not surface.Anchored or surface.CanCollide or surface.CanTouch or surface.CanQuery then
						problem("Unsafe decorative mesh " .. surface.Name)
					end
				end
			end
		end
		local expected = if name == "Pond" then 2 elseif name == "Garden" then 4 else 3
		if count ~= expected then
			problem(("%s has %d/%d meshes"):format(name, count, expected))
		end
	end
	local orders: { [number]: boolean } = {}
	for _, lamp in game:GetService("CollectionService"):GetTagged("RewardLight") do
		if lamp:GetAttribute("Zone") == "Backyard" then
			local order = lamp:GetAttribute("Order")
			if type(order) == "number" then
				if orders[order] then
					problem("Duplicate Backyard lamp " .. order)
				end
				orders[order] = true
			end
		end
	end
	for order = 1, 22 do
		if not orders[order] then
			problem("Missing Backyard lamp " .. order)
		end
	end
end

local HEIGHT, WIDTH, STEP = 5, 2, 0.75
local directions = { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis }
local ignore: { Instance } = {}
for _, player in game:GetService("Players"):GetPlayers() do
	if player.Character then
		table.insert(ignore, player.Character)
	end
end
local lids: { BasePart } = {}
for _, model in yard:WaitForChild("Manholes"):GetChildren() do
	local lid = if model:IsA("Model") then model.PrimaryPart else nil
	if lid then
		table.insert(lids, lid)
	end
end
if #lids ~= 4 then
	problem("Expected four manhole lids, found " .. #lids)
end
local masks: { BasePart } = {}
for _, obj in workspace:GetDescendants() do
	if obj:IsA("BasePart") and obj:GetAttribute("SnowBlock") then
		table.insert(masks, obj)
	end
end

-- Replicate BlowServer's masks on private Lua tables. A walking surface need not hold snow.
local fields: { [string]: { any } } = {}
local ground: { [Vector3]: number } = {}
local firstStage: { [Vector3]: number } = {}
local gates: { [BasePart]: number } = {}
local roots = table.clone(ignore)
for _, zone in zones.Zones do
	local name = zone.Name
	if zone.Gate then
		local gate = block:WaitForChild("Fences"):FindFirstChild(zone.Gate)
		local cap = block:WaitForChild("SnowCaps"):FindFirstChild(zone.Gate .. "_Snow")
		if not gate or not gate:IsA("BasePart") or not gate.CanCollide then
			local runtimeZone = yard:FindFirstChild(name)
			local state = runtimeZone and runtimeZone:FindFirstChild("State")
			if state and state:IsA("StringValue") and state.Value ~= "locked" then
				table.insert(report, zone.Gate .. " already open")
			else
				problem("Missing or non-solid closed gate " .. zone.Gate)
			end
		end
		local shortcut = block:WaitForChild("Fences"):FindFirstChild("Shortcut_" .. name)
		if
			not shortcut
			or not shortcut:IsA("BasePart")
			or (gate and gate:IsA("BasePart") and shortcut.CanCollide ~= gate.CanCollide)
		then
			problem(name .. " shortcut does not follow gate")
		end
		for _, part in { gate, cap, shortcut } do
			if part and part:IsA("BasePart") then
				gates[part] = zone.Stage
				table.insert(roots, part)
			end
		end
	end
	fields[name] = {}
	for _, fc in zone.Fields do
		local field = SnowField.new(fc, config)
		field:blockParts(masks, 0)
		field:meltDiscs(lids, 0.5, 3)
		if fc.Name == "SideYard" then
			local c, r = late.WarmCenter, late.WarmRadius
			field:forEachNear(
				Vector3.new(c.X, 0, c.Y),
				math.max(r.X, r.Y) * (1 + late.WarmFade),
				function(i: number, x: number, z: number)
					field:meltPoint(i, late.warmDistance(x, z) - 1, late.WarmFade)
				end
			)
		end
		field:fill(37)
		if fc.Name == "SideYard" or fc.Name == "Backyard" then
			for x = -56, (if fc.Name == "Backyard" then -26 else -33) do
				local z = if x <= -32 then -85 else -83
				local ix = math.round((x - field.x0) / field.res)
				local iz = math.round((z - field.z0) / field.res)
				local h = field:freshHeight(ix, iz, 37)
				if h > 0.21 then
					problem(("%s gate snow %.2f @%d,%d"):format(name, h, x, z))
				end
			end
		end
		table.insert(fields[name], field)
		-- Cuts include snow-free surfaces such as the ice and shop thresholds.
		for _, area in fc.Areas do
			for x = math.ceil(area.X0), math.floor(area.X1) do
				for z = math.ceil(area.Z0), math.floor(area.Z1) do
					local p = Vector3.new(x, 0, z)
					ground[p] = math.max(ground[p] or 0, fc.GroundTopY)
					firstStage[p] = math.min(firstStage[p] or math.huge, zone.Stage)
				end
			end
		end
	end
end

-- Excluding characters from both tests keeps the result independent of the spawn crowd.
-- Raycast for actual support beneath the feet, not the top of a canopy or the snow mesh.
local ray = RaycastParams.new()
ray.FilterDescendantsInstances = roots
ray.FilterType = Enum.RaycastFilterType.Exclude
ray.RespectCanCollide = true
local box = OverlapParams.new()
box.FilterDescendantsInstances = ignore
box.FilterType = Enum.RaycastFilterType.Exclude
box.RespectCanCollide = true
local size = Vector3.new(WIDTH - 0.02, HEIGHT - STEP, WIDTH - 0.02)
local floor: { [Vector3]: number } = {}
local unlock: { [Vector3]: number } = {}
local blocked: { [Vector3]: string } = {}
local sampled = 0
for p, baseline in ground do
	sampled += 1
	local hit = workspace:Raycast(p + Vector3.yAxis * (baseline + 1.6), -Vector3.yAxis * 3, ray)
	if not hit or hit.Normal.Y < 0.7 or math.abs(hit.Position.Y - baseline) > 1.2 then
		blocked[p] = if hit then hit.Instance.Name else "no floor"
		continue
	end
	local y = hit.Position.Y
	local cf = CFrame.new(p + Vector3.yAxis * (y + (HEIGHT + STEP) / 2))
	-- Never count a detour through a future field, even when its gate was already removed.
	local stage = firstStage[p]
	for _, obj in workspace:GetPartBoundsInBox(cf, size, box) do
		if gates[obj] then
			stage = math.max(stage, gates[obj])
		elseif obj ~= hit.Instance then
			blocked[p] = obj.Name
			break
		end
	end
	if not blocked[p] then
		floor[p], unlock[p] = y, stage
	end
end

-- The receiver does not exist until stage 3. Same cylinder as MelterServer.makeDrop.
local receiver = Vector3.new(late.Pivot.X, 0, late.Pivot.Z)
local start = flat(spawnPoint.Position)
local function flood(stage: number): ({ [Vector3]: number }, number)
	local distance: { [Vector3]: number } = {}
	local queue: { Vector3 } = {}
	local function enqueue(p: Vector3, d: number)
		if not floor[p] or unlock[p] > stage or distance[p] then
			return
		end
		if stage >= 3 and (p - receiver).Magnitude < 3.12 / 2 + WIDTH / 2 then
			return
		end
		distance[p] = d
		table.insert(queue, p)
	end
	enqueue(start, 0)
	local index = 1
	while index <= #queue do
		local p = queue[index]
		index += 1
		for _, step in directions do
			local nextPoint = p + step
			if floor[nextPoint] and math.abs(floor[p] - floor[nextPoint]) <= STEP then
				enqueue(nextPoint, distance[p] + 1)
			end
		end
	end
	return distance, #queue
end

-- Reach band on XZ just as in cutSnow: straight ahead, no extra reach from the edge fade.
local hand = config.BareTool
local offsets: { Vector3 } = {}
for dx = -hand.Range, hand.Range do
	for dz = -hand.Range, hand.Range do
		local offset = Vector3.new(dx, 0, dz)
		if offset.Magnitude >= hand.MinDistance and offset.Magnitude <= hand.Range then
			table.insert(offsets, offset)
		end
	end
end
local function canCut(p: Vector3, distance: { [Vector3]: number }): boolean
	for _, offset in offsets do
		if distance[p + offset] then
			return true
		end
	end
	return false
end

-- Report each inaccessible group separately rather than hiding isolated snow in a percentage.
local function islands(missing: { [Vector3]: boolean }): string
	local list: { string } = {}
	while next(missing) do
		local p = next(missing) :: Vector3
		local queue = { p }
		missing[p] = nil
		local i = 1
		while i <= #queue do
			local cell = queue[i]
			if cell.X < p.X or (cell.X == p.X and cell.Z < p.Z) then
				p = cell
			end
			for _, step in directions do
				local q = cell + step
				if missing[q] then
					missing[q] = nil
					table.insert(queue, q)
				end
			end
			i += 1
		end
		table.insert(list, ("%d@%s (%s)"):format(#queue, xy(p), blocked[p] or "disconnected"))
	end
	table.sort(list)
	return table.concat(list, ", ", 1, math.min(6, #list))
end

local sight = RaycastParams.new()
sight.FilterDescendantsInstances = ignore
sight.FilterType = Enum.RaycastFilterType.Exclude
for stage = 1, #zones.Stages do
	local distance, total = flood(stage)
	if total == 0 then
		problem("Spawn blocked @" .. xy(start) .. " " .. (blocked[start] or "unknown"))
		break
	end
	table.insert(report, ("S%d walk=%d"):format(stage, total))
	-- A reachable position inside the true box (melter), prompt sphere or approach radius.
	local function goal(name: string, pos: Vector3, radius: number, extent: Vector3?, prompt: ProximityPrompt?)
		local cells, shortest = 0, math.huge
		local reach = math.ceil(radius)
		for x = -reach, reach do
			for z = -reach, reach do
				local p = flat(pos) + Vector3.new(x, 0, z)
				if not distance[p] then
					continue
				end
				local root = p + Vector3.yAxis * (floor[p] + 3)
				local delta = root - pos
				if extent then
					if
						math.abs(delta.X) > extent.X / 2
						or math.abs(delta.Y) > extent.Y / 2
						or math.abs(delta.Z) > extent.Z / 2
					then
						continue
					end
				elseif prompt then
					if not prompt.Enabled or delta.Magnitude > radius then
						continue
					end
					if prompt.RequiresLineOfSight then
						local eye = root + Vector3.yAxis * 1.5
						local hit = workspace:Raycast(eye, pos - eye, sight)
						if hit and hit.Instance ~= prompt.Parent then
							continue
						end
					end
				elseif (p - Vector3.new(pos.X, 0, pos.Z)).Magnitude > radius then
					continue
				end
				cells += 1
				shortest = math.min(shortest, distance[p])
			end
		end
		if cells == 0 then
			problem(name .. " inaccessible @" .. xy(pos) .. " (" .. (blocked[flat(pos)] or "disconnected") .. ")")
		else
			table.insert(report, ("%s %d/%d"):format(name, cells, shortest))
		end
	end
	for _, zone in zones.Zones do
		if zone.Stage ~= stage then
			continue
		end
		local name = zone.Name
		local inside, snow, missed, volume = 0, 0, 0, 0
		local missing: { [Vector3]: boolean } = {}
		for _, field in fields[name] do
			for i, depth in field.depth do
				if depth <= 0 then
					continue
				end
				local p = flat(field:pointPos(i))
				if distance[p] and field.edgeDist[i] >= 1 then
					inside += 1
				end
				if field.h[i] > 0 then
					snow += 1
					if not canCut(p, distance) then
						missing[p] = true
						missed += 1
						volume += field.h[i]
					end
				end
			end
		end
		if inside == 0 or snow == 0 then
			problem(name .. " no walkable interior or no snow @" .. xy(zone.Fields[1].Center))
		end
		if missed > 0 then
			problem(
				("%s missed %d (%.2f portions): %s"):format(
					name,
					missed,
					volume / config.SnowPortionVolume,
					islands(missing)
				)
			)
		end
		table.insert(report, ("%s interior=%d snow=%d/%d"):format(name, inside, snow - missed, snow))
		local route = routes.byZone[name]
		if route then
			local gaps: { [Vector3]: boolean } = {}
			for row = 0, route.length - 1 do
				local z = route.startZ + row * route.step
				local offset = routes.offset(route, z)
				for _, track in route.tracks do
					for x = track - route.halfWidth, track + route.halfWidth do
						local p = Vector3.new(math.round(x + offset), 0, z)
						if not canCut(p, distance) then
							gaps[p] = true
						end
					end
				end
			end
			if next(gaps) then
				problem(name .. " track " .. islands(gaps))
			end
		end
	end
	for gate, at in gates do
		if at == stage and not gate.Name:match("_Snow$") then
			goal(gate.Name, gate.Position, 2)
		end
	end
	local lidCount = 0
	for _, lid in lids do
		local at = firstStage[flat(lid.Position)]
		if not at and stage == 1 then
			problem("Lid outside lot @" .. xy(lid.Position))
		elseif at == stage then
			lidCount += 1
			goal("Lid@" .. xy(lid.Position), lid.Position, lid.Size.Y / 2)
		end
	end
	if lidCount ~= ({ 2, 0, 1, 1 })[stage] then
		problem(("Stage %d has %d lids"):format(stage, lidCount))
	end
	if stage == 1 then
		local sell = yard:WaitForChild("Snowmelter"):WaitForChild("SellZone") :: BasePart
		goal("Sell", sell.Position, sell.Size.Magnitude / 2, sell.Size)
		local counter = yard:WaitForChild("UpgradeShop") :: BasePart
		local prompt = counter:FindFirstChild("UpgradePrompt")
		if prompt and prompt:IsA("ProximityPrompt") then
			goal("Backpack", counter.Position, prompt.MaxActivationDistance, nil, prompt)
		else
			problem("Missing UpgradePrompt")
		end
		for _, tool in config.Tools do
			if tool.Bare then
				continue
			end
			local shelf = workspace:WaitForChild("ToolShop"):WaitForChild("Shelves"):FindFirstChild("Shelf_" .. tool.Id)
			local anchor = shelf and shelf:FindFirstChild("PromptAnchor", true)
			local buy = anchor and anchor:FindFirstChild("BuyPrompt")
			if
				anchor
				and anchor:IsA("BasePart")
				and anchor:GetAttribute("ShopToolId") == tool.Id
				and buy
				and buy:IsA("ProximityPrompt")
			then
				goal(tool.Id, anchor.Position, buy.MaxActivationDistance, nil, buy)
			else
				problem("Missing shelf or incorrect ShopToolId " .. tool.Id)
			end
		end
		goal("Porch", Vector3.new(0, 0, -48), 2)
		goal("Tools door", Vector3.new(-19.5, 0, -42), 2)
	elseif stage == 3 then
		goal("LateSell", late.ZoneCenter, late.ZoneSize.Magnitude / 2, late.ZoneSize)
	elseif stage == #zones.Stages then
		goal("Ice", Vector3.new(-4, 0, -115), 2)
		for index, spot in finds.GnomeSpots do
			goal("Gnome" .. index, spot.Position, 5)
		end
	end
end
return ("%s | %d SnowBlock, %d samples, %gx%g, seed=37. Goals: cells/min steps.\n%s\n%s"):format(
	if #issues == 0 then "PASS" else "CHECK",
	#masks,
	sampled,
	WIDTH,
	HEIGHT,
	table.concat(issues, "\n"),
	table.concat(report, "; ")
)
