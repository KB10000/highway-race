-- update_s5_rig.luau : run in Edit after Import 3D of AvdiS5_RIG_split.fbx. Puts the new meshes in the installed S5 and keeps every look, attribute and tag it has now. One undo step.
local REV = "AvdiS5-v15rig-20270101"
local IMPORTED = assert(workspace:FindFirstChild("AvdiS5_RIG_split"), "import not found")
local car = assert(game.ReplicatedStorage.Assets.Nafis.Vehicles:FindFirstChild("AvdiS5"), "AvdiS5 not installed")
local new, n = {}, 0
for _, d in IMPORTED:GetDescendants() do
	if d:IsA("MeshPart") then
		assert(not new[d.Name], "twice: " .. d.Name)
		new[d.Name] = d
		n += 1
	end
end
local old = {}
for _, d in car:GetChildren() do
	if d:IsA("MeshPart") then old[d.Name] = d end
end
for k in old do assert(new[k], "missing in the import: " .. k) end
for k in new do assert(old[k] or k == "Bonnet", "unknown part: " .. k) end
assert(math.abs(new.Body.Size.Y - old.Body.Size.Y) < 0.004, -- the ride height comes from it
	 "Body size changed: " .. tostring(new.Body.Size))
local CH = game:GetService("ChangeHistoryService")
local id = CH:TryBeginRecording("Update Avdi S5")
-- RearDoors is the same mesh as before, so the car lines up on it
assert((new.RearDoors.Size - old.RearDoors.Size).Magnitude < 0.004, "RearDoors changed")
local shift = old.RearDoors.CFrame * new.RearDoors.CFrame:Inverse()
-- the bonnet was part of Body until v14: it looks and behaves like the other separate paint panel
if not old.Bonnet then
	local b = old.RearDoors:Clone()
	b.Name = "Bonnet"
	old.Bonnet = b
end
local worst = 0
for k, d in new do
	local o = old[k]
	d.CFrame = shift * d.CFrame
	if k ~= "Bonnet" then worst = math.max(worst, (d.Position - o.Position).Magnitude) end
	for _, p in { "Color", "Material", "Transparency", "Reflectance", "CastShadow", "DoubleSided", "Anchored", "CanCollide", "CanTouch", "CanQuery", "Massless", "CollisionGroup", "TextureID" } do (d :: any)[p] = (o :: any)[p] end
	for a, v in o:GetAttributes() do
		if a ~= "RBX_ReimportId" then d:SetAttribute(a, v) end
	end
	for _, t in o:GetTags() do d:AddTag(t) end
	for _, c in d:GetChildren() do c:Destroy() end
	for _, c in o:GetChildren() do c.Parent = d end
	o.Parent = nil
	d.Parent = car
end
for _, k in { "HatchDark", "Hatch" } do new[k].DoubleSided = true end -- the open boot lid is seen from below
car:SetAttribute("ModelRevision", REV)
IMPORTED.Parent = nil
if id then CH:FinishRecording(id, Enum.FinishRecordingOperation.Commit) end
return n .. " meshes, largest move of a part centre " .. string.format("%.4f", worst) .. ", " .. tostring(car:GetExtentsSize())
