-- Run in Edit after Import 3D of Suprema_A91_LOD0_split.fbx (IMPORTED = the imported model).
-- Backs up the old Suprema, then names, colours and tags the new one like MercC3. One undo step.
local IMPORTED = workspace:FindFirstChild("Suprema_A91_LOD0_split")
assert(IMPORTED, "import not found")
local V = game.ReplicatedStorage.Assets.Nafis.Vehicles
local old = assert(V:FindFirstChild("Suprema"))
local M, R = Enum.Material, Color3.fromRGB
local P = { -- colour, material, transparency, reflectance
	Body = { R(236, 237, 240), M.SmoothPlastic, 0, 0.12 }, Mirrors = { R(236, 237, 240), M.SmoothPlastic, 0, 0.12 },
	Carbon = { R(22, 22, 25), M.SmoothPlastic, 0, 0.14 }, Trim = { R(18, 18, 20), M.SmoothPlastic, 0, 0.05 },
	Chrome = { R(200, 202, 208), M.Metal, 0, 0.24 }, GrilleMesh = { R(23, 26, 30), M.Metal, 0, 0.03 },
	Glass = { R(25, 35, 45), M.Glass, 0, 0 }, RearGlass = { R(25, 35, 45), M.Glass, 0.5, 0.15 },
	Lens = { R(235, 240, 245), M.Glass, 0.75, 0 }, Headlights = { R(255, 250, 240), M.Neon, 0, 0 },
	Taillights = { R(200, 12, 12), M.Neon, 0, 0 }, Amber = { R(242, 120, 20), M.SmoothPlastic, 0, 0 },
	Accents = { R(150, 14, 18), M.Fabric, 0, 0 }, Interior = { R(52, 52, 56), M.Fabric, 0, 0 },
	InteriorTrim = { R(110, 112, 118), M.Metal, 0, 0.08 }, Screens = { R(8, 10, 14), M.Glass, 0, 0.3 },
	Wheels = { R(22, 22, 24), M.SmoothPlastic, 0, 0 }, Rims = { R(28, 28, 31), M.Metal, 0, 0.12 },
	Brakes = { R(115, 118, 123), M.Metal, 0, 0.08 }, Calipers = { R(196, 12, 16), M.SmoothPlastic, 0, 0 },
}
local new = Instance.new("Model")
new.Name = "Suprema"
new:SetAttribute("StudsPerMetre", 4)
new:SetAttribute("RealSize", true)
local tyres, seen = {}, {}
local parts = {}
for _, d in IMPORTED:GetDescendants() do
	if d:IsA("MeshPart") then
		local base, w = string.match(d.Name, "^(%a+)_W(%d)$")
		base = base or d.Name
		assert(P[base], "unknown part " .. d.Name)
		seen[base] = true
		table.insert(parts, { d, base, w })
		if base == "Wheels" then tyres[w] = d end
	end
end
for n in P do assert(seen[n], "missing part " .. n) end
local lamp, tail
for _, e in parts do if e[2] == "Headlights" then lamp = e[1] elseif e[2] == "Taillights" then tail = e[1] end end
assert(lamp.Position.Z < tail.Position.Z - 10, "nose must face -Z")
for _, e in parts do
	local part, base, w = e[1], e[2], e[3]
	local s = P[base]
	part.Name, part.Color, part.Material, part.Transparency, part.Reflectance = base, s[1], s[2], s[3], s[4]
	part.TextureID = ""
	part.Anchored = false
	for _, c in part:GetChildren() do if c:IsA("SurfaceAppearance") then c:Destroy() end end
	if w then
		local hub = tyres[w]
		local mid = (tyres["1"].Position + tyres["4"].Position) / 2
		part:SetAttribute("WheelCorner", (hub.Position.Z < mid.Z and "F" or "R") .. (hub.Position.X < mid.X and "L" or "R"))
		part:SetAttribute("HubOffset", hub.Position - part.Position)
		part:SetAttribute("RollRadius", hub.Size.Y / 2)
		part:SetAttribute("WheelRoll", base ~= "Calipers")
	end
	part.Parent = new
end
local CH = game:GetService("ChangeHistoryService")
local id = CH:TryBeginRecording("Replace Suprema with A91-CF")
local bk = old:Clone()
bk.Name = "Suprema_mk4_20261220"
bk.Parent = game.ServerStorage.OldCarSkins
new.Parent = V
old.Parent = nil
IMPORTED.Parent = nil
if id then CH:FinishRecording(id, Enum.FinishRecordingOperation.Commit) end
return #parts, new:GetExtentsSize()
