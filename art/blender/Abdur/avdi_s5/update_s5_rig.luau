-- update_s5_rig.luau : run in Edit after Import 3D of AvdiS5_RIG_split.fbx. Puts the new meshes in the installed S5 and keeps every look, attribute and tag it has now. One undo step.
local REV = "AvdiS5-v14rig-20261225"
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
for k in new do assert(old[k], "unknown part: " .. k) end
assert((new.Body.Size - old.Body.Size).Magnitude < 0.004, "Body size changed: " .. tostring(new.Body.Size))
local CH = game:GetService("ChangeHistoryService")
local id = CH:TryBeginRecording("Update Avdi S5")
local shift = old.Body.CFrame * new.Body.CFrame:Inverse()
local worst = 0
for k, d in new do
	local o = old[k]
	d.CFrame = shift * d.CFrame
	worst = math.max(worst, (d.Position - o.Position).Magnitude)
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
