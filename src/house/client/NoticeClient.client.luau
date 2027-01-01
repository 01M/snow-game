--!strict
-- NoticeClient: short answers of the server to a purchase (Remotes.Notice from ToolServer and UpgradeShopServer)
-- shown as toasts: bought a tool, bought an upgrade, bought the backpack upgrade, not enough Cash.
-- Only display: the purchase itself is decided on the server.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local snowGame = ReplicatedStorage:WaitForChild("SnowGame")
local notice = snowGame:WaitForChild("Remotes"):WaitForChild("Notice") :: RemoteEvent
local Toasts = require(snowGame:WaitForChild("Toasts"))
local L = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Locale")).t
local Ui = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Ui"))

local player = Players.LocalPlayer
local handoff = snowGame.Remotes:WaitForChild("PileHandoff") :: RemoteEvent
handoff.OnClientEvent:Connect(function(role: string)
	if role == "source" or role == "helper" then
		Toasts.get().show(L(if role == "source" then "Hud.Pile.Received" else "Hud.Pile.Helped"), "info", "Players")
	end
end)

player:GetAttributeChangedSignal("MatchSaveStatus"):Connect(function()
	if player:GetAttribute("MatchSaveStatus") == "Failed" and workspace:GetAttribute("MatchState") ~= "finished" then
		Toasts.get().show(L("MatchEnd.SaveFailed"), "error", "Clock")
	end
end)

local TOOL_ICONS: { [string]: string } = {
	Shovel = "ToolShovel",
	Blower = "ToolSnowPusher",
	Vacuum = "ToolSnowblower",
}

notice.OnClientEvent:Connect(function(kind: any, a: any, b: any)
	local toasts = Toasts.get()
	if kind == "NotEnough" and type(a) == "number" then
		toasts.show(L("Notice.NotEnoughCash", { price = Ui.number(a) }), "error", "Cash")
	elseif kind == "BoughtTool" and type(a) == "string" then
		toasts.show(
			L("Notice.BoughtTool", { tool = L("Tool." .. a) }),
			"reward",
			TOOL_ICONS[a] or "Check",
			false,
			"purchase"
		)
	elseif kind == "BoughtUpgrade" and type(a) == "string" and type(b) == "string" then
		local name = L("Upgrade." .. a .. "." .. b .. ".Name")
		toasts.show(L("Notice.BoughtUpgrade", { name = name }), "reward", "Upgrade", false, "purchase")
	elseif kind == "BoughtBackpack" and type(a) == "number" then
		toasts.show(L("Notice.BoughtBackpack", { n = a }), "reward", "Backpack", false, "purchase")
	end
end)
