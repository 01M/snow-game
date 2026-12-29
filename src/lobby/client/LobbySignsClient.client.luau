--!strict
-- Use the truck's own sign and fleet number at both viewing distances.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local storage = game:GetService("ReplicatedStorage")
local lobby = storage:WaitForChild("Lobby")
local QueueFeed = require(lobby:WaitForChild("QueueFeed"))
local shared = storage:WaitForChild("Shared")
local locale = shared:WaitForChild("Locale")
local L = require(locale).t
local Ui = require(shared:WaitForChild("Ui"))

local boards: { [number]: Frame } = {}
local links: { [number]: RBXScriptConnection } = {}
local nearest: number? = nil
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
	local distant = index ~= nearest
	local simple = idle and distant
	local sealed = state.phase == "teleporting"
		or (state.phase == "starting" and not state.waiting and state.timeLeft <= 0)
	local free = if sealed then 0 else math.max(0, state.maxPlayers - #state.players - (if state.waiting then 1 else 0))
	local seats = L(if free == 0 then "Lobby.Pad.Closed" else "Lobby.Pad.Free")

	-- The upper metal plate already carries 01–05. Keep the lower sign
	-- focused on availability. Show the boarding instruction on approach.
	if idle then
		main.Text = if simple then seats else L("Lobby.Board.PickMap")
	else
		local order = L("Order." .. state.order)
		main.Text = if distant then order else L("Map." .. state.mapId) .. " · " .. order
	end
	main.TextXAlignment = Enum.TextXAlignment.Center
	main.TextScaled = true
	main.Position = UDim2.fromScale(0.035, 0.075)
	main.Size = UDim2.fromScale(0.60, if simple then 0.85 else 0.45)

	status.Visible = not simple
	status.TextScaled = true
	status.TextXAlignment = Enum.TextXAlignment.Center
	status.Position = UDim2.fromScale(0.035, 0.55)
	status.Size = UDim2.fromScale(0.60, 0.36)
	status.Text = L(if state.waiting then "Lobby.Menu.Waiting" else statusKeys[state.phase], { n = state.timeLeft })
	status.TextColor3 = if idle then Ui.Color.textSoft else Ui.Color.gold
	line.Position = UDim2.fromScale(0.655, 0.14)
	line.Size = UDim2.fromScale(0.008, 0.72)
	line.BackgroundColor3 = status.TextColor3
	line.BackgroundTransparency = if idle then 0.65 else 0.15

	local caption = board:FindFirstChild("SeatCaption") :: TextLabel
	caption.Visible = not simple
	caption.Text = if state.friendsOnly and free > 0 then L("Lobby.Menu.FriendsOnly") else seats
	count.Position = UDim2.fromScale(0.683, if simple then 0.04 else 0.32)
	count.Size = UDim2.fromScale(0.285, if simple then 0.92 else 0.64)
	count.TextXAlignment = Enum.TextXAlignment.Center
	count.TextColor3 = if free > 0 then Ui.Color.goldLight else Ui.Color.textSoft
	count.Text = tostring(free)
	local limit = count:FindFirstChildOfClass("UITextSizeConstraint")
	if limit then
		limit.MaxTextSize = 512
	end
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
	if nearest == index then
		nearest = nil
	end
end

-- Follow the player rather than zoom. A small hysteresis prevents two
-- adjacent trucks trading the instruction on every step between ramps.
local function closestRamp(): number?
	local camera = workspace.CurrentCamera
	if not camera then
		return nil
	end
	local best = 27
	local selected: number? = nil
	for index, board in boards do
		local sign = board:FindFirstAncestorWhichIsA("BasePart")
		if sign then
			local distance = (camera.Focus.Position - sign.Position).Magnitude - (if index == nearest then 3 else 0)
			if distance < best then
				best, selected = distance, index
			end
		end
	end
	return selected
end

local function mount(board: Instance)
	local index = board:GetAttribute("QueueIndex")
	if typeof(index) == "number" and board:IsA("Frame") and board:IsDescendantOf(workspace) then
		detach(index)
		if not board:FindFirstChild("SeatCaption") then
			Ui.label({
				Name = "SeatCaption",
				Position = UDim2.fromScale(0.683, 0.045),
				Size = UDim2.fromScale(0.285, 0.28),
				Text = "",
				TextScaled = true,
				FontFace = Ui.Font.bold,
				TextXAlignment = Enum.TextXAlignment.Center,
				TextColor3 = Ui.Color.textSoft,
				Parent = board,
			})
		end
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

local elapsed = 0
RunService.Heartbeat:Connect(function(dt)
	elapsed += dt
	if elapsed < 0.15 then
		return
	end
	elapsed = 0
	local previous = nearest
	nearest = closestRamp()
	if previous ~= nearest then
		if previous then
			refresh(previous)
		end
		if nearest then
			refresh(nearest)
		end
	end
end)

local function fitNumber(label: Instance)
	local plate = label.Parent
	if label.Name == "Number" and label:IsA("TextLabel") and plate and plate.Name == "Fleet" then
		label.Size = UDim2.fromScale(0.96, 0.96)
		label.TextColor3 = Ui.Color.text
		local limit = label:FindFirstChildOfClass("UITextSizeConstraint")
		if limit then
			limit.MaxTextSize = 104
		end
	end
end
local pads = workspace:WaitForChild("Blockout"):WaitForChild("QueuePads")
pads.DescendantAdded:Connect(fitNumber)
for _, descendant in pads:GetDescendants() do
	fitNumber(descendant)
end
