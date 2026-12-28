--!strict
-- The complete print streams with LobbySignArt. LocaleClient handles its headings.
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Ui = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Ui"))
local LobbyFolder = ReplicatedStorage:WaitForChild("Lobby")
local TAG = "RecordsBoard"

local function records()
	local raw = LobbyFolder:GetAttribute("TopPlayers")
	if typeof(raw) == "string" then
		local ok, decoded = pcall(HttpService.JSONDecode, HttpService, raw)
		if ok and typeof(decoded) == "table" then
			return decoded
		end
	end
	return {}
end

local rows = records()
local function draw(gui: Instance)
	local panel = gui:FindFirstChild("Print")
	if not panel then
		return
	end
	local empty = true
	for _, row in panel:GetChildren() do
		if not row:IsA("Frame") then
			continue
		end
		local index = tonumber(string.match(row.Name, "^Row(%d+)$"))
		if not index then
			continue
		end
		local entry = rows[index]
		local valid = typeof(entry) == "table" and typeof(entry.n) == "string" and typeof(entry.c) == "number"
		local rank = row:FindFirstChild("Rank") :: TextLabel
		local name = row:FindFirstChild("PlayerName") :: TextLabel
		local snow = row:FindFirstChild("Snow") :: TextLabel
		rank.Text = if valid then string.format("%02d", index) else ""
		name.Text = if valid then entry.n else ""
		snow.Text = if valid then Ui.number(math.floor(entry.c)) else ""
		if valid then
			empty = false
		end
	end
	local message = panel:FindFirstChild("Empty") :: TextLabel
	message.Visible = empty
end

local function drawAll()
	for _, gui in CollectionService:GetTagged(TAG) do
		draw(gui)
	end
end
CollectionService:GetInstanceAddedSignal(TAG):Connect(draw)
LobbyFolder:GetAttributeChangedSignal("TopPlayers"):Connect(function()
	rows = records()
	drawAll()
end)
drawAll()
