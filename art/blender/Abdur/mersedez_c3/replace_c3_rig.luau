-- Run in Edit after Import 3D of MercC3_RIG_split.fbx, once Rigs.MercC3 holds the settings of the same build.
-- Puts a new build of the Mersedez C3 in place of the installed one: looks, tags and screens are copied from the installed car. One undo step.
local V = game.ReplicatedStorage.Assets.Nafis.Vehicles
local REVISION = "MercC3-v3rig" -- set a new one for each build
local old, imported = V.MercC3, assert(workspace:FindFirstChild("MercC3_RIG_split"), "import first")
local OLD_AT = require(game.ReplicatedStorage.Nafis.Rigs.MercC3).Anchor.At -- Rigs.MercC3 BEFORE the new settings go in
local NEW_AT = Vector3.new(0, 3.134, 0.474) -- Anchor.At of the new settings
local new, meshes, tyres = Instance.new("Model"), 0, {}
new.Name = "MercC3"
for name, value in old:GetAttributes() do new:SetAttribute(name, value) end
new:SetAttribute("ModelRevision", REVISION)
for _, d in imported:GetDescendants() do
	if d:IsA("MeshPart") then
		local s = assert(old:FindFirstChild(d.Name), "unknown part " .. d.Name)
		for _, p in { "Color", "Material", "Transparency", "Reflectance", "DoubleSided", "CastShadow", "Anchored" } do (d :: any)[p] = (s :: any)[p] end
		d.TextureID = ""
		for _, c in d:GetChildren() do if c:IsA("SurfaceAppearance") then c:Destroy() end end
		for _, t in s:GetTags() do d:AddTag(t) end
		if d.Name == "Body" then d:SetAttribute("CarRig", "MercC3") end
		if d.Name:match("^Tyre_") then tyres[d.Name] = d end
		meshes += 1
		d.Parent = new
	end
end
assert(meshes == 86, "expected 86 meshes, got " .. meshes)
local from, to = old.Body.CFrame * CFrame.new(-OLD_AT), new.Body.CFrame * CFrame.new(-NEW_AT)
for _, name in { "ClusterDisplay", "CentreScreen", "Roof" } do
	local p = old[name]:Clone()
	p.CFrame = to * from:ToObjectSpace(old[name].CFrame)
	p.Parent = new
end
local centre, low = Vector3.zero, math.huge
for _, t in tyres do centre += t.Position / 4; low = math.min(low, t.Position.Y - t.Size.Y / 2) end
new.WorldPivot = CFrame.new(centre.X, low, centre.Z)
new:PivotTo(old:GetPivot())
local CH = game:GetService("ChangeHistoryService")
local id = CH:TryBeginRecording("Replace Mersedez C3")
old.Parent, new.Parent, imported.Parent = nil, V, nil
if id then CH:FinishRecording(id, Enum.FinishRecordingOperation.Commit) end
