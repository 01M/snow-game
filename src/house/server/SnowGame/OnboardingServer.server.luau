--!strict
local Players = game:GetService("Players")
local Onboarding = require(script.Parent:WaitForChild("Onboarding"))

while workspace:GetAttribute("MatchState") ~= "finished" do
	task.wait(0.25)
	for _, player in Players:GetPlayers() do
		Onboarding.update(player)
	end
end
