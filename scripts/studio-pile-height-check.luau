--!strict
-- House Studio server, solo TestSave. Run while idle, before making any piles.
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsServer() and run:IsRunning() and game.PlaceId == 77433112786408, "House Play only")
assert(workspace:GetAttribute("TestSave") == true and workspace:GetAttribute("MatchState") == "playing", "Use TestSave")
local yard = assert(workspace:FindFirstChild("SnowYard"), "Wait for the yard")
local folder = assert(yard:FindFirstChild("Piles"), "Wait for the piles folder")
local snow = game:GetService("ReplicatedStorage"):WaitForChild("SnowGame")
local config = require(snow:WaitForChild("Config"))
local zones = require(snow:WaitForChild("ZoneConfig"))
local piles = require(game:GetService("ServerScriptService"):WaitForChild("SnowGame"):WaitForChild("PileServer"))

-- No player, work sources or rewards. Nothing yields between the empty checks and removal.
local actor = ({ UserId = -2147483648 } :: any) :: Player
local function all()
	return true
end
local function empty()
	assert(#folder:GetChildren() == 0 and not piles.firstIn(all), "Use an empty yard")
end

local dir = -Vector3.zAxis
local amount = 0.1
local radius = piles.radius(amount)
local owned: BasePart? = nil
local function check(z: number, floor: number, zone: string)
	empty()
	local point = Vector3.new(0, 0, z)
	piles.push(actor, point - dir * (config.PilePushGap + radius), dir, amount)
	local part = folder:FindFirstChild("SnowPile")
	assert(part and part:IsA("BasePart") and part:GetAttribute("PusherId") == actor.UserId, "Missing test pile")
	owned = part
	piles.release(actor)
	assert(not part:GetAttribute("PusherId"), "Pusher retained")
	local center = point + Vector3.yAxis * (floor + radius * 0.15)
	assert((part.Position - center).Magnitude < 0.001, "Pile height or clipping at Z=" .. z)
	local target = piles.firstIn(function(x: number, atZ: number)
		local area = zones.zoneAt(x, atZ)
		return area ~= nil and area.Name == zone
	end)
	local tip = center + Vector3.yAxis * math.max(1.5, radius * 1.1)
	assert(target and (target - tip).Magnitude < 0.001, "Wrong zone or cleanup target at Z=" .. z)
	local taken, sample = piles.take(actor, point - dir * 3, dir, 5, 0.6, amount)
	assert(taken == amount and not part.Parent, "Missed pickup at Z=" .. z)
	assert(sample and (sample - point - Vector3.yAxis * (floor + radius)).Magnitude < 0.001, "Pickup height at Z=" .. z)
	owned = nil
	empty()
end

local players = game:GetService("Players"):GetPlayers()
assert(#players == 1 and players[1].UserId ~= actor.UserId, "Solo only")
assert(zones.groundAt(0, -45) == 2.4 and zones.groundAt(0, -44) == 1.93, "Higher tread wins on shared edges")
assert(zones.groundAt(0, -43) == 1.47 and zones.groundAt(4.01, -43.5) == 1, "Lower tread or yard edge")
assert(zones.groundAt(-20, -47) == 1.4 and zones.groundAt(0, -84) == 2.1, "Shed or rear stoop")
local ok, problem = pcall(function()
	check(-49, 2.4, "Veranda")
	check(-44.5, 1.93, "Veranda")
	check(-43.5, 1.47, "Veranda")
	check(-40, 1, "Yard")

	-- The same pile crosses three edges without gaining volume.
	local function pushTo(z: number, volume: number, floor: number)
		local root = Vector3.new(0, 0, z) - dir * (config.PilePushGap + radius)
		piles.push(actor, root, dir, volume)
		local part = folder:FindFirstChild("SnowPile")
		assert(part and part:IsA("BasePart") and part:GetAttribute("PusherId") == actor.UserId, "Lost moving pile")
		assert((not owned or part == owned) and #folder:GetChildren() == 1, "Movement split a pile")
		owned = part
		local expected = Vector3.new(0, floor + radius * 0.15, z)
		assert((part.Position - expected).Magnitude < 0.001 and part:GetAttribute("Portions") == amount, "Moving pile")
	end
	pushTo(-42.5, amount, 1)
	pushTo(-43.5, 0, 1.47)
	pushTo(-44.5, 0, 1.93)
	pushTo(-45.5, 0, 2.4)
	piles.release(actor)
	local part = assert(owned, "Expected a pile on the porch")
	local from = Vector3.new(0, 0, -42.5)
	assert(piles.take(actor, from, dir, 5, 0.6, amount / 2) == amount / 2, "Partial pickup")
	local small = piles.radius(amount / 2)
	assert(
		part:GetAttribute("Portions") == amount / 2 and math.abs(part.Position.Y - 2.4 - small * 0.15) < 0.001,
		"Remaining height or volume"
	)
	local rest, sample = piles.take(actor, from, dir, 5, 0.6, amount)
	assert(rest == amount / 2 and sample and math.abs(sample.Y - 2.4 - small) < 0.001, "Remainder")
	owned = nil
	empty()
end)
if not ok then
	local part = owned or folder:FindFirstChild("SnowPile")
	if part and part:IsA("BasePart") and part.Parent == folder and #folder:GetChildren() == 1 then
		if part == owned or part:GetAttribute("PusherId") == actor.UserId then
			piles.release(actor)
			piles.take(actor, part.Position, dir, 0, 1, math.huge)
			empty()
		end
	end
	error(problem)
end
return "OK: porch, steps, yard, floor boundaries, cleanup target, movement, partial and full pickup"
