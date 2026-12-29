--!strict
-- Read-only horizontal separation of the moving car and authored roadside props.
assert(game:GetService("RunService"):IsEdit() and game.PlaceId == 77433112786408, "House Edit only")
local block = workspace.Blockout
local path = require(game:GetService("ReplicatedStorage").SnowGame.DrivePath:Clone())
local car = block.Props.Car
assert(car:GetAttribute("AlpineTouring"), "Install Snowline first")
local bumper = car.Lens.Size * 0.5 + Vector3.new(0.01, 0, 0.01) -- includes the lens offset
local road = {}
local function obstacle(label: string, frame: CFrame, size: Vector3)
	table.insert(road, { label = label, frame = frame, r = size * 0.5 })
end
for _, v in block.ParkedCars:GetChildren() do
	assert(v:IsA("Model"))
	local f, s = v:GetBoundingBox()
	obstacle("parking", f, s)
end
for _, group in { block.Snowbanks, block.FenceModel, block.StreetLamps } do
	for _, p in group:GetDescendants() do
		if not p:IsA("BasePart") or p.Transparency >= 1 then
			continue
		end
		if group == block.StreetLamps and p.Name ~= "Iron" then
			continue
		end
		if group == block.FenceModel and p.Name ~= "Trim" and p.Name ~= "EndPost" then
			continue
		end
		local open = p.Parent and p.Parent:HasTag("DrivewayGate")
		local pos = p.CFrame + (if open then Vector3.new(-9.1, 0, 1) else Vector3.zero)
		if pos.X > 25 and pos.Z > -45 then
			obstacle(group.Name, pos, p.Size)
		end
	end
end
local function extent(f: CFrame, r: Vector3, a: Vector3): number
	return math.abs(a:Dot(f.XVector)) * r.X + math.abs(a:Dot(f.YVector)) * r.Y + math.abs(a:Dot(f.ZVector)) * r.Z
end
local minimum: { [string]: number } = {}
local near: { [string]: string } = {}
local samples = math.ceil(path.duration * 120)
for i = 0, samples do
	local f = path.pose(i / 120)
	for _, b in road do
		local d = b.frame.Position - f.Position
		local gap = -math.huge
		for _, axis in { f.XVector, f.ZVector, b.frame.XVector, b.frame.ZVector } do
			local flat = axis * Vector3.new(1, 0, 1)
			if flat.Magnitude < 0.001 then
				continue
			end
			local a = flat.Unit
			gap = math.max(gap, math.abs(a:Dot(d)) - extent(b.frame, b.r, a) - extent(f, bumper, a))
		end
		if gap < (minimum[b.label] or math.huge) then
			minimum[b.label] = gap
			near[b.label] = string.format("%.3f at %.2f s beside %s", gap, i / 120, tostring(b.frame.Position))
		end
	end
end
for _, group in { "parking", "FenceModel", "StreetLamps", "Snowbanks" } do
	assert(minimum[group] and minimum[group] > 0.12, group .. " clearance: " .. tostring(near[group]))
end
return { pass = true, samples = samples + 1, closest = near }
