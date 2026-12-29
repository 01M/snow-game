--!strict
-- Once per player instance. Presence does not imply a character or a loaded save.
local Players = game:GetService("Players")
local PlayerPresence = {}

function PlayerPresence.onConnected(callback: (Player) -> ())
	local pending: { [Player]: RBXScriptConnection } = {}
	local seen: { [Player]: boolean } = {}

	local function stop(player: Player)
		local connection = pending[player]
		if connection then
			pending[player] = nil
			connection:Disconnect()
		end
	end

	local function check(player: Player)
		if seen[player] or player.Parent ~= Players then
			return
		end
		if player.Presence == Enum.PlayerPresence.Connected then
			stop(player)
			seen[player] = true
			callback(player)
		elseif not pending[player] then
			pending[player] = player:GetPropertyChangedSignal("Presence"):Connect(function()
				if pending[player] then
					check(player)
				end
			end)
		end
	end

	Players.PlayerRemoving:Connect(function(player)
		stop(player)
		seen[player] = nil
	end)
	Players.PlayerAdded:Connect(check)
	for _, player in Players:GetPlayers() do
		check(player)
	end
end

return PlayerPresence
