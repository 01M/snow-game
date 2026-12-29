--!strict
-- Local mix. Pro Sound Effects from the Creator Store. Trim points are seconds
-- measured from the recordings, so the transient meets the action on screen.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Sound = { Volume = 0.5 } -- level for the Studio audition panel
local random = Random.new()
type Clip = { id: number, start: number, gain: number, speed: number, gap: number, yard: boolean? }
local clips: { [string]: Clip } = {
	click = { id = 9119717523, start = 0, gain = 0.085, speed = 0.95, gap = 0.065 },
	error = { id = 9120917813, start = 0, gain = 0.32, speed = 0.67, gap = 0.25 },
	open = { id = 9118835414, start = 0.73, gain = 0.32, speed = 1.04, gap = 0.12 },
	close = { id = 9113248978, start = 0.12, gain = 0.21, speed = 0.9, gap = 0.12 },
	page = { id = 9125723208, start = 0.38, gain = 0.24, speed = 1.15, gap = 0.095 },
	leaf = { id = 9125723307, start = 0.15, gain = 0.2, speed = 1.28, gap = 0.095 },
	stamp = { id = 9114026047, start = 0, gain = 0.53, speed = 0.91, gap = 0.3 },
	purchase = { id = 9113849492, start = 0.045, gain = 0.55, speed = 1, gap = 0.25 },
	reward = { id = 9126073001, start = 0.075, gain = 0.65, speed = 1, gap = 0.56 },
	zone = { id = 9126073318, start = 0.08, gain = 0.56, speed = 0.88, gap = 0.72, yard = true },
	full = { id = 9113260462, start = 0.295, gain = 0.17, speed = 1.19, gap = 1.3, yard = true },
	sale = { id = 9113704038, start = 0.16, gain = 0.32, speed = 1.12, gap = 0.85, yard = true },
	steam = { id = 9118884046, start = 0.785, gain = 0.09, speed = 1.03, gap = 1.2, yard = true },
}

local voices: { [string]: AudioPlayer } = {}
local last: { [string]: number } = {}
local folder: Folder? = nil
local mix: AudioFader? = nil
local breeze: AudioPlayer? = nil
local shimmer: AudioPlayer? = nil
local aurora = false
local windGoal = 0
local focused, modal = true, false
local function wire(source: Instance, target: Instance)
	local cable = Instance.new("Wire")
	cable.SourceInstance = source
	cable.TargetInstance = target
	cable.Parent = source
end

local function fade(object: Instance, target: number, seconds: number)
	TweenService:Create(object, TweenInfo.new(seconds, Enum.EasingStyle.Sine), { Volume = target }):Play()
end

local function hushShimmer()
	local voice = shimmer
	if voice and voice.IsPlaying then
		fade(voice, 0, 0.16)
	end
end

local groupLevels: { [string]: number } = { ToolSfx = 1, ShovelSfx = 0.85 }
local function balance()
	local master = mix
	if not master then
		return
	end
	local level = if not focused then 0 elseif GuiService.MenuIsOpen then 0.14 else 1
	fade(master, level, if level < 1 then 0.1 else 0.22)
	local finished = workspace:GetAttribute("MatchState") == "finished"
	local action = level * (if finished then 0 elseif modal then 0.22 else 1)
	if action < 1 then
		hushShimmer()
	end
	for name, trim in groupLevels do
		local group = SoundService:FindFirstChild(name)
		if group and group:IsA("SoundGroup") then
			fade(group, action * trim, if action < 1 then 0.1 else 0.22)
		end
	end
	local bed = breeze
	if bed then
		local storm = workspace:GetAttribute("SnowEvent") ~= nil
		local gain = if modal or finished then 0.09 elseif aurora then 0.12 elseif storm then 0.52 else 0.24
		-- Progress packets for the same event must not keep restarting the fade.
		if windGoal ~= gain then
			windGoal = gain
			fade(bed, gain, if storm then 1.6 else 0.8)
		end
	end
end

function Sound.setModal(open: boolean)
	modal = open
	balance()
end

function Sound.start()
	if folder or not RunService:IsClient() then
		return
	end
	local root = Instance.new("Folder")
	root.Name = "WinterAudio"
	root.Parent = SoundService
	folder = root
	local output = Instance.new("AudioDeviceOutput")
	output.Player = Players.LocalPlayer
	output.Parent = root
	local master = Instance.new("AudioFader")
	master.Name = "Mix"
	master.Parent = root
	mix = master
	wire(master, output)
	local yard = game:GetService("ReplicatedStorage"):FindFirstChild("SnowGame") ~= nil
	for name, clip in clips do
		if clip.yard and not yard then
			continue
		end
		local player = Instance.new("AudioPlayer")
		player.Name = name
		player.Volume = clip.gain
		player.Asset = "rbxassetid://" .. clip.id
		player.Parent = root
		wire(player, master)
		voices[name] = player
	end
	if yard then
		local bell = Instance.new("AudioPlayer")
		bell.Name = "Aurora"
		bell.Asset = voices.zone.Asset
		bell.Volume = 0
		bell.Parent = root
		wire(bell, master)
		shimmer = bell
	end
	-- A quiet natural bed. Weather changes
	-- the envelope, so there is no additional overlapping storm loop.
	local wind = Instance.new("AudioPlayer")
	wind.Name = "Trees"
	wind.Asset = "rbxassetid://9116258071"
	wind.Volume = 0
	wind.PlaybackSpeed = if yard then 0.92 else 0.84
	wind.Looping = true
	wind.Parent = root
	breeze = wind
	wire(wind, master)
	wind:Play()
	GuiService.MenuOpened:Connect(balance)
	GuiService.MenuClosed:Connect(balance)
	UserInputService.WindowFocusReleased:Connect(function()
		focused = false
		balance()
	end)
	UserInputService.WindowFocused:Connect(function()
		focused = true
		balance()
	end)
	SoundService.ChildAdded:Connect(function(child)
		if child.Name == "ToolSfx" or child.Name == "ShovelSfx" then
			balance()
		end
	end)
	workspace:GetAttributeChangedSignal("MatchState"):Connect(balance)
	workspace:GetAttributeChangedSignal("SnowEvent"):Connect(balance)
	balance()
end

-- One reusable voice per cue. A page turn replaces the button click, and a
-- single payout can produce multiple notices without a pile of bells.
local alternate = false
local lastPaper = -math.huge
local lastAward = -math.huge

-- WeatherClient owns the sky transition, including expiry and match end.
-- Leave out the bell strike and swell into the slowed resonance as the wind dies.
function Sound.setAurora(enabled: boolean)
	if enabled == aurora then
		return
	end
	aurora = enabled
	Sound.start()
	balance()
	local wind, bell = breeze, shimmer
	if not wind or not bell then
		return
	end
	TweenService
		:Create(wind, TweenInfo.new(1.6, Enum.EasingStyle.Sine), { PlaybackSpeed = if enabled then 0.72 else 0.92 })
		:Play()
	if not focused or modal or GuiService.MenuIsOpen or workspace:GetAttribute("MatchState") ~= "playing" then
		return
	end
	if not bell.IsReady or os.clock() - lastAward < 0.8 then
		return
	end
	if bell.IsPlaying then
		bell:Stop()
	end
	bell.Volume = 0
	bell.TimePosition = if enabled then 0.18 else 0.24
	bell.PlaybackSpeed = if enabled then 0.41 else 0.34
	bell:Play()
	fade(bell, if enabled then 0.34 else 0.21, if enabled then 0.45 else 0.28)
end

function Sound.play(name: string)
	local clip = clips[name]
	if not clip or not focused or not RunService:IsClient() then
		return
	end
	Sound.start()
	local player: AudioPlayer? = voices[name]
	if name == "page" then
		alternate = not alternate
		local second: AudioPlayer? = voices["leaf"]
		if alternate and second and second.IsReady then
			player = second
			clip = clips["leaf"]
		end
	end
	if not player or not player.IsReady then
		return
	end
	local now = os.clock()
	if now - (last[name] or -math.huge) < clip.gap then
		return
	end
	if name == "click" and now - lastPaper < 0.075 then
		return
	end
	if name == "open" or name == "page" or name == "close" then
		lastPaper = now
		for _, other in { "page", "leaf", "open", "close" } do
			local previous = voices[other]
			if previous and previous.IsPlaying then
				previous:Stop()
			end
		end
	elseif name == "reward" or name == "zone" or name == "purchase" or name == "stamp" then
		if name == "reward" and now - lastAward < 0.6 then
			return
		end
		hushShimmer()
		lastAward = now
	end
	last[name] = now
	if player.IsPlaying then
		player:Stop()
	end
	player.TimePosition = clip.start
	player.PlaybackSpeed = clip.speed * random:NextNumber(0.97, 1.03)
	player:Play()
end
return Sound
