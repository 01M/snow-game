--!strict
-- Один снимок задания для позднего входа, метки, снега, погоды и HUD.
local HttpService = game:GetService("HttpService")
local Weather = {
	Power = 1.5,
	BoostSeconds = 45,
	colors = {
		Thaw = Color3.fromRGB(255, 191, 64),
		Gust = Color3.fromRGB(62, 177, 255),
		Aurora = Color3.fromRGB(64, 248, 183),
	} :: { [string]: Color3 },
}

export type Event = {
	id: number,
	kind: string,
	zone: string,
	phase: string,
	endsAt: number,
	step: number,
	steps: number,
	count: number,
	goal: number,
	x: number,
	z: number,
	span: number,
	alongX: boolean,
	radius: number,
}

function Weather.read(): Event?
	local data = workspace:GetAttribute("SnowEvent")
	return if type(data) == "string" then HttpService:JSONDecode(data) else nil
end

-- Расстояние до отрезка. Нулевой отрезок даёт круг, остальные — полосу со скруглёнными краями.
function Weather.distanceSquared(e: Event, x: number, z: number): number
	local dx, dz = math.abs(x - e.x), math.abs(z - e.z)
	if e.alongX then
		dx = math.max(0, dx - e.span)
	else
		dz = math.max(0, dz - e.span)
	end
	return dx * dx + dz * dz
end

-- У клиента и сервера одна сетка и одна граница. Возвращаем только задетые точки.
function Weather.points(e: Event, x0: number, z0: number, nx: number, nz: number, res: number): { [number]: boolean }
	local w = e.radius + (if e.alongX then e.span else 0)
	local d = e.radius + (if e.alongX then 0 else e.span)
	local indices = {}
	local minZ = math.max(0, math.ceil((e.z - d - z0) / res))
	local maxZ = math.min(nz - 1, math.floor((e.z + d - z0) / res))
	for ix = math.max(0, math.ceil((e.x - w - x0) / res)), math.min(nx - 1, math.floor((e.x + w - x0) / res)) do
		for iz = minZ, maxZ do
			if Weather.distanceSquared(e, x0 + ix * res, z0 + iz * res) <= e.radius * e.radius then
				indices[ix * nz + iz + 1] = true
			end
		end
	end
	return indices
end
return Weather
