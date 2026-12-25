-- Run in Edit after Import 3D of ElantisN_RIG_split.fbx, once Rigs.ElantisN and PaintWithBody are in the place. REPLACES the installed Elantis (old one goes to ServerStorage.OldCarSkins). One undo step.
local IMPORTED = workspace:FindFirstChild("ElantisN_RIG_split")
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
local OFF_RED = { R(120, 10, 12), M.SmoothPlastic, 0, 0.1 }
-- mesh name without its corner or side -> the look it takes
local LOOK = { Door = "Body", Hatch = "Body", Mirror = "Body", DoorDark = "Trim", DoorShell = "Trim", HatchInner = "Trim", HatchDark = "Trim", HatchChrome = "Chrome", HatchLens = "Lens", HatchAccent = "Accents",
	DoorTrim = "DoorCards", DoorDetail = "InteriorTrim", DoorAccent = "Accents", GlassDoor = "Glass", MirrorGlass = "Chrome", AmbientDoor = "Ambient",
	SteeringWheel = "Interior", SteeringWheelDark = "Trim", SteeringWheelMetal = "InteriorTrim", SteeringWheelAccent = "Accents", NitroButton = "Accents",
	Shifter = "Interior", ShifterDark = "Trim", ShifterMetal = "InteriorTrim", ShifterAccent = "Accents", HandbrakeDark = "Trim", HandbrakeMetal = "InteriorTrim",
	PedalClutch = "InteriorTrim", PedalClutchDark = "Trim", PedalBrake = "InteriorTrim", PedalBrakeDark = "Trim", PedalThrottle = "InteriorTrim", PedalThrottleDark = "Trim",
	Tyre = "Wheels", Rim = "Rims", Brake = "Brakes", Caliper = "Calipers" }
P.DRL = { R(240, 244, 255), M.Neon, 0, 0 }
P.LowBeam, P.HighBeam, P.MirrorSignal = { R(225, 228, 232), M.SmoothPlastic, 0, 0.2 }, { R(225, 228, 232), M.SmoothPlastic, 0, 0.2 }, { R(205, 200, 192), M.SmoothPlastic, 0, 0.1 }
P.RunningLights, P.HatchLight = { R(190, 14, 14), M.SmoothPlastic, 0, 0.1 }, { R(190, 14, 14), M.SmoothPlastic, 0, 0.1 }
P.BrakeLights, P.BrakeLight3, P.Indicator, P.RearFog, P.ReverseLights = OFF_RED, OFF_RED, OFF_RED, OFF_RED, OFF_RED
local new = Instance.new("Model")
new.Name = "ElantisN"
new:SetAttribute("StudsPerMetre", 4)
new:SetAttribute("RealSize", true)
for k, v in old:GetAttributes() do if k ~= "RBX_ReimportId" and k ~= "SourceModelId" then new:SetAttribute(k, v) end end
new:SetAttribute("ModelRevision", "Elantis-v5rig-20261225")
new:SetAttribute("Rig", "ElantisN")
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
		if base == "Body" then d:SetAttribute("CarRig", "ElantisN"); d:AddTag("RigShell") end
		-- keep the looks the live car has now
		local was = old:FindFirstChild(LOOK[base] or base)
		if (LOOK[base] or base) == "Body" or base == "Roof" or (LOOK[base] or base) == "Glass" or base == "RearGlass" then if was then d.Color, d.Material, d.Transparency, d.Reflectance = was.Color, was.Material, was.Transparency, was.Reflectance end end
		meshes += 1
		d.Parent = new
	end
end
assert(meshes == 88, "expected 88 meshes, got " .. meshes)
for _, k in { "FL", "FR", "RL", "RR" } do assert(tyres[k], "missing tyre " .. k) end
assert(tyres.FL.Position.Z < tyres.RL.Position.Z - 10 and tyres.FL.Position.X < tyres.FR.Position.X, "nose must face -Z, driver on -X")
-- the two live displays: thin plates a hair in front of the glass
local rig = require(game.ReplicatedStorage.Nafis.Rigs.ElantisN)
local origin = new.Body.CFrame * CFrame.new(-rig.Anchor.At)
for name, d in { ClusterDisplay = { Vector3.new(-1.45, 3.652, -2.616), Vector3.new(-0.004, 0.153, 0.988), Vector3.new(1.06, 0.36, 0.01) }, CentreScreen = { Vector3.new(-0.08, 3.652, -2.506), Vector3.new(-0.165, 0.151, 0.975), Vector3.new(0.88, 0.38, 0.01) } } do
	local p = Instance.new("Part")
	p.Name, p.Size, p.Color, p.Material, p.CastShadow = name, d[3], R(6, 9, 14), M.SmoothPlastic, false
	p.CFrame = origin * CFrame.lookAt(d[1], d[1] + d[2])
	p.Parent = new
end
local CH = game:GetService("ChangeHistoryService")
local id = CH:TryBeginRecording("Replace Elantis N")
local pv = old:GetPivot()
local OC = assert(game.ServerStorage:FindFirstChild("OldCarSkins"), "no OldCarSkins folder")
old.Name = "ElantisN_v938_before_rig"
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
