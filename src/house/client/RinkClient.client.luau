--!strict
-- Сервер даёт единый момент старта. Поздняя подгрузка восстанавливает положение без повтора звука.
local storage = game:GetService("ReplicatedStorage")
local run = game:GetService("RunService")
local tags = game:GetService("CollectionService")
local shared = storage:WaitForChild("Shared")
local Motion = require(shared:WaitForChild("Ui")).Motion
local YardAudio = require(shared:WaitForChild("YardAudio"))
local gameFolder = storage:WaitForChild("SnowGame")
local Rink = require(gameFolder:WaitForChild("Rink"))
local View = require(gameFolder:WaitForChild("RinkView"))
local zone = workspace:WaitForChild("SnowYard"):WaitForChild("Backyard")
local state = zone:WaitForChild("State") :: StringValue
local ice: BasePart? = nil
local puck: Model? = nil
local light: PointLight? = nil
local tickShot: RBXScriptConnection? = nil

local function clear()
	if tickShot then
		tickShot:Disconnect()
		tickShot = nil
	end
	if puck then
		puck:Destroy()
		puck = nil
	end
	if light and light.Parent then
		light.Parent:Destroy()
	end
	light = nil
end

local function flash(lamp: PointLight, level: number)
	if Motion.reduced() then
		return
	end
	lamp.Brightness = level
	Motion.tween(lamp, 0.85, { Brightness = 1.4 })
end

local function refresh()
	local surface = ice
	if not surface then
		return
	end
	local shot = tonumber(zone:GetAttribute("RinkShotAt"))
	local finished = state.Value == "finished"
	if not finished and not shot and zone:GetAttribute("RinkOpen") ~= true then
		clear()
		return
	end
	if not light then
		local spot = Instance.new("Attachment")
		spot.Name = "NetLight"
		spot.Parent = surface
		spot.WorldPosition = Vector3.new(13.5, 6, -115)
		local lamp = Instance.new("PointLight")
		lamp.Color = Color3.fromRGB(255, 193, 112)
		lamp.Range = 16
		lamp.Brightness = 1.4
		lamp.Parent = spot
		light = lamp
	end
	local lamp = light :: PointLight
	if finished then
		flash(lamp, 3.8)
	end
	if finished and not shot then
		if puck then
			puck:Destroy()
			puck = nil
		end
		return
	end
	if not puck then
		puck = View.puck(surface)
	end
	local disc = puck :: Model
	if not shot or tickShot then
		return
	end
	local startTime = shot
	local previous = workspace:GetServerTimeNow() - startTime
	if previous >= Rink.Duration or Motion.reduced() then
		disc:PivotTo(CFrame.new(Rink.Rest))
		if previous <= 0.18 then
			YardAudio.puck(Rink.Net, "net", 0.75)
		end
		return
	end
	local hit, net = false, false
	tickShot = run.Heartbeat:Connect(function()
		local elapsed = workspace:GetServerTimeNow() - startTime
		if elapsed < 0 then
			return
		end
		if not hit then
			hit = true
			if elapsed <= 0.18 then
				YardAudio.puck(Rink.Start, "hit", 1)
			end
		end
		disc:PivotTo(CFrame.new(Rink.position(elapsed)))
		if not net and elapsed >= Rink.Impact then
			net = true
			if elapsed <= Rink.Impact + 0.18 then
				YardAudio.puck(Rink.Net, "net", 0.92)
				flash(lamp, 5)
			end
		end
		if elapsed >= Rink.Duration and tickShot then
			tickShot:Disconnect()
			tickShot = nil
		end
	end)
end

local function attach(part: Instance)
	if part:IsA("BasePart") and part:IsDescendantOf(workspace) then
		clear()
		ice = part
		refresh()
	end
end

tags:GetInstanceRemovedSignal("SkateWash"):Connect(function(part)
	if ice == part then
		clear()
		ice = nil
	end
end)
tags:GetInstanceAddedSignal("SkateWash"):Connect(attach)
for _, part in tags:GetTagged("SkateWash") do
	attach(part)
end
zone:GetAttributeChangedSignal("RinkOpen"):Connect(refresh)
zone:GetAttributeChangedSignal("RinkShotAt"):Connect(refresh)
state.Changed:Connect(refresh)
