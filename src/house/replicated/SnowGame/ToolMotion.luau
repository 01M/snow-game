--!strict
-- The owner starts on input. Other clients read only server-accepted work
-- on the exact equipped Tool (or Character for bare hands).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ToolRig = require(script.Parent:WaitForChild("ToolRig"))
local ToolUse = require(script.Parent:WaitForChild("ToolUse"))
local ShovelSwing = require(script.Parent:WaitForChild("ShovelSwing"))
local Clearance = require(script.Parent:WaitForChild("ToolClearance"))
local motion = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Ui")).Motion
local ToolMotion = {}

local PERIOD = math.pi / 6
local HAND_PERIOD = 0.56
local bareTool = require(script.Parent:WaitForChild("Config")).BareTool :: { Cooldown: number }
local TAP_TIME = bareTool.Cooldown
local localSubject: Instance? = nil
local localStart = 0

type State = {
	subject: Instance,
	rig: ToolRig.Rig?,
	weld: Weld?,
	original: CFrame?,
	grip: CFrame?,
	start: number,
	cycle: number,
	phase: number,
	work: number,
}
local states: { [Player]: State } = {}

function ToolMotion.press(tool: Tool?)
	localSubject = tool or Players.LocalPlayer.Character
	localStart = workspace:GetServerTimeNow()
end

local function reset(owner: Player)
	local state = states[owner]
	if not state then
		return
	end
	if state.rig then
		ToolRig.restore(state.rig)
	end
	if owner == Players.LocalPlayer then
		Clearance.reset()
	end
	local weld = state.weld
	if weld and weld.Parent and weld.Part1 and weld.Part1.Parent == state.subject and state.original then
		weld.C1 = state.original
	end
	states[owner] = nil
end

local function markers(owner: Player, before: number, after: number)
	if before < 0.32 and after >= 0.32 then
		ShovelSwing.fireImpact(owner)
	end
	if before < 0.64 and after >= 0.64 then
		ShovelSwing.fireThrow(owner)
	end
end

-- Keep the last stroke on release. Timestamp-based phases don't drift by
-- one render frame on every loop, and a late join never replays old throws.
local function stroke(owner: Player, state: State, id: string, start: number, held: boolean, now: number): number
	local period = if id == "Shovel" then PERIOD elseif held then HAND_PERIOD else TAP_TIME
	local elapsed = math.max(0, now - start) / period
	if start ~= state.start then
		state.start = start
		state.cycle = if held then math.floor(elapsed) else 0
		state.phase = if held or elapsed < 1 then 0 else 1
	end
	local cycle = if held then math.floor(elapsed) else state.cycle
	local phase = math.clamp(elapsed - cycle, 0, 1)
	if id == "Shovel" then
		if cycle > state.cycle then
			markers(owner, state.phase, 1)
			state.phase = 0
		end
		markers(owner, state.phase, phase)
	end
	state.cycle, state.phase = cycle, phase
	return if phase < 1 then phase else 0
end

local function gripOf(character: Model, tool: Tool): Weld?
	local hand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
	local w = hand and hand:FindFirstChild("RightGrip")
	if w and w:IsA("Weld") and w.Part0 == hand then
		local handle = w.Part1
		if handle and handle.Parent == tool then
			return w
		end
	end
	return nil
end

function ToolMotion.step(owner: Player, character: Model, now: number, dt: number, reduced: boolean)
	local own = owner == Players.LocalPlayer
	local tool = character:FindFirstChildOfClass("Tool")
	local id = if tool then tool:GetAttribute("SnowToolId") else "Hand"
	local subject: Instance = tool or character
	local stamp = if own
		then (if localSubject == subject then localStart else 0)
		else subject:GetAttribute("SnowWorkStart")
	local held = if own then ToolUse.held() == id else subject:GetAttribute("SnowWorking") == true
	local start = if typeof(stamp) == "number" then stamp else 0
	local hand = not tool
	if
		typeof(id) ~= "string"
		or (hand and not held and now - start >= TAP_TIME and not states[owner])
		or (tool and id ~= "Shovel" and id ~= "Blower" and id ~= "Vacuum")
	then
		reset(owner)
		return
	end
	local hum = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	local weld = if tool then gripOf(character, tool) else nil
	if not hum or hum.Health <= 0 or not root or not root:IsA("BasePart") or (tool and not weld) then
		reset(owner)
		return
	end
	local previous = states[owner]
	local state: State
	if previous and previous.subject == subject and previous.weld == weld then
		state = previous
	else
		reset(owner)
		local fresh: State = {
			subject = subject,
			rig = nil,
			weld = weld,
			original = if weld then weld.C1 else nil,
			grip = nil,
			start = 0,
			cycle = 0,
			phase = 1,
			work = 0,
		}
		state = fresh
		states[owner] = fresh
	end
	local phase = stroke(owner, state, id, start, held, now)
	state.work += ((if held then 1 else 0) - state.work) * (1 - math.exp(-dt * 12))
	if hand and not held and now - start >= TAP_TIME and state.work < 0.01 then
		reset(owner)
		return
	end
	local animator = hum:FindFirstChildOfClass("Animator")
	if animator and animator.EvaluationThrottled then
		return
	end
	local rig = state.rig
	if not rig or not rig.waist.Parent or not rig.left.grip.Parent or not rig.right.grip.Parent then
		rig = ToolRig.bind(character)
		state.rig = rig
	end
	if rig then
		local floor = -hum.HipHeight - root.Size.Y / 2
		state.grip = ToolRig.apply(rig, id, floor, phase, math.max(0, now - start), state.work, reduced, weld)
	elseif weld and state.original and id == "Shovel" then
		-- R6 and partially streamed avatars keep the original Tool grip.
		local k = math.sin(phase * math.pi * 2) * (if reduced then 0.02 else 0.11)
		state.grip = CFrame.Angles(-k, 0, 0) * state.original
	end
	local grip = state.grip
	if weld and grip then
		weld.C1 = grip
	end
end

function ToolMotion.start()
	Players.PlayerRemoving:Connect(reset)
	Players.LocalPlayer.CharacterRemoving:Connect(function()
		localSubject = nil
		reset(Players.LocalPlayer)
	end)
	RunService.PreAnimation:Connect(function()
		for _, state in states do
			if state.rig then
				ToolRig.restore(state.rig)
			end
		end
	end)
	RunService.PreSimulation:Connect(function(dt)
		local now = workspace:GetServerTimeNow()
		local reduced = motion.reduced()
		for _, owner in Players:GetPlayers() do
			local character = owner.Character
			if character and character.Parent then
				ToolMotion.step(owner, character, now, dt, reduced)
			else
				reset(owner)
			end
		end
	end)
	-- First-person wall clearance is local and always probes the uncorrected
	-- grip after the camera update. Never feed last frame's pull into IK.
	RunService:BindToRenderStep("SnowToolPose", Enum.RenderPriority.Camera.Value + 1, function(dt)
		local player = Players.LocalPlayer
		local state = states[player]
		local character = player.Character
		if character and state and state.weld and state.subject:IsA("Tool") and state.subject.Parent == character then
			Clearance.apply(character, state.subject, state.weld, state.grip, dt)
		else
			Clearance.reset()
		end
	end)
end

return ToolMotion
