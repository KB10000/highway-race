-- Tuning for vehicles, traffic, near misses, crashes and the car camera.
-- Speeds are in mph; scripts convert with Shared.Units.

export type Vehicle = {
	DisplayName: string,
	Price: number,
	Size: Vector3, -- collision box (studs)
	MaxSpeedMph: number,
	ReverseMph: number,
	AccelMph: number, -- mph gained per second at low speed (tapers near top speed)
	BrakeMph: number, -- mph lost per second while braking
	CoastMph: number, -- mph lost per second off throttle
	SteerRateLow: number, -- yaw rate (rad/s) at low speed
	SteerRateHigh: number, -- yaw rate (rad/s) at top speed
	SteerFullMph: number, -- below this, steering fades out (no turning on the spot)
	StraightenRate: number, -- how fast the car lines up with the road after you let go of steering
	GripAccel: number, -- studs/s^2 the drive force can apply (arcade grip)
}

-- Every car the player can drive. Add new cars here; PlayerData stores the
-- selected id and the ids a player owns.
local Vehicles: { [string]: Vehicle } = {
	Starter = {
		DisplayName = "Starter",
		Price = 0,
		Size = Vector3.new(7, 2.2, 15),
		MaxSpeedMph = 170,
		ReverseMph = 25,
		AccelMph = 40,
		BrakeMph = 120,
		CoastMph = 10,
		SteerRateLow = 2.2,
		SteerRateHigh = 0.8,
		SteerFullMph = 20,
		StraightenRate = 1,
		GripAccel = 350,
	},
	HotHatch = {
		DisplayName = "Hot Hatch",
		Price = 8000,
		Size = Vector3.new(6.9, 2.4, 13),
		MaxSpeedMph = 180,
		ReverseMph = 25,
		AccelMph = 50,
		BrakeMph = 135,
		CoastMph = 10,
		SteerRateLow = 2.4,
		SteerRateHigh = 0.95,
		SteerFullMph = 18,
		StraightenRate = 1,
		GripAccel = 380,
	},
	Muscle = {
		DisplayName = "Muscle",
		Price = 25000,
		Size = Vector3.new(7.2, 2.6, 16),
		MaxSpeedMph = 195,
		ReverseMph = 25,
		AccelMph = 56,
		BrakeMph = 115,
		CoastMph = 9,
		SteerRateLow = 2.0,
		SteerRateHigh = 0.75,
		SteerFullMph = 20,
		StraightenRate = 1,
		GripAccel = 360,
	},
	Supercar = {
		DisplayName = "Supercar",
		Price = 75000,
		Size = Vector3.new(7.4, 2.0, 15.5),
		MaxSpeedMph = 215,
		ReverseMph = 25,
		AccelMph = 64,
		BrakeMph = 155,
		CoastMph = 8,
		SteerRateLow = 2.4,
		SteerRateHigh = 0.9,
		SteerFullMph = 18,
		StraightenRate = 1,
		GripAccel = 420,
	},
}

local CarConfig = {
	DefaultVehicle = "Starter",
	Vehicles = Vehicles,

	PlayerColors = {
		Color3.fromRGB(214, 40, 40),
		Color3.fromRGB(30, 110, 220),
		Color3.fromRGB(245, 180, 20),
		Color3.fromRGB(40, 170, 90),
		Color3.fromRGB(150, 60, 200),
		Color3.fromRGB(235, 235, 235),
	},

	Traffic = {
		-- Traffic mix. Skin = Blender model at ReplicatedStorage/Assets/Nafis/Traffic/<Skin>
		-- (falls back to blocks until imported). Size = physics box. Weight = how often
		-- it spawns. Lanes = lanes it may use (nil = any); trucks keep to the slow lanes.
		Types = {
			{ Skin = "Sedan", Size = Vector3.new(7, 2.6, 14), Weight = 4 },
			{ Skin = "Hatchback", Size = Vector3.new(6.8, 2.6, 12.5), Weight = 3 },
			{ Skin = "SUV", Size = Vector3.new(7.2, 3.4, 15.5), Weight = 2 },
			{ Skin = "BoxTruck", Size = Vector3.new(7.6, 4, 22), Weight = 1, Lanes = { 3, 4 } },
		},
		-- Each lane has one speed so traffic never rear-ends itself: lane 1 (left) is
		-- fastest, the last lane slowest.
		FastLaneMph = 70,
		SlowLaneMph = 45,
		PerPlayer = 26, -- cars kept in each player's window
		SpawnAhead = 1400, -- studs ahead of the player where new cars appear
		DespawnAhead = 1700,
		DespawnBehind = 500,
		MinGap = 70, -- studs between cars in the same lane
		PlayerClearance = 90, -- never spawn this close to a player car
		Colors = {
			Color3.fromRGB(120, 120, 125),
			Color3.fromRGB(200, 200, 205),
			Color3.fromRGB(25, 25, 30),
			Color3.fromRGB(110, 30, 30),
			Color3.fromRGB(30, 50, 100),
			Color3.fromRGB(70, 90, 70),
			Color3.fromRGB(180, 160, 120),
		},
	},

	NearMiss = {
		MinPlayerMph = 50, -- no near misses below this speed
		MaxEdgeGap = 8, -- studs between the two cars' sides to count
		CrashGrace = 1.5, -- seconds after a crash with no near misses
	},

	Crash = {
		Cooldown = 1, -- seconds between crashes
		SpeedKeep = 0.25, -- fraction of speed kept after hitting a car
		BarrierLateralMph = 18, -- sideways speed into a barrier that counts as a crash
		WreckMph = 45, -- impact speed (relative) at which a crash becomes a full physics wreck
		BarrierScrapeKeep = 0.985, -- per-touch speed kept while scraping a barrier
	},

	-- Gearbox shared by every car (top speed per gear scales with the car's MaxSpeedMph).
	Transmission = {
		GearTopFractions = { 0.24, 0.4, 0.55, 0.7, 0.85, 1.0 }, -- each gear's top speed / car top speed
		IdleRPM = 900,
		RedlineRPM = 7200,
		AutoUpshiftRPM = 6900,
		AutoDownshiftRPM = 3200,
		ShiftTime = 0.2, -- seconds of cut power while the gear changes
		LowGearBoost = 0.08, -- extra pull per gear below top gear
		DefaultMode = "Auto", -- "Auto" or "Manual"
	},

	-- Sounds: licensed Creator Store audio (Roblox Resources / Pro Sound Effects),
	-- usable in any experience.
	Sounds = {
		Engine = "rbxassetid://80317022777602", -- loop; pitch follows speed
		EngineVolume = 0.45,
		EnginePitchIdle = 0.6,
		EnginePitchTop = 1.7,
		Whoosh = "rbxassetid://9120704978", -- passing close to a car
		WhooshVolume = 0.7,
		WhooshDistance = 13, -- studs, centre to centre sideways
		Crash = "rbxassetid://9116546593",
		CrashVolume = 0.8,
	},

	Camera = {
		-- Cycled with C / gamepad Y / the touch button. The first is the default.
		Modes = { "Chase", "Outside", "Dashboard", "FirstPerson" },

		Chase = { Distance = 20, Height = 6.5, LookAhead = 30, LookHeight = 2, Swing = 4 }, -- loose, swings through turns
		Outside = { Distance = 15, Height = 5, LookAhead = 25, LookHeight = 2.5, Swing = 14 }, -- tight, locked behind

		BaseFov = 70,
		SpeedFov = 24, -- extra FOV at top speed (the "warp")
		AccelFov = 6, -- extra FOV kick while accelerating hard
		BrakeFov = 4, -- FOV pulled in while braking hard
		SpeedPullback = 5, -- studs the outside cameras drop back at top speed
		AccelPullback = 3, -- studs they drop back under hard acceleration (forward when braking)
		AccelReference = 60, -- studs/s^2 counted as "hard" acceleration
		MaxRollDegrees = 4, -- lean into turns
		RollPerYaw = 6, -- degrees of lean per rad/s of turning
		ShakeAtTopSpeed = 0.12, -- studs of shake at top speed (grows with speed squared)
		InteriorPitchDegrees = 1.5, -- dashboard / first person: nose-up on acceleration, nose-down on braking
	},
}

-- Stats for a vehicle id, falling back to the default car for unknown ids.
function CarConfig.GetVehicle(id: any): Vehicle
	return Vehicles[id] or Vehicles[CarConfig.DefaultVehicle]
end

return CarConfig
