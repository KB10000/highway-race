-- Run in Edit after Import 3D of ElantisN_LOD0_split.fbx. REPLACES the installed Elantis (old one goes to ServerStorage.OldCarSkins). One undo step.
local IMPORTED = workspace:FindFirstChild("ElantisN_LOD0_split")
assert(IMPORTED, "import not found")
local V = game.ReplicatedStorage.Assets.Nafis.Vehicles
local old = assert(V:FindFirstChild("ElantisN"), "ElantisN not installed") -- replaced; kept in ServerStorage.OldCarSkins
local M, R = Enum.Material, Color3.fromRGB
local P = { -- colour, material, transparency, reflectance
	Body = { R(176, 180, 186), M.SmoothPlastic, 0, 0.12 }, Roof = { R(176, 180, 186), M.SmoothPlastic, 0, 0.12 }, Mirrors = { R(136, 193, 239), M.SmoothPlastic, 0, 0.12 },
	Trim = { R(18, 18, 20), M.SmoothPlastic, 0, 0.05 }, Shadow = { R(5, 5, 6), M.SmoothPlastic, 0, 0 },
	Chrome = { R(158, 160, 166), M.Metal, 0, 0.2 }, GrilleMesh = { R(26, 27, 30), M.SmoothPlastic, 0, 0.05 },
	Glass = { R(25, 35, 45), M.SmoothPlastic, 0.2, 0.15 }, RearGlass = { R(25, 35, 45), M.SmoothPlastic, 0.28, 0 },
	Lens = { R(200, 210, 220), M.SmoothPlastic, 0.7, 0 }, Headlights = { R(255, 250, 240), M.Neon, 0, 0 }, Taillights = { R(235, 18, 14), M.Neon, 0, 0 },
	Accents = { R(190, 16, 20), M.SmoothPlastic, 0, 0.05 }, Interior = { R(46, 46, 50), M.SmoothPlastic, 0, 0 },
	Seats = { R(36, 36, 40), M.SmoothPlastic, 0, 0.03 }, DoorCards = { R(42, 42, 46), M.SmoothPlastic, 0, 0 }, Ambient = { R(225, 38, 30), M.Neon, 0, 0 },
	InteriorTrim = { R(84, 86, 92), M.SmoothPlastic, 0, 0.05 }, Screens = { R(8, 10, 14), M.SmoothPlastic, 0, 0.1 },
	Wheels = { R(22, 22, 24), M.SmoothPlastic, 0, 0 }, Rims = { R(70, 72, 77), M.SmoothPlastic, 0, 0.12 },
	Brakes = { R(115, 118, 123), M.Metal, 0, 0.08 }, Calipers = { R(190, 20, 24), M.SmoothPlastic, 0, 0 },
}
local new = Instance.new("Model")
new.Name = "ElantisN"
new:SetAttribute("StudsPerMetre", 4)
new:SetAttribute("RealSize", true)
for k, v in old:GetAttributes() do if k ~= "RBX_ReimportId" and k ~= "SourceModelId" then new:SetAttribute(k, v) end end
new:SetAttribute("ModelRevision", "Elantis-v4-20261224")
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
assert(tyres["1"].Position.Z < tyres["4"].Position.Z - 10, "nose must face -Z") -- Headlights also holds the rear reverse lamps
for _, e in parts do
	local part, base, w = e[1], e[2], e[3]
	local s = P[base]
	part.Name, part.Color, part.Material, part.Transparency, part.Reflectance = base, s[1], s[2], s[3], s[4]
	-- the tune shop colours every part called Interior: seats and door cards, not the dash
	if base == "Interior" then part.Name = "InteriorDetail" elseif base == "Seats" or base == "DoorCards" then part.Name = "Interior" end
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
	local was = old:FindFirstChild(part.Name)
	if (base == "Body" or base == "Roof" or base == "Mirrors" or base == "Glass" or base == "RearGlass") and was and was:IsA("BasePart") then part.Color, part.Material, part.Transparency, part.Reflectance = was.Color, was.Material, was.Transparency, was.Reflectance end
	part.Parent = new
end
local CH = game:GetService("ChangeHistoryService")
local id = CH:TryBeginRecording("Replace Elantis N")
local pv = old:GetPivot()
local OC = assert(game.ServerStorage:FindFirstChild("OldCarSkins"), "no OldCarSkins folder")
old.Name = "ElantisN_v914_second_pass"
old.Parent = OC
new.Parent = V
-- pivot on the ground, midway between the axles; stand on the old spot
local c, low = Vector3.zero, math.huge
for _, t in tyres do c += t.Position / 4; low = math.min(low, t.Position.Y - t.Size.Y / 2) end
new.WorldPivot = CFrame.new(c.X, low, c.Z)
new:PivotTo(pv)
IMPORTED.Parent = nil
if id then CH:FinishRecording(id, Enum.FinishRecordingOperation.Commit) end
return #parts, new:GetExtentsSize()
