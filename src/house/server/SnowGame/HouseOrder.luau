--!strict
-- Режим выбирается один раз при первом прибытии. Билет определяет задачу, награды считает сервер по работе.
local Players = game:GetService("Players")
local store = require(game:GetService("ServerScriptService"):WaitForChild("Shared"):WaitForChild("SaveStore"))
local replay = require(script.Parent:WaitForChild("CrewReplay"))
local HouseOrder = {}
local chosen: string? = nil

function HouseOrder.read(join: any, now: number): string
	local data = join.TeleportData
	if
		typeof(data) == "table"
		and data.map == "House"
		and data.order == "Departure"
		and (replay.fromLobby(join, now) or replay.read(join))
	then
		return "Departure"
	end
	return "Full"
end

function HouseOrder.current(): string
	if chosen then
		return chosen
	end
	local first = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
	-- Пока ожидали первого игрока, другой вызывающий скрипт мог уже принять билет.
	if chosen then
		return chosen
	end
	local order = HouseOrder.read(first:GetJoinData(), os.time())
	if store.TEST_SAVE and workspace:GetAttribute("TestSaveDeparture") == true then
		order = "Departure"
	end
	chosen = order
	workspace:SetAttribute("HouseOrder", order)
	if order == "Departure" then
		workspace:SetAttribute("OrderStep", "Path")
		workspace:SetAttribute("BlizzardOfferClosed", true)
	end
	return order
end

function HouseOrder.step(path: boolean, porch: boolean, tracks: boolean): string
	if not path then
		return "Path"
	elseif not porch then
		return "Porch"
	elseif not tracks then
		return "Tracks"
	end
	return "Sent"
end

return HouseOrder
