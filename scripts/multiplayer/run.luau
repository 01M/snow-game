--!strict
-- Edit Command Bar, after installing the matching local fixtures.
local count = 4 -- House also supports a pair. Lobby needs a passenger after the handover.
local pair = "together" -- House pair: "together", "split" or "disconnect" after voting.
local place = ({ [77433112786408] = "house", [91608833946402] = "lobby" })[game.PlaceId]
local tests = game:GetService("StudioTestService")
assert(place and tests.EditModeActive and game:GetService("RunService"):IsEdit(), "Use Edit in the expected place")
assert(count == 2 or count == 4, "Run a pair or a full truck")
assert(
	pair == "together" or (pair == "split" or pair == "disconnect") and place == "house" and count == 2,
	"Invalid pair scenario"
)
assert(
	game.ServerScriptService:FindFirstChild("CrewCheck")
		and game.StarterPlayer.StarterPlayerScripts:FindFirstChild("CrewCheck"),
	"Wait for Rojo"
)
assert(
	workspace:GetAttribute("TestSave") == nil and workspace:GetAttribute("TestSaveDeparture") == nil,
	"Start with a clean place"
)
local departure = place == "house" and count == 2 -- Set false with "together" to check a Full pair.
workspace:SetAttribute("TestSave", true)
if departure then
	workspace:SetAttribute("TestSaveDeparture", true)
end
local ok, result = pcall(function()
	return tests:ExecuteMultiplayerTestAsync(
		count,
		{ scenario = "SCS-crew", place = place, count = count, departure = departure, pair = pair }
	)
end)
if departure then
	workspace:SetAttribute("TestSaveDeparture", nil)
end
workspace:SetAttribute("TestSave", nil)
assert(ok and type(result) == "string" and result:sub(1, 4) == "PASS", tostring(result))
print(result)
