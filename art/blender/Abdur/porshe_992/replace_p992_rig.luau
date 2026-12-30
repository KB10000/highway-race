-- Run in Edit after Import 3D of Porshe991_RIG_split.fbx, once Rigs.Porshe991 and PaintWithBody are in the place. REPLACES the installed Porshe991 (old one goes to ServerStorage.OldCarSkins). One undo step.
local IMPORTED = workspace:FindFirstChild("Porshe991_RIG_split")
assert(IMPORTED, "import not found")
local V = game.ReplicatedStorage.Assets.Nafis.Vehicles
local old = assert(V:FindFirstChild("Porshe991"), "Porshe991 not installed") -- replaced; kept in ServerStorage.OldCarSkins
local M, R = Enum.Material, Color3.fromRGB
local P = { -- colour, material, transparency, reflectance
	Body = { R(176, 180, 186), M.SmoothPlastic, 0, 0.12 }, Roof = { R(176, 180, 186), M.SmoothPlastic, 0, 0.12 }, Mirrors = { R(136, 193, 239), M.SmoothPlastic, 0, 0.12 },
	Trim = { R(18, 18, 20), M.SmoothPlastic, 0, 0.05 }, Shadow = { R(5, 5, 6), M.SmoothPlastic, 0, 0 },
	Chrome = { R(158, 160, 166), M.Metal, 0, 0.2 }, GrilleMesh = { R(43, 45, 50), M.SmoothPlastic, 0, 0.05 },
	Glass = { R(25, 35, 45), M.SmoothPlastic, 0.2, 0.15 }, RearGlass = { R(25, 35, 45), M.SmoothPlastic, 0.28, 0 },
	Lens = { R(200, 210, 220), M.SmoothPlastic, 0.7, 0 }, Headlights = { R(255, 250, 240), M.Neon, 0, 0 }, Taillights = { R(235, 18, 14), M.Neon, 0, 0 },
	Accents = { R(190, 16, 20), M.SmoothPlastic, 0, 0.05 }, Interior = { R(46, 46, 50), M.SmoothPlastic, 0, 0 },
	Seats = { R(36, 36, 40), M.SmoothPlastic, 0, 0.03 }, DoorCards = { R(42, 42, 46), M.SmoothPlastic, 0, 0 }, Ambient = { R(225, 38, 30), M.Neon, 0, 0 },
	InteriorTrim = { R(84, 86, 92), M.SmoothPlastic, 0, 0.05 }, Screens = { R(8, 10, 14), M.SmoothPlastic, 0, 0.1 },
	Wheels = { R(22, 22, 24), M.SmoothPlastic, 0, 0 }, Rims = { R(70, 72, 77), M.SmoothPlastic, 0, 0.12 },
	Brakes = { R(115, 118, 123), M.Metal, 0, 0.08 }, Calipers = { R(204, 148, 5), M.SmoothPlastic, 0, 0 },
}
local OFF_RED = { R(120, 10, 12), M.SmoothPlastic, 0, 0.1 }
-- mesh name without its corner or side -> the look it takes
local LOOK = { RearSignal = "BrakeLights", RearDeck = "Body", CaliperMetal = "Trim", Door = "Body", Hatch = "Body", Mirror = "Body", DoorDark = "Trim", DoorInner = "Interior", TrimFront = "Trim", HatchCarbon = "Carbon", DoorShell = "Trim", HatchInner = "Trim", HatchDark = "Trim", HatchChrome = "Chrome", HatchLens = "RedLens", HatchAccent = "Accents",
	DoorTrim = "DoorCards", DoorDetail = "InteriorTrim", DoorAccent = "Accents", GlassDoor = "Glass", MirrorGlass = "MirrorFace", MirrorShell = "Trim", AmbientDoor = "Ambient",
	SteeringWheel = "Interior", SteeringWheelDark = "Trim", SteeringWheelMetal = "InteriorTrim", SteeringWheelAccent = "Accents", NitroButton = "Accents",
	Shifter = "Interior", ShifterDark = "Trim", ShifterMetal = "InteriorTrim", ShifterAccent = "Accents", HatchLight = "HatchLight", HatchReverse = "ReverseLights", HatchLining = "Interior", HatchMetal = "InteriorTrim", RearDoors = "Body", Diffuser = "Trim", TailLens = "RedLens", HandbrakeDark = "Trim", HandbrakeMetal = "InteriorTrim",
	PedalClutch = "InteriorTrim", PedalClutchDark = "Trim", PedalBrake = "InteriorTrim", PedalBrakeDark = "Trim", PedalThrottle = "InteriorTrim", PedalThrottleDark = "Trim",
	Tyre = "Wheels", Rim = "Rims", Brake = "Brakes", Caliper = "Calipers", GlassRear = "Glass" }
P.MirrorFace = { R(58, 64, 72), M.SmoothPlastic, 0, 0.35 }
P.Carbon = { R(24, 25, 28), M.SmoothPlastic, 0, 0.16 }
P.RedLens = { R(150, 8, 12), M.SmoothPlastic, 0.45, 0.08 }
P.DRL = { R(240, 244, 255), M.Neon, 0, 0 }
P.LowBeam, P.HighBeam, P.MirrorSignal = { R(60, 66, 74), M.SmoothPlastic, 0, 0.3 }, { R(60, 66, 74), M.SmoothPlastic, 0, 0.3 }, { R(205, 200, 192), M.SmoothPlastic, 0, 0.1 }
P.RunningLights, P.HatchLight = { R(190, 14, 14), M.SmoothPlastic, 0, 0.1 }, { R(190, 14, 14), M.SmoothPlastic, 0, 0.1 }
P.BrakeLights, P.HatchBrake, P.BrakeLight3 = OFF_RED, OFF_RED, OFF_RED
P.Indicator, P.HatchSignal, P.ReverseLights = { R(150, 84, 20), M.SmoothPlastic, 0, 0.1 }, { R(150, 84, 20), M.SmoothPlastic, 0, 0.1 }, { R(200, 200, 196), M.SmoothPlastic, 0, 0.1 }
local new = Instance.new("Model")
new.Name = "Porshe991"
new:SetAttribute("StudsPerMetre", 4)
new:SetAttribute("RealSize", true)
for k, v in old:GetAttributes() do if k ~= "RBX_ReimportId" and k ~= "SourceModelId" and k ~= "CabinAssetId" and k ~= "DetailAssetId" and k ~= "WheelAssetId" then new:SetAttribute(k, v) end end
new:SetAttribute("ModelRevision", "Porshe991-v1rig-20261229")
new:SetAttribute("Rig", "Porshe991")
local tyres, meshes = {}, 0
for _, d in IMPORTED:GetDescendants() do
	if d:IsA("MeshPart") then
		local base, corner = string.match(d.Name, "^(%a+%d?)_([FR]?[LR])$")
		base = base or d.Name
		local s = assert(P[LOOK[base] or base], "unknown part " .. d.Name)
		d.Color, d.Material, d.Transparency, d.Reflectance = s[1], s[2], s[3], s[4]
		d.TextureID, d.Anchored = "", false
		for _, c in d:GetChildren() do if c:IsA("SurfaceAppearance") then c:Destroy() end end
		if LOOK[base] == "Body" then d:AddTag("PaintWithBody") end
		if base == "Tyre" then tyres[corner] = d end
		if base == "Body" then d:SetAttribute("CarRig", "Porshe991"); d:AddTag("RigShell") end
		if (LOOK[base] or base) == "Body" then local was = old.Body d.Color, d.Material, d.Reflectance = was.Color, was.Material, 0.12 end
		if base == "Hatch" or base == "HatchDark" or base == "TrimFront" then d.DoubleSided = true end -- seen from below with the lid open
		meshes += 1
		d.Parent = new
	end
end
assert(meshes == 88, "expected 88 meshes, got " .. meshes)
for _, k in { "FL", "FR", "RL", "RR" } do assert(tyres[k], "missing tyre " .. k) end
assert(tyres.FL.Position.Z < tyres.RL.Position.Z - 9 and tyres.FL.Position.X < tyres.FR.Position.X, "nose must face -Z, driver on -X")
-- the two live displays: thin plates a hair in front of the glass
local rig = require(game.ReplicatedStorage.Nafis.Rigs.Porshe991)
local origin = new.Body.CFrame * CFrame.new(-rig.Anchor.At)
for name, d in { ClusterDisplay = { Vector3.new(-1.344, 3.308, -1.998), Vector3.new(0, 0.0995, 0.995), Vector3.new(1.57, 0.44, 0.01) }, CentreScreen = { Vector3.new(0.078, 3.176, -1.756), Vector3.new(0, 0.05, 0.9987), Vector3.new(0.94, 0.29, 0.01) } } do
	local p = Instance.new("Part")
	p.Name, p.Size, p.Color, p.Material, p.CastShadow = name, d[3], R(6, 9, 14), M.SmoothPlastic, false
	p.CFrame = origin * CFrame.lookAt(d[1], d[1] + d[2])
	p.Parent = new
end
-- The game measures headroom under "Roof": a small unseen marker does that here.
assert(new:FindFirstChild("GlassRear"), "old export: the glass is not split")
local function extra(name, size, cf, t)
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Transparency, p.CastShadow, p.CanCollide, p.Material = name, size, origin * cf, t, false, false, M.SmoothPlastic
	p.Parent = new
	return p
end
extra("Roof", Vector3.one * 0.05, CFrame.new(0, 4.95, 0.7), 1)
local CH = game:GetService("ChangeHistoryService")
local id = CH:TryBeginRecording("Replace Porshe 992")
local pv = old:GetPivot()
local OC = assert(game.ServerStorage:FindFirstChild("OldCarSkins"), "no OldCarSkins folder")
assert(not OC:FindFirstChild("Porshe991_before_rebuild"), "backup already there")
old.Name = "Porshe991_before_rebuild"
old.Parent = OC
new.Parent = V
-- pivot on the ground, midway between the axles; stand on the old spot
local c, low = Vector3.zero, math.huge
for _, t in tyres do c += t.Position / 4; low = math.min(low, t.Position.Y - t.Size.Y / 2) end
new.WorldPivot = CFrame.new(c.X, low, c.Z)
new:PivotTo(pv)
IMPORTED.Parent = nil
if id then CH:FinishRecording(id, Enum.FinishRecordingOperation.Commit) end
return meshes .. " " .. tostring(new:GetExtentsSize())
