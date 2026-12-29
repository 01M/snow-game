--!strict
-- House Edit. Insert SCS Meltwater Works (80839807938324) directly in ServerStorage.
-- The linked package stays untouched. Only mesh geometry is used in the yard.
local REMOVE = false
local run = game:GetService("RunService")
assert(run:IsStudio() and run:IsEdit() and game.PlaceId == 77433112786408, "House Edit only")
local storage = game:GetService("ServerStorage")
local history = game:GetService("ChangeHistoryService") :: any
local melter = workspace.SnowYard.Snowmelter
local base = melter.Melter_Concrete
local panel = melter.Melter_Fire
local installed = melter:FindFirstChild("DrainWorks")
local backup = storage:FindFirstChild("_DrainRollback")
assert((installed ~= nil) == (backup ~= nil), "Check drain archive")
if installed and backup then
	local old = backup:FindFirstChild("Melter_Ice")
	assert(old and old:IsA("MeshPart") and old.MeshId == "rbxassetid://99841658408441", "Original ice missing")
	assert(
		not melter:FindFirstChild("Melter_Ice")
			and installed:IsA("Model")
			and #installed:GetChildren() == 11
			and installed:GetPivot():FuzzyEq(base.CFrame, 0.001),
		"Inspect changed drain"
	)
	if not REMOVE then
		return "Drain installed"
	end
	assert(#backup:GetChildren() == 1 and backup:GetAttribute("PanelColor") and backup:GetAttribute("PanelMaterial"))
	history:SetWaypoint("Before restoring melter")
	installed.Parent = nil
	panel.Color = backup:GetAttribute("PanelColor")
	panel.Material = (Enum.Material :: any)[backup:GetAttribute("PanelMaterial")]
	old.Parent = melter
	backup:Destroy()
	installed:Destroy()
	history:SetWaypoint("Restored original ice and hearth")
	return "Original melter restored"
end
assert(not REMOVE, "No drain to remove")
local ice = melter.Melter_Ice
assert(ice.MeshId == "rbxassetid://99841658408441" and math.abs(base.Size.Y - 0.62) < 0.001, "Unknown melter")
local source = storage:FindFirstChild("SCS Meltwater Works")
assert(source and source:IsA("Model"), "Missing source package")
local metal = Enum.Material.Metal
local smooth = Enum.Material.SmoothPlastic
local colors: { [string]: { any } } = {
	Ice = { "AADEFF", Enum.Material.Ice },
	Foundry = { "323A3C", metal },
	Fittings = { "C4924C", metal },
	Handwheel = { "B13524", metal },
	Pool = { "487D90", smooth, 0.65 },
	Water = { "60B2CD", smooth, 1 },
	Crest = { "DBF7FC", smooth, 1 },
	Drop = { "89D0EB", smooth, 1 },
	Ripple = { "BDE7EE", smooth, 1 },
	Coal = { "34211B", smooth },
	Cinders = { "DA5B18", Enum.Material.Neon },
}
local kit = Instance.new("Model")
kit.Name = "DrainWorks"
local origin = source:GetPivot()
local floor = base.CFrame * CFrame.new(0, -base.Size.Y / 2, 0)
for _, raw in source:GetDescendants() do
	if not raw:IsA("MeshPart") then
		continue
	end
	local id = raw.Name:gsub("^Melter_", "")
	local style = colors[id]
	assert(style and not kit:FindFirstChild(id) and raw.MeshId ~= "" and raw.TextureID == "", raw.Name)
	local mesh = Instance.new("MeshPart")
	mesh:ApplyMesh(raw)
	mesh.Name = id
	mesh.Anchored = true
	mesh.CanCollide = false
	mesh.CanTouch = false
	mesh.CanQuery = false
	mesh.Size = raw.Size
	mesh.CFrame = floor * origin:ToObjectSpace(raw.CFrame)
	mesh.Color = Color3.fromHex(style[1])
	mesh.Material = style[2]
	mesh.Transparency = style[3] or 0
	-- The origin and end fans of the lathed pieces have mixed winding in revision 1.
	-- Keep the pool top, wheel hubs and nozzle caps visible from either side.
	mesh.DoubleSided = id ~= "Water" and id ~= "Ripple" and id ~= "Coal" and id ~= "Cinders"
	mesh.CastShadow = not style[3] and id ~= "Cinders"
	if style[3] then
		mesh.Reflectance = 0.12
	end
	mesh.Parent = kit
end
kit.WorldPivot = base.CFrame
assert(
	#kit:GetChildren() == 11 and (kit:GetExtentsSize() - Vector3.new(10.289, 8.81, 8.5481)).Magnitude < 0.01,
	"Unexpected kit size"
)
local function check(id: string, localPoint: Vector3)
	local part = kit:FindFirstChild(id)
	assert(
		part and part:IsA("MeshPart") and (floor:PointToObjectSpace(part.Position) - localPoint).Magnitude < 0.002,
		id
	)
end
check("Handwheel", Vector3.new(4.23, 3.45, -0.575))
check("Pool", Vector3.new(5, 0.654, 0))
check("Cinders", Vector3.new(0, 1.5253, -3.603))
local saved = Instance.new("Folder")
saved.Name = "_DrainRollback"
saved:SetAttribute("PanelColor", panel.Color)
saved:SetAttribute("PanelMaterial", panel.Material.Name)
history:SetWaypoint("Before drain installation")
saved.Parent = storage
ice.Parent = saved
panel.Material = smooth
panel.Color = Color3.fromHex("281C1A")
kit.Parent = melter
history:SetWaypoint("Installed valve, catch pan, water and coals")
return "Installed " .. kit:GetFullName() .. " " .. tostring(kit:GetExtentsSize())
