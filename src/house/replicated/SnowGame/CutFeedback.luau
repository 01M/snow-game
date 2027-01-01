--!strict
-- Один пакет BlowParticles, без истории прошлых взмахов или положения игрока.
local config = require(script.Parent:WaitForChild("Config"))
local groundAt = require(script.Parent:WaitForChild("ZoneConfig")).groundAt
local DEEP = config.SnowBaseDepth * 1.25
local CutFeedback = {}

-- Край конуса сглажен. Если инструмент лишь задел высокий сугроб,
-- почти нулевой срез не должен заглушать остальную полосу.
function CutFeedback.contact(depth: number, removed: number, rate: number): number
	return depth * math.min(1, removed * 4 / rate)
end

-- Сервер учитывает срез и кучу до случайной выборки. По самим точкам
-- восстанавливаем местную глубину только у пакета без этого измерения.
function CutFeedback.measure(points: { unknown }, peakDepth: unknown): (number, boolean)
	local depth = if type(peakDepth) == "number" and peakDepth > 0 and peakDepth < math.huge then peakDepth else 0
	local fallback = depth == 0
	local count = 0
	for _, p in points do
		if typeof(p) == "Vector3" then
			count += 1
			if fallback then
				depth = math.max(depth, p.Y - groundAt(p.X, p.Z))
			end
		end
	end
	if count == 0 then
		return 0, false
	end
	-- До четырёх проб за тик. Для звука учитываем и ширину контакта,
	-- для тяжёлого броска важна сама глубина даже у единственной точки.
	return math.min(1, depth / DEEP) * 0.8 + math.min(4, count) * 0.05, depth > DEEP
end

-- Keep the plume broad in fresh snow. A skim across exposed ground should
-- trail off before the auger stops, even when four points are still in reach.
function CutFeedback.discharge(samples: number, pressure: number): (number, number)
	local feed = math.clamp(samples, 0, 4) * math.clamp(pressure, 0, 1)
	return 14 + 10 * feed, 5 + 6 * feed
end

return CutFeedback
