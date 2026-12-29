--!strict
-- House Map. Detached copies only. Never require FindServer or touch profiles in Edit.
local run = game:GetService("RunService")
assert(run:IsStudio() and game.PlaceId == 77433112786408, "House Map Studio only")
assert(not run:IsRunning() or (run:IsServer() and workspace:GetAttribute("TestSave") == true), "TestSave server only")
local shared = game:GetService("ReplicatedStorage"):WaitForChild("SnowGame")
local box = Instance.new("Folder")
local templates = shared:WaitForChild("FindModels"):Clone()
templates.Parent = box
local module = shared:WaitForChild("FindVisuals"):Clone()
module.Parent = box
local visual = require(module)
local finds = require(shared:WaitForChild("Finds"):Clone())
local function check()
	local names = { "Ice", "Gold" }
	for _, item in finds.Items do
		table.insert(names, item.Id)
	end
	local ids = {}
	local atlas: string? = nil
	assert(#names == #templates:GetChildren(), "Check template count")
	for _, id in names do
		local p = visual.make(id, Vector3.new(2, 1.4, -7), 0.17)
		p.Parent = box
		assert(p:IsA("MeshPart") and p.Anchored and not p.CanCollide and not p.CanTouch and not p.CanQuery, id)
		assert(not ids[p.MeshId] and p.MeshId ~= "" and p.TextureID ~= "", id)
		ids[p.MeshId] = true
		atlas = atlas or p.TextureID
		assert(p.TextureID == atlas and p.Color == Color3.new(1, 1, 1), id)
		assert((p.Size * 0.28 - p.MeshSize).Magnitude < 0.0001, id)
		assert(math.abs(p.Position.Y - p.Size.Y * 0.5 - 1.4) < 0.0001, id)
	end
	local scarf = box:FindFirstChild("Scarf") :: MeshPart
	scarf:SetAttribute("LostItem", "Scarf")
	assert(not visual.available(scarf, 42, "", true), "Missing eligibility")
	scarf:SetAttribute("Eligible_42", true)
	assert(not visual.available(scarf, 42, nil, true), "Missing collection")
	assert(not visual.available(scarf, 42, "", false), "Inactive round")
	assert(visual.available(scarf, 42, "", true) and not visual.available(scarf, 43, "", true), "Player eligibility")
	assert(visual.available(scarf, 42, "Keys,Scarf", true), "Unpaid duplicate")
	scarf:SetAttribute("DuplicatePaid", true)
	assert(
		not visual.available(scarf, 42, "Keys,Scarf", true) and visual.available(scarf, 42, "Keys", true),
		"Duplicate credit"
	)
	scarf:SetAttribute("Eligible_42", false)
	assert(not visual.available(scarf, 42, "", true), "Expired eligibility")
	local ice = box:FindFirstChild("Ice") :: MeshPart
	local gold = box:FindFirstChild("Gold") :: MeshPart
	for _, part in { ice, gold } do
		part:SetAttribute("FindFloor", 1.4)
		visual.expose(part, nil)
		assert(part.Transparency == 1, "Hidden find")
		for _, h in { 3.8, 2.1, 1.4 } do
			visual.expose(part, h)
			assert(part.Transparency == 0, "Revealed find")
			if part == ice then
				assert(math.abs(part.Position.Y - part.Size.Y / 2 - 1.4) < 0.001, "Ice base height")
				assert(part.Position.Y + part.Size.Y / 2 > h + 0.38, "Ice above snow")
			else
				assert(part.Position.Y > h, "Gold above snow")
			end
		end
		visual.expose(part, nil)
		assert(part.Transparency == 1, "Reburied find")
	end
	if workspace:FindFirstChild("Skate") then
		assert(math.abs(visual.floor("Backyard", 1, -4, -115) - 1.128) < 0.0001, "Skate ice height")
		assert(math.abs(visual.floor("Backyard", 1, -1, -98) - 1.109) < 0.0001, "Skate landing height")
		assert(not visual.floor("Backyard", 1, -3, -97), "Landing drift")
		assert(not visual.floor("Backyard", 1, 3.6, -99), "Hockey box and pucks")
		assert(not visual.floor("Backyard", 1, -1, -102), "Landing ice edge")
	else
		assert(visual.floor("Backyard", 1, -4, -115) == 1.117, "Original pond height")
	end
	assert(not visual.floor("Backyard", 1, 16, -115), "Ice rim")
	assert(visual.floor("Yard", 1, 0, 30) > 1 and visual.floor("Yard", 1, 14, 0) == 1, "Yard path")
	assert(visual.floor("Veranda", 2.4, 0, -49) == 2.4, "Porch height")
	for _, h in { 360, 840, 1080 } do
		local hat = visual.promptOffset(false, h)
		local tall = visual.promptOffset(true, h)
		assert(hat.Y > 36 and tall.Y > hat.Y and tall.Y + 36 < h / 2, "Prompt layout")
	end
	for _, slot in finds.GnomeSpots do
		local gnome = visual.make("Gnome", slot.Position, math.rad(slot.Yaw))
		gnome:SetAttribute("FindFloor", slot.Position.Y)
		local original = gnome.CFrame
		local snow = slot.Position.Y + 2.2
		visual.seatGnome(gnome, snow)
		assert(gnome.Position.Y > snow and gnome.Position.Y - gnome.Size.Y / 2 < snow, "Gnome in snow")
		visual.seatGnome(gnome, nil)
		assert(
			(gnome.Position - original.Position).Magnitude < 0.001
				and gnome.CFrame.LookVector:Dot(original.LookVector) > 0.999,
			"Restored gnome transform"
		)
		assert(math.abs(gnome.Position.Y - gnome.Size.Y / 2 - slot.Position.Y) < 0.0001, "Restored gnome height")
		gnome:Destroy()
	end
	return ("PASS | %d unique meshes, common atlas, %d poses, floor, exposure, eligibility"):format(
		#names,
		#finds.GnomeSpots
	)
end
local ok, result = pcall(check)
box:Destroy()
assert(ok, result)
return result
