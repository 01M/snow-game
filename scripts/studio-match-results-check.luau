--!strict
-- Read only. Run on the House Studio client once the TestSave results have counted up.
-- In a fresh solo run or a full crew with no departures, departedCut must be zero.
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsRunning() and run:IsClient(), "Studio client only")
assert(
	workspace:GetAttribute("TestSave") == true and workspace:GetAttribute("MatchState") == "finished",
	"Finish TestSave"
)
local players = game:GetService("Players")
local player = players.LocalPlayer
local shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local L = require(shared:WaitForChild("Locale")).t
local number = require(shared:WaitForChild("Ui")).number
local gui = player:WaitForChild("PlayerGui"):FindFirstChild("MatchEndGui")
assert(gui and gui:IsA("ScreenGui") and gui.Enabled, "Open the match results")

local function label(parent: Instance, name: string, expected: string?): string
	local item = parent:FindFirstChild(name, true)
	assert(item and item:IsA("TextLabel") and item.Visible, "Missing " .. name)
	assert(item.Text ~= "" and not string.find(item.Text, "{", 1, true), item:GetFullName())
	if expected then
		assert(item.Text == expected, item:GetFullName() .. " expected " .. expected .. ", got " .. item.Text)
	end
	assert(item.TextFits, item:GetFullName() .. " does not fit: " .. item.Text)
	return item.Text
end

local function count(p: Player, key: string): number
	return (p:GetAttribute(key) or 0) :: number
end

local totals = assert(gui:FindFirstChild("Totals", true))
local function card(name: string, value: string, detail: string)
	local row = assert(totals:FindFirstChild(name))
	label(row, "Value", value)
	label(row, "Caption", nil)
	label(row, "Detail", detail)
end
local sold = count(player, "SnowSold") + count(player, "MatchEndSold")
local finds, tasks = count(player, "FindCash"), count(player, "TaskCash")
local sales = count(player, "MatchCashEarned") - finds
assert(sales >= 0, "Finds exceed total earnings")
card("Snow", number(count(player, "SnowCut")), L("MatchEnd.Delivered", { n = number(sold) }))
card("Cash", number(sales + tasks + finds), L("MatchEnd.Reset"))
card("Crystals", "+" .. number(count(player, "MatchCrystals")), L("MatchEnd.Keep"))
label(
	gui,
	"CashBreakdown",
	L("MatchEnd.CashBreakdown", { snow = number(sales), finds = number(finds), tasks = number(tasks) })
)

local present, presentHelp = 0, 0
for _, p in players:GetPlayers() do
	local row = assert(gui:FindFirstChild("Player_" .. p.UserId, true))
	local cut, help = count(p, "SnowCut"), count(p, "MatchAssisted")
	present += cut
	presentHelp += help
	label(
		row,
		"Contribution",
		L(if help > 0 then "MatchEnd.Mixed" else "MatchEnd.Cut", { n = number(cut), help = number(help) })
	)
	local choice = p:GetAttribute("EndChoice")
	local save = p:GetAttribute("MatchSaveStatus")
	label(
		row,
		"Decision",
		L(
			if save == "Failed"
				then "MatchEnd.ChoiceFailed"
				elseif save == "Saving" then "MatchEnd.ChoiceSaving"
				elseif choice == "again" and save == "Saved" then "MatchEnd.ChoiceReady"
				elseif choice == "again" then "MatchEnd.ChoiceAgain"
				elseif choice == "lobby" then "MatchEnd.ChoiceLobby"
				else "MatchEnd.ChoicePending"
		)
	)
end
local total = workspace:GetAttribute("TeamSnow")
assert(type(total) == "number" and total >= present, "Team credit below present players")
local assisted = workspace:GetAttribute("TeamAssisted")
assert(type(assisted) == "number" and assisted >= presentHelp, "Team assistance below present players")
label(
	gui,
	"TeamSnow",
	L(if assisted > 0 then "MatchEnd.TeamWork" else "MatchEnd.TeamSnow", {
		n = number(total),
		help = number(assisted),
	})
)
local offered = workspace:GetAttribute("ReplayOfferedTotal")
local final = workspace:GetAttribute("FinalReplayVotes")
local yes = if final ~= nil then final else workspace:GetAttribute("PlayAgainVotes")
assert(type(offered) == "number" and type(yes) == "number" and yes >= 0 and yes <= offered, "Invalid ballot")
label(
	gui,
	"TeamHeading",
	if offered > 1
		then L(if final ~= nil then "MatchEnd.FinalVotes" else "MatchEnd.Team", { n = yes, m = offered })
		else L("MatchEnd.TeamHeading")
)
local retry
if player:GetAttribute("MatchSaveStatus") == "Failed" then
	local choice = player:GetAttribute("EndChoice")
	assert(choice == "again" or choice == "lobby", "Retry needs a destination")
	retry = L(if choice == "again" then "MatchEnd.RetryAgainHint" else "MatchEnd.RetryLobbyHint")
	label(assert(gui:FindFirstChild("PlayAgain", true)), "Text", L("MatchEnd.RetrySave"))
end
local hint = label(gui, "DecisionHint", retry)
return {
	team = total,
	assisted = assisted,
	departedHelp = assisted - presentHelp,
	votes = yes,
	offered = offered,
	present = present,
	departedCut = total - present,
	sold = sold,
	sales = sales,
	finds = finds,
	tasks = tasks,
	hint = hint,
}
