--!strict
-- House server. Reconstruct the client grid from real SnowField messages, without touching live fields.
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsServer(), "Run in a House Studio server")
local source = game:GetService("ReplicatedStorage"):WaitForChild("SnowGame")
local config = require(source:WaitForChild("Config"))
local zones = require(source:WaitForChild("ZoneConfig"))
local Field = require(game:GetService("ServerScriptService"):WaitForChild("SnowGame"):WaitForChild("SnowField"))
local bytes = 0
local oldBytes = 0
local quant = config.SnowHeightQuant

local function verify(field, grid: buffer, expect: string?)
	local before = field:serializeFull()
	local kind, data = field:collectUpdate()
	assert(kind == expect, "Unexpected packet " .. tostring(kind))
	local n = buffer.len(grid)
	local dirty = 0
	local snapshot = field:serializeFull()
	for i = 0, n - 1 do
		assert(buffer.readu8(before, i) == buffer.readu8(grid, i), "Changed previous snapshot")
		if buffer.readu8(grid, i) ~= buffer.readu8(snapshot, i) then
			dirty += 1
		end
	end
	if kind == "full" then
		assert(buffer.len(data) == n, "Full size")
		buffer.copy(grid, 0, data)
	elseif kind == "delta" then
		for off = 0, buffer.len(data) - 3, 3 do
			buffer.writeu8(grid, buffer.readu16(data, off), buffer.readu8(data, off + 2))
		end
	else
		assert(data == nil, "No empty buffers")
	end
	local length = if data then buffer.len(data) else 0
	assert(length == math.min(n, dirty * 3), "Expected smaller encoding")
	bytes += length
	oldBytes += dirty * 3
	for i, h in field.h do
		local expected = math.clamp(math.floor(h / quant + 0.5), 0, 255)
		assert(buffer.readu8(snapshot, i - 1) == expected and buffer.readu8(grid, i - 1) == expected, "Height mismatch")
	end
	assert(field:collectUpdate() == nil, "Duplicate packet")
end

for _, area in zones.Fields do
	local field = Field.new(area, config)
	field:fill(120)
	local grid = field:serializeFull()
	local n = buffer.len(grid)
	verify(field, grid, nil)
	field:setAll(table.create(n, 0.5))
	verify(field, grid, "full")
	field:remove(1, quant * 0.2, 1)
	verify(field, grid, nil)
	field:remove(1, quant, 1)
	field:remove(n, 1, 1)
	verify(field, grid, "delta")
	field:clear()
	verify(field, grid, "full")
end

-- Last possible u16 index and the exact break-even point at three bytes per record.
for _, n in { 9, 65536 } do
	local field = setmetatable({ h = table.create(n, 0), config = config, dirty = {}, sent = buffer.create(n) }, Field)
	local grid = field:serializeFull()
	field.h[n] = 100
	field.dirty[n] = true
	verify(field, grid, "delta")
	if n == 9 then
		for i = 1, 3 do
			field.h[i] = 1
			field.dirty[i] = true
		end
		verify(field, grid, "full")
	end
end
return ("OK %d fields, %d vs %d payload bytes before compression"):format(#zones.Fields, bytes, oldBytes)
