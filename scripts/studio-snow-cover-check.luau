--!strict
-- House client. Stand still before the first zone finishes. Requires the forced flat fallback.
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsClient(), "Use a House Studio client")
assert(workspace:GetAttribute("TestSave") and workspace:GetAttribute("DebugSnowBlocks"), "Force fallback before Play")
local source = game:GetService("ReplicatedStorage"):WaitForChild("SnowGame")
local config = require(source:WaitForChild("Config"))
local fields = require(source:WaitForChild("ZoneConfig")).Fields
local sync = source:WaitForChild("Remotes"):WaitForChild("SnowSync") :: RemoteEvent
local cover = workspace:WaitForChild("LocalSnow", 5)
assert(cover, "Missing local cover")
local grids: { [number]: buffer } = {}
local requests = 0
local connection = sync.OnClientEvent:Connect(function(kind, index, data)
	if kind == "full" then
		grids[index] = data
	elseif grids[index] then
		for off = 0, buffer.len(data) - 3, 3 do
			buffer.writeu8(grids[index], buffer.readu16(data, off), buffer.readu8(data, off + 2))
		end
	end
end)
repeat
	requests += 1
	sync:FireServer("full")
	task.wait(2.2)
until #grids == #fields or requests >= 3
connection:Disconnect()
assert(#grids == #fields, "Missing field snapshots")
local pieces, points = 0, 0
local res = config.SnowGridRes
for index, field in fields do
	local data = grids[index]
	local folder = assert(cover:FindFirstChild("Snow_" .. field.Name .. "_Cover"), "Missing field " .. field.Name)
	local nx, nz = math.round(field.SizeX / res) + 1, math.round(field.SizeZ / res) + 1
	local x0, z0 = field.Center.X - field.SizeX / 2, field.Center.Z - field.SizeZ / 2
	local hit = {}
	for _, part in folder:GetChildren() do
		assert(
			part:IsA("BasePart") and not part.CanCollide and not part.CanQuery and not part.CanTouch,
			"Interactive cover"
		)
		pieces += 1
		local minX = math.ceil((part.Position.X - part.Size.X / 2 - x0) / res - 0.001)
		local maxX = math.floor((part.Position.X + part.Size.X / 2 - x0) / res + 0.001)
		local iz = math.round((part.Position.Z - z0) / res)
		assert(minX >= 0 and maxX < nx and iz >= 0 and iz < nz, "Outside the field")
		for ix = minX, maxX do
			local offset = ix * nz + iz
			assert(not hit[offset], "Overlapping strips")
			hit[offset] = part.Size.Y
		end
	end
	for offset = 0, buffer.len(data) - 1 do
		-- The low frost around the melter remains visible without collectible snow.
		assert(
			((hit[offset] or 0) > 0.1) == (buffer.readu8(data, offset) > 0),
			field.Name .. " disagreement at " .. offset
		)
		points += 1
	end
end
return ("OK %d grid points, %d strips"):format(points, pieces)
