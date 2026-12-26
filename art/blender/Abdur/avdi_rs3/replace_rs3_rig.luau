-- Run in Edit after Import 3D of AvdiRS3_RIG_split.fbx, once Rigs.AvdiRS3 and PaintWithBody are in the place. REPLACES the installed RS3 (old one goes to ServerStorage.OldCarSkins). One undo step.
local IMPORTED = workspace:FindFirstChild("AvdiRS3_RIG_split")
assert(IMPORTED, "import not found")
local V = game.ReplicatedStorage.Assets.Nafis.Vehicles
local old = assert(V:FindFirstChild("AvdiRS3"), "AvdiRS3 not installed") -- replaced; kept in ServerStorage.OldCarSkins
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
	Brakes = { R(115, 118, 123), M.Metal, 0, 0.08 }, Calipers = { R(190, 20, 24), M.SmoothPlastic, 0, 0 },
}
local OFF_RED = { R(120, 10, 12), M.SmoothPlastic, 0, 0.1 }
-- mesh name without its corner or side -> the look it takes
local LOOK = { Door = "Body", Hatch = "Body", Mirror = "Body", DoorDark = "Trim", DoorShell = "Trim", HatchInner = "Trim", HatchDark = "Trim", HatchChrome = "Chrome", HatchLens = "RedLens", HatchAccent = "Accents",
	DoorTrim = "DoorCards", DoorDetail = "InteriorTrim", DoorAccent = "Accents", GlassDoor = "Glass", MirrorGlass = "Chrome", MirrorShell = "Trim", AmbientDoor = "Ambient",
	SteeringWheel = "Interior", SteeringWheelDark = "Trim", SteeringWheelMetal = "InteriorTrim", SteeringWheelAccent = "Accents", NitroButton = "Accents",
	Shifter = "Interior", ShifterDark = "Trim", ShifterMetal = "InteriorTrim", ShifterAccent = "Accents", HatchLight = "HatchLight", HatchReverse = "ReverseLights", HatchLining = "Interior", HatchMetal = "InteriorTrim", RearDoors = "Body", Diffuser = "Trim", TailLens = "RedLens", HandbrakeDark = "Trim", HandbrakeMetal = "InteriorTrim",
	PedalClutch = "InteriorTrim", PedalClutchDark = "Trim", PedalBrake = "InteriorTrim", PedalBrakeDark = "Trim", PedalThrottle = "InteriorTrim", PedalThrottleDark = "Trim",
	Tyre = "Wheels", Rim = "Rims", Brake = "Brakes", Caliper = "Calipers", GlassRear = "Glass" }
P.RedLens = { R(150, 8, 12), M.SmoothPlastic, 0.45, 0.08 }
P.DRL = { R(240, 244, 255), M.Neon, 0, 0 }
P.LowBeam, P.HighBeam, P.MirrorSignal = { R(60, 66, 74), M.SmoothPlastic, 0, 0.3 }, { R(60, 66, 74), M.SmoothPlastic, 0, 0.3 }, { R(205, 200, 192), M.SmoothPlastic, 0, 0.1 }
P.RunningLights, P.HatchLight = { R(190, 14, 14), M.SmoothPlastic, 0, 0.1 }, { R(190, 14, 14), M.SmoothPlastic, 0, 0.1 }
P.BrakeLights, P.HatchBrake, P.BrakeLight3 = OFF_RED, OFF_RED, OFF_RED
P.Indicator, P.HatchSignal, P.ReverseLights = { R(150, 84, 20), M.SmoothPlastic, 0, 0.1 }, { R(150, 84, 20), M.SmoothPlastic, 0, 0.1 }, { R(200, 200, 196), M.SmoothPlastic, 0, 0.1 }
local new = Instance.new("Model")
new.Name = "AvdiRS3"
new:SetAttribute("StudsPerMetre", 4)
new:SetAttribute("RealSize", true)
for k, v in old:GetAttributes() do if k ~= "RBX_ReimportId" and k ~= "SourceModelId" and k ~= "CabinAssetId" and k ~= "DetailAssetId" and k ~= "WheelAssetId" then new:SetAttribute(k, v) end end
new:SetAttribute("ModelRevision", "AvdiRS3-v1rig-20261225")
new:SetAttribute("Rig", "AvdiRS3")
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
		if base == "Body" then d:SetAttribute("CarRig", "AvdiRS3"); d:AddTag("RigShell") end
		if (LOOK[base] or base) == "Body" then local was = old.Body d.Color, d.Material, d.Reflectance = was.Color, was.Material, 0.12 end
		if base == "RearGlass" or base == "Hatch" or base == "HatchDark" then d.DoubleSided = true end -- seen from below with the lid open
		meshes += 1
		d.Parent = new
	end
end
assert(meshes == 86, "expected 86 meshes, got " .. meshes)
for _, k in { "FL", "FR", "RL", "RR" } do assert(tyres[k], "missing tyre " .. k) end
assert(tyres.FL.Position.Z < tyres.RL.Position.Z - 10 and tyres.FL.Position.X < tyres.FR.Position.X, "nose must face -Z, driver on -X")
-- the two live displays: thin plates a hair in front of the glass
local rig = require(game.ReplicatedStorage.Nafis.Rigs.AvdiRS3)
local origin = new.Body.CFrame * CFrame.new(-rig.Anchor.At)
for name, d in { ClusterDisplay = { Vector3.new(-1.4, 3.608, -2.563), Vector3.new(0, 0.119, 0.993), Vector3.new(0.94, 0.33, 0.01) }, CentreScreen = { Vector3.new(0.056, 3.389, -2.058) + Vector3.new(-0.146, 0.414, 0.899) * 0.004, Vector3.new(-0.146, 0.414, 0.899), Vector3.new(0.97, 0.34, 0.01) } } do
	local p = Instance.new("Part")
	p.Name, p.Size, p.Color, p.Material, p.CastShadow = name, d[3], R(6, 9, 14), M.SmoothPlastic, false
	p.CFrame = origin * CFrame.lookAt(d[1], d[1] + d[2])
	p.Parent = new
end
-- The game measures headroom under "Roof": a small unseen marker does that here. Then the number plate.
assert(new:FindFirstChild("GlassRear"), "old export: the glass is not split")
local function extra(name, size, cf, t)
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Transparency, p.CastShadow, p.CanCollide, p.Material = name, size, origin * cf, t, false, false, M.SmoothPlastic
	p.Parent = new
	return p
end
extra("Roof", Vector3.one * 0.05, CFrame.new(0, 5.125, 0.6), 1)
local out = Vector3.new(0, 0.109, 0.994).Unit
local spot = Vector3.new(0, 3.052, 8.7168) + out * 0.012
local plate = extra("HatchPlate", Vector3.new(1.2, 0.41, 0.012), CFrame.lookAt(spot, spot + out), 0)
plate.Color = R(160, 163, 168)
local face = Instance.new("SurfaceGui")
face.Name, face.Face, face.SizingMode, face.PixelsPerStud, face.LightInfluence = "PlateFace", Enum.NormalId.Front, Enum.SurfaceGuiSizingMode.PixelsPerStud, 120, 1
face.Parent = plate
local text = Instance.new("TextLabel")
text.Size, text.Position, text.BackgroundTransparency = UDim2.fromScale(0.86, 0.86), UDim2.fromScale(0.07, 0.07), 1
text.Text, text.TextScaled, text.Font, text.TextColor3 = "AVDI3", true, Enum.Font.RobotoMono, R(28, 30, 36)
text.Parent = face
local CH = game:GetService("ChangeHistoryService")
local id = CH:TryBeginRecording("Replace Avdi RS3")
local pv = old:GetPivot()
local OC = assert(game.ServerStorage:FindFirstChild("OldCarSkins"), "no OldCarSkins folder")
assert(not OC:FindFirstChild("AvdiRS3_before_rebuild"), "backup already there")
old.Name = "AvdiRS3_before_rebuild"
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
