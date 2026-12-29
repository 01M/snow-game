--!strict
-- Шаблоны в FindModels.rbxmx. Геометрия центрирована, перед импортированного меша смотрит в -Z.
local models = script.Parent:WaitForChild("FindModels")
local FindVisuals = {}

-- Камни дорожек и лёд AlpineEstate исключены из Raycast. Берём высоту по осям
-- из blender/estate/surface.py, не кладём мелкие вещи в высокий бортик катка.
function FindVisuals.floor(zone: string, ground: number, x: number, z: number): number?
	if zone == "Backyard" then
		local skate = workspace:FindFirstChild("Skate")
		local r = ((x + 4) / 20.55) ^ 2 + ((z + 115) / 11.25) ^ 2
		if r < 0.72 then
			return ground + (if skate then 0.128 else 0.117)
		elseif r < 1.69 then
			return nil
		end
		-- У настила и ящика с шайбами исключаем снежные валики, середина свободна.
		if skate and z >= -101.5 and z <= -95 and x >= -4.5 and x <= 4.5 then
			if x < -2.5 or x > 1.5 then
				return nil
			end
			return ground + 0.109
		end
		if x >= -45 and x <= 15 and math.abs(z + 91.45 + 2.6 * math.sin((x + 44) / 16)) <= 1 then
			return ground + 0.095
		end
	elseif zone == "Yard" then
		local t = (-4 - x) / 15
		local branch = t >= 0 and t <= 1 and math.abs(z + 22 + 18 * t - 1.6 * math.sin(t * math.pi)) <= 1
		if branch or (z >= -42 and z <= 31 and math.abs(x - 2.4 * math.sin((30 - z) * math.pi / 36)) <= 1.84) then
			return ground + 0.095
		end
	elseif zone == "SideYard" and z <= 27 and math.abs(x + 46 - 2.6 * math.sin((z + 24) / 10.75)) <= 1.18 then
		return ground + 0.095
	end
	return ground
end

function FindVisuals.make(id: string, ground: Vector3, yaw: number): MeshPart
	local template = models:FindFirstChild(id)
	assert(template and template:IsA("MeshPart"), "Missing find mesh: " .. id)
	local part = template:Clone()
	part.CFrame = CFrame.new(ground + Vector3.yAxis * (part.Size.Y * 0.5)) * CFrame.Angles(0, math.pi + yaw, 0)
	return part
end

-- Решение касается только картинки и подсказок. Сервер проверяет право на подбор повторно.
function FindVisuals.available(part: BasePart, userId: number, collection: any, playing: boolean): boolean
	local id = part:GetAttribute("LostItem")
	return playing
		and part:GetAttribute("Eligible_" .. userId) == true
		and typeof(collection) == "string"
		and typeof(id) == "string"
		and not (part:GetAttribute("DuplicatePaid") and table.find(string.split(collection, ","), id))
end

-- В стандартном BillboardGui положительный Y поднимает подсказку. На низком экране
-- оставляем место под HUD, у высокого снеговика освобождаем цилиндр.
function FindVisuals.promptOffset(gnome: boolean, viewportHeight: number): Vector2
	local height = math.clamp(viewportHeight, 0, 840)
	return Vector2.new(0, math.round(44 + height * (if gnome then 0.155 else 0.075)))
end

-- В глубоком сугробе прячем нижний ком, оставляя лицо снаружи.
-- Позиция на сервере и проверка дистанции остаются привязанными к тайнику.
function FindVisuals.seatGnome(part: BasePart, surface: number?)
	local ground = part:GetAttribute("FindFloor")
	if typeof(ground) ~= "number" then
		return
	end
	local y = math.max(ground, (surface or ground) - part.Size.Y * 0.36) + part.Size.Y / 2
	if math.abs(part.Position.Y - y) > 0.025 then
		part.Position = Vector3.new(part.Position.X, y, part.Position.Z)
	end
end

-- У видимой поверхности есть собственная толщина и следы. Держим корень льда в земле,
-- чтобы при срезе не оставался летать осколок. Снежинку приоткрываем под наклоном.
function FindVisuals.expose(part: MeshPart, surface: number?)
	local ground = part:GetAttribute("FindFloor")
	if not surface or typeof(ground) ~= "number" then
		part.Transparency = 1
		return
	end
	local x, z = part.Position.X, part.Position.Z
	if part.Name == "Ice" then
		local height = math.max(0.75, surface - ground + 0.49)
		if part.Transparency == 1 or math.abs(part.Size.Y - height) > 0.025 then
			part.Size = Vector3.new(part.Size.X, height, part.Size.Z)
			part.Position = Vector3.new(x, ground + height * 0.5, z)
		end
	else
		local y = math.max(ground + 0.51, surface + 0.08)
		if part.Transparency == 1 or math.abs(part.Position.Y - y) > 0.025 then
			part.CFrame = CFrame.new(x, y, z) * CFrame.Angles(math.rad(37), 0, math.rad(12))
		end
	end
	if part.Transparency ~= 0 then
		part.Transparency = 0
	end
end

return FindVisuals
