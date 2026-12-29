--!strict
-- RewardLightsClient: фонари отмечают готовые участки дорожек. При закрытии зоны зажигаем оставшиеся огни.
-- Деталь с тегом RewardLight: атрибуты Zone (имя зоны из ZoneConfig), Order (порядок в волне), OnColor (цвет горящей).
-- Без OnColor деталь только несёт Light: он включается вместе с волной. В самом месте все огни стоят погашенными.
-- Состояние — State зоны от сервера (BlowServer), поэтому зашедший в середине матча сразу видит огни очищенных зон.
-- Тег, а не обход папок: Workspace подгружается по частям (StreamingEnabled), деталь может появиться и после очистки.
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local zoneConfig = require(ReplicatedStorage:WaitForChild("SnowGame"):WaitForChild("ZoneConfig"))
local Routes = require(ReplicatedStorage:WaitForChild("SnowGame"):WaitForChild("Routes"))
local Ui = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Ui"))
local Motion = Ui.Motion
local yard = workspace:WaitForChild("SnowYard")

local TAG = "RewardLight"
local CHASE_TIME = 1 -- за сколько секунд волна проходит все огни зоны
local OFF_COLOR = Color3.fromRGB(40, 42, 52)
local OFF_MIX = 0.7 -- погашенная лампочка: цвет ближе к серому, но ещё видно какой
local SPARKLES = 3

local alreadyOn: { [Instance]: boolean } = {}
local progress: { [string]: number } = {}
local rinkLit = false

-- Перед домом каждый фонарь относится к участку дорожки на его высоте по Z.
-- У выезда RequiredRouteMask задаёт нужные участки независимо от положения фонаря.
local function earned(part: Instance): boolean
	if not part:IsA("BasePart") then
		return false
	end
	local zone = part:GetAttribute("Zone")
	local n = if type(zone) == "string" then progress[zone] or 0 else 0
	if zone == "Yard" then
		local bit = 2 ^ (Routes.section(Routes.byZone.Yard, math.round(part.Position.Z)) - 1)
		return bit32.band(n, bit) ~= 0
	elseif zone == "Driveway" then
		local required = part:GetAttribute("RequiredRouteMask")
		return type(required) == "number" and required > 0 and bit32.band(n, required) == required
	elseif zone == "Backyard" then
		local order = part:GetAttribute("Order")
		-- Три огня за сеткой. Остальная гирлянда ждёт волны на финише.
		local behindNet = part.Name == "Filament" and part.Position.X > 18 and math.abs(part.Position.Z + 115) <= 3.8
		return (rinkLit and behindNet) or (type(order) == "number" and order <= n)
	end
	return false
end

local function setLit(part: Instance, lit: boolean)
	alreadyOn[part] = lit
	local onColor = part:GetAttribute("OnColor")
	if part:IsA("BasePart") and typeof(onColor) == "Color3" then
		part.Material = lit and Enum.Material.Neon or Enum.Material.SmoothPlastic
		part.Color = lit and onColor or onColor:Lerp(OFF_COLOR, OFF_MIX)
	end
	for _, child in part:GetChildren() do
		if child:IsA("Light") then
			child.Enabled = lit
		end
	end
end

local function sparkle(part: Instance)
	if not part:IsA("BasePart") or part:GetAttribute("OnColor") == nil or Motion.reduced() then
		return
	end
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false
	emitter.Lifetime = NumberRange.new(0.4, 0.8)
	emitter.Speed = NumberRange.new(2, 4)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Size = NumberSequence.new(0.25, 0)
	emitter.Color = ColorSequence.new(part.Color)
	emitter.LightEmission = 1
	emitter.Parent = part
	emitter:Emit(SPARKLES)
	Debris:AddItem(emitter, 1.5)
end

local function isFinished(zoneName: unknown): boolean
	local zone = if type(zoneName) == "string" then yard:FindFirstChild(zoneName) else nil
	local state = zone and zone:FindFirstChild("State") :: StringValue?
	return state ~= nil and state.Value == "finished"
end

local function lightOrder(part: Instance): number
	local order = part:GetAttribute("Order")
	return if type(order) == "number" then order else 0
end

-- Волна по огням зоны
local function chase(zoneName: string)
	local parts: { Instance } = {}
	for _, part in CollectionService:GetTagged(TAG) do
		if part:GetAttribute("Zone") == zoneName and not alreadyOn[part] then
			table.insert(parts, part)
		end
	end
	table.sort(parts, function(a: Instance, b: Instance)
		return lightOrder(a) < lightOrder(b)
	end)
	Ui.Sound.play("zone")
	for i, part in parts do
		task.delay(if Motion.reduced() then 0 else (i - 1) / #parts * CHASE_TIME, function()
			if part.Parent and not alreadyOn[part] then
				setLit(part, true)
				sparkle(part)
			end
		end)
	end
end

local function restore(part: Instance)
	setLit(part, isFinished(part:GetAttribute("Zone")) or earned(part))
end

CollectionService:GetInstanceAddedSignal(TAG):Connect(restore)
CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(part)
	alreadyOn[part] = nil
end)
for _, part in CollectionService:GetTagged(TAG) do
	restore(part)
end

local function updateProgress(zone: string, value: number)
	local previous = progress[zone]
	if value == previous then
		return
	end
	progress[zone] = value
	for _, part in CollectionService:GetTagged(TAG) do
		if part:GetAttribute("Zone") ~= zone or isFinished(zone) then
			continue
		end
		local lit = earned(part)
		if lit ~= alreadyOn[part] then
			setLit(part, lit)
			if lit and previous ~= nil then
				sparkle(part)
			end
		end
	end
end

for _, zc in zoneConfig.Zones do
	local zone = yard:WaitForChild(zc.Name)
	local state = zone:WaitForChild("State") :: StringValue
	state.Changed:Connect(function(value: string)
		if value == "finished" then
			chase(zc.Name)
		end
	end)
	if zc.Name == "Yard" or zc.Name == "Driveway" then
		local function refresh()
			updateProgress(zc.Name, tonumber(zone:GetAttribute("RouteMask")) or 0)
		end
		zone:GetAttributeChangedSignal("RouteMask"):Connect(refresh)
		refresh()
	elseif zc.Name == "Backyard" then
		local score = zone:WaitForChild("Score") :: IntValue
		local total = zone:WaitForChild("Total") :: IntValue
		local function refresh()
			-- По фонарю на 20, 40, 60 и 80 процентах. Гирлянда ждёт закрытия всей зоны.
			updateProgress(zc.Name, math.min(4, math.floor(score.Value * 5 / math.max(1, total.Value))))
		end
		local function netLights()
			if rinkLit or not (zone:GetAttribute("RinkOpen") or zone:GetAttribute("RinkShotAt")) then
				return
			end
			rinkLit = true
			for _, part in CollectionService:GetTagged(TAG) do
				if part:GetAttribute("Zone") == "Backyard" and not alreadyOn[part] and earned(part) then
					setLit(part, true)
				end
			end
		end
		zone:GetAttributeChangedSignal("RinkOpen"):Connect(netLights)
		netLights()
		score.Changed:Connect(refresh)
		total.Changed:Connect(refresh)
		refresh()
	end
	-- Зона могла очиститься, пока ждали её State
	if state.Value == "finished" then
		for _, part in CollectionService:GetTagged(TAG) do
			if part:GetAttribute("Zone") == zc.Name then
				setLit(part, true)
			end
		end
	end
end

local startFinale = require(ReplicatedStorage.SnowGame:WaitForChild("BackyardLights"))
startFinale()
