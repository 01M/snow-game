--!strict
local rs = game:GetService("ReplicatedStorage")
local p = game:GetService("Players").LocalPlayer
if not game:GetService("RunService"):IsStudio() or workspace:GetAttribute("TestSave") ~= true then
	return
end
local remote = rs:WaitForChild("CrewCheck", 30) :: RemoteEvent?
if not remote then
	return
end
local channel = remote
local tests = game:GetService("StudioTestService")
local args = channel:GetAttribute("Count")
local lobby = rs:FindFirstChild("Lobby")
if lobby then
	local stateRemote = lobby:WaitForChild("Remotes"):WaitForChild("QueueState") :: RemoteEvent
	local queue = lobby:WaitForChild("Remotes"):WaitForChild("QueueAction") :: RemoteEvent
	stateRemote.OnClientEvent:Connect(function(index, state)
		if index ~= 3 or not table.find(state.players, p.UserId) then
			return
		end
		local owner = state.ownerUserId == p.UserId
		if state.phase == "starting" and state.order == "Departure" then
			if #state.players == args then
				channel:FireServer("starting")
			elseif owner and state.timeLeft >= 4 then
				channel:FireServer("succeeded")
			end
		elseif state.phase == "setup" then
			if #state.players == args and state.order == "Departure" then
				channel:FireServer("aboard")
			elseif owner then
				channel:FireServer(if state.order == "Departure" then "ordered" else "owner")
			end
		end
	end)
	queue.OnClientEvent:Connect(function(action, reason)
		if action == "tripFailed" then
			channel:FireServer(reason)
		end
	end)
	channel.OnClientEvent:Connect(function(command)
		if command == "order" then
			queue:FireServer("setOrder", "Departure")
		elseif command == "confirm" then
			queue:FireServer("confirm")
		elseif command == "disconnect" and tests:CanLeaveTest() then
			tests:LeaveTest()
		end
	end)
else
	local remotes = rs:WaitForChild("SnowGame"):WaitForChild("Remotes")
	local dig = remotes:WaitForChild("ToolClick") :: RemoteEvent
	local vote = remotes:WaitForChild("MatchAction") :: RemoteEvent
	local handoff = remotes:WaitForChild("PileHandoff") :: RemoteEvent
	local gui = p:WaitForChild("PlayerGui")
	local L = require(rs.Shared.Locale).t
	local function expect(label: string, seconds: number, ready: () -> boolean)
		local deadline = os.clock() + seconds
		repeat
			task.wait(0.1)
			if ready() then
				channel:FireServer(label)
				return
			end
		until os.clock() >= deadline
		error("Missing client feedback: " .. label)
	end
	handoff.OnClientEvent:Connect(function(role)
		channel:FireServer("handoff", role)
		local message = L(if role == "source" then "Hud.Pile.Received" else "Hud.Pile.Helped")
		expect(role, 6, function()
			local toasts = gui:FindFirstChild("MatchToasts")
			if toasts and toasts:IsA("ScreenGui") and toasts.Enabled then
				for _, item in toasts:GetDescendants() do
					if item:IsA("TextLabel") and item.Text == message and item.Visible and item.AbsoluteSize.X > 0 then
						return true
					end
				end
			end
			return false
		end)
	end)
	channel.OnClientEvent:Connect(function(command, i)
		if command == "dig" then
			local c = assert(p.Character, "missing character")
			local minimum = require(rs.Shared.Crystals).Match.MinWork
			local goal = if i == 4 then 1 else minimum
			for step = 1, 77 do
				if (tonumber(p:GetAttribute("SnowCut")) or 0) >= goal then
					break
				end
				if step % 2 == 1 then
					c:PivotTo(CFrame.new((i - 2.5) * 7, 4, 27 - step * 0.75))
					task.wait(0.09)
				end
				dig:FireServer(-Vector3.zAxis)
				task.wait(0.36)
			end
			channel:FireServer("dug")
		elseif command == "marker" then
			-- Preview post-sale guidance locally. Leave the actual profile and bag untouched.
			local step = p:GetAttribute("OnboardingStep")
			p:SetAttribute("OnboardingStep", 2)
			local camera = assert(workspace.CurrentCamera)
			local mode, original = camera.CameraType, camera.CFrame
			camera.CameraType = Enum.CameraType.Scriptable
			camera.CFrame = CFrame.lookAt(Vector3.new(-11, 8, 29), Vector3.new(-11, 3, 12))
			assert(p.Character):PivotTo(CFrame.new(-11, 4, 25))
			expect("marker", 6, function()
				local pointer = (gui :: any).SellPointer
				local text = pointer.SellMarker.Text
				return pointer.Enabled
					and pointer.SellMarker.Visible
					and text.Text == L("Hud.Pile.Handoff")
					and text.TextFits
			end)
			camera.CFrame, camera.CameraType = original, mode
			p:SetAttribute("OnboardingStep", step)
		elseif command == "results" then
			expect("results", 9, function()
				local results = (gui :: any).MatchEndGui
				local hint = results:FindFirstChild("DecisionHint", true)
				if not results.Enabled or not hint or hint.Text ~= L("MatchEnd.Invited") or not hint.TextFits then
					return false
				end
				local cards = 0
				for _, item in results:GetDescendants() do
					if item:IsA("TextLabel") and (item.Name == "Decision" or item.Name == "Contribution") then
						if not item.Visible or not item.TextFits or item.Text == "" or item.AbsoluteSize.X <= 0 then
							return false
						end
						cards += 1
					end
				end
				return cards == 2 * args
			end)
		elseif command == "disconnect" and tests:CanLeaveTest() then
			tests:LeaveTest()
		else
			vote:FireServer(command)
			channel:FireServer("sent:" .. command)
		end
	end)
end
channel:FireServer("ready")
