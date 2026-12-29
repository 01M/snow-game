--!strict
-- Координаты ледовой площадки Homestead.Rink и створа AlpineEstate.Goal.
local Rink = {
	Start = Vector3.new(-16, 1.30, -115),
	Line = 12.57,
	Net = Vector3.new(14.13, 1.30, -115.62),
	Rest = Vector3.new(13.26, 1.30, -115.98),
	Impact = 0.88,
	Duration = 1.42,
}

-- Без физической репликации. До сетки почти прямая, затем короткий отскок с трением.
function Rink.position(seconds: number): Vector3
	if seconds < Rink.Impact then
		local t = math.max(0, seconds) / Rink.Impact
		return Rink.Start:Lerp(Rink.Net, t * (1.14 - 0.14 * t))
	end
	local u = math.min(1, (seconds - Rink.Impact) / (Rink.Duration - Rink.Impact))
	return Rink.Net:Lerp(Rink.Rest, 1 - (1 - u) ^ 2)
end

return Rink
