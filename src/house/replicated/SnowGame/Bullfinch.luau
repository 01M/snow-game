--!strict
-- Снегирь смотрит вдоль -Z. Начало координат на лапках, шарниры крыльев под серой мантией.
local V = Vector3.new
local C = CFrame.new
local R = CFrame.Angles
local rgb = Color3.fromRGB
local cap = rgb(26, 32, 42)
local flight = rgb(38, 45, 57)
local grey = rgb(111, 124, 143)
local pearl = rgb(235, 229, 213)

return function()
	local model = Instance.new("Model")
	model.Name = "Bullfinch"
	local parts: { BasePart } = {}
	local offsets: { CFrame } = {}
	local frames: { CFrame } = {}
	local function oval(name: string, color: Color3, size: Vector3, frame: CFrame)
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size
		part.Color = color
		part.Material = if name == "Eye"
				or name == "Bill"
				or name == "Glint"
			then Enum.Material.SmoothPlastic
			else Enum.Material.Snow
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.CastShadow = name == "Breast"
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
		part.Parent = model
		table.insert(parts, part)
		table.insert(offsets, frame)
	end

	oval("Rump", pearl, V(0.476, 0.37, 0.7), C(0, 0.318, 0.145) * R(-0.16, 0, 0))
	oval("Breast", rgb(203, 65, 45), V(0.575, 0.592, 0.685), C(0, 0.447, -0.104) * R(0.51, 0, 0))
	oval("Mantle", grey, V(0.54, 0.39, 0.72), C(0, 0.562, 0.104) * R(0.46, 0, 0))
	for _, side in { -1, 1 } do
		oval("Tail", flight, V(0.151, 0.076, 0.68), C(side * 0.063, 0.308, 0.583) * R(0.12, side * 0.09, 0))
	end
	local neck = #parts + 1
	oval("Crown", cap, V(0.451, 0.355, 0.461), C(0, 0.08, -0.014) * R(0.23, 0, 0))
	oval("Bib", cap, V(0.315, 0.21, 0.2), C(0, -0.025, -0.142))
	oval("Bill", rgb(47, 48, 54), V(0.126, 0.093, 0.191), C(0, 0.004, -0.244) * R(-0.19, 0, 0))
	for _, side in { -1, 1 } do
		oval("Eye", rgb(9, 11, 17), V(0.056, 0.069, 0.067), C(side * 0.169, 0.067, -0.148))
		oval("Glint", pearl, V(0.016, 0.017, 0.017), C(side * 0.185, 0.08, -0.17))
	end
	local feet = #parts + 1
	for _, side in { -1, 1 } do
		oval("Leg", flight, V(0.035, 0.227, 0.035), C(side * 0.102, 0.095, 0.007) * R(0.31, 0, 0))
		oval("Toes", flight, V(0.051, 0.035, 0.189), C(side * 0.102, 0.012, -0.04) * R(0, -side * 0.16, 0))
	end
	local wings = #parts + 1
	for _ = 1, 2 do
		oval("Coverts", grey, V(0.314, 0.142, 0.592), C(0, 0, 0.185))
		oval("Secondaries", flight, V(0.315, 0.083, 0.538), C(0, 0.017, 0.429))
		oval("Primaries", cap, V(0.208, 0.056, 0.531), C(0, 0.006, 0.539))
		oval("Bar", pearl, V(0.292, 0.049, 0.086), C(0, 0.055, 0.283))
	end
	local right = wings + (#parts - wings + 1) / 2
	local function wing(side: number, spread: number, beat: number): CFrame
		return C(side * 0.243, 0.529, -0.089)
			* R(0.36 * (1 - spread), 0, side * beat)
			* R(0, side * (1.425 * spread - 0.09), 0)
			* R(0, 0, -side * 1.3 * (1 - spread))
	end
	local function pose(base: CFrame, spread: number, beat: number, turn: number)
		local neckFrame = base * C(0, 0.628, -0.211) * R(0.08, turn, 0)
		local legs = base * C(0, 0.185, 0) * R(-spread * 1.39, 0, 0) * C(0, -0.185, 0)
		local leftWing = base * wing(-1, spread, beat)
		local rightWing = base * wing(1, spread, beat)
		local joint = base
		for i, offset in offsets do
			if i == neck then
				joint = neckFrame
			elseif i == feet then
				joint = legs
			elseif i == wings then
				joint = leftWing
			elseif i == right then
				joint = rightWing
			end
			frames[i] = joint * offset
		end
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	return model, pose
end
