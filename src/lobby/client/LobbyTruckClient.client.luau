--!strict
-- Грузовики очереди оживают по состоянию площадки (QueueFeed). Только показ, сами площадки на месте.
-- В ожидании горит рабочая лампа №03. Настройка — маячки мягко дышат. Отсчёт — маячки чаще, из трубы дымок,
-- за RUMBLE_TIME секунд до отправки плавно заводится двигатель: кабина подрагивает, дыма больше.
-- Модель: Blockout.QueuePads.QueueN.Truck (детали Beacon, в Metal вложение Exhaust с ParticleEmitter).
-- Трясутся только кабина и кузов (SHAKING): настил Pad, трап и колёса стоят, иначе они мерцают друг о друга.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local QueueFeed = require(ReplicatedStorage:WaitForChild("Lobby"):WaitForChild("QueueFeed"))
local PadsFolder = workspace:WaitForChild("Blockout"):WaitForChild("QueuePads")

local BEACON_DIM = Color3.fromRGB(150, 74, 20)
local BEACON_BRIGHT = Color3.fromRGB(235, 120, 20)
local BEACON_OFF = Color3.fromRGB(120, 72, 30)
local LIGHT_BRIGHTNESS = 2
local PULSE_PERIOD = { setup = 1.8, starting = 0.8, teleporting = 0.5 } :: { [string]: number }
local RUMBLE_TIME = 4 -- сек до отправки, когда заводится двигатель
local RUMBLE_SIZE = 0.05 -- studs
local SMOKE_IDLE, SMOKE_FULL = 3, 18 -- частиц в секунду
local FADE_SPEED = 3 -- как быстро значения догоняют цель

local SHAKING = {
	Body = true,
	Yellow = true,
	TailLight = true,
	Glass = true,
	Light = true,
	Beacon = true,
	Rack = true,
} :: { [string]: boolean }

type Truck = {
	model: Model,
	shaking: { [BasePart]: CFrame },
	beacon: BasePart?,
	smoke: ParticleEmitter?,
	lights: { Light },
	engine: AudioPlayer?,
	started: AudioPlayer?,
	standby: boolean,
	pulse: number,
	rumble: number,
}
type Pad = { phase: string, departAt: number }

local pads: { [number]: Pad } = {}
local trucks: { [number]: Truck } = {}
local dirty = false

-- Pad и отдельные меши могут догрузиться после сообщения об отправке.
-- Пересобираем состав активных машин один раз за кадр, сохраняя исходные
-- позиции уже трясущихся деталей. Не трогаем трап, колёса и коллизии.
local function syncTrucks()
	dirty = false
	for index, truck in trucks do
		if not truck.model:IsDescendantOf(PadsFolder) then
			trucks[index] = nil
		end
	end
	for _, folder in PadsFolder:GetChildren() do
		local pad = folder:FindFirstChild("Pad")
		local index = pad and pad:GetAttribute("QueueIndex")
		if typeof(index) ~= "number" or not pads[index] or trucks[index] then
			continue
		end
		local model = folder:FindFirstChild("Truck")
		if model and model:IsA("Model") then
			trucks[index] = { model = model, shaking = {}, pulse = 0, rumble = 0, lights = {}, standby = false }
		end
	end
	for _, truck in trucks do
		local base = truck.shaking
		truck.shaking = {}
		truck.beacon = nil
		truck.smoke = nil
		truck.engine = nil
		table.clear(truck.lights)
		for _, part in truck.model:GetDescendants() do
			if part:IsA("BasePart") and SHAKING[part.Name] and part.Transparency < 1 and not part.CanCollide then
				truck.shaking[part] = base[part] or part.CFrame
				if part.Name == "Beacon" then
					truck.beacon = part
				end
			elseif part:IsA("ParticleEmitter") and part.Parent and part.Parent.Name == "Exhaust" then
				truck.smoke = part
			elseif part:IsA("Light") and part:FindFirstAncestor("WorkLamp") then
				table.insert(truck.lights, part)
				truck.standby = part:GetAttribute("GuideLight") == true
			elseif part:IsA("AudioPlayer") and part.Name == "Ignition" then
				truck.engine = part
			end
		end
	end
end

local function changed(item: Instance)
	if
		item:IsA("BasePart")
		or item:IsA("ParticleEmitter")
		or item:IsA("Light")
		or item:IsA("AudioPlayer")
		or item.Name == "Truck"
	then
		dirty = true
	end
end
PadsFolder.DescendantAdded:Connect(changed)
PadsFolder.DescendantRemoving:Connect(changed)

local function applyBeacon(beacon: BasePart, pulse: number)
	local lit = pulse > 0.02
	beacon.Color = if lit then BEACON_DIM:Lerp(BEACON_BRIGHT, pulse) else BEACON_OFF
	local material = if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic
	if beacon.Material ~= material then
		beacon.Material = material
	end
	local light = beacon:FindFirstChildOfClass("PointLight")
	if light then
		light.Enabled = lit
		light.Brightness = if lit then LIGHT_BRIGHTNESS * pulse else LIGHT_BRIGHTNESS
	end
end

local function applyRumble(truck: Truck, now: number)
	-- Только вниз: кузов никогда не поднимается выше своего места и не протыкает настил
	local down = truck.rumble * RUMBLE_SIZE * (0.5 + 0.25 * math.sin(now * 47) + 0.25 * math.sin(now * 31))
	local side = truck.rumble * RUMBLE_SIZE * 0.4 * math.sin(now * 37)
	local offset = CFrame.new(side, -down, 0)
	for part, base in truck.shaking do
		part.CFrame = offset * base
	end
end

QueueFeed.observe(function(index, state)
	if PULSE_PERIOD[state.phase] then
		pads[index] = { phase = state.phase, departAt = os.clock() + state.timeLeft }
		if not trucks[index] then
			dirty = true
		end
	else
		pads[index] = nil
	end
end)

RunService.Heartbeat:Connect(function(dt: number)
	if next(pads) == nil and next(trucks) == nil then
		return
	end
	if dirty then
		syncTrucks()
	end
	local now = os.clock()
	local blend = math.min(1, dt * FADE_SPEED)
	for index, truck in trucks do
		local pad = pads[index]
		local targetPulse, targetRumble, smokeRate = 0, 0, 0
		if pad then
			local period = PULSE_PERIOD[pad.phase]
			-- Не до нуля: пока площадка занята, маячок дышит и не переключается в выключенный вид
			targetPulse = 0.6 + 0.4 * math.cos(now / period * 2 * math.pi)
			if pad.phase ~= "setup" then
				local closeness = 1 - math.clamp((pad.departAt - now) / RUMBLE_TIME, 0, 1)
				if pad.phase == "teleporting" then
					closeness = 1
				end
				targetRumble = closeness * closeness
				smokeRate = SMOKE_IDLE + (SMOKE_FULL - SMOKE_IDLE) * targetRumble
			end
		end
		-- Разгораемся и гаснем плавно; пульс быстрее общего затухания, поэтому за ним идём втрое резвее
		truck.pulse += (targetPulse - truck.pulse) * (if pad then math.min(1, blend * 3) else blend)
		local wasShaking = truck.rumble > 0
		truck.rumble += (targetRumble - truck.rumble) * blend
		if truck.rumble < 0.005 and targetRumble == 0 then
			truck.rumble = 0
		end

		if not pad and truck.pulse <= 0.02 and truck.rumble == 0 then
			trucks[index] = nil
		end
		if truck.beacon then
			applyBeacon(truck.beacon, truck.pulse)
		end
		for _, light in truck.lights do
			local enabled = truck.standby or pad ~= nil
			if light.Enabled ~= enabled then
				light.Enabled = enabled
			end
		end
		local engine = truck.engine
		if engine then
			if smokeRate > 0 and engine.IsReady and truck.started ~= engine then
				engine:Play()
				truck.started = engine
			elseif smokeRate == 0 and truck.started then
				engine:Stop()
				truck.started = nil
			end
		end
		if truck.rumble > 0 or wasShaking then
			applyRumble(truck, now)
		end
		if truck.smoke then
			truck.smoke.Enabled = smokeRate > 0
			truck.smoke.Rate = smokeRate
		end
	end
end)
