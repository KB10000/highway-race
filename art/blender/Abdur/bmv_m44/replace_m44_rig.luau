-- Run in Edit after Import 3D of BmvM44_RIG_split.fbx, when the BmvM44 rig is already in the place (rig for rig). Every new mesh takes the look and tags of the one it replaces. One undo step.
local V = game.ReplicatedStorage.Assets.Nafis.Vehicles
local old, imp, REV, KEEP = V.BmvM44, workspace.BmvM44_RIG_split, "BmvM44-v5rig-20261227", "BmvM44_v4rig_20261227"
local OC = game.ServerStorage.OldCarSkins
assert(old:GetAttribute("ModelRevision") ~= REV and not OC:FindFirstChild(KEEP), "already swapped")
local function mid(m)
	local c = Vector3.zero
	for _, k in { "FL", "FR", "RL", "RR" } do c += m:FindFirstChild("Tyre_" .. k, true).Position / 4 end
	return c
end
local shift = mid(old) - mid(imp)
local new, n = old:Clone(), 0
local parts = {}
for _, d in imp:GetDescendants() do if d:IsA("MeshPart") then parts[d.Name] = d end end
for _, was in new:GetChildren() do
	local d = parts[was.Name]
	if was:IsA("MeshPart") then
		assert(d and (d.Position + shift - was.Position).Magnitude < (({ DoorDetail_L = 1, DoorDetail_R = 1, InteriorTrim = 1 })[was.Name] and 0.2 or 0.05), "does not fit " .. was.Name)
		for _, p in { "Color", "Material", "Transparency", "Reflectance", "DoubleSided", "CastShadow", "Anchored", "CanCollide", "CanQuery", "CanTouch", "Massless", "CollisionGroup" } do d[p] = was[p] end
		d.TextureID = ""
		for _, c in d:GetChildren() do c:Destroy() end
		for _, t in was:GetTags() do d:AddTag(t) end
		for k, v in was:GetAttributes() do if k ~= "RBX_ReimportId" then d:SetAttribute(k, v) end end
		d.CFrame += shift
		was:Destroy()
		d.Parent = new
		n += 1
	end
end
assert(n == 88, n)
new:SetAttribute("ModelRevision", REV)
local CH = game:GetService("ChangeHistoryService")
local id = CH:TryBeginRecording("Replace BMV M44")
local pv = old:GetPivot()
old.Name = KEEP
old.Parent = OC
new.Parent = V
new.WorldPivot = pv
imp.Parent = nil
if id then CH:FinishRecording(id, Enum.FinishRecordingOperation.Commit) end
return n .. " parts, " .. #new:GetChildren() .. " children, " .. tostring(new:GetExtentsSize()) .. " " .. new:GetAttribute("ModelRevision")
