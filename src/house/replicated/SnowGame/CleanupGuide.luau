--!strict
-- Leave the middle of the cut clear so the player can see the snow.
local CrewFeedback = require(script.Parent:WaitForChild("CrewFeedback"))
local CleanupGuide = {}

-- nil progress is the zone's last patch, already gated by four quiet seconds.
-- Early route previews are an invitation to start, never a target at the feet.
function CleanupGuide.mode(
	distance: number,
	progress: number?,
	pile: boolean,
	wasNear: boolean,
	idle: number
): (string, boolean)
	local near = if progress == nil then 6 else 8
	local eligible = progress == nil or pile or progress >= 75
	if distance >= near + (if eligible and wasNear then 1 else 0) then
		return "card", false
	end
	if not eligible or idle < 1 then
		return "hidden", eligible
	end
	return "edges", true
end

-- Do not keep a stale position after pickup, merge or streaming. A moving
-- mound belongs to its pusher until it is released.
function CleanupGuide.pile(target: Vector3, parts: { Instance }): BasePart?
	for _, part in parts do
		if part:IsA("BasePart") and part:GetAttribute("Portions") and CrewFeedback.samePile(part.Position, target) then
			return if part:GetAttribute("PusherId") then nil else part
		end
	end
	return nil
end

type Surface = (Vector3) -> number?
type Floor = (number, number) -> number

-- RouteGap stays at the lane centre. Discard a span from a different lane
-- during replication. A single cell uses the same marks as a lone patch.
function CleanupGuide.row(center: Vector3, halfWidth: number, span: unknown): (Vector3, number?)
	if
		typeof(span) ~= "Vector2"
		or span.X > span.Y
		or span.X < center.X - halfWidth
		or span.Y > center.X + halfWidth
	then
		return center, halfWidth
	end
	local x = (span.X + span.Y) / 2
	return Vector3.new(x, center.Y, center.Z), if span.Y > span.X then (span.Y - span.X) / 2 else nil
end

-- Two short tapered strokes. Sample both ends on the displayed mesh, including
-- the stepped porch. A pile's rounded RouteGap and its elevated CleanupTarget
-- both resolve to the actual base of the mound before calling this function.
function CleanupGuide.stroke(
	center: Vector3,
	side: number,
	halfWidth: number?,
	radius: number?,
	surface: Surface,
	floorAt: Floor
): (Vector3, Vector3)
	local edge = if radius then radius * 1.1 + 0.1 elseif halfWidth then halfWidth + 0.5 else 0.66
	local function at(offset: number, lift: number): Vector3
		local p = center + Vector3.xAxis * (side * offset)
		return Vector3.new(p.X, math.max(floorAt(p.X, p.Z), surface(p) or -math.huge) + lift, p.Z)
	end
	-- On a pile both strokes point inward from outside the footprint.
	local outer = if radius then edge + 0.42 else edge
	return at(outer, 0.25), at(outer - 0.42, 0.09)
end

return CleanupGuide
