--!strict
-- Один общий бросок за смену. Каток не участвует в обязательных заказах, выплатах и открытии ворот.
local Rink = require(game:GetService("ReplicatedStorage"):WaitForChild("SnowGame"):WaitForChild("Rink"))
type Field = { x0: number, z0: number, res: number, nz: number, h: { number } }
local RinkLane = {}

function RinkLane.gap(field: Field, piles: Instance): (Vector3?, boolean)
	local z = Rink.Start.Z
	local first = math.round((Rink.Start.X - field.x0) / field.res)
	local last = math.round((Rink.Net.X - field.x0) / field.res)
	local center = math.round((z - field.z0) / field.res)
	local margin = math.max(1, math.round(1 / field.res))
	for ix = first, last do
		for iz = center - margin, center + margin do
			if field.h[ix * field.nz + iz + 1] > 0.16 then
				return Vector3.new(field.x0 + ix * field.res, 1, field.z0 + iz * field.res), false
			end
		end
	end
	for _, pile in piles:GetChildren() do
		if pile:IsA("BasePart") and (tonumber(pile:GetAttribute("Portions")) or 0) > 0 then
			local p = pile.Position
			local dx = p.X - math.clamp(p.X, Rink.Start.X, Rink.Net.X)
			if dx * dx + (p.Z - z) ^ 2 <= (1 + pile.Size.X * 0.35) ^ 2 then
				return p, true
			end
		end
	end
	return nil, false
end

function RinkLane.new(field: Field, zone: Instance, piles: Instance): () -> ()
	local home = workspace:FindFirstChild("Homestead")
	local rink = home and home:FindFirstChild("Rink")
	local glass = rink and rink:FindFirstChild("PondGlass")
	local estate = workspace:FindFirstChild("AlpineEstate")
	if not glass or not glass:IsA("BasePart") or not estate or not estate:FindFirstChild("Goal") then
		return function() end
	end
	local state = zone:WaitForChild("State") :: StringValue
	local spot = Instance.new("Attachment")
	spot.Name = "Faceoff"
	spot.Parent = glass
	-- В первом лице взгляд направлен на ворота. Кнопка чуть выше льда оставляет шайбу внизу кадра.
	spot.WorldPosition = Rink.Start + Vector3.yAxis * 2.1
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Shoot"
	prompt.Enabled = false
	prompt.MaxActivationDistance = 7
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("LocaleAction", "Rink.Shoot")
	prompt:AddTag("Localized")
	prompt.Parent = spot

	local function update()
		if zone:GetAttribute("RinkShotAt") or state.Value ~= "active" then
			prompt.Enabled = false
			return
		end
		local gap, pile = RinkLane.gap(field, piles)
		zone:SetAttribute("RinkGap", gap)
		zone:SetAttribute("RinkPile", pile)
		zone:SetAttribute("RinkOpen", gap == nil)
		prompt.Enabled = gap == nil
	end
	state.Changed:Connect(update)
	prompt.Triggered:Connect(function(player)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if
			not prompt.Enabled
			or not root
			or not root:IsA("BasePart")
			or not humanoid
			or humanoid.Health <= 0
			or (root.Position - spot.WorldPosition).Magnitude > prompt.MaxActivationDistance + 1
			or workspace:GetAttribute("MatchState") ~= "playing"
		then
			return
		end
		-- За полсекунды между общими проверками на лёд могли вытолкнуть кучу.
		update()
		if prompt.Enabled then
			prompt.Enabled = false
			zone:SetAttribute("RinkShotAt", workspace:GetServerTimeNow() + 0.12)
		end
	end)
	return update
end

return RinkLane
