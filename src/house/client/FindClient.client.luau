--!strict
-- FindClient: тост (общая стопка SnowGame.Toasts) и звук, когда игрок что-то нашёл (Remotes.FindEvent от FindServer).
-- Снеговик-гном остаётся на карте для других игроков, поэтому у нашедшего его промпт выключается здесь.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local snowGame = ReplicatedStorage:WaitForChild("SnowGame")
local findEvent = snowGame:WaitForChild("Remotes"):WaitForChild("FindEvent") :: RemoteEvent
local L = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Locale")).t
local finds = require(snowGame:WaitForChild("Finds"))
local Toasts = require(snowGame:WaitForChild("Toasts"))

-- Участники видят одну физическую находку независимо. После выплаты за повтор она всё ещё нужна
-- тем, у кого нет этого слота. При повторной подгрузке читаем состояние с сервера заново.
local player = Players.LocalPlayer
local eligibility = "Eligible_" .. player.UserId
local watching: { [BasePart]: { RBXScriptConnection } } = {}
local function refresh(part: BasePart)
	local collection = player:GetAttribute("Collection")
	local item = part:GetAttribute("LostItem")
	local available = workspace:GetAttribute("MatchState") == "playing"
		and part:GetAttribute(eligibility) == true
		and typeof(collection) == "string"
		and typeof(item) == "string"
		and not (part:GetAttribute("DuplicatePaid") and table.find(string.split(collection, ","), item))
	part.LocalTransparencyModifier = if available then 0 else 1
	local prompt = part:FindFirstChildOfClass("ProximityPrompt")
	local icon = part:FindFirstChildOfClass("BillboardGui")
	if prompt then
		prompt.Enabled = available
	end
	if icon then
		icon.Enabled = available
	end
end

local function watch(part: Instance)
	if not part:IsA("BasePart") or watching[part] then
		return
	end
	local function update()
		refresh(part)
	end
	watching[part] = {
		part.AttributeChanged:Connect(update),
		part.ChildAdded:Connect(update),
		player:GetAttributeChangedSignal("Collection"):Connect(update),
		workspace:GetAttributeChangedSignal("MatchState"):Connect(update),
	}
	update()
end

CollectionService:GetInstanceAddedSignal("SharedLostFind"):Connect(watch)
CollectionService:GetInstanceRemovedSignal("SharedLostFind"):Connect(function(part)
	if part:IsA("BasePart") and watching[part] then
		for _, connection in watching[part] do
			connection:Disconnect()
		end
		watching[part] = nil
	end
end)
for _, part in CollectionService:GetTagged("SharedLostFind") do
	watch(part)
end

-- Let the queue sound the notice when it is visible. Zone and match
-- payouts are already scored by the light chase and the results panel.
local function show(text: string, cue: string, icon: string)
	Toasts.get().show(text, "reward", icon, true, cue)
end

local function iconOf(id: string?): string
	for _, item in finds.Items do
		if item.Id == id then
			return item.Icon
		end
	end
	return "Question"
end

findEvent.OnClientEvent:Connect(function(kind: string, id: string?, value: number, goldCrystals: number?)
	-- id — вещь коллекции, у ZoneCrystals — имя зоны
	local name = if id and kind ~= "ZoneCrystals" then L("Find.Item." .. id) else nil
	if kind == "Ice" then
		show(L("Find.Ice", { n = value }), "click", "SnowArt")
	elseif kind == "Gold" then
		local key = if goldCrystals and goldCrystals > 0 then "Find.GoldWithCrystals" else "Find.Gold"
		show(L(key, { cash = value, n = goldCrystals }), "reward", "CashArt")
	elseif kind == "New" then
		show(L("Find.New", { name = name, n = value }), "reward", iconOf(id))
	elseif kind == "Duplicate" then
		show(L("Find.Duplicate", { name = name, cash = value }), "purchase", iconOf(id))
	elseif kind == "SetDone" then
		show(L("Find.SetDone", { n = value }), "zone", "GemArt")
	elseif kind == "ZoneCrystals" then
		show(L("Find.ZoneCrystals", { zone = L("Zone." .. tostring(id)), n = value }), "silent", "GemArt")
	elseif kind == "MatchCrystals" then
		-- приходит вместе с наградой за последнюю зону: встаёт в очередь после неё
		show(L("Find.MatchCrystals", { n = value }), "silent", "GemArt")
	end
	if id == "Gnome" then
		local folder = workspace:WaitForChild("SnowYard"):FindFirstChild("Finds")
		local gnome = folder and folder:FindFirstChild("Gnome")
		local prompt = gnome and gnome:FindFirstChild("PickPrompt") :: ProximityPrompt?
		if prompt then
			prompt.Enabled = false
		end
	end
end)
