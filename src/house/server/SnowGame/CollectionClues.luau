--!strict
-- План без изменения мира и сейва. Подсказка появляется только после успешного размещения.
local finds = require(game:GetService("ReplicatedStorage"):WaitForChild("SnowGame"):WaitForChild("Finds"))
local CollectionClues = {}

export type Slot = {
	id: string,
	available: boolean,
	replaceable: boolean,
	personal: boolean,
}

-- Если остался только гном, серия и гарантия больше не нужны.
function CollectionClues.afterFinish(dry: number, found: boolean, known: { [string]: boolean }): number
	if found or not finds.pickLost(0, known) then
		return 0
	end
	return math.min(finds.ClueAfter, dry + 1)
end

-- Сначала используем существующую вещь. Перемещать чью-то цель или менять уже
-- открытую модель нельзя. Если обе позиции заняты, подменяем одну только для этого игрока.
function CollectionClues.choose(
	dry: number,
	known: { [string]: boolean },
	slots: { Slot },
	roll: number
): (string?, number?, string?)
	if dry < finds.ClueAfter then
		return nil, nil, nil
	end
	local free, personal
	for i, slot in slots do
		if slot.available and not known[slot.id] then
			if not slot.personal then
				return "existing", i, slot.id
			end
			personal = i
		end
		if slot.replaceable then
			free = i
		end
	end
	if personal then
		return "existing", personal, slots[personal].id
	end
	local item = finds.pickLost(roll, known)
	if not item then
		return nil, nil, nil
	end
	-- Если единственная недостающая вещь лежала в уже закрытой зоне, не создаём
	-- второй общий экземпляр и возможность ещё раз заплатить за тот же дубль.
	for _, slot in slots do
		if slot.id == item.Id then
			return "personal", nil, item.Id
		end
	end
	return if free then "replace" else "personal", free, item.Id
end

return CollectionClues
