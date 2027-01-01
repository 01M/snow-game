--!strict
-- Server or client. No player, profile or world mutations.
local feedback = require(game.ReplicatedStorage:WaitForChild("SnowGame"):WaitForChild("CrewFeedback"))
local viewer, other = -1, -2
assert(not feedback.offersHelp(viewer, viewer, other), "Don't ask the driver to help")
assert(feedback.offersHelp(viewer, other, viewer), "A teammate is pushing")
assert(not feedback.offersHelp(viewer, nil, viewer), "Solo pile")
assert(not feedback.offersHelp(viewer, nil, nil), "No known source")
assert(not feedback.offersHelp(viewer, nil, "bad"), "Malformed source")
assert(feedback.offersHelp(viewer, nil, other), "Dropped pile")
assert(feedback.offersHelp(viewer, nil, 0), "Dropped mixed pile")
assert(feedback.samePile(Vector3.new(1.48, 0.5, 2.51), Vector3.new(1, 5.4, 3)), "Rounded route target")
assert(not feedback.samePile(Vector3.new(2.4, 0.5, 3), Vector3.new(1, 5.4, 3)), "Different pile")

local function status(choice: string?, saved: string?, key: string, icon: string)
	local label, mark = feedback.decision(choice, saved)
	assert(label == "MatchEnd.Choice" .. key and mark == icon, key)
end
status(nil, nil, "Pending", "Clock")
status("again", nil, "Again", "Play")
for _, choice in { "lobby", "again" } do
	status(choice, "Saving", "Saving", "Clock")
	status(choice, "Failed", "Failed", "Question")
end
status("again", "Saved", "Ready", "Check")
status("lobby", "Saved", "Lobby", "Leave")

local function tally(
	votes: number,
	active: number,
	offered: number?,
	final: number?,
	expected: number,
	original: number
)
	local n, m = feedback.tally(votes, active, offered, final)
	assert(n == expected and m == original, "Vote snapshot")
end
tally(1, 2, nil, nil, 1, 2)
tally(1, 1, 2, nil, 1, 2)
tally(3, 3, 4, nil, 3, 4)
tally(0, 0, 4, 3, 3, 4)
tally(1, 1, 2, 0, 0, 2)
tally(0, 0, 2, 2, 2, 2)
assert(feedback.hint(false, 0, 1) == nil, "Solo keeps next goal")
assert(feedback.hint(false, 0, 2) == nil, "No invitation yet")
assert(feedback.hint(false, 1, 2, true) == nil, "Keep the incompatible order reminder")
assert(feedback.hint(true, 1, 2, true) == "MatchEnd.FirstVote")
assert(feedback.hint(false, 1, 2) == "MatchEnd.Invited")
assert(feedback.hint(true, 1, 2) == "MatchEnd.FirstVote")
assert(feedback.hint(true, 2, 4) == "MatchEnd.JoinedHint")
return "OK: moving, released and mixed piles, partial replay, vote cancellation and teammate saves"
