--!strict
-- MatchCache: прогресс матча в памяти сервера по UserId (Cash, инструменты, апгрейды, рюкзак, итоги матча).
-- Cash и покупки за Cash живут один матч и в сохранение не пишутся (B1); если игрок вышел и зашёл обратно
-- на тот же сервер, прогресс матча возвращается. Очищается в конце матча (MatchState = "finished") и при закрытии.
-- Снимок переносит LeaderstatsServer. Доли порций учитываются там же, где целые счётчики.
local MatchCache = {}

-- Атрибуты игрока, которые относятся к этому матчу и переживают перезаход
MatchCache.ATTRIBUTES = {
	"BackpackUpgradeLevel",
	"SnowCollected",
	"SnowSold",
	"OnboardingStat", -- начало активного шага теряется только при смене матча
	"OnboardingStatBase",
	"MatchCashEarned",
	"ManholeCash",
	"UpgradesBought",
	"TaskCash",
	"FindCash",
	"IapCash",
	"MatchCrystals",
	"CareerStartXP", -- опыт в начале именно этого матча
	"SnowCut", -- срезанные порции за матч (BlowServer): итоги и таблица рекордов
	"CutCarry", -- срезанный снег без повторного сбора из куч
	"BackpackCarry", -- уже занятый объём сверх целых порций в рюкзаке
	"ManholeSnowCarry", -- порции для счётчиков сбора и продажи через люки
	"ManholeCashCarry", -- Cash после применения тарифа и множителя в момент сдачи
	"MatchAssisted", -- порции чужих куч, разобранные за матч
	"AssistCarry", -- остаток помощи после частичного разбора
	"WeatherCarry", -- доля порции для задания дня на погодных участках
	"CrystalCarry", -- дробный остаток Crystal Sense (PlayerData.addCrystals)
}

-- Четыре независимых счётчика. Остаток округления зачёта и выплат компенсируется
-- на следующем срезе. Свободный объём рюкзака не должен превышать вместимость.
type Carry = "CutCarry" | "BackpackCarry" | "ManholeSnowCarry" | "ManholeCashCarry"
function MatchCache.takeWhole(player: Player, key: Carry, amount: number): number
	local total = ((player:GetAttribute(key) or 0) :: number) + amount
	local whole = math.max(0, math.floor(total + 1e-6))
	local rest = total - whole
	player:SetAttribute(key, if key == "BackpackCarry" then math.max(0, rest) else rest)
	return whole
end

export type State = {
	Cash: number,
	Backpack: number?, -- порции снега, включая ледышки сверх вместимости. Без поля рюкзак пуст.
	OwnedTools: { string },
	ToolUpgrades: { [string]: any },
	Attributes: { [string]: any },
}

local states: { [number]: State } = {}
local closed = false

function MatchCache.store(userId: number, state: State)
	if not closed then
		states[userId] = state
	end
end

-- Забрать сохранённое состояние (после этого его в кэше нет); nil — заходит впервые
function MatchCache.take(userId: number): State?
	local state = states[userId]
	states[userId] = nil
	return state
end

-- Конец матча или закрытие сервера: больше ничего не храним
function MatchCache.clear()
	closed = true
	table.clear(states)
end

return MatchCache
