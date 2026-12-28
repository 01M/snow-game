--!strict
-- Lobby Edit, after the alpine village. Run with REMOVE = true to restore the previous sky.
local REMOVE = false
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsEdit() and game.PlaceId == 91608833946402, "Lobby Edit only")
local scene = workspace.WinterHarbor
assert(scene:GetAttribute("AlpineRevision") == 1, "Install the alpine village first")
local storage = game:GetService("ServerStorage")
local light = game:GetService("Lighting")
local sky: any = light.WinterSky
local air: any = light.Atmosphere
assert(sky:IsA("Sky") and air:IsA("Atmosphere"), "Check WinterSky and Atmosphere")
for _, item in light:GetChildren() do
	assert(not item:IsA("Sky") or item == sky, "Unexpected second sky")
end

-- Columns are the previous and current asset IDs, indexed by Studio property.
local faces = {
	SkyboxFt = { "rbxassetid://74490128360480", "rbxassetid://116697100236423" },
	SkyboxBk = { "rbxassetid://136718126456723", "rbxassetid://107400696920523" },
	SkyboxLf = { "rbxassetid://85204550347756", "rbxassetid://96953538768308" },
	SkyboxRt = { "rbxassetid://106007898161536", "rbxassetid://117128476694921" },
	SkyboxUp = { "rbxassetid://121405185601503", "rbxassetid://113811124171328" },
	SkyboxDn = { "rbxassetid://97107397169298", "rbxassetid://138259992153696" },
}
-- Yaw keeps the clouds continuous across Studio's two rotated polar faces.
local rotation = Vector3.new(4, -90, 0)
local airSettings: { [string]: any } = {
	Density = 0.261,
	Haze = 2.015,
	Glare = 0.52,
	Offset = 0.019,
	Color = Color3.fromRGB(230, 239, 255),
	Decay = Color3.fromRGB(240, 232, 218),
}
local archiveName = "_HarborSkyRollback"
local archive = storage:FindFirstChild(archiveName)
local revision = scene:GetAttribute("SkyRevision")
if REMOVE then
	assert(scene:GetAttribute("ValleyRevision") == nil, "Remove High Valley first")
end
assert(revision == nil or revision == 1, "Unknown sky revision")
local installed = revision == 1
local previous: any = archive and archive:FindFirstChild("WinterSky")
local originalAir: any = archive and archive:FindFirstChild("Atmosphere")
assert(not installed or archive, "Missing sky backup")
if archive then
	assert(previous and previous:IsA("Sky") and originalAir and originalAir:IsA("Atmosphere"), "Incomplete sky backup")
	assert(previous.SkyboxOrientation == Vector3.zero, "Check previous sky rotation")
end
assert(sky.SkyboxOrientation == (if installed then rotation else Vector3.zero), "Check sky rotation")
for key, ids in faces do
	assert(sky[key] == ids[if installed then 2 else 1], "Unexpected " .. key)
	assert(not previous or previous[key] == ids[1], "Inspect backup " .. key)
end
if archive then
	for key, value in airSettings do
		local expected = if installed then value else originalAir[key]
		local actual = air[key]
		assert(
			if type(expected) == "number" then math.abs(actual - expected) < 0.0001 else actual == expected,
			"Check Atmosphere." .. key
		)
	end
end
if installed ~= REMOVE then
	return if installed then "Already installed" else "Already restored"
end

if not archive then
	local backup = Instance.new("Folder")
	backup.Name = archiveName
	sky:Clone().Parent = backup
	air:Clone().Parent = backup
	backup.Parent = storage
end
for key, ids in faces do
	sky[key] = if REMOVE then previous[key] else ids[2]
end
sky.SkyboxOrientation = if REMOVE then previous.SkyboxOrientation else rotation
for key, value in airSettings do
	air[key] = if REMOVE then originalAir[key] else value
end
scene:SetAttribute("SkyRevision", if REMOVE then nil else 1)
game:GetService("ChangeHistoryService"):SetWaypoint(if REMOVE then "Restore harbor sky" else "Install summit sky")
return if REMOVE then "Restored" else "Installed"
