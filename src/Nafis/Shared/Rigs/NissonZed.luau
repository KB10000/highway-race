-- Nisson Zed rig. Pivots and the suspension table come from the Blender export (cars/NissonZed);
-- everything else is hand-tuned. Studs, car facing -Z, origin on the road under the model's centre.
local rgb = Color3.fromRGB

return {
	Pivots = {
		Hinge_Door_L = { At = Vector3.new(-3.6233, 2.2000, -2.1777), Axis = Vector3.new(0.0000, 1.0000, 0.0000) },
		Hinge_Door_R = { At = Vector3.new(3.6233, 2.2000, -2.1777), Axis = Vector3.new(0.0000, 1.0000, 0.0000) },
		Hinge_Hatch = { At = Vector3.new(0.0000, 4.9541, 3.2726), Axis = Vector3.new(-1.0000, 0.0000, 0.0000) },
		PedalClutch = { At = Vector3.new(-1.9135, 2.4563, -3.2271), Axis = Vector3.new(-1.0000, 0.0000, 0.0000) },
		PedalBrake = { At = Vector3.new(-1.4775, 2.4963, -3.2271), Axis = Vector3.new(-1.0000, 0.0000, 0.0000) },
		PedalThrottle = { At = Vector3.new(-1.0997, 2.4371, -3.2275), Axis = Vector3.new(-1.0000, 0.0000, 0.0000) },
		Needle1 = { At = Vector3.new(-0.3360, 3.6960, -1.9520), Axis = Vector3.new(-0.4208, 0.1099, 0.9005) },
		Needle2 = { At = Vector3.new(0.0140, 3.7080, -1.7960), Axis = Vector3.new(-0.4208, 0.1099, 0.9005) },
		Needle3 = { At = Vector3.new(0.3640, 3.7200, -1.6400), Axis = Vector3.new(-0.4208, 0.1099, 0.9005) },
		SteeringWheel = { At = Vector3.new(-1.4606, 3.2350, -0.3637), Axis = Vector3.new(-0.0002, 0.2408, 0.9706) },
		ClusterDisplay = { At = Vector3.new(-1.4264, 3.5809, -1.4798), Axis = Vector3.new(0.0004, 0.0042, 1.0000) },
		Shifter = { At = Vector3.new(0.0002, 2.0000, -0.1444), Axis = Vector3.new(-1.0000, 0.0000, 0.0000) },
		Handbrake = { At = Vector3.new(-0.3219, 2.2671, 1.1929), Axis = Vector3.new(-1.0000, 0.0000, 0.0000) },
		Wheel_FL = { At = Vector3.new(-3.1801, 1.3600, -4.9840), Axis = Vector3.new(-1.0000, 0.0000, 0.0000) },
		Wheel_FR = { At = Vector3.new(3.1801, 1.3600, -4.9840), Axis = Vector3.new(-1.0000, 0.0000, 0.0000) },
		Wheel_RL = { At = Vector3.new(-3.1801, 1.3600, 5.2160), Axis = Vector3.new(-1.0000, 0.0000, 0.0000) },
		Wheel_RR = { At = Vector3.new(3.1801, 1.3600, 5.2160), Axis = Vector3.new(-1.0000, 0.0000, 0.0000) },
	},
	-- How far (studs) a wheel moves in while the body sinks over it: one row per steering angle, one column per 10 mm of travel.
	TravelStep = 0.0400,
	Inset = {
		Front = {
			{ Steer = -24, Row = { 0.0000, 0.0880, 0.1240, 0.1480, 0.1720, 0.1960, 0.2080, 0.2200 } },
			{ Steer = -12, Row = { 0.0000, 0.0840, 0.0960, 0.1080, 0.1320, 0.1440, 0.1440, 0.1440 } },
			{ Steer = 0, Row = { 0.0000, 0.0600, 0.0720, 0.0720, 0.0720, 0.0840, 0.0840, 0.0840 } },
			{ Steer = 12, Row = { 0.0000, 0.0840, 0.1080, 0.1320, 0.1560, 0.1680, 0.1800, 0.1800 } },
			{ Steer = 24, Row = { 0.0000, 0.0880, 0.1240, 0.1600, 0.1960, 0.2200, 0.2440, 0.2560 } },
		},
		Rear = {
			{ Steer = 0, Row = { 0.0000, 0.0600, 0.0720, 0.0720, 0.0720, 0.0720, 0.0720, 0.0720 } },
		},
	},
	RollInset = 0.030, -- extra studs in per degree of body roll, so the leaning arch clears the tyre at small travel
	RollFade = 0.04, -- studs of droop over which that fades out
	LeanDegPerStud = 30.00,
	LeanMaxDeg = 4.5,
	-- Bump stop: the body's visible lean / dive / sink gets stiffer and never passes StopMax studs over a wheel. Looks only: the driving physics are not touched. Set per car.
	StopMax = 0.29,
	StopRelease = 1.2, -- how fast it lets go again (per second)
	-- One mesh whose place in the layout is known: the rig finds the car's origin from it.
	Anchor = { Part = "Body", At = Vector3.new(0, 2.5017, -0.0012) },
	TyreRadius = 1.465,
	WheelBase = 10.2,
	HubInset = 0.4, -- studs from the wheel centre inboard to the point it steers and leans about
	SteerDeg = 24,

	-- Which meshes move with which joint. Anything not listed (tuning kits too) follows the body.
	Groups = {
		Door_L = { "Door_L", "DoorSeal_L", "DoorTrim_L", "GlassDoor_L", "Mirror_L", "MirrorGlass_L", "MirrorSignal_L", "AmbientDoor_L", "AmbientTrim_L", "CabinSeal_L" },
		Door_R = { "Door_R", "DoorSeal_R", "DoorTrim_R", "GlassDoor_R", "Mirror_R", "MirrorGlass_R", "MirrorSignal_R", "AmbientDoor_R", "AmbientTrim_R", "CabinSeal_R" },
		Hatch = { "Hatch", "HatchInner", "HatchSeal", "GlassRear", "CabinSeal_Hatch", "BrakeLight3" },
		SteeringWheel = { "SteeringWheel", "NitroButton", "NitroBezel" },
		PedalClutch = { "PedalClutch" },
		PedalBrake = { "PedalBrake" },
		PedalThrottle = { "PedalThrottle" },
		Shifter = { "Shifter" },
		Handbrake = { "Handbrake" },
		Needle1 = { "Needle1" },
		Needle2 = { "Needle2" },
		Needle3 = { "Needle3" },
	},
	-- Rolls with the road / only steers and tucks (brake calipers never roll).
	Wheels = {
		FL = { Roll = { "Tyre_FL", "Rim_FL" }, Still = { "Caliper_FL" } },
		FR = { Roll = { "Tyre_FR", "Rim_FR" }, Still = { "Caliper_FR" } },
		RL = { Roll = { "Tyre_RL", "Rim_RL" }, Still = { "Caliper_RL" } },
		RR = { Roll = { "Tyre_RR", "Rim_RR" }, Still = { "Caliper_RR" } },
	},
	DoorDeg = { Door_L = -58, Door_R = 58, Hatch = 62 },

	-- Textured paint: the game colours Body / Roof, the rig passes it on to these meshes' texture tint.
	-- Tone > 1 deepens strong colours under Roblox's light and leaves white and black alone.
	Paint = { From = "Body", To = { "Body", "Hatch", "Door_L", "Door_R" }, Tone = 1.6 },
	RoofColour = rgb(14, 14, 16), -- unless the car carries a RoofColour attribute
	-- Tuning shop looks (Shared/Tuning.ApplyCosmetics): which meshes each one colours.
	Looks = {
		Headlights = { "DRL", "LowBeam", "HighBeam" },
		Rims = { "Rim_FL", "Rim_FR", "Rim_RL", "Rim_RR" },
		Tint = { "Glass", "GlassDoor_L", "GlassDoor_R", "GlassRear" },
		Interior = { "Seats", "DoorTrim_L", "DoorTrim_R" },
	},
	-- What comes off when a mirror is knocked off: the housing flies, the rest goes with it.
	MirrorParts = { { "Mirror_L", "MirrorGlass_L", "MirrorSignal_L" }, { "Mirror_R", "MirrorGlass_R", "MirrorSignal_R" } },

	Lamps = {
		DRL = { Parts = { "DRL" }, Colour = rgb(214, 226, 245) },
		Low = { Parts = { "LowBeam" }, Colour = rgb(255, 246, 232) },
		High = { Parts = { "HighBeam" }, Colour = rgb(235, 242, 255) },
		Running = { Parts = { "RunningLights" }, Colour = rgb(255, 24, 14) },
		Brake = { Parts = { "BrakeLights" }, Colour = rgb(255, 60, 40) },
		Brake3 = { Parts = { "BrakeLight3" }, Colour = rgb(255, 40, 25) },
		Reverse = { Parts = { "ReverseLights" }, Colour = rgb(255, 255, 250) },
		Left = { Parts = { "Indicator_L", "MirrorSignal_L" }, Colour = rgb(255, 120, 10) },
		Right = { Parts = { "Indicator_R", "MirrorSignal_R" }, Colour = rgb(255, 120, 10) },
	},
	-- Smoked lens over the tail lamps: clearer while they are lit.
	Lens = { Part = "TailLens", Lit = 0.68, By = { "Running", "Brake" } },
	-- Light thrown on the road (mirrored left / right). The tail ones sit behind the bumper and aim
	-- away from it, so the number plate and exhaust tips stay their own colour.
	Beams = {
		Low = { At = Vector3.new(2.45, 2.6, -8.4), Dir = Vector3.new(0, -0.11, -1), Range = 60, Angle = 75, Brightness = 4, Colour = rgb(255, 246, 230), Shadows = true },
		High = { At = Vector3.new(2, 2.7, -8.4), Dir = Vector3.new(0, -0.03, -1), Range = 60, Angle = 48, Brightness = 6, Colour = rgb(235, 242, 255) },
		Brake = { At = Vector3.new(2.4, 2.9, 9.6), Dir = Vector3.new(0, -0.35, 1), Range = 11, Angle = 80, Brightness = 0.7, Colour = rgb(255, 20, 10) },
		Reverse = { At = Vector3.new(1.9, 2.8, 9.4), Dir = Vector3.new(0, -0.3, 1), Range = 18, Angle = 90, Brightness = 1.4, Colour = rgb(255, 255, 250) },
	},

	-- The driver as an actor (Client/Rig/RigDriver), measured from the seat, wheel and pedals.
	Driver = {
		Glass = { "Glass", "GlassDoor_L", "GlassDoor_R" },
		Shell = { "Body", "Roof", "Cabin", "Trim", "Door_L", "Door_R", "DoorTrim_L", "DoorTrim_R", "Hatch", "HatchInner", "Mirror_L", "Mirror_R", "Dash" }, -- throws no shadow on the face in a close-up
		Hip = Vector3.new(-1.42, 2.02, 0.72), -- between the hips, sitting on the cushion
		HeadY = 3.86, -- middle of the head
		HalfWidth = 1.3, -- door trim to console
		RoofY = 4.88,
		BackZ = 1.95, -- the backrest behind the shoulders
		Recline = 6,
		Wheel = { Radius = 0.77, Grip = -8 },
		Shifter = Vector3.new(0, 2.78, -0.12),
		Nitro = Vector3.new(-1.02, 3.27, -0.31),
		Lap = Vector3.new(-1.42, 2.5, 0.1),
		Throttle = Vector3.new(-1.1, 1.62, -2.1),
		Brake = Vector3.new(-1.45, 1.78, -2.14),
		Rest = Vector3.new(-2.05, 1.45, -1.9),
	},

	-- Straight-line driving (Rigs/SimDrive), from the car's own spec sheet and gearbox. Mph per second.
	Drive = { Turbo = true, Grip = 24, Punch = 1.9, EngineBrake = 2, Brake = 55 },

	-- Glass of each mirror: place, the way it faces, size, and where it looks (back along the car).
	Mirrors = {
		{ Main = true, At = Vector3.new(-0.048, 4.562, -0.396), Normal = Vector3.new(-0.32, -0.06, 0.94), Size = Vector2.new(0.87, 0.215), Look = Vector3.new(0, -0.03, 1), Fov = 24, Round = 0.35 },
		{ Part = "MirrorGlass_L", At = Vector3.new(-3.57, 3.88, -0.39), Normal = Vector3.new(0.375, 0, 0.927), Size = Vector2.new(0.6, 0.48), Look = Vector3.new(-0.2, -0.07, 1), Fov = 34, Round = 0.25 },
		{ Part = "MirrorGlass_R", At = Vector3.new(3.57, 3.88, -0.39), Normal = Vector3.new(-0.375, 0, 0.927), Size = Vector2.new(0.6, 0.48), Look = Vector3.new(0.2, -0.07, 1), Fov = 34, Round = 0.25 },
	},
	Exhaust = { Tips = { Vector3.new(-1.5, 1.36, 8.45), Vector3.new(1.5, 1.36, 8.45) }, Radius = 0.24 },

	Cockpit = {
		Eye = Vector3.new(-1.46, 4.28, 1.35), -- first person: the driver's eyes
		EyePitch = -6,
		-- First person: steady and clear. The view barely zooms with speed, leans or shakes, and
		-- turns a little into the bend. The mouse wheel changes Fov between Min and Max.
		View = { Fov = 66, Min = 50, Max = 85, SpeedFov = 5, NitroFov = 4, AccelFov = 1.5, BrakeFov = 1.5, Roll = 0.2, Shake = 0.2, IntoBend = 0.13, BendMaxDeg = 9 },
		Dash = Vector3.new(0, 4.35, 0.3), -- the dashboard view
		Cluster = "ClusterDisplay",
		ClusterFace = "Back",
		Screen = "CentreScreen",
		ScreenFace = "Front",
		Redline = 7000,
		WheelTurnDeg = 130,
		PedalDeg = 14,
		ShiftDeg = 9,
		HandbrakeDeg = 22,
		NeedleSweepDeg = 270, -- the needles are modelled at full scale
		Strips = { "Ambient_Dash", "AmbientDoor_L", "AmbientDoor_R" },
		NitroButton = "NitroButton",
		-- Soft light at night, only while you look from inside (it would shine through the body
		-- outside): position, range, strength. "Ambient" ones take the player's colour.
		Glow = {
			{ At = Vector3.new(-1.43, 4.5, 1.1), Range = 6, Brightness = 1.3, Colour = rgb(190, 205, 235) },
			{ At = Vector3.new(0.3, 3.3, 0.3), Range = 6, Brightness = 1.1, Colour = rgb(190, 205, 235) },
			{ At = Vector3.new(1.7, 3.2, 0.3), Range = 5, Brightness = 0.8, Colour = rgb(190, 205, 235) },
			{ At = Vector3.new(-1.5, 1.8, -1.8), Range = 5, Brightness = 1.6, Ambient = true },
			{ At = Vector3.new(1.5, 1.8, -1.8), Range = 5, Brightness = 1.6, Ambient = true },
			{ At = Vector3.new(-2.2, 3, 0.6), Range = 4, Brightness = 1.1, Ambient = true },
			{ At = Vector3.new(2.2, 3, 0.6), Range = 4, Brightness = 1.1, Ambient = true },
		},
		NightDim = { MirrorGlass_L = 0.25, MirrorGlass_R = 0.25 }, -- mirrors go dark with the street
	},
}
