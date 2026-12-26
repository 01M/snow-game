--!strict
-- В профиле хранятся только счётчики. Опыт, уровни и нашивки вычисляются из них и уже найденных вещей.
local HttpService = game:GetService("HttpService")
local Daily = require(script.Parent:WaitForChild("Daily"))
local Locale = require(script.Parent:WaitForChild("Locale"))

export type State = {
	Cut: number,
	Sold: number,
	Assisted: number,
	Finishes: number,
	Tasks: number,
	Day: number,
	DayCut: number,
	DaySold: number,
	DayAlt: number,
	Finds: number?,
}
export type Mission = {
	kind: string,
	cut: number,
	sold: number,
	cutGoal: number,
	soldGoal: number,
	altKind: string,
	alt: number,
	altGoal: number,
	done: boolean,
	share: number,
}
export type Badge = { id: string, icon: string, tier: number, value: number, goal: number, share: number }
export type View = {
	level: number,
	xp: number,
	into: number,
	needed: number,
	earned: number,
	today: Mission,
	tomorrow: Mission,
	badges: { Badge },
}
local Career = { TaskXP = 150, FinishXP = 300, FindXP = 50 }
-- Порядок и основные пороги v5 сохраняются: уже закрытая цель не оплачивается второй раз.
local targets = {
	{ kind = "Cut", cut = 150, sold = 0, altKind = "Route", altGoal = 1 },
	{ kind = "Both", cut = 90, sold = 60, altKind = "Assisted", altGoal = 12 },
	{ kind = "Sold", cut = 0, sold = 120, altKind = "Weather", altGoal = 5 },
}
local function count(value: any): number
	local n = tonumber(value) or 0
	return if n > 0 and n < math.huge then math.floor(n) else 0
end

function Career.clean(raw: any): State
	local s = if type(raw) == "table" then raw else {}
	return {
		Cut = count(s.Cut),
		Sold = count(s.Sold),
		Assisted = count(s.Assisted),
		Finishes = count(s.Finishes),
		Tasks = count(s.Tasks),
		Day = count(s.Day),
		DayCut = count(s.DayCut),
		DaySold = count(s.DaySold),
		DayAlt = count(s.DayAlt),
	}
end

local function completed(s: State, goal: typeof(targets[1])): boolean
	return s.DayAlt >= goal.altGoal or (s.DayCut >= goal.cut and s.DaySold >= goal.sold)
end

local function mission(s: State, day: number): Mission
	local goal = targets[day % #targets + 1]
	local cut = if s.Day == day then math.min(s.DayCut, goal.cut) else 0
	local sold = if s.Day == day then math.min(s.DaySold, goal.sold) else 0
	local alt = if s.Day == day then math.min(s.DayAlt, goal.altGoal) else 0
	return {
		kind = goal.kind,
		cut = cut,
		sold = sold,
		cutGoal = goal.cut,
		soldGoal = goal.sold,
		altKind = goal.altKind,
		alt = alt,
		altGoal = goal.altGoal,
		done = s.Day == day and completed(s, goal),
		share = math.max(alt / goal.altGoal, (cut + sold) / (goal.cut + goal.sold)),
	}
end

-- Вызывается сервером при фактической работе. Помощь даёт XP независимо от задачи дня.
-- Повторное чтение атрибутов при перезаходе не является новым действием.
function Career.add(s: State, kind: string, amount: number, now: number): boolean
	local n = count(amount)
	if n == 0 then
		return false
	end
	if kind == "Finishes" then
		s.Finishes += n
		return false
	elseif kind == "Cut" then
		s.Cut += n
	elseif kind == "Sold" then
		s.Sold += n
	elseif kind == "Assisted" then
		s.Assisted += n
	elseif kind ~= "Route" and kind ~= "Weather" then
		return false
	end
	local day = Daily.dayIndex(now)
	if day < s.Day then
		return false
	end
	if day > s.Day then
		s.Day, s.DayCut, s.DaySold, s.DayAlt = day, 0, 0, 0
	end
	local goal = targets[day % #targets + 1]
	if completed(s, goal) then
		return false
	end
	if kind == "Cut" then
		s.DayCut = math.min(goal.cut, s.DayCut + n)
	elseif kind == "Sold" then
		s.DaySold = math.min(goal.sold, s.DaySold + n)
	elseif kind == goal.altKind then
		s.DayAlt = math.min(goal.altGoal, s.DayAlt + n)
	else
		return false
	end
	if completed(s, goal) then
		s.Tasks += 1
		return true
	end
	return false
end

function Career.level(s: State): (number, number)
	local xp = s.Cut
		+ s.Assisted
		+ s.Finishes * Career.FinishXP
		+ s.Tasks * Career.TaskXP
		+ (s.Finds or 0) * Career.FindXP
	return math.floor(math.sqrt(xp / 200)) + 1, xp
end

local function badge(id: string, icon: string, v: number, a: number, b: number, c: number): Badge
	local tier = if v >= c then 3 elseif v >= b then 2 elseif v >= a then 1 else 0
	local goal = if v < a then a elseif v < b then b else c
	return { id = id, icon = icon, tier = tier, value = v, goal = goal, share = math.min(1, v / goal) }
end

function Career.view(s: State, now: number): View
	local level, xp = Career.level(s)
	local base = 200 * (level - 1) ^ 2
	local badges = {
		badge("Cut", "ToolShovel", s.Cut, 100, 2500, 10000),
		badge("Sold", "Melter", s.Sold, 120, 2000, 8000),
		badge("Finishes", "Map", s.Finishes, 1, 5, 20),
		badge("Finds", "Mitten", s.Finds or 0, 1, 5, 9),
		badge("Tasks", "AlarmClock", s.Tasks, 1, 3, 7),
		badge("Level", "Star", level, 3, 8, 15),
	}
	local earned = 0
	for _, item in badges do
		earned += item.tier
	end
	local day = Daily.dayIndex(now)
	return {
		level = level,
		xp = xp,
		into = xp - base,
		needed = 200 * level ^ 2 - base,
		earned = earned,
		today = mission(s, day),
		tomorrow = mission(s, day + 1),
		badges = badges,
	}
end

-- Один согласованный снимок. Коллекция остаётся единственным источником списка находок.
function Career.publish(player: Player, s: State)
	player:SetAttribute("Career", HttpService:JSONEncode(s))
end
function Career.read(player: Player): State?
	local raw = player:GetAttribute("Career")
	if type(raw) ~= "string" then
		return nil
	end
	local s = Career.clean(HttpService:JSONDecode(raw))
	local items = player:GetAttribute("Collection")
	local seen: { [string]: boolean } = {}
	local found = 0
	if type(items) == "string" then
		for _, id in string.split(items, ",") do
			if not seen[id] and Locale.has("Find.Item." .. id) then
				found += 1
				seen[id] = true
			end
		end
	end
	s.Finds = found
	return s
end

function Career.watch(player: Player, callback: () -> ())
	for _, key in { "Career", "Collection" } do
		player:GetAttributeChangedSignal(key):Connect(callback)
	end
end

return Career
