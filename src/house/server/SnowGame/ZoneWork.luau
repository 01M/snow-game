--!strict
-- Вклад в пределах одного матча. Карта высот и личный рекорд учитывают только исходный срез.
local ZoneWork = {}

type Zone = {
	config: { Stage: number },
	portions: number,
	work: { [number]: number },
	onContribution: (Player, Zone) -> (),
}
-- Состав кучи по зоне и автору. В куче хранятся числа, а не ссылки на игроков.
export type Sources = { [Zone]: { [number]: number } }

function ZoneWork.record(zone: Zone, player: Player, amount: number)
	local id = player.UserId
	local previous = zone.work[id] or 0
	local total = previous + amount
	zone.work[id] = total
	if previous < 1 and total >= 1 then
		zone.onContribution(player, zone)
	end
end

function ZoneWork.addSource(sources: Sources, zone: Zone, userId: number, amount: number)
	local byUser = sources[zone]
	if not byUser then
		byUser = {}
		sources[zone] = byUser
	end
	byUser[userId] = (byUser[userId] or 0) + amount
end

function ZoneWork.merge(target: Sources, other: Sources)
	for zone, byUser in other do
		for id, amount in byUser do
			ZoneWork.addSource(target, zone, id, amount)
		end
	end
end

-- После отпускания кучи авторы остаются прежними. Ноль обозначает смесь, nil — нет данных.
function ZoneWork.soleSourceId(sources: Sources): number?
	local source: number? = nil
	for _, byUser in sources do
		for id, amount in byUser do
			if amount > 0 then
				if source ~= nil and source ~= id then
					return 0
				end
				source = id
			end
		end
	end
	return source
end

-- При частичном разборе содержимое убывает пропорционально. Автор уже получил зачёт за срез.
function ZoneWork.deliver(sources: Sources, player: Player, fraction: number, authors: { [number]: boolean }?): number
	local total = 0
	fraction = math.clamp(fraction, 0, 1)
	for zone, byUser in sources do
		local assisted = 0
		for id, amount in byUser do
			local taken = amount * fraction
			byUser[id] = amount - taken
			if id ~= player.UserId and taken > 0 then
				assisted += taken
				if authors then
					authors[id] = true
				end
			end
		end
		if assisted > 0 then
			total += assisted
			ZoneWork.record(zone, player, assisted)
		end
	end
	return total
end

-- Остаток общий для всех зон и люков. В карьеру передаём только новые целые порции.
function ZoneWork.addAssisted(player: Player, amount: number): number
	if amount <= 0 then
		return 0
	end
	local portions = ((player:GetAttribute("AssistCarry") or 0) :: number) + amount
	local whole = math.floor(portions + 1e-6)
	player:SetAttribute("AssistCarry", portions - whole)
	if whole > 0 then
		player:SetAttribute("MatchAssisted", ((player:GetAttribute("MatchAssisted") or 0) :: number) + whole)
	end
	return whole
end

-- Выплачиваем за этап при закрытии последней его зоны. На старте сарай, веранда и двор
-- образуют один этап. Достаточно самому закрыть малую зону с учётом допуска на крошки.
function ZoneWork.rewards(
	zones: { Zone },
	stage: number,
	id: number,
	minimum: number,
	crumbs: number
): (number, boolean)
	local count, stageWork, total = 0, 0, 0
	local completedSmall = false
	for _, zone in zones do
		local work = zone.work[id] or 0
		total += work
		if zone.config.Stage == stage then
			count += 1
			stageWork += work
			if zone.portions < minimum and work > 0 and work + crumbs + 1e-6 >= zone.portions then
				completedSmall = true
			end
		end
	end
	local earned = stageWork + 1e-6 >= minimum or completedSmall
	return if earned then count else 0, total + 1e-6 >= minimum
end

return ZoneWork
