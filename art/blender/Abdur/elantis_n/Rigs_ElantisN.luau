-- Elantis N rig: settings only, same layout as NissonZed. Pivots and the suspension table come from
-- the Blender export (ELANTRA_work/rigsplit.py, insets.py). Studs, car facing -Z, origin on the road
-- under the model's centre. No Drive table on purpose: the car drives exactly as it did before.
local rgb = Color3.fromRGB
local v3 = Vector3.new

local PAD = v3(-1, 0, 0) -- pedals, levers and wheels turn about the car's cross axis

return {
	Pivots = {
		Hinge_Door_L = { At = v3(-3.26, 2.4, -3.448), Axis = v3(0, 1, 0) },
		Hinge_Door_R = { At = v3(3.26, 2.4, -3.448), Axis = v3(0, 1, 0) },
		Hinge_Hatch = { At = v3(0, 4.6, 6.8), Axis = PAD },
		PedalClutch = { At = v3(-1.68, 2.27, -3.8), Axis = PAD },
		PedalBrake = { At = v3(-1.2, 2.27, -3.8), Axis = PAD },
		PedalThrottle = { At = v3(-0.76, 2.33, -3.82), Axis = PAD },
		-- The gauges are drawn on the display, so these three turn nothing.
		Needle1 = { At = v3(-1.62, 3.65, -2.63), Axis = v3(0, 0.153, 0.988) },
		Needle2 = { At = v3(-1.62, 3.65, -2.63), Axis = v3(0, 0.153, 0.988) },
		Needle3 = { At = v3(-1.62, 3.65, -2.63), Axis = v3(0, 0.153, 0.988) },
		SteeringWheel = { At = v3(-1.44, 3.572, -1.728), Axis = v3(0, 0.4254, 0.905) },
		Shifter = { At = v3(-0.016, 2.34, -1.496), Axis = PAD },
		Handbrake = { At = v3(-0.258, 2.4, -0.33), Axis = PAD },
		Wheel_FL = { At = v3(-3.1232, 1.308, -5.44), Axis = PAD },
		Wheel_FR = { At = v3(3.1232, 1.308, -5.44), Axis = PAD },
		Wheel_RL = { At = v3(-3.1232, 1.308, 5.44), Axis = PAD },
		Wheel_RR = { At = v3(3.1232, 1.308, 5.44), Axis = PAD },
	},
	TravelStep = 0.03,
	Inset = {
		Front = {
			{ Steer = -24, Row = { 0, 0, 0.072, 0.132, 0.17 } },
			{ Steer = -12, Row = { 0, 0, 0.072, 0.108, 0.132 } },
			{ Steer = 0, Row = { 0, 0, 0.036, 0.048, 0.048 } },
			{ Steer = 12, Row = { 0, 0, 0.048, 0.084, 0.12 } },
			{ Steer = 24, Row = { 0, 0, 0.06, 0.12, 0.17 } },
		},
		Rear = { { Steer = 0, Row = { 0, 0, 0, 0, 0 } } },
	},
	RollInset = 0.012,
	RollFade = 0.03,
	LeanDegPerStud = 30,
	LeanMaxDeg = 4.5,
	StopMax = 0.1, -- a firm track car: the body dips about 2.5 cm at most
	StopRelease = 1.2,
	Anchor = { Part = "Body", At = v3(0, 3.1389, 0.2749) },
	TyreRadius = 1.308,
	WheelBase = 10.88,
	HubInset = 0,
	SteerDeg = 24,

	Groups = {
		Door_L = { "Door_L", "DoorDark_L", "DoorShell_L", "DoorTrim_L", "DoorDetail_L", "DoorAccent_L", "GlassDoor_L", "Mirror_L", "MirrorGlass_L", "MirrorSignal_L", "AmbientDoor_L" },
		Door_R = { "Door_R", "DoorDark_R", "DoorShell_R", "DoorTrim_R", "DoorDetail_R", "DoorAccent_R", "GlassDoor_R", "Mirror_R", "MirrorGlass_R", "MirrorSignal_R", "AmbientDoor_R" },
		Hatch = { "Hatch", "HatchDark", "HatchInner", "HatchAccent", "HatchChrome", "HatchLens", "HatchLight" },
		SteeringWheel = { "SteeringWheel", "SteeringWheelDark", "SteeringWheelMetal", "SteeringWheelAccent", "NitroButton" },
		PedalClutch = { "PedalClutch", "PedalClutchDark" },
		PedalBrake = { "PedalBrake", "PedalBrakeDark" },
		PedalThrottle = { "PedalThrottle", "PedalThrottleDark" },
		Shifter = { "Shifter", "ShifterDark", "ShifterMetal", "ShifterAccent" },
		Handbrake = { "HandbrakeDark", "HandbrakeMetal" },
		Needle1 = {},
		Needle2 = {},
		Needle3 = {},
	},
	Wheels = {
		FL = { Roll = { "Tyre_FL", "Rim_FL", "Brake_FL" }, Still = { "Caliper_FL" } },
		FR = { Roll = { "Tyre_FR", "Rim_FR", "Brake_FR" }, Still = { "Caliper_FR" } },
		RL = { Roll = { "Tyre_RL", "Rim_RL", "Brake_RL" }, Still = { "Caliper_RL" } },
		RR = { Roll = { "Tyre_RR", "Rim_RR", "Brake_RR" }, Still = { "Caliper_RR" } },
	},
	DoorDeg = { Door_L = -58, Door_R = 58, Hatch = 62 },

	-- Plain paint, no textures: the tag PaintWithBody (Abdur/Client/PaintWithBody) copies Body's colour.
	Paint = { From = "Body", To = {}, Tone = 1 },
	RoofColour = rgb(136, 193, 239),
	Looks = {
		Headlights = { "DRL", "LowBeam", "HighBeam" },
		Rims = { "Rim_FL", "Rim_FR", "Rim_RL", "Rim_RR" },
		Tint = { "Glass", "GlassDoor_L", "GlassDoor_R", "RearGlass" },
		Interior = { "Seats", "DoorCards", "DoorTrim_L", "DoorTrim_R" },
	},
	MirrorParts = { { "Mirror_L", "MirrorGlass_L", "MirrorSignal_L" }, { "Mirror_R", "MirrorGlass_R", "MirrorSignal_R" } },

	Lamps = {
		DRL = { Parts = { "DRL" }, Colour = rgb(235, 242, 255) },
		Low = { Parts = { "LowBeam" }, Colour = rgb(255, 248, 236) },
		High = { Parts = { "HighBeam" }, Colour = rgb(235, 242, 255) },
		Running = { Parts = { "RunningLights", "HatchLight" }, Colour = rgb(235, 18, 14) },
		Brake = { Parts = { "BrakeLights" }, Colour = rgb(255, 50, 35) },
		Brake3 = { Parts = { "BrakeLight3" }, Colour = rgb(255, 40, 25) },
		Reverse = { Parts = { "ReverseLights" }, Colour = rgb(255, 255, 250) },
		Left = { Parts = { "Indicator_L", "MirrorSignal_L" }, Colour = rgb(255, 120, 10) },
		Right = { Parts = { "Indicator_R", "MirrorSignal_R" }, Colour = rgb(255, 120, 10) },
	},
	Beams = {
		Low = { At = v3(2.9, 2.44, -8.7), Dir = v3(0, -0.11, -1), Range = 60, Angle = 75, Brightness = 4, Colour = rgb(255, 246, 230), Shadows = true },
		High = { At = v3(2.45, 2.44, -8.8), Dir = v3(0, -0.03, -1), Range = 60, Angle = 48, Brightness = 6, Colour = rgb(235, 242, 255) },
		Brake = { At = v3(2.6, 3.4, 9.5), Dir = v3(0, -0.35, 1), Range = 11, Angle = 80, Brightness = 0.7, Colour = rgb(255, 20, 10) },
		Reverse = { At = v3(0.3, 1.55, 9.8), Dir = v3(0, -0.2, 1), Range = 18, Angle = 90, Brightness = 1.4, Colour = rgb(255, 255, 250) },
	},

	Driver = {
		Glass = { "Glass", "GlassDoor_L", "GlassDoor_R" },
		Shell = { "Body", "Roof", "Trim", "Interior", "InteriorTrim", "Door_L", "Door_R", "DoorDark_L", "DoorDark_R", "DoorTrim_L", "DoorTrim_R", "Hatch", "HatchInner", "Mirror_L", "Mirror_R" },
		Hip = v3(-1.44, 2.02, 0.05),
		HeadY = 4.2,
		HalfWidth = 1.2,
		RoofY = 5.35,
		BackZ = 1.1,
		Recline = 8,
		Wheel = { Radius = 0.676, Grip = -8 },
		Shifter = v3(-0.016, 2.95, -1.47),
		Nitro = v3(-1.09, 3.29, -1.6),
		Lap = v3(-1.44, 2.5, -0.5),
		Throttle = v3(-0.76, 1.5, -3.05),
		Brake = v3(-1.2, 1.62, -3.08),
		Rest = v3(-2.2, 1.5, -3.0),
	},

	Mirrors = {
		{ Main = true, At = v3(0, 4.86, -1.695), Normal = v3(0, 0.008, 1), Size = Vector2.new(0.9, 0.2), Look = v3(0, -0.03, 1), Fov = 24, Round = 0.3 },
		{ Part = "MirrorGlass_L", At = v3(-3.844, 3.902, -2.374), Normal = v3(0.378, -0.003, 0.926), Size = Vector2.new(0.7, 0.45), Look = v3(-0.2, -0.07, 1), Fov = 34, Round = 0.3 },
		{ Part = "MirrorGlass_R", At = v3(3.844, 3.902, -2.374), Normal = v3(-0.378, -0.003, 0.926), Size = Vector2.new(0.7, 0.45), Look = v3(0.2, -0.07, 1), Fov = 34, Round = 0.3 },
	},
	Exhaust = { Tips = { v3(-2.44, 1.32, 9.0), v3(2.44, 1.32, 9.0) }, Radius = 0.16 },

	Cockpit = {
		Eye = v3(-1.44, 4.5, 0.2),
		EyePitch = -6,
		View = { Fov = 66, Min = 50, Max = 85, SpeedFov = 5, NitroFov = 8, AccelFov = 1.5, BrakeFov = 1.5, Roll = 0.2, Shake = 0.2, IntoBend = 0.13, BendMaxDeg = 9 },
		Dash = v3(0, 4.65, -0.85),
		Cluster = "ClusterDisplay",
		ClusterFace = "Front",
		Screen = "CentreScreen",
		ScreenFace = "Front",
		Redline = 7000,
		WheelTurnDeg = 130,
		PedalDeg = 14,
		ShiftDeg = 9,
		HandbrakeDeg = 22,
		NeedleSweepDeg = 270,
		Strips = { "Ambient", "AmbientDoor_L", "AmbientDoor_R" },
		NitroButton = "NitroButton",
		Glow = {
			{ At = v3(-1.43, 4.8, -0.1), Range = 6, Brightness = 1.3, Colour = rgb(190, 205, 235) },
			{ At = v3(0.3, 3.7, -0.9), Range = 6, Brightness = 1.1, Colour = rgb(190, 205, 235) },
			{ At = v3(1.7, 3.6, -0.9), Range = 5, Brightness = 0.8, Colour = rgb(190, 205, 235) },
			{ At = v3(-1.5, 2, -3), Range = 5, Brightness = 1.6, Ambient = true },
			{ At = v3(1.5, 2, -3), Range = 5, Brightness = 1.6, Ambient = true },
			{ At = v3(-2.3, 3.2, -0.6), Range = 4, Brightness = 1.1, Ambient = true },
			{ At = v3(2.3, 3.2, -0.6), Range = 4, Brightness = 1.1, Ambient = true },
		},
		NightDim = {},
	},
}
