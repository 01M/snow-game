--!strict
-- Local spatial effects. Pro Sound Effects recordings from Creator Store.
-- One private listener feeds the existing WinterAudio mix, so neither the
-- default listener nor voice chat picks up a second copy of this scene.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Ui = require(script.Parent:WaitForChild("Ui"))
local YardAudio = {}
local group = "WinterScenery"

Ui.Sound.start()
local root = SoundService:WaitForChild("WinterAudio")
local master = root:WaitForChild("Mix") :: AudioFader
local bus = Instance.new("AudioFader")
bus.Name = "World"
bus.Parent = root

local function wire(source: Instance, target: Instance)
	local cable = Instance.new("Wire")
	cable.SourceInstance = source
	cable.TargetInstance = target
	cable.Parent = source
end
wire(bus, master)
local listener: AudioListener?
local function listen()
	if listener then
		listener:Destroy()
		listener = nil
	end
	local camera = workspace.CurrentCamera
	if camera then
		local mic = Instance.new("AudioListener")
		mic.Name = group
		mic.AudioInteractionGroup = group
		mic.Parent = camera
		wire(mic, bus)
		listener = mic
	end
end
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(listen)
listen()

local function balance()
	-- В коротком заказе машина выезжает до открытия итогов.
	local departure = workspace:GetAttribute("HouseOrder") == "Departure"
	local finished = workspace:GetAttribute("MatchState") == "finished"
	local level = if finished and (not departure or Ui.hasOpenWindow()) then 0 elseif Ui.hasOpenWindow() then 0.22 else 1
	TweenService:Create(bus, TweenInfo.new(0.18), { Volume = level }):Play()
end
Ui.windowChanged:Connect(balance)
workspace:GetAttributeChangedSignal("MatchState"):Connect(balance)
balance()

type Voice = {
	player: AudioPlayer,
	point: Attachment,
	range: number,
	began: number,
}
local voices: { [string]: Voice } = {}
local function newVoice(name: string, id: number, near: number, range: number): Voice
	local point = Instance.new("Attachment")
	point.Name = group .. "_" .. name
	point.Parent = workspace.Terrain
	local speaker = Instance.new("AudioEmitter")
	speaker.AudioInteractionGroup = group
	speaker.DistanceAttenuationMode = Enum.DistanceAttenuationMode.Custom
	speaker:SetDistanceAttenuation({ [0] = 1, [near] = 0.9, [(near + range) / 2] = 0.38, [range] = 0 })
	speaker.Parent = point
	local player = Instance.new("AudioPlayer")
	player.Name = name
	player.AutoLoad = true
	player.Asset = "rbxassetid://" .. id
	player.Volume = 0
	player.Parent = bus
	wire(player, speaker)
	return { player = player, point = point, range = range, began = -math.huge }
end

local function voice(name: string, id: number, near: number, range: number)
	voices[name] = newVoice(name, id, near, range)
end

if ReplicatedStorage:FindFirstChild("SnowGame") then
	voice("hit", 9114811938, 14, 54) -- Hockey Puck Drop Slap On Ice 3
	voice("net", 9117074116, 22, 72) -- 30 studs of ice plus the camera behind the shooter
	voice("gate", 9116875342, 16, 78) -- Tube Gate Open And Close
	voice("snow", 9125964822, 12, 39) -- Snow Falls Into Powder
	voice("relay", 9114026047, 12, 40) -- short mechanical contact, shared with the journal stamp
	voice("glass", 9126073318, 15, 50) -- same bell as the zone finish, only a light tap
	voice("engine", 9112969258, 16, 98) -- 1978 Impala station wagon, exterior
	voice("tires", 9120077922, 14, 73) -- Tire Snow Downhill Roll
else
	voice("train", 9117151168, 105, 373) -- Chicago elevated train pass, track clack
end

local function audible(v: Voice, pos: Vector3): boolean
	local camera = workspace.CurrentCamera
	return camera ~= nil
		and master.Volume > 0
		and bus.Volume > 0
		and v.player.IsReady
		and (camera.CFrame.Position - pos).Magnitude < v.range
end

-- Never queue an impact while its recording or the scenery loads. The same
-- voice is reused after each strike, even in a four-player match.
local function strike(v: Voice, pos: Vector3, start: number, finish: number, gain: number, speed: number)
	local now = os.clock()
	if not v or now - v.began < 0.14 or not audible(v, pos) then
		return
	end
	local player = v.player
	if player.IsPlaying then
		player:Stop()
	end
	v.began = now
	v.point.WorldPosition = pos
	player.Volume = gain
	player.PlaybackSpeed = speed
	player.PlaybackRegion = NumberRange.new(start, finish)
	player.TimePosition = start
	player:Play()
end

function YardAudio.puck(pos: Vector3, event: "hit" | "net", strength: number?)
	local power = math.clamp(strength or 1, 0, 1)
	if event == "hit" then
		strike(voices.hit, pos, 0.122, 0.87, 0.21 * power, 0.93 + 0.11 * power)
	else
		-- End before the second contact and the distant voices in the recording.
		strike(voices.net, pos, 0.13, 0.46, 1.05 * power, 0.8 + 0.1 * power)
	end
end

function YardAudio.gate(pos: Vector3, duration: number)
	strike(voices.gate, pos, 0.231, 1.12, 0.21, math.clamp(0.69 / duration, 0.76, 1.1))
end

function YardAudio.snow(pos: Vector3)
	strike(voices.snow, pos, 0, 0.94, 0.14, 1.05)
end

function YardAudio.lamp(pos: Vector3, complete: boolean)
	strike(voices.relay, pos, 0, 0.24, 0.24, 1.14)
	if complete then
		strike(voices.glass, pos, 0.082, 1.36, 0.19, 1.16)
	end
end

local function stop(v: Voice)
	if v.player.IsPlaying then
		v.player:Stop()
	end
end

-- Each receiver owns its voices until stream-out. Nearby sales on the other
-- machine and snow falling off the roof must never move or steal a playing cue.
function YardAudio.melter(primary: boolean, hopper: Vector3, wheel: Vector3, pan: Vector3)
	local prefix = if primary then "Melter" else "SideMelter"
	local pitch = if primary then 1 else 1.14
	local level = if primary then 1 else 0.84
	local snow = newVoice(prefix .. "Load", 9125965053, 13, 49) -- Semi-deep snow impact
	local steam = newVoice(prefix .. "Pressure", 9118884046, 12, 43)
	local lever = newVoice(prefix .. "Valve", 9125626478, 11, 40) -- Crank and metal latch
	local water = newVoice(prefix .. "Stream", 9114612188, 12, 42) -- Glass pot into bowl
	local drip = newVoice(prefix .. "Drip", 9126190492, 9, 29) -- Isolated drops into a filled bowl
	local all = { snow, steam, lever, water, drip }
	local stream = water.player
	stream.Looping = true
	stream.LoopRegion = NumberRange.new(0.48, 2.28)
	local function silence()
		for _, v in all do
			stop(v)
		end
	end
	return {
		load = function(pressure: number)
			local weight = level * pressure
			strike(snow, hopper, 0, 0.68, 0.36 * weight, (1.02 - 0.21 * pressure) * pitch)
			strike(steam, hopper, 0.57, 1.97, 0.105 * weight, 0.98 * pitch)
		end,
		valve = function(opening: boolean)
			if opening then
				strike(lever, wheel, 0, 0.74, 0.38 * level, 1.13 * pitch)
			else
				strike(lever, wheel, 0.15, 0.78, 0.28 * level, 0.92 * pitch)
			end
		end,
		flow = function(begin: boolean, gain: number)
			-- Start once at contact. Only the steady middle loops on long loads.
			if begin then
				strike(water, pan, 0.27, 2.4, 0, 0.88 * pitch)
			end
			if gain <= 0 then
				stop(water)
			else
				stream.Volume = 0.65 * gain * level
			end
		end,
		drop = function(last: boolean)
			if last then
				strike(drip, pan, 1.096, 1.41, 0.235 * level, 1.12 * pitch)
			else
				strike(drip, pan, 0.254, 0.465, 0.31 * level, 0.86 * pitch)
			end
		end,
		stop = silence,
		destroy = function()
			silence()
			for _, v in all do
				v.player:Destroy()
				v.point:Destroy()
			end
		end,
	}
end

-- The two passes are finite recordings. Seek once on entering earshot,
-- then let the mixer advance. Stream-in never replays the ignition or approach.
local function move(v: Voice, pos: Vector3, offset: number, gain: number, speed: number)
	local player = v.player
	if gain <= 0 or not audible(v, pos) or offset >= player.TimeLength then
		stop(v)
		return
	end
	v.point.WorldPosition = pos
	player.PlaybackSpeed = speed
	local now = os.clock()
	if not player.IsPlaying then
		v.began = now
		player.Volume = 0
		player.TimePosition = offset
		player:Play()
	end
	player.Volume = gain * math.min(1, (now - v.began) / 0.23)
end

function YardAudio.drive(frame: CFrame, age: number, duration: number, warning: number)
	local fade = math.clamp(duration - age, 0, 1)
	local speed = math.clamp(age / 1.6, 0, 1)
	local openRoad = math.clamp((age - 7.3) / 2, 0, 1)
	-- The starter and first rev are about 10 dB louder than the running motor.
	local engine = 0.067 + 0.1 * math.clamp(age + 0.2, 0, 1)
	move(
		voices.engine,
		frame * Vector3.new(0, 1.6, 4),
		math.max(0, age + warning),
		engine * fade,
		0.94 + speed * 0.14 + openRoad * 0.1
	)
	move(voices.tires, frame.Position, 2.6 + age, 0.27 * speed * fade, 0.89 + speed * 0.08 + openRoad * 0.1)
end

function YardAudio.stopDrive()
	stop(voices.engine)
	stop(voices.tires)
end

function YardAudio.train(pos: Vector3, age: number, level: number)
	move(voices.train, pos, 2 + age * 0.86, 0.38 * level, 0.86)
end

function YardAudio.stopTrain()
	stop(voices.train)
end

return YardAudio
