--!strict
-- На каждой дорожке три участка. Порядок от тротуара к крыльцу или от бампера к улице.
export type Route = {
	center: number,
	startZ: number,
	step: number,
	length: number,
	tracks: { number },
	halfWidth: number,
}
local routes: { [string]: Route } = {
	Yard = { center = 0, startZ = 30, step = -1, length = 73, tracks = { 0 }, halfWidth = 1 },
	Driveway = { center = 42.5, startZ = -19, step = 1, length = 50, tracks = { 40.5, 44.5 }, halfWidth = 0.5 },
}

local Routes = { byZone = routes }
function Routes.section(route: Route, z: number): number
	local row = (z - route.startZ) * route.step
	return math.clamp(math.floor(row * 3 / route.length) + 1, 1, 3)
end

-- Вес следа только для рендера. У колеи тёмный край, на дорожке виден примятый снег.
function Routes.imprint(route: Route, x: number, z: number): number
	local row = (z - route.startZ) * route.step
	if row < 0 or row >= route.length then
		return 0
	end
	for _, track in route.tracks do
		if math.abs(x - track) <= route.halfWidth + 0.01 then
			if #route.tracks == 2 then
				return if math.floor(row) % 3 == 0 then 0.6 else 1
			end
			return if math.abs(x) < 0.5 then 0.33 else 0.58
		end
	end
	return 0
end

return Routes
