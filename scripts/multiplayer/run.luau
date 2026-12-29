--!strict
-- Edit Command Bar, after installing the matching local fixtures.
local count = 4 -- House also supports a pair. Lobby needs a passenger after the handover.
local place = ({ [77433112786408] = "house", [91608833946402] = "lobby" })[game.PlaceId]
local tests = game:GetService("StudioTestService")
assert(place and tests.EditModeActive and game:GetService("RunService"):IsEdit(), "Use Edit in the expected place")
assert(count == 2 or count == 4, "Run a pair or a full truck")
assert(
	game.ServerScriptService:FindFirstChild("CrewCheck")
		and game.StarterPlayer.StarterPlayerScripts:FindFirstChild("CrewCheck"),
	"Wait for Rojo"
)
assert(workspace:GetAttribute("TestSave") == nil, "Start with a clean place")
workspace:SetAttribute("TestSave", true)
local ok, result = pcall(function()
	return tests:ExecuteMultiplayerTestAsync(count, { scenario = "SCS-crew", place = place, count = count })
end)
workspace:SetAttribute("TestSave", nil)
assert(ok and type(result) == "string" and result:sub(1, 4) == "PASS", tostring(result))
print(result)
