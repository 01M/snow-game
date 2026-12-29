--!strict
-- Boards are authored with their trucks. Only the live departure data changes.
local CollectionService = game:GetService("CollectionService")
local storage = game:GetService("ReplicatedStorage")
local lobby = storage:WaitForChild("Lobby")
local QueueFeed = require(lobby:WaitForChild("QueueFeed"))
local shared = storage:WaitForChild("Shared")
local locale = shared:WaitForChild("Locale")
local L = require(locale).t
local Ui = require(shared:WaitForChild("Ui"))

local boards: { [number]: Frame } = {}
local links: { [number]: RBXScriptConnection } = {}
local statusKeys = {
	empty = "Lobby.Pad.Create",
	setup = "Lobby.Pad.Setup",
	starting = "Lobby.Pad.StartIn",
	teleporting = "Lobby.Teleporting",
}

local function render(index: number, state: QueueFeed.State)
	local board = boards[index]
	if not board then
		return
	end
	local main = board:FindFirstChild("Main")
	local status = board:FindFirstChild("QueueStatus")
	local count = board:FindFirstChild("QueueCount")
	local line = board:FindFirstChild("ServiceLine")
	if
		not (
			main
			and main:IsA("TextLabel")
			and status
			and status:IsA("TextLabel")
			and count
			and count:IsA("TextLabel")
			and line
			and line:IsA("Frame")
		)
	then
		return
	end
	local idle = state.phase == "empty"
	main.Text = if idle
		then L("Lobby.Board.PickMap")
		else L("Map." .. state.mapId) .. " · " .. L("Order." .. state.order)
	status.Text = L(if state.waiting then "Lobby.Menu.Waiting" else statusKeys[state.phase], { n = state.timeLeft })
	status.TextColor3 = if idle then Ui.Color.textSoft else Ui.Color.gold
	line.BackgroundColor3 = status.TextColor3
	line.BackgroundTransparency = if idle then 0.65 else 0.15
	count.Text = #state.players .. "/" .. state.maxPlayers
end

local function refresh(index: number)
	local state = QueueFeed.get(index)
	if state then
		render(index, state)
	end
end

local function detach(index: number)
	if links[index] then
		links[index]:Disconnect()
		links[index] = nil
	end
	boards[index] = nil
end

local function mount(board: Instance)
	local index = board:GetAttribute("QueueIndex")
	if typeof(index) == "number" and board:IsA("Frame") and board:IsDescendantOf(workspace) then
		detach(index)
		boards[index] = board
		links[index] = board.ChildAdded:Connect(function()
			refresh(index)
		end)
		refresh(index)
	end
end

CollectionService:GetInstanceAddedSignal("QueueBoard"):Connect(mount)
CollectionService:GetInstanceRemovedSignal("QueueBoard"):Connect(function(board)
	local index = board:GetAttribute("QueueIndex")
	if typeof(index) == "number" and boards[index] == board then
		detach(index)
	end
end)
QueueFeed.observe(render)
locale:GetAttributeChangedSignal("ForceLanguage"):Connect(function()
	for index in boards do
		refresh(index)
	end
end)
for _, board in CollectionService:GetTagged("QueueBoard") do
	mount(board)
end
