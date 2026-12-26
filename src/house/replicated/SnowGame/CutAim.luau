--!strict
-- Серверный срез и временные направляющие на снегу используют одну геометрию.
local config = require(script.Parent:WaitForChild("Config"))

return function(
	root: CFrame,
	aim: Vector3?,
	range: number,
	tool: { MinDistance: number?, NozzleOffset: number? }
): (Vector3?, number, Vector3, number)
	local origin = root.Position
	local look = Vector3.new(root.LookVector.X, 0, root.LookVector.Z)
	local minDist = tool.MinDistance or config.BlowMinDistance
	if look.Magnitude < 0.05 then
		return nil, 0, origin, minDist
	end
	look = look.Unit
	local reach = range
	if aim then
		-- Взгляд не дальше 90° от корпуса задаёт направление. Взгляд вниз сокращает дальность.
		local flat = Vector3.new(aim.X, 0, aim.Z)
		local length = flat.Magnitude
		if length > 0.05 and flat:Dot(look) >= 0 then
			look = flat / length
		end
		if aim.Y < -0.02 then
			local eyeY = origin.Y + config.BlowEyeHeight
			local snowTopY = config.GroundTopY + config.SnowBaseDepth
			local groundDist = (eyeY - snowTopY) / -aim.Y * length
			reach = math.clamp(groundDist + 1, math.min(minDist + 1, range), range)
		end
	end
	return look, reach, origin + look * (tool.NozzleOffset or config.BlowNozzleOffset), minDist
end
