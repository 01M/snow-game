-- PileServer: кучи снега от Движка и люки теплотрассы.
-- Куча — один Part-шар в Workspace.SnowYard.Piles (атрибут Portions — сколько порций в ней, дробно).
-- Снег в куче уже снят с карты высот, поэтому уже засчитан в Score зоны; из кучи его забирают Рука/Лопата
-- (в рюкзак, см. BlowServer.cutSnow) или кучу задвигают на люк: она тает и сразу платит Cash
-- (× Config.ManholePayRatio × множитель магазина Shop.cashMultiplier).
-- Люки — модели в Workspace.SnowYard.Manholes (PrimaryPart Lid, в нём ParticleEmitter Steam).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local snowGame = ReplicatedStorage:WaitForChild("SnowGame")
local config = require(snowGame:WaitForChild("Config"))
local handoff = snowGame:WaitForChild("Remotes"):WaitForChild("PileHandoff") :: RemoteEvent
local PilePath = require(ReplicatedStorage:WaitForChild("SnowGame"):WaitForChild("PilePath"))
local ZoneConfig = require(ReplicatedStorage:WaitForChild("SnowGame"):WaitForChild("ZoneConfig"))
local Shop = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Shop"))
local ZoneWork = require(script.Parent:WaitForChild("ZoneWork"))
local PlayerData = require(script.Parent:WaitForChild("PlayerData"))
local MatchCache = require(script.Parent:WaitForChild("MatchCache"))

local yard = workspace:WaitForChild("SnowYard")
local pileFolder = yard:FindFirstChild("Piles") or Instance.new("Folder")
pileFolder.Name = "Piles"
pileFolder.Parent = yard
local manholeFolder = yard:FindFirstChild("Manholes")

local PileServer = {}
local path = PilePath.watch()

function PileServer.configure(obstacles: { BasePart })
	for _, part in obstacles do
		part:AddTag(PilePath.tag)
	end
	local blockout = workspace:FindFirstChild("Blockout")
	local props = blockout and blockout:FindFirstChild("Props")
	local car = props and props:FindFirstChild("Car")
	local collider = car and car:FindFirstChild("Collision")
	if collider and collider:IsA("BasePart") then
		collider:AddTag(PilePath.tag)
		-- DrivewayExit убирает коллизию после сигнала. Маска остаётся для поля
		-- снега, но пустое парковочное место больше не задерживает кучи.
		collider:GetPropertyChangedSignal("CanCollide"):Connect(function()
			if not collider.CanCollide then
				collider:RemoveTag(PilePath.tag)
				for _, part in obstacles do
					if part.Name == "UnderCar" then
						part:RemoveTag(PilePath.tag)
					end
				end
			end
		end)
	end
	-- Стены дома и мастерской ограничивают кучи. Низкие ступени и пол остаются проходимыми.
	local function walls(folder: Instance?)
		if not folder then
			return
		end
		for _, part in folder:GetChildren() do
			if
				part:IsA("BasePart")
				and part.CanCollide
				and part.Size.Y >= 4
				and part.Position.Y - part.Size.Y * 0.5 <= 1.6
			then
				part:AddTag(PilePath.tag)
			end
		end
	end
	local house = blockout and blockout:FindFirstChild("HouseModel")
	local shed = workspace:FindFirstChild("ToolShop")
	walls(house and house:FindFirstChild("Collision"))
	walls(shed and shed:FindFirstChild("Structure"))
	local fences = blockout and blockout:FindFirstChild("Fences")
	if fences then
		for _, part in fences:GetDescendants() do
			if part:IsA("BasePart") and part.CanCollide then
				part:AddTag(PilePath.tag)
			end
		end
	end
	local function receiver(drop: Instance)
		if drop.Name == "LateSnowDrop" then
			local body = drop:FindFirstChild("ReceiverBody")
			if body then
				body:AddTag(PilePath.tag)
			end
		end
	end
	yard.ChildAdded:Connect(receiver)
	for _, child in yard:GetChildren() do
		receiver(child)
	end
end

type Pile = { part: Part, portions: number, pusher: Player?, sources: ZoneWork.Sources }

local piles: { Pile } = {}
-- Куча, которую игрок сейчас толкает Движком
local attached: { [Player]: Pile } = {}

-- У кучи ровно один водитель. У отпущенной кучи остаётся состав снега, но нет получателя выплаты.
local function attach(player: Player, pile: Pile?)
	local prev = attached[player]
	if prev == pile then
		return
	end
	if prev then
		prev.pusher = nil
		prev.part:SetAttribute("PusherId", nil)
	end
	attached[player] = pile
	if pile then
		pile.pusher = player
		pile.part:SetAttribute("PusherId", player.UserId)
	end
end

function PileServer.radius(portions: number): number
	return math.min(config.PileBaseRadius + config.PileRadiusPerCbrt * portions ^ (1 / 3), config.PileMaxRadius)
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function place(pile: Pile, pos: Vector3)
	local r = PileServer.radius(pile.portions)
	local d = r * 2
	pile.part.Size = Vector3.new(d, d, d)
	-- Шар чуть утоплен в землю (сугроб), но заметно торчит над снегом вокруг
	pile.part.Position = Vector3.new(pos.X, ZoneConfig.groundAt(pos.X, pos.Z) + r * 0.15, pos.Z)
	pile.part:SetAttribute("Portions", pile.portions)
end

local function pilePos(pile: Pile): Vector3
	return flat(pile.part.Position)
end

local function destroyPile(pile: Pile)
	local idx = table.find(piles, pile)
	if idx then
		table.remove(piles, idx)
	end
	if pile.pusher then
		attached[pile.pusher] = nil
		pile.pusher = nil
	end
	pile.part:Destroy()
end

local function newPile(pos: Vector3): Pile
	local part = Instance.new("Part")
	part.Name = "SnowPile"
	part.Shape = Enum.PartType.Ball
	part.Material = Enum.Material.Snow
	part.Color = Color3.fromRGB(214, 228, 246) -- чуть голубее снега, чтобы кучу было видно
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	local pile: Pile = { part = part, portions = 0, pusher = nil, sources = {} }
	place(pile, pos)
	part.Parent = pileFolder
	table.insert(piles, pile)
	return pile
end

-- Люки: { pos (плоская), radius, steam }
local function getManholes()
	local list = {}
	if not manholeFolder then
		return list
	end
	for _, m in manholeFolder:GetChildren() do
		local lid = m:IsA("Model") and m.PrimaryPart
		if lid then
			local area = ZoneConfig.zoneAt(lid.Position.X, lid.Position.Z)
			table.insert(list, {
				zone = area and area.Name,
				pos = flat(lid.Position),
				radius = lid.Size.Y / 2, -- цилиндр лежит: диаметр по Y/Z
				steam = lid:FindFirstChild("Steam"),
			})
		end
	end
	return list
end
local manholes = getManholes()

-- Детали люков (для SnowField:meltDiscs — на тёплом люке снега нет)
function PileServer.manholeParts(): { BasePart }
	local list = {}
	if manholeFolder then
		for _, m in manholeFolder:GetChildren() do
			if m:IsA("Model") and m.PrimaryPart then
				table.insert(list, m.PrimaryPart)
			end
		end
	end
	return list
end

local function addStat(player: Player, name: string, amount: number)
	player:SetAttribute(name, ((player:GetAttribute(name) or 0) :: number) + amount)
end

-- Подтверждение сразу при передаче даже части порции. Серия взмахов даёт один отклик.
local lastCue: { [Player]: number } = {}
local function cue(player: Player, role: "source" | "helper")
	local now = os.clock()
	if now - (lastCue[player] or -math.huge) >= 4 and player.Parent == Players and PlayerData.isLoaded(player) then
		lastCue[player] = now
		handoff:FireClient(player, role)
	end
end

-- Сумма целых порций помощи за матч. Выход, возврат из MatchCache и повторная загрузка
-- профиля не меняют её. Та же порция уже вошла в TeamSnow при срезе поля.
local function creditAssistance(player: Player, amount: number, authors: { [number]: boolean })
	if amount <= 0 then
		return
	end
	local whole = ZoneWork.addAssisted(player, amount)
	if player.Parent ~= Players or not PlayerData.isLoaded(player) then
		return
	end
	if whole > 0 then
		PlayerData.recordCareer(player, "Assisted", whole)
		workspace:SetAttribute("TeamAssisted", (workspace:GetAttribute("TeamAssisted") or 0) + whole)
	end
	cue(player, "helper")
	for id in authors do
		local author = Players:GetPlayerByUserId(id)
		if author then
			cue(author, "source")
		end
	end
end

-- Куча на люке тает: тому, кто её толкал, сразу Cash за порции × ManholePayRatio
local function melt(pile: Pile, manhole)
	local player = pile.pusher
	local portions = pile.portions
	destroyPile(pile)
	if manhole.steam and manhole.steam:IsA("ParticleEmitter") then
		manhole.steam:Emit(math.clamp(math.floor(portions), 8, 40))
	end
	if not player or player.Parent ~= Players or not PlayerData.isLoaded(player) then
		return
	end
	local ls = player:FindFirstChild("leaderstats")
	local cash = ls and ls:FindFirstChild("Cash")
	if not cash then
		return
	end
	local authors = {}
	local assisted = ZoneWork.deliver(pile.sources, player, 1, authors)
	creditAssistance(player, assisted, authors)
	local payment = portions * config.ManholePayRatio * Shop.cashMultiplier(player)
	local pay = MatchCache.takeWhole(player, "ManholeCashCarry", payment)
	cash.Value += pay
	local whole = MatchCache.takeWhole(player, "ManholeSnowCarry", portions)
	-- Итоги матча и задачи журнала: снег собран и «продан»
	addStat(player, "SnowCollected", whole)
	addStat(player, "SnowSold", whole)
	PlayerData.recordCareer(player, "Sold", whole)
	addStat(player, "ManholeCash", pay)
	addStat(player, "MatchCashEarned", pay)
end

local function checkManholes(pile: Pile)
	local pos = pilePos(pile)
	local r = PileServer.radius(pile.portions)
	for _, m in manholes do
		if (pos - m.pos).Magnitude < m.radius + r * 0.5 then
			local folder = m.zone and yard:FindFirstChild(m.zone)
			local state = folder and folder:FindFirstChild("State")
			if state and state.Value ~= "locked" and path.clear(pos, m.pos) then
				melt(pile, m)
				return
			end
		end
	end
end

-- При встрече двух Движков сохраняем обе кучи. Сливаются только отпущенные.
local function mergeInto(pile: Pile)
	local pos = pilePos(pile)
	local r = PileServer.radius(pile.portions)
	for i = #piles, 1, -1 do
		local q = piles[i]
		if
			not q.pusher
			and (pilePos(q) - pos).Magnitude < (r + PileServer.radius(q.portions)) * 0.7
			and path.clear(pos, pilePos(q))
		then
			pile.portions += q.portions
			ZoneWork.merge(pile.sources, q.sources)
			destroyPile(q)
		end
	end
end

-- Движок: куча едет перед игроком, срезанный снег (portions) добавляется в неё.
-- rootPos — корень персонажа, look — горизонтальный unit. Возвращает позицию кучи (для комьев) или nil.
function PileServer.push(
	player: Player,
	rootPos: Vector3,
	look: Vector3,
	portions: number,
	sources: ZoneWork.Sources?
): Vector3?
	local root = path.outside(flat(rootPos))
	local pile = attached[player]
	local function frontFor(p: number): Vector3
		local r = PileServer.radius(p)
		return path.clip(root, root + look * (r + config.PilePushGap), r)
	end

	-- Куча уже далеко (игрок отошёл или отвернулся) — отцепляем
	if
		pile
		and (
			not path.clear(root, pilePos(pile))
			or (pilePos(pile) - frontFor(pile.portions)).Magnitude
				> PileServer.radius(pile.portions) + config.PileGrabDistance
		)
	then
		pile = nil
	end
	if not pile then
		-- Ближайшая куча перед игроком
		local best, bestDist = nil, math.huge
		for _, q in piles do
			if q.pusher then
				continue
			end
			if
				(pilePos(q) - root).Magnitude
				> config.PilePushGap + 2 * config.PileMaxRadius + config.PileGrabDistance
			then
				continue
			end
			local d = (pilePos(q) - frontFor(q.portions)).Magnitude
			if
				d < PileServer.radius(q.portions) + config.PileGrabDistance
				and d < bestDist
				and path.clear(root, pilePos(q))
			then
				best, bestDist = q, d
			end
		end
		pile = best
	end
	if not pile then
		if portions <= 0 then
			attach(player, nil)
			return nil
		end
		pile = newPile(frontFor(portions))
	end
	attach(player, pile)
	pile.portions += portions
	if sources then
		ZoneWork.merge(pile.sources, sources)
	end

	local radius = PileServer.radius(pile.portions)
	local target = path.push(pilePos(pile), root, look, radius + config.PilePushGap, radius)
	place(pile, target)
	mergeInto(pile)
	-- Частичный разбор пропорционален и не меняет состав. Обновляем только при толкании.
	pile.part:SetAttribute("SoleSourceId", ZoneWork.soleSourceId(pile.sources))
	place(pile, pilePos(pile))
	checkManholes(pile)
	return target
end

-- Игрок отпустил Движок
function PileServer.release(player: Player)
	attach(player, nil)
end

-- Рука/Лопата берут из куч в конусе: до maxPortions суммарно. Возвращает (взято, точка для комьев)
function PileServer.take(
	player: Player,
	origin: Vector3,
	look: Vector3,
	reach: number,
	coneCos: number,
	maxPortions: number
): (number, Vector3?)
	if maxPortions <= 0 then
		return 0, nil
	end
	local o = flat(origin)
	local taken, sample = 0, nil
	local assisted = 0
	local authors: { [number]: boolean }? = nil
	for i = #piles, 1, -1 do
		if taken >= maxPortions then
			break
		end
		local pile = piles[i]
		local r = PileServer.radius(pile.portions)
		local off = pilePos(pile) - o
		local dist = off.Magnitude
		local inReach = dist - r <= reach
		local inCone = dist < r + 0.5 or off.Unit:Dot(look) >= coneCos
		-- край большой кучи может быть в конусе, даже когда центр в стороне
		if not inCone and dist > 0 then
			local lateral = math.abs(off.X * look.Z - off.Z * look.X)
			inCone = off:Dot(look) > 0 and lateral < r
		end
		if inReach and inCone and path.clear(o, pilePos(pile)) then
			local original = pile.portions
			local got = math.min(original, maxPortions - taken)
			pile.portions -= got
			taken += got
			local pos = pile.part.Position
			sample = Vector3.new(pos.X, ZoneConfig.groundAt(pos.X, pos.Z) + r, pos.Z)
			-- Полный зачёт только при разборе последней порции. Доли тоже занимают рюкзак.
			authors = authors or {}
			if got == original then
				assisted += ZoneWork.deliver(pile.sources, player, 1, authors)
				destroyPile(pile)
			else
				assisted += ZoneWork.deliver(pile.sources, player, got / original, authors)
				place(pile, pilePos(pile))
			end
		end
	end
	if authors then
		creditAssistance(player, assisted, authors)
	end
	return taken, sample
end

-- Подсказка и условие завершения всегда указывают на одну и ту же оставшуюся кучу.
function PileServer.firstIn(inside: (number, number) -> boolean): Vector3?
	for _, pile in piles do
		local p = pile.part.Position
		if inside(p.X, p.Z) then
			-- Над видимой вершиной PileClient, а не в центре утопленного серверного шара.
			return p + Vector3.yAxis * math.max(1.5, pile.part.Size.Y * 0.55)
		end
	end
	return nil
end

Players.PlayerRemoving:Connect(function(player)
	attach(player, nil)
	lastCue[player] = nil
end)

return PileServer
