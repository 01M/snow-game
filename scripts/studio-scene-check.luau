--!strict
-- Read-only. Run in either Edit place after Rojo sync and before a coordinated release.
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsEdit(), "Run in Edit")
local lobby = game.PlaceId == 91608833946402
assert(lobby or game.PlaceId == 77433112786408, "Unknown place")
local tags = game:GetService("CollectionService")
local shared = game:GetService("ReplicatedStorage").Shared
local Locale = require(shared.Locale)
local function path(root: Instance, names: string): Instance
	for _, name in string.split(names, ".") do
		root = assert(root:FindFirstChild(name), root:GetFullName() .. "." .. name)
	end
	return root
end
local function active(tag: string, count: number)
	local items = {}
	for _, item in tags:GetTagged(tag) do
		if item:IsDescendantOf(workspace) then
			table.insert(items, item)
		end
	end
	assert(#items == count, ("%s expected %d, found %d"):format(tag, count, #items))
	return items
end
local function text(parent: Instance, name: string): string
	local label = path(parent, name)
	assert(label:IsA("TextLabel") and label.Visible, label:GetFullName())
	return label.Text
end

local retired =
	{ PadGui = true, PriceBillboard = true, ShopBillboard = true, ManholeBillboard = true, MelterBillboard = true }
for _, item in workspace:GetDescendants() do
	if item:IsA("BillboardGui") then
		assert(not retired[item.Name] and item.Name ~= "BillboardGui", "Legacy sign " .. item:GetFullName())
	end
	if item:HasTag("Localized") then
		for _, attribute in if item:IsA("ProximityPrompt") then { "LocaleAction", "LocaleObject" } else { "LocaleKey" } do
			local key = item:GetAttribute(attribute)
			assert(typeof(key) == "string" and Locale.has(key), item:GetFullName() .. "." .. attribute)
		end
	end
end

if lobby then
	local harbor = path(workspace, "WinterHarbor")
	assert(harbor:GetAttribute("Revision") == 6, "Check the harbor installation")
	assert(harbor:GetAttribute("TrimRevision") == 1, "Install the harbor trim package")
	assert(harbor:GetAttribute("AlpineRevision") == 1, "Install the alpine village and forest")
	assert(harbor:GetAttribute("SkyRevision") == 1, "Install the summit sky")
	assert(harbor:GetAttribute("ValleyRevision") == 1, "Install the high valley")
	assert(harbor:GetAttribute("LakesideRevision") == 3, "Install Lakeside and update the train")
	local starter = game:GetService("StarterPlayer")
	assert(starter.CameraMaxZoomDistance == 22 and starter.CameraMinZoomDistance == 0.5, "Lobby zoom limits")
	assert(path(starter, "StarterPlayerScripts.ArrivalView"):IsA("LocalScript"), "Sync the arrival camera")
	local valley = path(game:GetService("ServerStorage"), "_ValleyRollback")
	assert(typeof(valley:GetAttribute("CameraMaxZoomDistance")) == "number", "Previous zoom limit")
	for _, key in { "Moraine", "Divide" } do
		assert(not path(harbor, "Slopes"):FindFirstChild(key) and path(valley, key):IsA("MeshPart"), key)
	end
	local sky = path(game:GetService("Lighting"), "WinterSky")
	assert(sky:IsA("Sky") and sky.SkyboxOrientation == Vector3.new(4, -90, 0), "Summit orientation")
	local expected = {
		SkyboxFt = "rbxassetid://116697100236423",
		SkyboxBk = "rbxassetid://107400696920523",
		SkyboxLf = "rbxassetid://96953538768308",
		SkyboxRt = "rbxassetid://117128476694921",
		SkyboxUp = "rbxassetid://113811124171328",
		SkyboxDn = "rbxassetid://138259992153696",
	}
	for key, id in expected do
		assert((sky :: any)[key] == id, "Check WinterSky." .. key)
	end
	local backup = path(game:GetService("ServerStorage"), "_HarborSkyRollback")
	assert(path(backup, "WinterSky"):IsA("Sky") and path(backup, "Atmosphere"):IsA("Atmosphere"), "Sky backup")
	local remaining: { [string]: number } = {
		Fir = 10,
		Spire = 6,
		Balsam = 3,
		Timberline = 214,
		Grove = 26,
		Chalet = 8,
		Cottage = 9,
		Workshop = 1,
		Station = 2,
		Lodge = 1,
		Shop = 1,
		Outfitter = 1,
		Foothill = 1,
		Saddle = 1,
		Larches = 1,
		Treeline = 1,
		Thicket = 1,
	}
	local storage = game:GetService("ServerStorage")
	local edgeCount = 0
	for _, p in harbor:GetDescendants() do
		local key = p:GetAttribute("AlpineSource")
		if not key then
			continue
		end
		assert(typeof(key) == "string" and remaining[key] and remaining[key] > 0, p:GetFullName())
		remaining[key] -= 1
		local group = assert(p.Parent).Name
		local home = p:GetAttribute("ValleyOrigin")
		local edge = home ~= nil
		assert(p:IsA("MeshPart") and p.Anchored and not p.CanTouch, p:GetFullName())
		assert(p.CanCollide == edge and p.CanQuery == edge, p:GetFullName())
		if edge then
			assert(group == "Woods" and p.Name == "Pine" and typeof(home) == "Vector3", p:GetFullName())
			assert((p.Position - home).Magnitude <= 4.01, "Perimeter pine")
			edgeCount += 1
		end
		local packageName = if group == "Woods"
			then "SCS White Fir"
			elseif group == "Slopes" then "SCS High Valley"
			elseif group == "Village" then "SCS Alpine Joinery"
			else "SCS Railway Arcade"
		local source = path(storage, packageName):FindFirstChild(key, true)
		assert(source and source:IsA("MeshPart") and source.MeshId == p.MeshId, key)
		if group == "Slopes" then
			assert(
				p.TextureID == "rbxassetid://107455003650613" and p.TextureID == source.TextureID and not p.CastShadow,
				key
			)
			assert((p.Size - source.Size / 0.28).Magnitude < 0.01 and p.CFrame.LookVector.Z > 0.999, key)
			continue
		end
		local skin = p:FindFirstChildOfClass("SurfaceAppearance")
		local maps = source:FindFirstChildOfClass("SurfaceAppearance")
		assert(
			skin
				and maps
				and skin.ColorMap ~= ""
				and skin.ColorMap == maps.ColorMap
				and skin.NormalMap ~= ""
				and skin.NormalMap == maps.NormalMap
				and skin.RoughnessMap ~= ""
				and skin.RoughnessMap == maps.RoughnessMap
				and skin.MetalnessMap ~= ""
				and skin.MetalnessMap == maps.MetalnessMap,
			key
		)
		if group ~= "Woods" then
			local mask = if group == "Village" then "rbxassetid://106448291316083" else "rbxassetid://128739576584212"
			assert(skin.EmissiveMaskContent.Uri == mask and skin.EmissiveStrength > 0, "Window lighting " .. key)
		end
	end
	assert(edgeCount == 24, "Perimeter pines")
	for key, n in remaining do
		assert(n == 0, "Missing " .. key)
	end
	local daily = path(harbor, "Square.Lodge.DailySpot")
	assert(
		daily:IsA("Attachment") and (daily.WorldPosition - Vector3.new(-31.65, 10.2, 45.85)).Magnitude < 0.01,
		"Calendar anchor"
	)
	local function trim(part: Instance, key: string, marker: string?)
		assert(part:IsA("MeshPart") and part:GetAttribute(marker or "TrimSource") == key, part:GetFullName())
		assert(part.Anchored and not part.CanCollide and not part.CanQuery and not part.CanTouch, part:GetFullName())
		local skin = part:FindFirstChildOfClass("SurfaceAppearance")
		assert(
			skin
				and skin.ColorMap ~= ""
				and skin.NormalMap ~= ""
				and skin.RoughnessMap ~= ""
				and skin.MetalnessMap ~= "",
			key
		)
	end
	local stone = { Slate = 0, Gneiss = 0, Scree = 0 } :: { [string]: number }
	local rockCount = 0
	for _, p in path(harbor, "Slopes"):GetChildren() do
		if p.Name == "Rock" then
			local key = p:GetAttribute("TrimSource")
			assert(typeof(key) == "string" and stone[key], p:GetFullName())
			trim(p, key)
			stone[key] += 1
			rockCount += 1
		end
	end
	assert(rockCount == 94 and math.min(stone.Slate, stone.Gneiss, stone.Scree) > 0, "Harbor crags")
	local square = path(harbor, "Square.Piazza")
	local lakeside = path(harbor, "Lakeside")
	local saved = path(storage, "_LakesideRollback")
	assert(
		#path(saved, "Poses"):GetChildren() == 26 and #path(saved, "Slopes"):GetChildren() == 46,
		"Check shore backup"
	)
	assert(
		#path(saved, "Square"):GetChildren() == 5 and #path(saved, "Waterfront"):GetChildren() == 1,
		"Check surface backup"
	)
	trim(path(saved, "Square.Piazza"), "Paving")
	local oldIce = path(saved, "Waterfront.Inlet")
	assert(oldIce:IsA("MeshPart") and oldIce.MeshId == "rbxassetid://82952147020143", "Ice backup")
	local function surface(p: Instance, key: string, kit: string, center: Vector3)
		trim(p, key, "LakesideSource")
		local src = path(storage, kit):FindFirstChild(key, true)
		assert(src and src:IsA("MeshPart") and p:IsA("MeshPart") and src.MeshId == p.MeshId, key)
		assert(
			(p.Size - src.Size / 0.28).Magnitude < 0.01
				and (p.Position - center).Magnitude < 0.01
				and p.CFrame.LookVector.Z > 0.999,
			key
		)
		local skin = assert(p:FindFirstChildOfClass("SurfaceAppearance"))
		local maps = assert(src:FindFirstChildOfClass("SurfaceAppearance"))
		local edge = p.Parent == lakeside
		assert(skin.ColorMap == (if edge then "rbxassetid://109364537719148" else maps.ColorMap), key)
		assert(skin.NormalMap == (if edge then "rbxassetid://139382094214409" else maps.NormalMap), key)
		assert(skin.RoughnessMap == maps.RoughnessMap and skin.MetalnessMap == maps.MetalnessMap, key)
	end
	surface(square, "Promenade", "SCS Winter Promenade", Vector3.new(8, 2.925, 10))
	surface(path(harbor, "Waterfront.Inlet"), "Glacier", "SCS Glacier Bay", Vector3.new(-154, -2.8, -130))
	surface(path(lakeside, "Narrows"), "Narrows", "SCS Lakeshore", Vector3.new(-104.544826, 13.490698, -148.732101))
	surface(path(lakeside, "Icefoot"), "Icefoot", "SCS Lakeshore", Vector3.new(-87.5, -1.010132, -8.122199))
	local outcrops = 0
	for _, p in lakeside:GetChildren() do
		if p.Name == "Outcrop" then
			local key = p:GetAttribute("LakesideSource")
			assert(typeof(key) == "string" and stone[key], p.Name)
			trim(p, key, "LakesideSource")
			outcrops += 1
		end
	end
	assert(outcrops == 29 and #lakeside:GetChildren() == 31, "Shore rocks")
	local frost = 0
	for _, p in path(harbor, "Square"):GetChildren() do
		if p.Name == "Frost" then
			assert(p:IsA("BasePart") and p.Size.X == 80 and p.Position.Z == -73, "Old grain overlay")
			frost += 1
		end
	end
	assert(frost == 1, "Lane frost")
	assert(
		square:IsA("MeshPart")
			and (square.Size - Vector3.new(144, 7, 148)).Magnitude < 0.01
			and (square.Position - Vector3.new(8, 2.925, 10)).Magnitude < 0.01
			and square.CFrame.LookVector.Z > 0.999,
		"Check tread alignment"
	)
	local footing = path(harbor, "Slopes.SummitFooting")
	assert(
		footing:IsA("MeshPart")
			and footing.Anchored
			and not footing.CanCollide
			and not footing.CanQuery
			and not footing.CanTouch
			and (footing.Position - Vector3.new(236, 68.32, -148)).Magnitude < 0.01,
		"Upper station"
	)
	local line = active("HarborLine", 1)[1]
	assert(line:IsA("Model") and line.ModelStreamingMode == Enum.ModelStreamingMode.Atomic, "Rail streaming")
	for _, name in { "Train", "Uphill", "Downhill" } do
		local moving = path(line, name)
		assert(moving:IsA("MeshPart") and moving.Anchored and not moving.CanCollide, name)
		assert(typeof(moving:GetAttribute("Mount")) == "CFrame", name)
	end
	local train = path(line, "Train")
	local rail = line:GetAttribute("Rail")
	assert(typeof(rail) == "CFrame" and not train:FindFirstChild("Exhaust"), "Check train rig")
	local function socket(name: string, pos: Vector3)
		local anchor = path(train, name)
		assert(
			anchor:IsA("Attachment") and (rail:PointToObjectSpace(anchor.WorldPosition) - pos).Magnitude < 0.01,
			name
		)
		return anchor
	end
	local glow = path(socket("HeadlightSpill", Vector3.new(55.5, 3.8, 0)), "Reflection")
	assert(glow:IsA("PointLight") and not glow.Enabled and glow.Brightness > 0 and glow.Range > 7, "Headlight spill")
	local function snowEmitter(anchor: Attachment, name: string)
		local dust = path(anchor, name)
		assert(
			dust:IsA("ParticleEmitter")
				and not dust.Enabled
				and not dust.LockedToPart
				and dust.Rate > 0
				and dust.Lifetime.Max < 1.2
				and dust.Acceleration.Y < 0
				and dust.Texture ~= ""
				and dust.EmissionDirection == Enum.NormalId.Front,
			"Check train snow " .. anchor.Name .. "." .. name
		)
		return dust
	end
	for suffix, side in { Left = -1, Right = 1 } do
		local front = socket("Bogie" .. suffix, Vector3.new(46.67, 0.78, side * 3.72))
		local rear = socket("Wake" .. suffix, Vector3.new(-50.4, 0.82, side * 3.84))
		local dust = snowEmitter(front, "Powder")
		local grains = snowEmitter(front, "Grains")
		local wake = snowEmitter(rear, "Powder")
		assert(
			rail:VectorToObjectSpace(front.WorldCFrame.LookVector).Z * side > 0.5
				and rail:VectorToObjectSpace(rear.WorldCFrame.LookVector).Z * side > 0.5
				and grains.Speed.Min > dust.Speed.Max
				and wake.Rate < dust.Rate
				and wake.RotSpeed.Min * side > 0,
			"Check outward spray and rear wake " .. suffix
		)
	end
	for i = 1, 6 do
		assert(typeof(line:GetAttribute("Guide" .. i)) == "Vector3", "Missing lift guide " .. i)
		if i < 6 then
			assert(typeof(line:GetAttribute("Sag" .. i)) == "number", "Missing cable sag " .. i)
		end
	end
	for _, name in { "Pier", "Landing", "Ice", "Rise", "Yard", "Market" } do
		local floor = path(harbor, "Walkable." .. name)
		assert(floor:IsA("BasePart") and floor.CanCollide, name)
	end
	active("SlideStart", 1)
	local layer = path(harbor, "Walkable.HarborCollisions")
	local collisionBackup = path(storage, "_HarborCollisionsRollback")
	assert(
		layer:GetAttribute("Revision") == 2 and collisionBackup:GetAttribute("Added") == #layer:GetChildren(),
		"Harbor collisions"
	)
	assert(collisionBackup:GetAttribute("Count") == #collisionBackup:GetChildren(), "Collision backup")
	for _, p in layer:GetChildren() do
		assert(
			p:IsA("BasePart") and p.Anchored and p.CanCollide and p.CanQuery and not p.CanTouch and p.Transparency == 1,
			p.Name
		)
	end
	local ray = RaycastParams.new()
	ray.RespectCanCollide = true
	local function contact(origin: Vector3, delta: Vector3, expected: string)
		local hit = workspace:Raycast(origin, delta, ray)
		assert(
			hit and hit.Instance.Name == expected,
			("Expected %s at %s, hit %s"):format(
				expected,
				tostring(origin),
				if hit then hit.Instance.Name else "nothing"
			)
		)
		return hit.Position
	end
	local v = Vector3.new
	for _, xz in { { -51, 28 }, { -52, 51 }, { -34, 56.2 }, { 34, 61 }, { 48, 44 }, { 49, 27 } } do
		contact(v(xz[1] - 2, 10, xz[2]), v(4, 0, 0), "FirTrunk")
	end
	local drifts = 0
	for _, p in path(harbor, "Slopes"):GetChildren() do
		if p:IsA("BasePart") and p.Name == "Drift" and p.CanCollide then
			assert(p.Anchored and p.CanQuery and not p.CanTouch, "Snowbank flags")
			drifts += 1
		end
	end
	assert(drifts == 44, "Playable snowbanks")
	-- Check the actual physical surface: a coarse bank hull can bridge the channel.
	for x = -44, -9 do
		for _, z in { 65, 68, 71 } do
			contact(v(x, 24, z), v(0, -22, 0), "Chute")
		end
	end
	contact(v(-41, 24, 60), v(0, -20, 0), "SlideBank")
	contact(v(-34, 24, 77), v(0, -20, 0), "Stairs")
	contact(v(-47, 28, 68), v(0, -10, 0), "Platform")
	contact(v(-14, 12, -79), v(0, -14, 0), "VillageSteps")
	contact(v(-14, 15, -92), v(0, -10, 0), "UpperLanding")
	local bay = CFrame.new(51, 0, -73) * CFrame.Angles(0, math.rad(-19), 0)
	for _, x in { -13, 13 } do
		contact(bay * v(x, 4, 22), bay.LookVector * 10, "GarageDoor")
	end
	assert(
		not workspace:Blockcast(bay * CFrame.new(0, 3.4, 22), v(12, 5.4, 0.5), bay.LookVector * 18, ray),
		"Garage entrance"
	)
	-- Scenery with CanQuery off is invisible to the doorway cast. Check the fitted
	-- slope as well as the separate visible and physical pieces at the right wall.
	local function fitted(parent: Instance, name: string, position: Vector3): BasePart
		for _, p in parent:GetChildren() do
			if p.Name == name and p:IsA("BasePart") and (p.Position - position).Magnitude < 0.02 then
				return p
			end
		end
		error("Check workshop " .. name)
	end
	local slopes = path(harbor, "Slopes")
	local slope = fitted(slopes, "Terrace", v(89.539, 2.4, -91.294))
	assert(
		(slope.Size - v(71.3, 22, 60)).Magnitude < 0.01 and math.abs(slope.Orientation.Y + 153) < 0.01,
		"Workshop hillside"
	)
	local crag = fitted(slopes, "Rock", v(69.715, 3.988, -64.995))
	local hull = fitted(layer, "Outcrop", crag.Position)
	assert(hull.CFrame:FuzzyEq(crag.CFrame) and (hull.Size - crag.Size).Magnitude < 0.01, "Workshop outcrop")
	assert(fitted(slopes, "Drift", bay * v(11.1, -0.142, 18.6)).CanCollide, "Workshop drift")
	fitted(path(harbor, "Square"), "Lamp", bay * v(-10.4, 4.654, 18.4))
	contact(bay * v(-10.4, 10, 18.4), v(0, -10, 0), "Post")
	contact(bay * v(0, 5, 7), v(0, -8, 0), "GarageFloor")
	contact(v(-78, 6, -22), v(0, -8, 0), "Pier")
	contact(v(-47.5, 6, -76), v(0, -8, 0), "Landing")
	contact(v(-82, 5, -53), v(0, -10, 0), "Ice")
	assert(path(harbor, "Square.Lodge.DailySpot.DailyPrompt"):HasTag("DailyPrompt"), "DailyPrompt")
	active("QueueBoard", 5)
	local seen = {}
	-- The current depot and ticket have four seats per truck.
	for _, queue in path(workspace, "Blockout.QueuePads"):GetChildren() do
		local index = path(queue, "Pad"):GetAttribute("QueueIndex")
		assert(
			typeof(index) == "number" and index % 1 == 0 and index >= 1 and index <= 5 and not seen[index],
			queue.Name
		)
		seen[index] = true
		local pad = path(queue, "Pad")
		local fan = CFrame.new(0, 2.47, 49) * CFrame.Angles(0, math.rad((3 - index) * 15), 0)
		assert(pad:IsA("BasePart") and (pad.Position - fan * Vector3.new(0, 0, -72)).Magnitude < 0.02, queue.Name)
		assert(pad.CFrame.LookVector:Dot(fan.LookVector) > 0.999, queue.Name)
		local lamp = path(queue, "Truck.ThawFleet.WorkLamp"):FindFirstChildWhichIsA("Light", true)
		assert(lamp and lamp.Enabled == (index == 3), "Standby light " .. index)
		assert(path(queue, "Truck.Metal.Motor.Ignition"):IsA("AudioPlayer"), "Truck ignition " .. index)
		assert(pad.Transparency == 1 and pad.CanCollide, "Truck floor " .. index)
		local ramp = path(queue, "TruckCollision.Ramp")
		assert(ramp:IsA("BasePart") and ramp.CanCollide, "Ramp " .. index)
		local gear = path(queue, "Truck.Metal")
		trim(gear, "RunningGear")
		local guards = 0
		for _, part in gear:GetChildren() do
			if part.Name == "Kickboard" then
				assert(part:IsA("BasePart") and part.Anchored and not part.CanCollide, part:GetFullName())
				guards += 1
			end
		end
		assert(guards == 2, "Truck lining " .. index)
		assert(not path(queue, "Truck"):FindFirstChild("Depot"), "Overlapping truck parts " .. index)
		local base = pad.CFrame - Vector3.yAxis * pad.Position.Y
		for _, x in { -6.3, 6.3 } do
			local top = contact(base * v(x, 8, 0), v(0, -5, 0), "Rail")
			assert(math.abs(top.Y - 5.9) < 0.02, "Truck side clearance " .. index)
		end
		contact(base * v(0, 7, 0), v(0, -6, 0), "Pad")
		contact(base * v(0, 7, 9), v(0, -8, 0), "Ramp")
		contact(base * v(0, 4, 0), base.LookVector * 6, "Headboard")
		assert(
			gear:IsA("MeshPart")
				and (gear.Position - base * Vector3.new(0, 1.81035, -3.87343)).Magnitude < 0.01
				and gear.CFrame.LookVector:Dot(base.LookVector) < -0.999,
			"Chassis " .. index
		)
		local exhaust = path(gear, "Exhaust")
		assert(
			exhaust:IsA("Attachment")
				and (exhaust.WorldPosition - base * Vector3.new(5.95, 13.4, -14.9)).Magnitude < 0.01,
			"Exhaust " .. index
		)
		local press = path(queue, "Truck.ThawFleet.Presswork")
		trim(path(press, "Rack"), "Hauler")
		trim(path(press, "Body"), if index == 1 or index == 5 then "Spruce" else "Ochre")
		trim(path(press, "Yellow"), "Moldboard")
		local board = path(queue, "Sign.BoardGui.Board")
		assert(board:HasTag("QueueBoard") and board:GetAttribute("QueueIndex") == index, queue.Name)
		assert(not board:FindFirstChild("Strip") and board:FindFirstChild("ServiceLine"), queue.Name)
		assert(text(board, "Main") == Locale.format("en", "Lobby.Board.PickMap"), queue.Name)
		assert(text(board, "QueueStatus") == Locale.format("en", "Lobby.Pad.Create"), queue.Name)
		assert(text(board, "QueueCount") == "0/4", queue.Name)
		assert(text(queue, "Truck.ThawFleet.Presswork.FleetPlate.Fleet.Number") == ("%02d"):format(index), queue.Name)
	end
	for _, face in active("LobbySignFace", 3) do
		local title = path(face, "LobbyPrint.Title")
		assert(
			title:HasTag("Localized") and title:GetAttribute("LocaleKey") == face:GetAttribute("SignText"),
			face.Name
		)
	end
	local records = active("RecordsBoard", 1)[1]
	assert(records:IsA("SurfaceGui") and records.Enabled, "Missing records board")
	for i = 1, 8 do
		local row = path(records, "Print.Row" .. i)
		assert(text(row, "PlayerName") == "" and text(row, "Snow") == "", row.Name)
	end
	local flag = active("DailyMarker", 1)[1]
	assert(
		flag == path(harbor, "Square.CalendarPost.Pennant")
			and flag:IsA("MeshPart")
			and flag.Anchored
			and not flag.CanCollide
			and not daily:FindFirstChild("DailyMarker"),
		"Check the calendar flag and retire the floating gift"
	)
	local box = path(harbor, "Square.CalendarPost.Parcels")
	assert(box:IsA("MeshPart") and box.TextureID == "rbxassetid://99197699825543", "Mail post")
	return "PASS Lobby: summit sky, high valley, arrival camera, 233 firs, 26 groves, 23 lit buildings, train lights and snow, transit, harbor collisions, promenade, ice, 29 shore rocks, 94 crags, five trucks and signs, three directories, eight record rows and gift"
end

local house = path(workspace, "Homestead")
local rollback = path(game:GetService("ServerStorage"), "_HomesteadRollback")
assert(house:GetAttribute("Revision") == 1, "Install House Homestead after AlpineEstate 9")
assert(
	rollback:GetAttribute("Count") == #rollback:GetChildren()
		-- The retired workshop mural and its material are in _WindowsRollback.
		and rollback:GetAttribute("SceneSize") == #house:GetDescendants() + 2,
	"Check House rollback"
)
local required = {
	SnowBasin = 8,
	AcrossTheRoad = 10,
	Woodland = 101,
	GardenFirs = 38,
	FirstThaw = 3,
	CedarHouse = 5,
	Workshop = 4,
	Rink = 5,
	Toboggans = 3,
}
local total = 0
for name, size in required do
	local group = path(house, name)
	assert(#group:GetChildren() == size, "Check Homestead." .. name)
	for _, mesh in group:GetChildren() do
		assert(
			mesh:IsA("MeshPart")
				and mesh.MeshId ~= ""
				and mesh.Anchored
				and not mesh.CanCollide
				and not mesh.CanTouch
				and not mesh.CanQuery,
			"Unsafe decoration " .. mesh:GetFullName()
		)
		local surface = mesh:FindFirstChildOfClass("SurfaceAppearance")
		if name == "SnowBasin" then
			assert(mesh.TextureID == "rbxassetid://132955872207159", mesh.Name)
		else
			assert(
				surface and surface.ColorMap ~= "" and surface.NormalMap ~= "" and surface.RoughnessMap ~= "",
				"Missing material " .. mesh.Name
			)
			if name == "CedarHouse" or name == "AcrossTheRoad" or mesh.Name == "Stove" then
				local id = if name == "CedarHouse"
					then "83764242186719"
					elseif name == "AcrossTheRoad" then "106448291316083"
					else "113146020558395"
				assert(
					surface.EmissiveMaskContent.Uri == "rbxassetid://" .. id and surface.EmissiveStrength > 0,
					"Missing lamp mask " .. mesh.Name
				)
			end
		end
		total += 1
	end
end
local basin = path(house, "SnowBasin")
assert(basin:IsA("Model") and basin.ModelStreamingMode == Enum.ModelStreamingMode.Persistent, "Snow Basin streaming")
local lake = path(workspace, "AlpineEstate.Pond.Lake")
local ice = path(house, "Rink.PondGlass")
assert(
	lake:IsA("MeshPart")
		and lake.Transparency == 1
		and ice:IsA("MeshPart")
		and (ice.Position - lake.Position).Magnitude < 0.05
		and (ice.Size - lake.Size).Magnitude < 0.05,
	"Check pond overlay"
)
assert(
	total == 177
		and not workspace.Blockout:FindFirstChild("Town")
		and not workspace.Blockout:FindFirstChild("Neighborhood"),
	"Duplicate scenery"
)
local trunks = 0
for _, item in path(workspace, "Blockout.Trees"):GetDescendants() do
	if item:IsA("BasePart") then
		assert(
			item.Name == "TrunkCollision" and item.CanCollide and item.Transparency == 1,
			"Check gameplay tree " .. item.Name
		)
		trunks += 1
	end
end
assert(trunks == 3, "Missing gameplay trunks")

for _, prompt in active("PricePrompt", 4) do
	assert(prompt:IsA("ProximityPrompt") and prompt:HasTag("Localized"), prompt.Name)
	local anchor = assert(prompt.Parent)
	local face = if prompt.Name == "UpgradePrompt"
		then path(anchor, "CounterPlaque.Counter_CreamEnamel")
		else path(assert(anchor.Parent), "ShedPricePlaque_ArtPrototype.Plaque_CreamEnamel")
	assert(
		face:IsA("MeshPart") and face.Color == Color3.fromRGB(20, 65, 66),
		"Apply the enamel finish to " .. face:GetFullName()
	)
end
active("ShopPass", 0)
local melter = path(workspace, "SnowYard.Snowmelter")
assert(melter:IsA("Model") and melter.ModelStreamingMode == Enum.ModelStreamingMode.Atomic, "Melter streaming")
local plate = path(melter, "SellZone.IndustrialNameplate.Melter_Enamel.MelterNameplatePrint")
assert(plate:IsA("SurfaceGui") and plate.Enabled and path(plate, "Snowflake"):IsA("ImageLabel"), "Install House signs")
for _, key in { "Title", "Instruction" } do
	assert(path(plate, key):HasTag("Localized") and text(plate, key) ~= "", "Melter " .. key)
end
assert(
	path(game:GetService("ReplicatedStorage"), "SnowGame.Remotes.MelterBatch"):IsA("RemoteEvent"),
	"Sync MelterBatch"
)
assert(
	path(game:GetService("StarterPlayer"), "StarterPlayerScripts.MelterClient"):IsA("LocalScript"),
	"Sync MelterClient"
)
for _, name in { "Melter_Dial", "Melter_Needle", "Melter_Fire", "Melter_Concrete" } do
	local mesh = path(melter, name)
	assert(mesh:IsA("MeshPart") and mesh.Anchored and not mesh.CanCollide, name)
end
path(melter, "HopperVent.HopperSteam")
path(melter, "SteamVent.Steam")
path(melter, "Melter_Fire.FireSpill")
local panel = path(melter, "Melter_Fire")
assert(panel:IsA("MeshPart") and panel.Material == Enum.Material.SmoothPlastic and not panel:FindFirstChild("Firebox"))
local drain = path(melter, "DrainWorks")
local base = path(melter, "Melter_Concrete") :: BasePart
assert(drain:IsA("Model") and drain:GetPivot():FuzzyEq(base.CFrame, 0.001) and drain:GetScale() == 1, "Drain pivot")
assert(not melter:FindFirstChild("Melter_Ice"), "Remove the frozen stream")
for _, name in
	{ "Ice", "Coal", "Cinders", "Foundry", "Fittings", "Handwheel", "Pool", "Water", "Crest", "Drop", "Ripple" }
do
	local mesh = path(drain, name)
	assert(
		mesh:IsA("MeshPart") and mesh.Anchored and not mesh.CanCollide and not mesh.CanTouch and not mesh.CanQuery,
		name
	)
	local hidden = name == "Water" or name == "Crest" or name == "Drop" or name == "Ripple"
	assert((mesh.Transparency == 1) == hidden, "Check idle " .. name)
end
path(game:GetService("ServerStorage"), "_DrainRollback.Melter_Ice")
assert(
	not path(game:GetService("ServerScriptService"), "SnowGame.LateDropModel"):FindFirstChild("Melter_Ice"),
	"Sync the late melter"
)
local car = path(workspace, "Blockout.Props.Car")
assert(car:IsA("Model") and car.ModelStreamingMode == Enum.ModelStreamingMode.Atomic, "Car streaming")
local storage = game:GetService("ServerStorage")
local previous = path(storage, "_SnowlineRollback")
assert(
	house:GetAttribute("SnowlineRevision") == 1
		and previous:GetAttribute("Count") == #previous:GetChildren()
		and previous:GetAttribute("InstalledContacts") == workspace:GetAttribute("YardSnowContacts"),
	"Check Snowline installer"
)
local contacts = game:GetService("HttpService"):JSONDecode(previous:GetAttribute("InstalledContacts"))
local markers, sleds = 0, 0
for _, spot in contacts do
	if spot[5] == 2.52 then
		markers += 1
	elseif spot[5] == 0.69 then
		sleds += 1
	end
end
assert(markers == 8 and sleds == 3, "Check snow cover around lamps and sleds")
local powder = path(game:GetService("MaterialService"), "SCS Wind Powder")
assert(
	powder:IsA("MaterialVariant")
		and powder.BaseMaterial == Enum.Material.Snow
		and powder.StudsPerTile == 22
		and powder.MaterialPattern == Enum.MaterialPattern.Organic
		and powder.ColorMap == "rbxassetid://74871363556302"
		and powder.NormalMap == "rbxassetid://87859393898921"
		and powder.RoughnessMap == "rbxassetid://127124714598229",
	"Check wind powder"
)
local function finishCount(group: Instance, map: string): number
	local count = 0
	for _, s in group:GetDescendants() do
		if s:IsA("SurfaceAppearance") and s.ColorMap == "rbxassetid://" .. map then
			local p = s.Parent
			assert(
				p
					and p:IsA("MeshPart")
					and p.Anchored
					and not p.CanCollide
					and not p.CanTouch
					and not p.CanQuery
					and p.Transparency == 0
					and s.NormalMap ~= ""
					and s.RoughnessMap ~= "",
				"Check " .. s:GetFullName()
			)
			count += 1
		end
	end
	return count
end
local props = path(workspace, "Blockout.Props")
assert(
	finishCount(house, "126805905839785") == 96 and finishCount(props, "126555660528653") == 8,
	"Check boughs and shrubs"
)
local thaw = path(workspace, "SpringThaw")
local snapshot = path(storage, "_ThawRollback")
local surfaceY = workspace:GetAttribute("ThawSurfaceY")
assert(
	thaw:IsA("Model")
		and thaw.ModelStreamingMode == Enum.ModelStreamingMode.Atomic
		and #thaw:GetChildren() == 6
		and #thaw:GetDescendants() == snapshot:GetAttribute("SceneSize")
		and snapshot:GetAttribute("Count") == #snapshot:GetChildren()
		and typeof(surfaceY) == "number"
		and math.abs(surfaceY - 1.017) < 0.00001,
	"SpringThaw ground and rollback"
)
for _, key in { "YardSoil", "SideSoil", "CourtFlags", "WestFlags", "DrainCollars", "Rills" } do
	local p = path(thaw, key)
	local s = p:FindFirstChildOfClass("SurfaceAppearance")
	assert(
		p:IsA("MeshPart")
			and p.Anchored
			and not p.CanQuery
			and not p.CanCollide
			and not p.CanTouch
			and p.Transparency == 0
			and p.MeshId ~= ""
			and s
			and s.ColorMap ~= ""
			and s.NormalMap ~= ""
			and s.RoughnessMap ~= "",
		key
	)
end
for _, key in
	{
		"Homestead.FirstThaw.YardThaw",
		"Homestead.FirstThaw.SideThaw",
		"AlpineEstate.Paving.PathGranite",
		"AlpineEstate.Paving.PathSandstone",
		"AlpineEstate.Paving.PathShale",
	}
do
	local p = path(workspace, key)
	assert(p:IsA("BasePart") and p.Transparency == 1, key)
end
for i = 1, 4 do
	local drain = path(workspace, "SnowYard.Manholes.Manhole" .. i)
	local ring = path(drain, "WetRing")
	assert(
		drain:IsA("Model")
			and drain.PrimaryPart == path(drain, "Lid")
			and ring:IsA("BasePart")
			and ring.Transparency == (if i == 4 then 0 else 1),
		drain.Name
	)
end
local lamplight = path(workspace, "Lamplight")
local archive = path(storage, "_LamplightRollback")
assert(
	#archive:GetChildren() == archive:GetAttribute("Count")
		-- Five Part/GUI/image/sky/gradient stacks became five mesh/material pairs.
		and #lamplight:GetDescendants() + 15 == archive:GetAttribute("Size"),
	"Check Lamplight rollback"
)
local function checkWindows()
	local backup = path(storage, "_WindowsRollback")
	assert(lamplight:GetAttribute("WindowRevision") == 1 and #backup:GetChildren() == 16, "Install the window refit")
	local bay = path(workspace, "ToolShop.Structure.DayWorkshop")
	local glass = path(bay, "Day_Glass")
	assert(
		glass:IsA("MeshPart") and glass.Transparency >= 0.7 and glass.Transparency < 1 and not glass.CastShadow,
		"Check transparent panes"
	)
	assert(not path(house, "Workshop"):FindFirstChild("WorkshopGlass"), "Old workshop mural")
	for _, entry in backup:GetChildren() do
		local original = entry:FindFirstChild(entry.Name)
		assert(
			entry:IsA("ObjectValue")
				and entry.Value
				and original
				and #original:GetDescendants() == entry:GetAttribute("OriginalChildren"),
			entry.Name
		)
		if entry.Name ~= "WorkshopGlass" then
			local ref = path(entry, "Installed")
			local p = path(entry.Value, entry.Name)
			assert(
				ref:IsA("ObjectValue")
					and ref.Value == p
					and p:IsA("MeshPart")
					and p.MeshId == entry:GetAttribute("Mesh"),
				entry.Name
			)
			assert(p.Anchored and not p.CanCollide and not p.CanQuery and not p.CanTouch, "Unsafe window " .. p.Name)
			assert(
				p.CFrame:FuzzyEq(entry:GetAttribute("Frame"), 0.0002)
					and (p.Size - entry:GetAttribute("Size")).Magnitude < 0.0002,
				"Shifted " .. p.Name
			)
		end
	end
	for _, room in { "Porch.Library", "Porch.Curtain", "Porch.Landing", "Porch.Balcony", "Sauna.ReadingLamp" } do
		local panel = path(lamplight, room)
		local skin = panel:FindFirstChildOfClass("SurfaceAppearance")
		assert(
			panel:IsA("MeshPart")
				and not panel:FindFirstChildWhichIsA("SurfaceGui", true)
				and skin
				and skin.ColorMap == "rbxassetid://122924009476628"
				and skin.EmissiveMaskContent.Uri == "rbxassetid://83764242186719",
			room
		)
	end
	local light = path(lamplight, "Sauna.ReadingLamp.PorchLight")
	assert(
		light:IsA("Attachment") and (light.WorldPosition - Vector3.new(-38.55, 6.34, -128.13)).Magnitude < 0.001,
		"Sauna lamp"
	)
end
checkWindows()
local focusedLights = 0
for _, item in lamplight:GetDescendants() do
	if item:IsA("BasePart") then
		assert(
			item.Anchored and not item.CanCollide and not item.CanTouch and not item.CanQuery,
			"Unsafe detail " .. item.Name
		)
	elseif item:IsA("SpotLight") then
		assert(
			item.Enabled and item.Brightness > 0 and not item.Shadows and item.Parent and item.Parent:IsA("Attachment"),
			item.Name
		)
		focusedLights += 1
	end
end
assert(focusedLights == 7, "Missing local lights")
for _, key in { "Driveway", "SideYard", "Backyard" } do
	local face = path(workspace, "Blockout.Fences.Gate_" .. key .. ".GateModel.Snow")
	assert(face:IsA("BasePart") and face.Size.X > 6.5 and face.Size.Y > 2, "Gate plate needs a snow cap: " .. key)
end
local function checkSkate()
	local layer = path(workspace, "Skate")
	assert(
		layer:IsA("Model")
			and layer.ModelStreamingMode == Enum.ModelStreamingMode.Atomic
			and layer:GetAttribute("Revision") == 1
			and layer:GetAttribute("Size") == #layer:GetDescendants(),
		"Check Skate layer"
	)
	local film = active("SkateWash", 1)[1]
	assert(
		film:IsA("MeshPart")
			and film == path(layer, "Wash")
			and ice:IsA("MeshPart")
			and film.MeshId == ice.MeshId
			and (film.Position - ice.Position - Vector3.new(0, 0.011, 0)).Magnitude < 0.001
			and (film.Size - ice.Size).Magnitude < 0.001
			and film.Transparency > 0
			and film.Transparency < 1,
		"Check ice height and shape"
	)
	local counts: { [string]: number } = {}
	for _, v in layer:GetDescendants() do
		if v:IsA("Beam") or v:IsA("BasePart") then
			counts[v.Name] = (counts[v.Name] or 0) + 1
		end
		if v:IsA("BasePart") then
			assert(v.Anchored and not v.CanQuery and not v.CanCollide and not v.CanTouch and not v.CastShadow, v.Name)
			if v.Name == "Tread" then
				assert(
					math.abs(v.Position.Y + v.Size.Y / 2 - 1.109) < 0.001
						and v.MaterialVariant == "SCS Valley Pine"
						and v.Position.X + v.Size.X / 2 < 3
						and v.Position.Z - v.Size.Z / 2 > -101.5,
					"Check tread and puck clearance"
				)
			end
		elseif v:IsA("Beam") then
			assert(
				v.Attachment0
					and v.Attachment1
					and v.Attachment0.Parent == film
					and v.Attachment1.Parent == film
					and not v.FaceCamera
					and v.Enabled,
				"Check surface mark " .. v.Name
			)
		end
	end
	assert(counts.Tread == 9 and counts.Pin == 18 and counts.Wet == 10 and counts.TreadMark == 25, "Check landing")
	assert(
		counts.OutsideEdge == 2 and counts.InsideEdge == 2 and counts.Brake == 13 and counts.Hoarfrost == 17,
		"Check skate cuts"
	)
end
checkSkate()
local function touring(vehicle: Instance, hero: boolean)
	assert(
		vehicle:IsA("Model")
			and vehicle:GetAttribute("AlpineTouring")
			and vehicle.ModelStreamingMode == Enum.ModelStreamingMode.Atomic
			and vehicle.PrimaryPart == path(vehicle, "Collision")
			and finishCount(vehicle, "125663989055763") == (if hero then 10 else 8),
		"Check Alpine Touring"
	)
	for _, k in { "WheelFL", "WheelFR", "WheelRL", "WheelRR" } do
		local wheel = path(vehicle, k)
		local rest = wheel:GetAttribute("Rest")
		assert(
			wheel:IsA("MeshPart")
				and typeof(rest) == "CFrame"
				and (vehicle:GetPivot() * rest):FuzzyEq(wheel.CFrame, 0.001),
			"Check " .. k
		)
	end
	path(vehicle, "Lens")
end
touring(car, true)
local parked = path(workspace, "Blockout.ParkedCars"):GetChildren()
assert(#parked == 3, "Street parking")
for _, vehicle in parked do
	touring(vehicle, false)
end
local lamps = 0
local rail = path(workspace, "AlpineEstate.ArrivalGate")
for _, model in props:GetChildren() do
	if model.Name ~= "GardenLamp" then
		continue
	end
	local bulb = path(model, "Light")
	if bulb:IsA("BasePart") and bulb:GetAttribute("Zone") == "Yard" and bulb:GetAttribute("Order") <= 2 then
		lamps += 1
		for _, p in rail:GetDescendants() do
			if p:IsA("BasePart") and p.Transparency < 1 then
				local q = p.CFrame:PointToObjectSpace(bulb.Position)
				local dx, dz = math.max(0, math.abs(q.X) - p.Size.X / 2), math.max(0, math.abs(q.Z) - p.Size.Z / 2)
				assert(dx * dx + dz * dz > 0.83 ^ 2, "Entry lamp touches " .. p.Name)
			end
		end
	end
end
assert(lamps == 2, "Check entry lights")
-- GateMotion uses the three iron pins as pivots. The snow caps support the moving bird.
local garden = path(workspace, "AlpineEstate.GardenGate")
local function hinge(model: Instance, x: number, z: number)
	assert(model:IsA("Model") and model.ModelStreamingMode == Enum.ModelStreamingMode.Atomic, model.Name)
	for _, part in model:GetChildren() do
		if
			part:IsA("BasePart")
			and part.Name == "iron"
			and (part.Position - Vector3.new(x, 4.42, z)).Magnitude < 0.03
		then
			assert(part.Anchored and not part.CanCollide, "Moving gate hardware")
			return
		end
	end
	error("Check hinge in " .. model.Name)
end
hinge(rail, -7.68, 26.68)
hinge(rail, 7.68, 26.68)
hinge(garden, -51.68, -88.32)
local counter = path(workspace, "Thaw.Supplies.Saddlery")
assert(
	counter:IsA("MeshPart")
		and counter.Anchored
		and counter.Material == Enum.Material.Fabric
		and not counter.CanCollide
		and counter.MeshId == "rbxassetid://114074386988012"
		and counter.TextureID == "rbxassetid://131691541221732",
	"Saddlery"
)
path(workspace, "SnowYard.UpgradeShop.CounterPlaque")
for name, id in
	{
		Erratics = "81575529030534",
		RockCaps = "122210487481863",
		Willow = "111908400642083",
		Rush = "134234655999995",
	}
do
	local plant = path(workspace, "AlpineEstate.Garden." .. name)
	assert(plant:IsA("MeshPart") and plant.MeshId == "rbxassetid://" .. id and plant.CFrame.LookVector.Z > 0.999, name)
end
for _, target in { Vector3.new(-9.3, 5.785, 28.52), Vector3.new(-4.3, 5.785, 3), Vector3.new(4.65, 5.785, -22) } do
	local matches = 0
	for _, model in props:GetChildren() do
		local cap = model:FindFirstChild("Lantern_Snow")
		if
			cap
			and cap:IsA("BasePart")
			and (cap.Position + Vector3.yAxis * (cap.Size.Y / 2) - target).Magnitude < 0.05
		then
			matches += 1
		end
	end
	assert(matches == 1, "Check Bullfinch perch " .. tostring(target))
end
assert(path(workspace, "AlpineEstate.Cordwood.warm"):FindFirstChildOfClass("PointLight"), "Wood shelter lamp")
assert(active("DrivewayGate", 1)[1]:IsDescendantOf(path(workspace, "Blockout.FenceModel")), "Driveway gate")
local tools = path(game:GetService("ServerStorage"), "SnowTools")
assert(not tools:FindFirstChild("SuctionDust", true), "Retired automatic dust on a playable tool")
return "PASS House: 177 Homestead meshes, open workshop, five window lights, Snowline, SpringThaw, Lamplight, Skate, powder, 96 firs, 8 shrubs, 4 cars, 2 entry lamps, 3 perches, gate hinges, rollback, pond, three trunks, four prices, melter, driveway, tools and localized signs"
