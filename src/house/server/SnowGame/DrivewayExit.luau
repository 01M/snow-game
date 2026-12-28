--!strict
-- Только окружение текущего матча. Граница для игроков и маска UnderCar не двигаются.
local CollectionService = game:GetService("CollectionService")
local DrivePath = require(game:GetService("ReplicatedStorage"):WaitForChild("SnowGame"):WaitForChild("DrivePath"))
local DrivewayExit = {}

-- Секция остаётся обычным Picket для редактора ограды. В игре её определяет тег.
local function streetGate(block: Instance): Model?
	local gate: Model? = nil
	for _, model in CollectionService:GetTagged("DrivewayGate") do
		if model:IsA("Model") and model:IsDescendantOf(block) then
			if gate then
				warn("[DrivewayExit] В Blockout несколько створок DrivewayGate")
				return nil
			end
			gate = model
		end
	end
	if not gate then
		warn("[DrivewayExit] В Blockout нет створки DrivewayGate")
	end
	return gate
end

function DrivewayExit.prepare(): (Instance) -> ()
	local block = workspace:FindFirstChild("Blockout")
	local props = block and block:FindFirstChild("Props")
	local car = props and props:FindFirstChild("Car")
	if not block or not car or not car:IsA("Model") then
		warn("[DrivewayExit] В сцене нет Blockout.Props.Car")
		return function() end
	end
	local vehicle: Model = car
	local gate = streetGate(block)
	local started = false
	return function(folder: Instance)
		if started then
			return
		end
		started = true
		local start = workspace:GetServerTimeNow() + DrivePath.warning
		folder:SetAttribute("DepartureAt", start)
		-- Водитель отъезжает после сигнала. Машина не толкает игрока и не перекрывает старое место.
		task.delay(DrivePath.warning, function()
			local collider = vehicle:FindFirstChild("Collision")
			if collider and collider:IsA("BasePart") then
				collider.CanCollide = false
				collider.CanTouch = false
				collider.CanQuery = false
			end
		end)
		if gate then
			local panel: Model = gate
			local parked = panel:GetPivot()
			task.spawn(function()
				for i = 1, 26 do
					local k = 0.5 - 0.5 * math.cos(math.pi * i / 26)
					panel:PivotTo(parked + Vector3.new(-9.1 * k, 0, math.min(1, 6 * k)))
					task.wait(0.045)
				end
			end)
		end
		task.delay(DrivePath.warning + DrivePath.duration, function()
			vehicle:Destroy()
		end)
	end
end
return DrivewayExit
