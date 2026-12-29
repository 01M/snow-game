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
		else
			vote:FireServer(command)
		end
	end)
end
channel:FireServer("ready")
