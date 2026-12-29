--!strict
-- SaveSchema: версия схемы сохранения игрока и шаги миграции. Общий для Lobby и House Map.
-- Поле SchemaVersion в сохранении; нет поля — версия 0. steps[n] переводит данные версии n-1 в версию n.
-- Шаги вызываются внутри функции UpdateAsync: она может выполниться несколько раз, поэтому шаг —
-- чистая функция без yield, без DataStore и Instance, меняет только переданную таблицу.
-- Шаг только добавляет значения по умолчанию или меняет форму полей; непонятные ему данные не удаляет.
-- Уже выпущенный шаг не правится: новое изменение схемы — новый шаг и CURRENT + 1.
-- Сохранение новее CURRENT (из более новой версии игры) не перезаписывается никогда: upgrade вернёт "newer".
local SaveSchema = {}

export type Status = "ok" | "newer" | "failed"

SaveSchema.CURRENT = 8

local steps: { [number]: (data: { [string]: any }) -> () } = {
	-- 0 → 1: поля те же, только появляется SchemaVersion
	[1] = function(_data) end,
	-- 1 → 2: Crystals (постоянная валюта) и Daily (ежедневная награда лобби, Shared.Daily).
	-- Daily = { First = номер UTC-дня первого получения или nil, Claimed = { номера личных дней }, Total = всего получений }.
	-- Код намеренно свой, без общего модуля: выпущенный шаг не меняется, даже если санитайзер Daily потом изменится.
	[2] = function(data)
		local function count(v: any): number
			local n = tonumber(v) or 0
			if n ~= n or n == math.huge then
				return 0
			end
			return math.max(0, math.floor(n))
		end
		data.Crystals = count(data.Crystals)
		local old = data.Daily
		local daily: { [string]: any } = { Claimed = {}, Total = 0 }
		if typeof(old) == "table" then
			local first = old.First
			if typeof(first) == "number" and first == first and first == math.floor(first) and first > 0 then
				daily.First = first
			end
			if typeof(old.Claimed) == "table" then
				for _, day in old.Claimed do
					if typeof(day) == "number" and day == math.floor(day) and day >= 1 then
						table.insert(daily.Claimed, day)
					end
				end
				table.sort(daily.Claimed)
			end
			daily.Total = count(old.Total)
		end
		data.Daily = daily
	end,
	-- 2 → 3: Stats — постоянные статы за Crystals ({ [Id] = уровень }, Shared.Crystals). Шаг только создаёт таблицу;
	-- уровни проверяются при чтении и покупке, не здесь.
	[3] = function(data)
		if typeof(data.Stats) ~= "table" then
			data.Stats = {}
		end
	end,
	-- 3 → 4: MatchSaveId is optional until the first match save.
	[4] = function(_data) end,
	-- 4 → 5: карьеру пишет только матч. Существующие счётчики и коллекция остаются на месте.
	[5] = function(data)
		if typeof(data.Career) ~= "table" then
			data.Career = { Cut = 0, Sold = 0, Finishes = 0, Tasks = 0, Day = 0, DayCut = 0, DaySold = 0 }
		end
	end,
	-- 5 → 6: помощь и второй способ выполнить задачу. Старые дневные счётчики остаются на месте.
	[6] = function(data)
		if typeof(data.Career) ~= "table" then
			data.Career = {}
		end
		data.Career.Assisted = data.Career.Assisted or 0
		data.Career.DayAlt = data.Career.DayAlt or 0
	end,
	-- 6 → 7: последние чеки остаются в Purchases. Старшие id переносим в архив по мере новых покупок.
	[7] = function(data)
		if data.PurchaseArchive == nil then
			data.PurchaseArchive = {}
		end
	end,
	-- 7 → 8: новые счётчики заказов и полных выездов без новой обычной вещи.
	[8] = function(data)
		if typeof(data.Career) ~= "table" then
			data.Career = {}
		end
		local career = data.Career
		career.Departure = career.Departure or 0
		career.Route = career.Route or 0
		career.Weather = career.Weather or 0
		career.CollectionDryRuns = career.CollectionDryRuns or 0
	end,
}

-- Версия схемы таблицы сохранения; нет поля или мусор — 0
function SaveSchema.versionOf(data: { [string]: any }): number
	local v = data.SchemaVersion
	if typeof(v) ~= "number" or v ~= v or v < 0 then
		return 0
	end
	return math.floor(v)
end

-- Доводит data до CURRENT на месте. Возвращает статус и исходную версию (и текст ошибки при "failed").
-- При "newer" и "failed" вызывающий не должен записывать data (вернуть nil из UpdateAsync).
function SaveSchema.upgrade(data: { [string]: any }): (Status, number, string?)
	local from = SaveSchema.versionOf(data)
	if from > SaveSchema.CURRENT then
		return "newer", from, nil
	end
	for version = from + 1, SaveSchema.CURRENT do
		local step = steps[version]
		if not step then
			return "failed", from, "нет шага миграции " .. version
		end
		local ok, err = pcall(function(): string?
			step(data)
			return nil
		end)
		if not ok then
			return "failed", from, tostring(err)
		end
		data.SchemaVersion = version
	end
	data.SchemaVersion = SaveSchema.CURRENT
	return "ok", from, nil
end

return SaveSchema
