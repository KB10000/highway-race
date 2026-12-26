-- Run in Edit after Import 3D of AvdiRS3_RIG_split.fbx. New meshes take over look and settings of the installed RS3; places come from the import itself. One undo step.
local EXPECT, NEXT = "AvdiRS3-v3rig-20261225", "AvdiRS3-v4rig-20261226"
local imp = workspace:WaitForChild("AvdiRS3_RIG_split", 30); assert(imp, "no import")
local car = game.ReplicatedStorage.Assets.Nafis.Vehicles.AvdiRS3
assert(car:GetAttribute("ModelRevision") == EXPECT, "revision is " .. tostring(car:GetAttribute("ModelRevision")))
local N, O, n = {}, {}, 0
for _, d in imp:GetDescendants() do if d:IsA("MeshPart") then assert(not N[d.Name], "twice " .. d.Name); N[d.Name] = d; n += 1 end end
for _, d in car:GetDescendants() do if d:IsA("MeshPart") then assert(not O[d.Name], "twice old " .. d.Name); O[d.Name] = d end end
assert(n == 86, "meshes " .. n)
for k in N do assert(O[k], "new only " .. k) end
for k in O do assert(N[k], "old only " .. k) end
local T = O.Body.CFrame * N.Body.CFrame:Inverse()
local moved = {}
for k, d in N do
	local off, size = ((T * d.CFrame).Position - O[k].Position).Magnitude, (d.Size - O[k].Size).Magnitude
	if off > .01 or size > .01 then
		table.insert(moved, string.format("%s off %.3f size %.3f", k, off, size))
		assert(k == "GrilleMesh", "unexpected change " .. moved[#moved])
	end
end
local H = game:GetService("ChangeHistoryService")
local rec = H:TryBeginRecording("RS3 v4")
for k, d in N do
	local o = O[k]
	for _, p in { "Color", "Material", "Transparency", "Reflectance", "DoubleSided", "CanCollide", "CanQuery", "CanTouch", "CastShadow", "Massless", "CollisionGroup", "Anchored", "CustomPhysicalProperties" } do d[p] = o[p] end
	for a, v in o:GetAttributes() do if a ~= "RBX_ReimportId" then d:SetAttribute(a, v) end end
	for _, t in o:GetTags() do d:AddTag(t) end
	for _, c in d:GetChildren() do if c:IsA("SurfaceAppearance") then c:Destroy() end end
	d.TextureID = o.TextureID
	d.CFrame = T * d.CFrame
	for _, c in o:GetChildren() do c.Parent = d end
	if car.PrimaryPart == o then car.PrimaryPart = nil; o:SetAttribute("WasPrimary", true) end
	d.Parent = o.Parent
	if o:GetAttribute("WasPrimary") then car.PrimaryPart = d end
end
local refs = 0
for _, x in car:GetDescendants() do
	if x:IsA("JointInstance") or x:IsA("WeldConstraint") then for _, p in { "Part0", "Part1" } do for k, o in O do if x[p] == o then x[p] = N[k]; refs += 1 end end end end
	if x:IsA("ObjectValue") then for k, o in O do if x.Value == o then x.Value = N[k]; refs += 1 end end end
end
for _, o in O do o:Destroy() end
imp:Destroy()
car:SetAttribute("ModelRevision", NEXT)
if rec then H:FinishRecording(rec, Enum.FinishRecordingOperation.Commit) end
local c = 0; for _, d in car:GetDescendants() do if d:IsA("MeshPart") then c += 1 end end
return NEXT .. " meshes " .. c .. " refs " .. refs .. " changed: " .. table.concat(moved, "; ")
