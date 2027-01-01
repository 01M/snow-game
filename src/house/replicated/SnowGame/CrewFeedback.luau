--!strict
-- Display rules only. A replay vote, a confirmed save and an arrival are three separate facts.
local CrewFeedback = {}

-- A moving pile belongs under its current driver's marker. A released one can contain
-- several cutters' snow (zero). A missing source is not proof of a handoff.
function CrewFeedback.offersHelp(viewer: number, driver: unknown, source: unknown): boolean
	if driver ~= nil then
		return typeof(driver) == "number" and driver ~= viewer
	end
	return typeof(source) == "number" and source ~= viewer
end

-- Route markers use rounded ground coordinates plus a separate height offset.
function CrewFeedback.samePile(pile: Vector3, marker: Vector3): boolean
	return (pile.X - marker.X) ^ 2 + (pile.Z - marker.Z) ^ 2 <= 1
end

function CrewFeedback.decision(choice: string?, save: string?): (string, string)
	if save == "Failed" then
		return "MatchEnd.ChoiceFailed", "Question"
	elseif save == "Saving" then
		return "MatchEnd.ChoiceSaving", "Clock"
	elseif choice == "lobby" then
		return "MatchEnd.ChoiceLobby", "Leave"
	elseif choice == "again" then
		if save == "Saved" then
			return "MatchEnd.ChoiceReady", "Check"
		end
		return "MatchEnd.ChoiceAgain", "Play"
	end
	return "MatchEnd.ChoicePending", "Clock"
end

-- A zero at voting close is a real decision. Ignore subsequent changes to the live count.
function CrewFeedback.tally(votes: number, active: number, offered: number?, final: number?): (number, number)
	local count = final or votes
	return count, math.max(offered or 0, active, count)
end

function CrewFeedback.hint(again: boolean, votes: number, total: number, otherOrder: boolean?): string?
	if total <= 1 or (not again and (votes == 0 or otherOrder)) then
		return nil
	end
	if again then
		return if votes > 1 then "MatchEnd.JoinedHint" else "MatchEnd.FirstVote"
	end
	return "MatchEnd.Invited"
end

return CrewFeedback
