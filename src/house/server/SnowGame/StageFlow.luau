--!strict
-- Сервер проверяет повтор и дорожку к крыльцу отдельно. Здесь только порядок этапов.
type Zone = { config: { Name: string, Stage: number }, state: string }
local StageFlow = {}

function StageFlow.early(zones: { Zone }): boolean
	local firstActive, drivewayLocked = false, false
	for _, zone in zones do
		if zone.config.Stage == 1 and zone.state == "active" then
			firstActive = true
		elseif zone.config.Name == "Driveway" and zone.state == "locked" then
			drivewayLocked = true
		end
	end
	return firstActive and drivewayLocked
end

-- Один вызов после каждого перехода active → finished. Платим за последний участок
-- своего этапа, а следующие ворота ждут завершения всех уже открытых этапов.
function StageFlow.after(zones: { Zone }, finishedZone: Zone): (boolean, number?, boolean)
	local nextStage: number? = nil
	local pending = false
	for _, zone in zones do
		local stage = zone.config.Stage
		if stage == finishedZone.config.Stage and zone.state ~= "finished" then
			return false, nil, false
		end
		if zone.state == "active" then
			pending = true
		elseif zone.state == "locked" and (nextStage == nil or stage < nextStage) then
			nextStage = stage
		end
	end
	if pending then
		return true, nil, false
	end
	return true, nextStage, nextStage == nil
end

return StageFlow
