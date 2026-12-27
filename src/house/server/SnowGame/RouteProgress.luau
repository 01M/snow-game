--!strict
-- Состояние заказа общее. Для зачёта нужен проход по всей длине, а не просто большой объём среза.
local Routes = require(game:GetService("ReplicatedStorage"):WaitForChild("SnowGame"):WaitForChild("Routes"))
type Field = { x0: number, z0: number, res: number, nz: number, h: { number } }
type Row = { section: number, z: number, offset: number, indices: { number } }

local RouteProgress = {}

-- Подготовить индексы один раз. Проходим только по 200-220 точкам текущего маршрута.
function RouteProgress.new(field: Field, folder: Instance, piles: Instance): (() -> ())?
	local route = Routes.byZone[folder.Name]
	if not route then
		return nil
	end
	local rows: { Row } = {}
	for k = 0, route.length - 1 do
		local z = route.startZ + k * route.step
		local offset = Routes.offset(route, z)
		local iz = math.round((z - field.z0) / field.res)
		local indices = {}
		for _, track in route.tracks do
			for x = track - route.halfWidth, track + route.halfWidth do
				local ix = math.round((x + offset - field.x0) / field.res)
				table.insert(indices, ix * field.nz + iz + 1)
			end
		end
		table.insert(rows, { section = Routes.section(route, z), z = z, offset = offset, indices = indices })
	end

	local done = false
	folder:SetAttribute("RouteMask", 0)
	folder:SetAttribute("RoutePercent", 0)
	return function()
		if done then
			return
		end
		local mask, complete = 7, 0
		local gap: Vector3? = nil
		local pileGap: Vector3? = nil
		for _, row in rows do
			local worst, index = 0, 0
			for i, key in row.indices do
				local depth = field.h[key]
				if depth > worst then
					worst = depth
					index = i
				end
			end
			-- Допускаем тонкий слой, включая края конуса. Один высокий поперечный вал всё ещё мешает.
			if worst > 0.16 then
				mask = bit32.band(mask, bit32.bnot(2 ^ (row.section - 1)))
				if not gap then
					local track = math.ceil(index / (2 * route.halfWidth + 1))
					gap = Vector3.new(route.tracks[track] + row.offset, 1, row.z)
				end
			else
				complete += 1
			end
		end
		-- Движок может снять слой полностью, но оставить саму кучу посреди пути.
		for _, pile in piles:GetChildren() do
			if not pile:IsA("BasePart") or not pile:GetAttribute("Portions") then
				continue
			end
			local p = pile.Position
			local along = (p.Z - route.startZ) * route.step
			local half = route.tracks[#route.tracks] - route.center + route.halfWidth
			if
				along >= -0.5
				and along < route.length - 0.5
				and math.abs(p.X - route.center - Routes.offset(route, p.Z)) <= half + pile.Size.X * 0.35
			then
				local section = Routes.section(route, p.Z)
				mask = bit32.band(mask, bit32.bnot(2 ^ (section - 1)))
				pileGap = Vector3.new(math.round(p.X), 1, math.round(p.Z))
			end
		end
		done = mask == 7
		local percent = if done then 100 else math.min(99, math.floor(100 * complete / #rows))
		folder:SetAttribute("RouteGap", gap or pileGap)
		folder:SetAttribute("RoutePile", if not gap and pileGap then true else nil)
		folder:SetAttribute("RoutePercent", percent)
		folder:SetAttribute("RouteMask", mask)
	end
end

return RouteProgress
