--!strict
-- Одна проба на UserId в течение жизни матча. Даже истёкший срок помнит выдачу.
-- Время передаёт сервер. В профиле и списке купленных инструментов проба не появляется.
local VacuumTrial = {}

export type Context = {
	owned: boolean,
	unlocked: boolean,
	crew: number,
	work: number,
}
export type State = "ready" | "active" | "done"

function VacuumTrial.new(duration: number, minimum: number)
	local deadlines: { [number]: number } = {}

	local function state(id: number, now: number, context: Context): (State?, number?)
		if context.owned then
			return nil, nil
		end
		local deadline = deadlines[id]
		if deadline then
			-- Уход напарника не прерывает уже начатую пробу.
			if now < deadline then
				return "active", deadline
			end
			return "done", nil
		end
		if context.unlocked and context.crew >= 2 and context.work >= minimum then
			return "ready", nil
		end
		return nil, nil
	end

	local function claim(id: number, now: number, context: Context): number?
		if state(id, now, context) ~= "ready" then
			return nil
		end
		deadlines[id] = now + duration
		return deadlines[id]
	end

	local function active(id: number, now: number): boolean
		local deadline = deadlines[id]
		return deadline ~= nil and now < deadline
	end

	-- Окончательно закрыть начатую пробу. В том числе на время повторного применения снимка.
	local function purchase(id: number)
		if deadlines[id] then
			deadlines[id] = 0
		end
	end

	return { state = state, claim = claim, active = active, purchase = purchase }
end

return VacuumTrial
