--!strict
-- Edit-only template. Generate install.luau with build.py. For removal set REMOVE to true in the generated copy.
local REMOVE = false
local PALETTE = {
-- PALETTE
}
local DATA = [[
-- GEOMETRY
]]
local history = game:GetService("ChangeHistoryService")
local storage = game:GetService("ServerStorage")
assert(game.PlaceId == 77433112786408 and game:GetService("RunService"):IsEdit(), "House Map Edit only")
local archiveName = "AlpineEstateUndo"
local old = storage:FindFirstChild(archiveName)
local worldName = "AlpineEstate"
local block = workspace:WaitForChild("Blockout")
local fences = block:WaitForChild("Fences")
local holes = workspace:WaitForChild("SnowYard"):WaitForChild("Manholes")

local function restore(archive)
    -- Targets outside this package retain their identity and any unrelated edits.
    for _, item in archive:GetChildren() do
        if item.Name == "Original" and item.Value then
            local obj = item.Value
            if item:FindFirstChild("Home") then
                obj.Parent = item.Home.Value
            end
            for key, value in item:GetAttributes() do
                obj[key] = value
            end
        end
    end
    for _, item in archive:GetChildren() do
        if item.Name == "Added" and item.Value then
            item.Value:Destroy()
        end
    end
    if archive:GetAttribute("OldContacts") then
        workspace:SetAttribute("YardSnowContacts", archive:GetAttribute("OldContacts"))
    end
    archive:Destroy()
end

if REMOVE then
    assert(old, "No installation to undo")
    restore(old)
    history:SetWaypoint("Restored original grounds")
    return "Restored"
end
if old then
    assert(workspace:FindFirstChild(worldName), "Incomplete install, undo first")
    return "Already installed"
end
assert(#DATA > 1000 and not workspace:FindFirstChild(worldName), "Use generated installer on a clean site")
assert(not holes:FindFirstChild("Manhole3") and not holes:FindFirstChild("Manhole4"))
local archive = Instance.new("Folder")
archive.Name = archiveName
archive.Parent = storage
local originals = {}

local function ref(parent, name, obj)
    local v = Instance.new("ObjectValue")
    v.Name, v.Value, v.Parent = name, obj, parent
    return v
end

local function added(obj)
    ref(archive, "Added", obj)
    return obj
end

local function remember(obj)
    if not originals[obj] then
        local parent = obj
        while parent and parent ~= workspace do
            assert(not parent:FindFirstChildWhichIsA("PackageLink"), parent.Name)
            parent = parent.Parent
        end
        originals[obj] = ref(archive, "Original", obj)
    end
    return originals[obj]
end

local function change(obj, key, value)
    local v = remember(obj)
    if v:GetAttribute(key) == nil then
        v:SetAttribute(key, obj[key])
    end
    obj[key] = value
end

local function plant(parent, name)
    local model = Instance.new("Model")
    model.Name, model.Parent = name, parent
    return model
end

local function walker(obj, pos)
    local delta = pos - obj.Position
    for _, part in obj.Parent:GetChildren() do
        if part:IsA("BasePart") then
            change(part, "CFrame", part.CFrame + delta)
        end
    end
end

local function install()
    local root = added(Instance.new("Folder"))
    root.Name = worldName
    local variants = { Wood = "SCS Valley Pine", Snow = "SCS Fresh Powder", Metal = "SCS Service Enamel" }
    local shapes = { B = Enum.PartType.Block, C = Enum.PartType.Cylinder, S = Enum.PartType.Ball }
    local group, index = nil, 0
    for _, line in string.split(DATA, "\n") do
        if line:sub(1,1) == "@" then
            group = plant(root, line:sub(2))
            group.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
        elseif #line > 0 then
            local a = string.split(line, " ")
            local part = Instance.new("Part")
            local mat = a[2]
            local color, material = unpack(PALETTE[mat])
            part.Shape = shapes[a[1]]
            part.Name = mat
            part.Color = Color3.fromHex(color)
            part.Material = material
            local variant = variants[material.Name]
            if variant and game:GetService("MaterialService"):FindFirstChild(variant) then
                part.MaterialVariant = variant
            end
            part.Size = Vector3.new(tonumber(a[6]), tonumber(a[7]), tonumber(a[8]))
            part.CFrame = CFrame.new(tonumber(a[3]), tonumber(a[4]), tonumber(a[5]))
                * CFrame.Angles(tonumber(a[9]) or 0, tonumber(a[10]) or 0, tonumber(a[11]) or 0)
            local solid = mat == "hit"
            part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, solid, false, solid
            part.CastShadow = not solid and part.Size.Magnitude > 1 and group.Name ~= "Pond"
            if solid then
                part.Name = "Footprint"
                part.Transparency = 1
                part:SetAttribute("SnowBlock", true)
            elseif mat == "ice" then
                part.Reflectance = 0.075
            elseif mat == "bulb" then
                index += 1
                part.Name = "Filament"
                part:SetAttribute("Zone", "Backyard")
                part:SetAttribute("Order", 5 + index)
                part:SetAttribute("OnColor", Color3.fromRGB(255, 207, 135))
                part:AddTag("RewardLight")
            end
            if (mat == "warm" and (group.Name ~= "Bathhouse" or part.Size.X > 4))
                or (mat == "bulb" and index % 4 == 2) then
                local light = Instance.new("PointLight")
                light.Enabled = mat == "warm"
                light.Color = Color3.fromRGB(255, 183, 109)
                light.Brightness, light.Range = .67, 12
                light.Parent = part
            end
            if a[1] == "S" and part.Size.X > part.Size.Y * 1.5 then
                -- Native balls otherwise render at the smallest axis on the client.
                part.Shape = Enum.PartType.Block
                local mesh = Instance.new("SpecialMesh")
                mesh.MeshType = Enum.MeshType.Sphere
                mesh.Parent = part
            end
            part.Parent = group
        end
    end

    local wall = fences.Perimeter_DrivewayE
    assert(math.abs(wall.Position.X - 48) < .1 and wall.CanCollide, "Verify driveway boundary")
    change(wall, "CFrame", wall.CFrame + Vector3.new(5, 0, 0))

    -- Keep access lanes through the two main gates free.
    for _, obj in block.Props:GetChildren() do
        local hit = obj:FindFirstChild("Collision")
        if obj.Name == "Bush" and hit then
            -- The original berry crowns were retired. Only the low rock/root core needs a collider.
            change(hit, "Size", Vector3.new(2.4, 1.7, 2.2))
            change(hit, "CFrame", hit.CFrame + Vector3.new(0, 1.85 - hit.Position.Y, 0))
        end
        if obj.Name == "Woodpile" and hit and hit.Position.X < -50 then
            change(obj.Logs_Snow, "Transparency", 1)
        end
        if hit and obj.Name == "Bench" and math.abs(hit.Position.X + 26) < .1 then
            walker(hit, Vector3.new(-26, hit.Position.Y, 14))
        elseif hit and obj.Name == "Bush" and math.abs(hit.Position.X - 36.5) < .1 then
            walker(hit, Vector3.new(34.54, hit.Position.Y, 16))
        elseif obj.Name == "Stone" and obj.Position.X < -40 and obj.Position.Z >= -82 then
            local z = obj.Position.Z
            local x = -46 + 2.6 * math.sin((z + 24) / 10.75)
            if math.abs(z + 24) < 3 then
                change(obj, "Transparency", 1)
            else
                change(obj, "CFrame", CFrame.new(x, .76, z) * CFrame.Angles(0, .23 * math.cos(z/11), 0))
                change(obj, "Size", Vector3.new(3.88 + .62 * math.sin(z), .6, 3.55 + .3 * math.cos(z)))
                change(obj, "Color", Color3.fromHex("817B70"))
            end
        end
    end

    -- The sculpted foliage and the old boulders are two independent mesh sets.
    for _, p in workspace.AlpineLight.DwarfPines:GetChildren() do
        if p:IsA("MeshPart") and (p.Position - Vector3.new(36.5, 2, 4)).Magnitude < 4 then
            change(p, "CFrame", p.CFrame + Vector3.new(-1.96, 0, 12))
        end
    end
    for _, gate in fences:GetChildren() do
        if gate.Name:match("^Gate_") then
            for _, p in gate:GetDescendants() do
                if p:IsA("BasePart") then
                    if p.Name == "GateStripe" or p.Name == "GateDiamond" or p.Name == "GateInlay" then
                        change(p, "Transparency", 1)
                    elseif p.Name == "Trim" then
                        change(p, "Color", Color3.fromHex("395354"))
                    elseif p.Name == "GateRail" or p.Name == "GateCap" then
                        change(p, "Color", Color3.fromHex("77543D"))
                    end
                end
            end
        end
    end

    local panels = block.FenceModel:GetChildren()
    local function wicket(name, collider, x, z, width)
        local panel
        for _, p in panels do
            local trim = p:FindFirstChild("Trim")
            if p.Name == "Picket" and trim and trim:IsA("BasePart") and math.abs(trim.Position.X-x)<.12 and math.abs(trim.Position.Z-z)<.12 then
                assert(not panel, name)
                panel = p
            end
        end
        assert(panel, name)
        local wallPart = fences[collider]
        local leaf = added(wallPart:Clone())
        leaf.Name = "Shortcut_" .. name
        leaf.Parent = fences
        if width then
            local lo, hi = wallPart.Position.Z - wallPart.Size.Z/2, wallPart.Position.Z + wallPart.Size.Z/2
            local left, right = z-width/2, z+width/2
            local tail = added(wallPart:Clone())
            tail.Name = collider .. "_Return"
            tail.Parent = fences
            local function section(low, high)
                assert(high > low)
                return Vector3.new(1,20,high-low), CFrame.new(x,11,(high+low)/2)
            end
            leaf.Size, leaf.CFrame = section(left, right)
            tail.Size, tail.CFrame = section(lo, left)
            local size, cf = section(right, hi)
            change(wallPart, "Size", size)
            change(wallPart, "CFrame", cf)
        else
            change(wallPart, "CanCollide", false)
            change(wallPart, "CanQuery", false)
        end
        ref(remember(panel), "Home", panel.Parent)
        panel.Parent = leaf
    end
    wicket("Driveway", "Fence_YardEast_N", 31.5, -39.1, 8.4)
    wicket("SideYard", "Fence_YardWest_N", -31.5, -63.87, 8.33)
    wicket("Backyard", "Fence_HouseWest", -28.25, -83)
    for _, panel in panels do
        if panel.Name == "Picket" then
            for _, p in panel:GetChildren() do
                if p.Name == "Picket_Teal" or p.Name == "Trim" then
                    change(p, "Color", Color3.fromHex("48615A"))
                end
            end
        end
    end

    for i, pos in { Vector3.new(-46, 1.09, -24), Vector3.new(30, 1.09, -114) } do
        local hole = added(holes.Manhole1:Clone())
        hole.Name = "Manhole" .. (i + 2)
        hole:PivotTo(hole:GetPivot() + (pos - hole.Lid.Position))
        hole.Parent = holes
    end
    for _, hole in holes:GetChildren() do
        local sign = hole:FindFirstChild("ManholeBillboard", true)
        if sign then
            change(sign, "Enabled", false)
        end
    end

    -- Reuse the game's snow fir meshes and PBR. Never copy a package, collision or script.
    local source
    for _, p in block.Trees:GetChildren() do
        local trunk = p:FindFirstChild("TrunkCollision")
        if trunk and (trunk.Position - Vector3.new(-52,6,-120)).Magnitude < .2 then
            source = p
        end
    end
    assert(source, "Find the north-west fir")
    local grove = plant(root, "Needles")
    local function fir(x,z,s,yaw)
        local origin = CFrame.new(-52,1,-120)
        local target = CFrame.new(x, 1, z) * CFrame.Angles(0, yaw, 0)
        for _, piece in source:GetChildren() do
            if piece:IsA("MeshPart") then
                local clone = piece:Clone()
                local cf = origin:ToObjectSpace(piece.CFrame)
                clone.Size *= s
                clone.CFrame = target * CFrame.new(cf.Position*s) * cf.Rotation
                clone.CanCollide, clone.CanQuery, clone.CanTouch = false, false, false
                clone.Parent = grove
            end
        end
    end
    for _, spec in {
        {59,-41,1.1,.2}, {63,-25,.71,2}, {57,-21,.51,1.5}, {58,5,.79,4}, {60,12,.51,1},
        {-55,23,.46,.88}, {-57,18,.28,1}, {-38,-45,.34,4}, {-39,-42,.21,2},
        {-56,-70,.48,.35}, {-49,-137,.43,.78}, {-29,-137,.52,.7}, {-26,-138,.33,1.3},
        {37,-137,.68,.44}, {42,-136,.39,.2}, {55,-102,.56,2},
        {-24.6,22,.31,.52}, {-21.5,23,.17,2}, {24,21,.36,1.3}, {27,21,.2,.77},
    } do
        fir(unpack(spec))
    end
    local http = game:GetService("HttpService")
    local originalContacts = workspace:GetAttribute("YardSnowContacts")
    local contacts = http:JSONDecode(originalContacts)
    archive:SetAttribute("OldContacts", originalContacts)
    for _, spot in {
        {-26,14,4,.28}, {-18.1,26.66,2,.35}, {34.54,16,3,.24}, {49,-44,4,.28},
        {-55,-14,4,.33}, {-55,-19,4,.33}, {-55,-24,4,.33}, {-55,-28,4,.33},
        {-36,-127,4,.32}, {-42,-129,4,.33}, {-24,-127.3,2,.32}, {19,-128.8,2,.32},
        {12.57,-118.2,1.9,.27}, {12.57,-111.8,1.9,.27}, {-8,-97,4,.25}, {8,-97,4,.25},
        {-55,-60,4,.3}, {-52,-120,4,.3}, {50,-128,4,.3}, {-22,-135,5,.3},
    } do
        table.insert(contacts, spot)
    end
    workspace:SetAttribute("YardSnowContacts", http:JSONEncode(contacts))
    root.Parent = workspace
    return #root:GetDescendants()
end

local ok, result = pcall(install)
if not ok then
    restore(archive)
    error(result)
end
history:SetWaypoint("Alpine grounds")
return { objects = result, changed = #archive:GetChildren(), lids = #holes:GetChildren() }
