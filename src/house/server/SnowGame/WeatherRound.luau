--!strict
-- Три необязательных события за матч. Сервер засчитывает только новый срез карты высот.
local Weather = require(game:GetService("ReplicatedStorage"):WaitForChild("SnowGame"):WaitForChild("Weather"))
type Event = Weather.Event
type Field = { x0: number, z0: number, nx: number, nz: number, res: number, h: { number } }
type Zone = {
	config: { Name: string },
	state: string,
	cleared: boolean,
	fields: { Field },
	score: IntValue,
	portions: number,
	portionVolume: number,
}
type Job = { kind: string, trigger: number, goal: number, seconds: number }
type Mask = { [number]: boolean }
local WeatherRound = {}

-- Центры находятся на открытом снегу, в стороне от стен и печки. Случайный порядок
-- даёт разные полосы на лужайке и разные цепочки за домом.
local centers: { [string]: { x: { number }, z: { number } } } = {
	Yard = { x = { -14, 0, 14 }, z = { -17, 0, 17 } },
	Driveway = { x = { 42.5 }, z = { -4, 5, 15 } },
	SideYard = { x = { -49, -43 }, z = { -58, -35, -13, 8 } },
	Backyard = { x = { -48, -32, -16, 0, 16, 32, 48 }, z = { -129, -112, -95 } },
}

local function chooseSpot(e: Event, zone: Zone, random: Random, goal: number, used: { Vector2 }): Mask?
	local field = zone.fields[1]
	local grid = centers[e.zone]
	local order: { Vector2 } = {}
	for _, x in grid.x do
		for _, z in grid.z do
			local v = Vector2.new(x, z)
			if not table.find(used, v) then
				table.insert(order, v)
			end
		end
	end
	random:Shuffle(order)
	local last = used[#used]
	if last then
		-- Ближайший новый огонь, с выбором из нескольких соседей.
		local function nearby(p: Vector2): number
			return math.floor((p - last).Magnitude / 15)
		end
		table.sort(order, function(a, b)
			return nearby(a) < nearby(b)
		end)
	end
	local best: Mask? = nil
	local bestGoal = 0
	for _, v in order do
		e.x, e.z = v.X, v.Y
		local points = Weather.points(e, field.x0, field.z0, field.nx, field.nz, field.res)
		local sum = 0
		for i in points do
			sum += field.h[i]
		end
		-- Не требуем вылизать край, даже если снег успели снять до события.
		local achievable = math.min(goal, math.floor(0.52 * sum / zone.portionVolume))
		if achievable > bestGoal then
			best, bestGoal = points, achievable
			used[e.step] = v
			if achievable == goal then
				break
			end
		end
	end
	if not best or bestGoal < 3 then
		return nil
	end
	e.x, e.z = used[e.step].X, used[e.step].Y
	e.goal, e.count = bestGoal, 0
	return best
end

function WeatherRound.new(random: Random, publish: (Event?) -> ())
	local first = random:NextInteger(1, 2) == 1
	local middle = if random:NextInteger(1, 2) == 1 then "Driveway" else "SideYard"
	local jobs: { [string]: Job } = {
		Yard = {
			kind = if first then "Thaw" else "Gust",
			trigger = random:NextNumber(0.17, 0.28),
			goal = 14,
			seconds = 80,
		},
		[middle] = {
			kind = if first then "Gust" else "Thaw",
			trigger = random:NextNumber(0.14, 0.29),
			goal = 24,
			seconds = 65,
		},
		Backyard = { kind = "Aurora", trigger = random:NextNumber(0.20, 0.36), goal = 9, seconds = 95 },
	}
	local current: Event? = nil
	local active: Zone? = nil
	local mask: Mask? = nil
	local used: { Vector2 } = {}
	local serial, removed, nextGoal = 0, 0, 0
	local dirty = false
	local round = {}

	local function send()
		dirty = false
		publish(current)
	end
	function round.stop()
		if not current then
			return
		end
		current, active, mask = nil, nil, nil
		send()
	end
	local function begin(zone: Zone, job: Job, now: number)
		local name = zone.config.Name
		local lane = job.kind == "Gust"
		local aurora = job.kind == "Aurora"
		local e: Event = {
			id = serial + 1,
			kind = job.kind,
			zone = name,
			phase = "active",
			endsAt = now + job.seconds,
			step = 1,
			steps = if aurora then 3 else 1,
			count = 0,
			goal = job.goal,
			x = 0,
			z = 0,
			span = if lane then (if name == "Driveway" then 9 else 12) else 0,
			alongX = lane and name == "Yard",
			radius = if aurora then 7 elseif lane then 5 elseif name == "Driveway" then 9 else 11,
		}
		table.clear(used)
		mask = chooseSpot(e, zone, random, job.goal, used)
		if mask then
			serial, removed, nextGoal = e.id, 0, job.goal
			current, active = e, zone
			send()
		end
	end

	-- Полсекунды между проверками. Переход на новый огонь и выигрыш сообщаем сразу.
	function round.update(zones: { Zone }, now: number)
		local e = current
		if e then
			if now >= e.endsAt or (active and (active.state ~= "active" or active.cleared)) then
				round.stop()
			elseif dirty then
				send()
			end
			return
		end
		for _, zone in zones do
			local name = zone.config.Name
			local job = jobs[name]
			if job and zone.state == "active" and not zone.cleared then
				local share = zone.score.Value / zone.portions
				if share >= job.trigger then
					jobs[name] = nil
					if share < 0.78 then
						begin(zone, job, now)
					end
					return
				end
			end
		end
	end

	function round.power(now: number): number
		local e = current
		return if e and e.phase == "boost" and now < e.endsAt then Weather.Power else 1
	end
	function round.target(field: Field, now: number): Mask?
		if active and active.fields[1] == field and current and now < current.endsAt then
			return mask
		end
		return nil
	end
	function round.record(points: Mask, amount: number, now: number)
		local e, zone = current, active
		if not e or not zone or mask ~= points or now >= e.endsAt or amount <= 0 then
			return
		end
		removed += amount
		local count = math.floor(removed + 1e-6)
		if count <= e.count then
			return
		end
		e.count = math.min(count, e.goal)
		dirty = true
		if e.count < e.goal then
			return
		end
		if e.step < e.steps then
			e.step += 1
			mask = chooseSpot(e, zone, random, nextGoal, used)
			if mask then
				removed = 0
				send()
				return
			end
			-- За время работы другие игроки могли расчистить все оставшиеся площадки.
			e.step -= 1
			e.steps = e.step
		end
		e.phase = "boost"
		e.endsAt = now + Weather.BoostSeconds
		active, mask = nil, nil
		send()
	end
	return round
end
return WeatherRound
