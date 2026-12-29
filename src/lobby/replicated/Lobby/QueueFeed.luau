--!strict
-- The menu, HUD, trucks and signs can load in any order. Keep the latest
-- authoritative snapshot even when the corresponding truck streams out.
local remote = script.Parent:WaitForChild("Remotes"):WaitForChild("QueueState") :: RemoteEvent

export type State = {
	phase: string,
	ownerUserId: number,
	players: { number },
	maxPlayers: number,
	mapId: string,
	order: string,
	timeLeft: number,
	friendsOnly: boolean,
	waiting: boolean,
	canWait: boolean,
}

local latest: { [number]: State } = {}
local changed = Instance.new("BindableEvent")
local QueueFeed = {}

remote.OnClientEvent:Connect(function(index: number, state: State)
	latest[index] = state
	changed:Fire(index, state)
end)

function QueueFeed.observe(render: (number, State) -> ()): RBXScriptConnection
	local connection = changed.Event:Connect(render)
	for index, state in latest do
		render(index, state)
	end
	return connection
end

function QueueFeed.get(index: number): State?
	return latest[index]
end

return QueueFeed
