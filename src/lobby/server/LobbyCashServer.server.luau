-- Показ буста, Crystals, ежедневной награды и статов в лобби: только читаем сохранение (без блокировки сессии).
-- Cash в лобби не показываем и не читаем: он живёт только внутри матча (поле Cash в сохранении больше не обновляется).
-- Пишут в сохранение в лобби только ShopServer (покупки за Robux), DailyServer (Crystals и Daily) и StatServer (Stats).
-- Атрибуты Stat_<Id> — уровни постоянных статов (Shared.Crystals).
-- Атрибуты Crystals, DailyFirst (0 — ещё не получал), DailyClaimed ("1,2,4"); DailyDay и DailyReady считает DailyServer.
-- Хранилище и ключ общие с ServerScriptService.SnowGame.PlayerData в House Map (Shared.SaveStore).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local SaveStore = require(script.Parent:WaitForChild("Shared"):WaitForChild("SaveStore"))
local Daily = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Daily"))
local Crystals = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Crystals"))
local Career = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Career"))
local Locale = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Locale"))

local ATTEMPTS = 3
local RETRY_WAIT = 3

local store = SaveStore.store

-- В лобби нет модуля Finds из House Map. Из сохранения берём только известные названия вещей.
local function collectionIds(raw: any): string
	local ids: { string } = {}
	if typeof(raw) == "table" then
		for _, id in raw do
			if typeof(id) == "string" and Locale.has("Find.Item." .. id) and not table.find(ids, id) then
				table.insert(ids, id)
			end
		end
	end
	return table.concat(ids, ",")
end

local function loadCash(player)
	SaveStore.prepare(player)
	for attempt = 1, ATTEMPTS do
		local ok, result = pcall(function()
			return store:GetAsync(SaveStore.key(player))
		end)
		if ok then
			local data = typeof(result) == "table" and result or {}
			-- Пока GetAsync ждал, ShopServer мог подтвердить более новый буст.
			player:SetAttribute(
				"BoostUntil",
				math.max(tonumber(player:GetAttribute("BoostUntil")) or 0, tonumber(data.BoostUntil) or 0)
			)
			local daily = Daily.sanitize(data.Daily)
			player:SetAttribute("Crystals", Daily.count(data.Crystals))
			player:SetAttribute("DailyFirst", daily.First or 0)
			player:SetAttribute("DailyClaimed", Daily.encodeClaimed(daily.Claimed))
			player:SetAttribute("Collection", collectionIds(data.Collection))
			Career.publish(player, Career.clean(data.Career))
			local stats = Crystals.cleanStats(data.Stats)
			for _, stat in Crystals.Stats do
				player:SetAttribute("Stat_" .. stat.Id, stats[stat.Id] or 0)
			end
			return
		end
		if RunService:IsStudio() and string.find(tostring(result), "403") then
			warn("[LobbyCashServer] в Studio выключен доступ к API Services, баланс 0")
			player:SetAttribute("Crystals", 0)
			Career.publish(player, Career.clean(nil))
			return
		end
		warn(
			string.format(
				"[LobbyCashServer] чтение %s не удалось (попытка %d): %s",
				player.Name,
				attempt,
				tostring(result)
			)
		)
		if not player.Parent then
			return
		end
		task.wait(RETRY_WAIT)
	end
end

Players.PlayerAdded:Connect(loadCash)
for _, p in ipairs(Players:GetPlayers()) do
	task.spawn(loadCash, p)
end
