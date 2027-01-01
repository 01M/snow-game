--!strict
-- Состояние заказа общее. Для зачёта нужен проход по всей длине, а не просто большой объём среза.
local Routes = require(game:GetService("ReplicatedStorage"):WaitForChild("SnowGame"):WaitForChild("Routes"))
type Field = { x0: number, z0: number, res: number, nz: number, h: { number } }
type Row = { section: number, patch: number, z: number, offset: number, indices: { number } }

local RouteProgress = {}
local CLEAR_DEPTH = 0.16
local PATCH_COUNT = 9

-- Три коротких отрезка на каждый из трёх участков дорожки. Куча может стоять между рядами.
local function patchBit(along: number, length: number): number
	return 2 ^ math.clamp(math.floor(along * PATCH_COUNT / length), 0, PATCH_COUNT - 1)
end

-- Подготовить индексы один раз. Проходим только по 200-220 точкам текущего маршрута.
function RouteProgress.new(field: Field, folder: Instance, piles: Instance): (() -> ())?
	local route = Routes.byZone[folder.Name]
	if not route then
		return nil
	end
	local lanes = #route.tracks == 2
	local trackWidth = 2 * route.halfWidth + 1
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
		table.insert(rows, {
			section = Routes.section(route, z),
			patch = patchBit(k, route.length),
			z = z,
			offset = offset,
			indices = indices,
		})
	end

	local done = false
	folder:SetAttribute("RouteMask", 0)
	folder:SetAttribute("RoutePercent", 0)
	folder:SetAttribute("RouteLanes", if lanes then Vector2.zero else nil)
	folder:SetAttribute("RoutePatches", if lanes then nil else 0)
	return function()
		if done then
			return
		end
		local mask, complete = 7, 0
		local patches = 2 ^ PATCH_COUNT - 1
		local first, second = 0, 0
		local gap: Vector3? = nil
		local span: Vector2? = nil
		local pileGap: Vector3? = nil
		for _, row in rows do
			local worst, index = 0, 0
			local firstClear, secondClear = true, true
			for i, key in row.indices do
				local depth = field.h[key]
				if lanes and depth > CLEAR_DEPTH then
					if i <= trackWidth then
						firstClear = false
					else
						secondClear = false
					end
				end
				if depth > worst then
					worst = depth
					index = i
				end
			end
			if lanes then
				first += if firstClear then 1 else 0
				second += if secondClear then 1 else 0
			end
			-- Допускаем тонкий слой, включая края конуса. Один высокий поперечный вал всё ещё мешает.
			if worst > CLEAR_DEPTH then
				mask = bit32.band(mask, bit32.bnot(2 ^ (row.section - 1)))
				patches = bit32.band(patches, bit32.bnot(row.patch))
				if not gap then
					local track = math.ceil(index / trackWidth)
					gap = Vector3.new(route.tracks[track] + row.offset, 1, row.z)
					-- The distant card stays on the lane. Up close, frame only its uncleared cells.
					local left, right = math.huge, -math.huge
					for j = 1, trackWidth do
						if field.h[row.indices[(track - 1) * trackWidth + j]] > CLEAR_DEPTH then
							local x = gap.X - route.halfWidth + j - 1
							left, right = math.min(left, x), math.max(right, x)
						end
					end
					span = Vector2.new(left, right)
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
				patches = bit32.band(patches, bit32.bnot(patchBit(along, route.length)))
				pileGap = Vector3.new(math.round(p.X), 1, math.round(p.Z))
			end
		end
		done = mask == 7
		local percent = if done then 100 else math.min(99, math.floor(100 * complete / #rows))
		folder:SetAttribute("RouteGap", gap or pileGap)
		folder:SetAttribute("RouteSpan", if percent >= 75 then span else nil)
		folder:SetAttribute("RoutePile", if not gap and pileGap then true else nil)
		folder:SetAttribute("RoutePercent", percent)
		-- Колеи показывают срез поля. Кучи и возможность проезда по-прежнему проверяем для всего пути.
		if lanes then
			folder:SetAttribute("RouteLanes", Vector2.new(first / #rows, second / #rows))
		else
			folder:SetAttribute("RoutePatches", patches)
		end
		folder:SetAttribute("RouteMask", mask)
	end
end

return RouteProgress
