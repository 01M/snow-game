--!strict
-- FindClient: тост (общая стопка SnowGame.Toasts) и звук, когда игрок что-то нашёл (Remotes.FindEvent от FindServer).
-- Снеговик-гном остаётся на карте для других игроков, поэтому у нашедшего его промпт выключается здесь.
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local snowGame = ReplicatedStorage:WaitForChild("SnowGame")
local findEvent = snowGame:WaitForChild("Remotes"):WaitForChild("FindEvent") :: RemoteEvent
local L = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Locale")).t
local finds = require(snowGame:WaitForChild("Finds"))
local visuals = require(snowGame:WaitForChild("FindVisuals"))
local surface = require(snowGame:WaitForChild("CutSurface"))
local Ui = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Ui"))
local Toasts = require(snowGame:WaitForChild("Toasts"))

-- Участники видят одну физическую находку независимо. После выплаты за повтор она всё ещё нужна
-- тем, у кого нет этого слота. При повторной подгрузке читаем состояние с сервера заново.
local player = Players.LocalPlayer
local watching: { [BasePart]: { RBXScriptConnection } } = {}

local function updateHints(part: BasePart)
	local camera = workspace.CurrentCamera
	local prompt = part:FindFirstChildOfClass("ProximityPrompt")
	if prompt and prompt.Enabled and camera then
		local offset = visuals.promptOffset(part:HasTag("HiddenGnome"), camera.ViewportSize.Y)
		if prompt.UIOffset ~= offset then
			prompt.UIOffset = offset
		end
	end
	local icon = part:FindFirstChildOfClass("BillboardGui")
	if not icon then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	-- Гистерезис на границе радиуса промпта, чтобы рисунок не мигал между шагами.
	icon.Enabled = part.Transparency == 0
		and root ~= nil
		and root:IsA("BasePart")
		and (part.Position - root.Position).Magnitude > (if icon.Enabled then 8.5 else 9.5)
end

local function refresh(part: BasePart)
	local playing = workspace:GetAttribute("MatchState") == "playing"
	local gnome = part:HasTag("HiddenGnome")
	local available: boolean
	if gnome then
		available = playing and not player:GetAttribute("GnomeFound")
	else
		available = visuals.available(part, player.UserId, player:GetAttribute("Collection"), playing)
		-- Серверная модель всегда прозрачна. Пока не пришла личная отметка, предмет скрыт.
		part.Transparency = if available then 0 else 1
	end
	local prompt = part:FindFirstChildOfClass("ProximityPrompt")
	if prompt then
		prompt.Enabled = available
	end
	updateHints(part)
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
		player:GetAttributeChangedSignal("GnomeFound"):Connect(update),
		workspace:GetAttributeChangedSignal("MatchState"):Connect(update),
	}
	update()
end

local function forget(part: Instance)
	if part:IsA("BasePart") and watching[part] then
		for _, connection in watching[part] do
			connection:Disconnect()
		end
		watching[part] = nil
	end
end

for _, tag in { "HiddenGnome", "SharedLostFind" } do
	CollectionService:GetInstanceAddedSignal(tag):Connect(watch)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(forget)
	for _, part in CollectionService:GetTagged(tag) do
		watch(part)
	end
end

-- Частота синхронизации высот. Рисуем только открытый этап с уже загруженным снежным покровом.
local elapsed = 0
RunService.Heartbeat:Connect(function(dt)
	elapsed += dt
	if elapsed < 0.1 then
		return
	end
	elapsed = 0
	for part in watching do
		if part:HasTag("HiddenGnome") then
			visuals.seatGnome(part, surface.height(part.Position))
		end
		updateHints(part)
	end
	for _, part in CollectionService:GetTagged("SnowCrystal") do
		if part:IsA("MeshPart") then
			visuals.expose(part, surface.height(part.Position))
		end
	end
end)

-- Последний срез может сразу открыть и забрать золото. На миг показываем его копию над снегом.
local function liftGold(origin: Vector3)
	local camera = workspace.CurrentCamera
	if not camera or Ui.Motion.reduced() or (camera.CFrame.Position - origin).Magnitude > 45 then
		return
	end
	local start = Vector3.new(origin.X, math.max(surface.height(origin) or origin.Y, origin.Y) + 0.56, origin.Z)
	local token = visuals.make("Gold", start, 0)
	token.CFrame = CFrame.lookAt(start, camera.CFrame.Position) * CFrame.Angles(-math.pi / 2, 0, 0)
	token.CastShadow = false
	token.Parent = workspace
	TweenService:Create(token, TweenInfo.new(0.53, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = (token.CFrame + Vector3.yAxis * 1.65) * CFrame.Angles(0, math.rad(38), 0),
	}):Play()
	TweenService:Create(token, TweenInfo.new(0.22, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, 0.36), {
		Transparency = 1,
	}):Play()
	Debris:AddItem(token, 0.62)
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

findEvent.OnClientEvent:Connect(
	function(kind: string, id: string?, value: number, goldCrystals: number?, origin: Vector3?)
		-- id — вещь коллекции, у ZoneCrystals — имя зоны
		local name = if id and kind ~= "ZoneCrystals" then L("Find.Item." .. id) else nil
		if kind == "Ice" then
			show(L("Find.Ice", { n = value }), "click", "SnowArt")
		elseif kind == "Gold" then
			if origin then
				liftGold(origin)
			end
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
	end
)
