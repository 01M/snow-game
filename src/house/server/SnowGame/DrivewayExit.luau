--!strict
-- Только окружение текущего матча. Граница для игроков и маска UnderCar не двигаются.
local DrivePath = require(game:GetService("ReplicatedStorage"):WaitForChild("SnowGame"):WaitForChild("DrivePath"))
local DrivewayExit = {}

local function shift(model: Model, dx: number)
	model:PivotTo(model:GetPivot() + Vector3.new(dx, 0, 0))
end

-- Декор собран из повторяющихся моделей без уникальных имён. Выбираем только соседей выезда.
local function clearStreet(block: Instance): Model?
	local gate: Model? = nil
	for _, part in block:GetDescendants() do
		if not part:IsA("BasePart") then
			continue
		end
		local model = part.Parent
		if not model or not model:IsA("Model") then
			continue
		end
		local x, z = part.Position.X, part.Position.Z
		if model.Name == "Picket" and part.Name == "Trim" and math.abs(z - 31.5) < 0.5 then
			if math.abs(x - 42.5) < 1 then
				gate = model
			elseif math.abs(x - 35.4) < 1 then
				shift(model, -1.55)
			elseif math.abs(x - 49.4) < 1 then
				shift(model, 1.55)
			end
		elseif
			model.Name == "StreetLamp"
			and part.Name == "Iron"
			and math.abs(x - 45) < 0.5
			and math.abs(z - 33) < 0.5
		then
			shift(model, 9)
		elseif model.Name == "Bush" and part.Name == "Collision" then
			if math.abs(x - 36.5) < 0.5 and math.abs(z - 4) < 0.5 then
				shift(model, -2.55)
			end
			if math.abs(x - 47.8) < 0.5 and math.abs(z - 22) < 0.5 then
				shift(model, 2.55)
			end
		elseif part.Name == "Snow" and z > 31 and z < 48 then
			if model.Name == "RoadBank" and math.abs(x - 48.6) < 1 then
				-- Широкий вал на внешней стороне поворота перекрывал всю полосу.
				part.Transparency = 1
			elseif model.Name == "RoadBank" and math.abs(x - 28.2) < 1 then
				shift(model, -4)
			elseif model.Name == "SideBank" and math.abs(x - 34.6) < 1 then
				shift(model, -5)
			elseif model.Name == "Snowbank" and math.abs(x - 42.7) < 1 then
				shift(model, 18)
			end
		end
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
	vehicle.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local gate = clearStreet(block)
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
