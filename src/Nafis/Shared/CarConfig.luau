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
	Engine: string?, -- key into CarConfig.Engines (sound character); default "I4"
	Tier: number?, -- 1..4, scales upgrade prices (default 1)
	Armor: number?, -- 0..1 base crash/blast damage reduction (default 0)
	Skin: string?, -- Blender skin to use (Assets/Nafis/Vehicles/<Skin>); default = the car's id
	Blurb: string?, -- one line for the shop card
}

-- Engine sound character. Every engine is built from the licensed engine loop, layered
-- and shaped so each type sounds different:
--   IdlePitch / TopPitch: playback speed at idle and at the redline
--   Layers: extra copies of the loop at a pitch ratio and volume (harmonics: a V8's
--     half-speed rumble, a V12's smooth stack, an I5's off-beat warble)
--   Low / Mid / High: equalizer gains in dB (deep and boomy vs thin and screamy)
--   Distortion: 0..1 grit
--   Chorus: true = smooth multi-cylinder shimmer (V12)
--   Induction: "NA", "Turbo", "TwinTurbo" (spool whistle that builds with boost, blow-off
--     when you lift), "Supercharged" (whine locked to engine speed, no lag)
export type Engine = {
	DisplayName: string,
	IdlePitch: number,
	TopPitch: number,
	Layers: { { Ratio: number, Volume: number } },
	Low: number,
	Mid: number,
	High: number,
	Distortion: number,
	Chorus: boolean?,
	Induction: string,
	Volume: number,
}

local Engines: { [string]: Engine } = {
	I4 = {
		DisplayName = "Inline-4",
		IdlePitch = 0.78,
		TopPitch = 2.05,
		Layers = { { Ratio = 2, Volume = 0.12 } },
		Low = -5,
		Mid = 1,
		High = 3,
		Distortion = 0.05,
		Induction = "NA",
		Volume = 0.42,
	},
	I5 = {
		DisplayName = "Turbo Inline-5",
		IdlePitch = 0.7,
		TopPitch = 1.9,
		-- Two copies a hair apart beat against each other: the five-cylinder warble.
		Layers = { { Ratio = 1.03, Volume = 0.55 }, { Ratio = 0.5, Volume = 0.18 } },
		Low = -1,
		Mid = 3,
		High = 1,
		Distortion = 0.18,
		Induction = "Turbo",
		Volume = 0.45,
	},
	V6 = {
		DisplayName = "V6",
		IdlePitch = 0.64,
		TopPitch = 1.78,
		Layers = { { Ratio = 0.5, Volume = 0.28 }, { Ratio = 1.5, Volume = 0.12 } },
		Low = 1,
		Mid = 1,
		High = 0,
		Distortion = 0.2,
		Induction = "NA",
		Volume = 0.45,
	},
	V6TT = {
		DisplayName = "Twin-Turbo V6",
		IdlePitch = 0.64,
		TopPitch = 1.8,
		Layers = { { Ratio = 0.5, Volume = 0.25 }, { Ratio = 1.5, Volume = 0.14 } },
		Low = 0,
		Mid = 2,
		High = 1,
		Distortion = 0.16,
		Induction = "TwinTurbo",
		Volume = 0.45,
	},
	V6SC = {
		DisplayName = "Supercharged V6",
		IdlePitch = 0.62,
		TopPitch = 1.76,
		Layers = { { Ratio = 0.5, Volume = 0.3 }, { Ratio = 1.5, Volume = 0.12 } },
		Low = 2,
		Mid = 1,
		High = 0,
		Distortion = 0.24,
		Induction = "Supercharged",
		Volume = 0.46,
	},
	V8 = {
		DisplayName = "V8",
		IdlePitch = 0.5,
		TopPitch = 1.52,
		-- The cross-plane burble: a strong half-speed layer under the main loop.
		Layers = { { Ratio = 0.5, Volume = 0.65 }, { Ratio = 0.25, Volume = 0.2 } },
		Low = 7,
		Mid = 0,
		High = -3,
		Distortion = 0.38,
		Induction = "NA",
		Volume = 0.5,
	},
	V8TT = {
		DisplayName = "Twin-Turbo V8",
		IdlePitch = 0.52,
		TopPitch = 1.6,
		Layers = { { Ratio = 0.5, Volume = 0.5 }, { Ratio = 1.5, Volume = 0.1 } },
		Low = 5,
		Mid = 1,
		High = -1,
		Distortion = 0.26,
		Induction = "TwinTurbo",
		Volume = 0.5,
	},
	V10 = {
		DisplayName = "V10",
		IdlePitch = 0.7,
		TopPitch = 2.25,
		-- High-revving scream: an octave-up layer that comes through near the redline.
		Layers = { { Ratio = 2, Volume = 0.3 }, { Ratio = 0.5, Volume = 0.2 } },
		Low = -2,
		Mid = 2,
		High = 5,
		Distortion = 0.24,
		Induction = "NA",
		Volume = 0.48,
	},
	V12 = {
		DisplayName = "V12",
		IdlePitch = 0.62,
		TopPitch = 2.15,
		-- Smooth and dense: stacked fifths and octaves with a chorus shimmer.
		Layers = { { Ratio = 1.5, Volume = 0.35 }, { Ratio = 2, Volume = 0.18 }, { Ratio = 0.5, Volume = 0.2 } },
		Low = 0,
		Mid = 1,
		High = 3,
		Distortion = 0.1,
		Chorus = true,
		Induction = "NA",
		Volume = 0.48,
	},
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
		Engine = "I4",
		Tier = 1,
		Blurb = "Honest inline-4. Cheap, light and forgiving.",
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
		Engine = "I5",
		Tier = 1,
		Blurb = "Turbo five-pot. Nimble, with a whistle.",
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
		Engine = "V8",
		Tier = 2,
		Blurb = "Big V8 muscle. Huge pull, heavy steering.",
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
		Engine = "V12",
		Tier = 3,
		Blurb = "Screaming V12. Fast and sharp.",
	},
	-- Newer cars (2026-11-11), each with its own Blender model (tools/blender/cars.py).
	Rally = {
		DisplayName = "Rally Hatch",
		Price = 15000,
		Size = Vector3.new(6.9, 2.5, 13),
		MaxSpeedMph = 175,
		ReverseMph = 28,
		AccelMph = 58,
		BrakeMph = 140,
		CoastMph = 10,
		SteerRateLow = 2.6,
		SteerRateHigh = 1.05,
		SteerFullMph = 16,
		StraightenRate = 1.1,
		GripAccel = 400,
		Engine = "V6SC",
		Tier = 2,
		Blurb = "Supercharged V6. Quick off the line, loves to drift.",
	},
	Pickup = {
		DisplayName = "Pickup",
		Price = 18000,
		Size = Vector3.new(7.6, 3.0, 17),
		MaxSpeedMph = 170,
		ReverseMph = 25,
		AccelMph = 48,
		BrakeMph = 110,
		CoastMph = 11,
		SteerRateLow = 1.9,
		SteerRateHigh = 0.7,
		SteerFullMph = 20,
		StraightenRate = 0.9,
		GripAccel = 340,
		Engine = "V8",
		Tier = 2,
		Armor = 0.2,
		Blurb = "Big V8 truck. Shrugs off a few hits.",
	},
	Coupe = {
		DisplayName = "Sports Coupe",
		Price = 40000,
		Size = Vector3.new(7.2, 2.2, 15),
		MaxSpeedMph = 200,
		ReverseMph = 25,
		AccelMph = 60,
		BrakeMph = 150,
		CoastMph = 9,
		SteerRateLow = 2.5,
		SteerRateHigh = 0.95,
		SteerFullMph = 18,
		StraightenRate = 1,
		GripAccel = 410,
		Engine = "V6TT",
		Tier = 3,
		Blurb = "Twin-turbo V6. Balanced and grippy.",
	},
	Armored = {
		DisplayName = "Armoured SUV",
		Price = 55000,
		Size = Vector3.new(7.8, 3.4, 17),
		MaxSpeedMph = 180,
		ReverseMph = 25,
		AccelMph = 52,
		BrakeMph = 120,
		CoastMph = 10,
		SteerRateLow = 1.9,
		SteerRateHigh = 0.72,
		SteerFullMph = 20,
		StraightenRate = 0.9,
		GripAccel = 360,
		Engine = "V8TT",
		Tier = 3,
		Armor = 0.45,
		Blurb = "Twin-turbo V8 tank. Takes a beating.",
	},
	Hypercar = {
		DisplayName = "Hypercar",
		Price = 150000,
		Size = Vector3.new(7.4, 1.9, 15.5),
		MaxSpeedMph = 235,
		ReverseMph = 25,
		AccelMph = 72,
		BrakeMph = 170,
		CoastMph = 8,
		SteerRateLow = 2.5,
		SteerRateHigh = 0.95,
		SteerFullMph = 18,
		StraightenRate = 1,
		GripAccel = 450,
		Engine = "V10",
		Tier = 4,
		Blurb = "V10 hypercar. The fastest thing on the road.",
	},
	-- 2026-11-11 afternoon. Skin borrows an existing body until GTCar.fbx /
	-- SportSedanCar.fbx are imported to Assets/Nafis/Vehicles/<Id>; drop Skin then.
	SportSedan = {
		DisplayName = "Sport Sedan",
		Price = 12000,
		Size = Vector3.new(7.1, 2.4, 14.5),
		MaxSpeedMph = 185,
		ReverseMph = 25,
		AccelMph = 53,
		BrakeMph = 140,
		CoastMph = 10,
		SteerRateLow = 2.3,
		SteerRateHigh = 0.92,
		SteerFullMph = 18,
		StraightenRate = 1,
		GripAccel = 390,
		Engine = "I4",
		Tier = 1,
		Skin = "Starter",
		Blurb = "Straight-piped turbo four. Pops and bangs, all day.",
	},
	GT = {
		DisplayName = "GT-R8",
		Price = 110000,
		Size = Vector3.new(7.5, 2.0, 16),
		MaxSpeedMph = 228,
		ReverseMph = 25,
		AccelMph = 70,
		BrakeMph = 165,
		CoastMph = 8,
		SteerRateLow = 2.45,
		SteerRateHigh = 0.93,
		SteerFullMph = 18,
		StraightenRate = 1,
		GripAccel = 440,
		Engine = "V8TT",
		Tier = 4,
		Skin = "Supercar",
		Blurb = "Twin-turbo V8 grand tourer. Brutal shove, Italian howl.",
	},
}

-- Per-car upgrades (Garage.Upgrade): 5 levels each, bought with cash.
local UPGRADE_LEVEL_PRICES = { 1500, 3500, 7500, 15000, 30000 } -- x the car's Tier
local Upgrades = {
	Stats = { "Engine", "Grip", "Armor", "Nitro" },
	MaxLevel = 5,
	LevelPrices = UPGRADE_LEVEL_PRICES,
	-- Effect per level:
	EngineSpeed = 0.035, -- +3.5% top speed
	EngineAccel = 0.07, -- +7% acceleration
	GripSteer = 0.05, -- +5% steering rates
	GripAccel = 0.06, -- +6% grip force
	ArmorPerLevel = 0.1, -- -10% damage taken (adds to the car's base Armor, capped at 0.8)
	NitroPerLevel = 0.12, -- +12% nitro boost and refill
}

-- Paint shop (Garage.Paint): palette index -> colour. Index 0 = factory colour.
local PAINT_PRICE = 750
local Paints = {
	Color3.fromRGB(214, 40, 40), -- red
	Color3.fromRGB(30, 110, 220), -- blue
	Color3.fromRGB(245, 180, 20), -- yellow
	Color3.fromRGB(40, 170, 90), -- green
	Color3.fromRGB(150, 60, 200), -- purple
	Color3.fromRGB(235, 235, 235), -- white
	Color3.fromRGB(25, 25, 28), -- black
	Color3.fromRGB(255, 120, 20), -- orange
	Color3.fromRGB(120, 125, 130), -- gunmetal
	Color3.fromRGB(255, 90, 170), -- pink
}

local CarConfig = {
	DefaultVehicle = "Starter",
	Vehicles = Vehicles,
	Engines = Engines,
	Upgrades = Upgrades,
	Paints = Paints,
	-- Recorded engine sets (ElevenLabs SFX, generated for this game; Nafis uploads them as
	-- private audio). When an engine's Idle id is set, Client/CarSounds crossfades the
	-- Idle / Mid / High loops by RPM instead of the synthesized engine, plays a random Pops
	-- take on lift-off, and uses Turbo (blow-off) / Whine (supercharger) if given.
	-- Files: audio-raw/elevenlabs/<Engine>_<idle|mid|high|turbo|whine|pops_N>.mp3.
	EngineSamples = {
		I4 = {
			Idle = "rbxassetid://116641864585873",
			Mid = "rbxassetid://72151448079780",
			High = "rbxassetid://99528247969029",
			Turbo = "rbxassetid://91894243438978",
			Pops = { "rbxassetid://124147358064195", "rbxassetid://122363600926736", "rbxassetid://74201063331446" },
		},
		I5 = {
			Idle = "rbxassetid://125193153045236",
			Mid = "rbxassetid://130700400393317",
			High = "rbxassetid://119646720992477",
			Turbo = "rbxassetid://83913660006999",
			Pops = { "rbxassetid://112326295767790", "rbxassetid://111917512912831", "rbxassetid://110510491140571" },
		},
		V6 = {
			Idle = "rbxassetid://79182030816838",
			Mid = "rbxassetid://75426859593624",
			High = "rbxassetid://92086316035569",
			Pops = { "rbxassetid://70586387302579", "rbxassetid://93921318511449", "rbxassetid://109423623845167" },
		},
		V6TT = {
			Idle = "rbxassetid://124729371739656",
			Mid = "rbxassetid://92732996387097",
			High = "rbxassetid://92141037262331",
			Turbo = "rbxassetid://72950228450257",
			Pops = { "rbxassetid://90701644681895", "rbxassetid://89907451399975", "rbxassetid://73672505817148" },
		},
		V6SC = {
			Idle = "rbxassetid://135149402014608",
			Mid = "rbxassetid://90705508569368",
			High = "rbxassetid://97899655932187",
			Whine = "rbxassetid://99117849770602",
			Pops = { "rbxassetid://131339719922790", "rbxassetid://107106525773058", "rbxassetid://74293745212232" },
		},
		V8 = {
			Idle = "rbxassetid://92870197589823",
			Mid = "rbxassetid://72326115371913",
			High = "rbxassetid://125967983590649",
			Pops = { "rbxassetid://93681734249534", "rbxassetid://72181868636787", "rbxassetid://78492934726303" },
		},
		V8TT = {
			Idle = "rbxassetid://108429615241193",
			Mid = "rbxassetid://88748953025652",
			High = "rbxassetid://79241454474104",
			Turbo = "rbxassetid://99806089012622",
			Pops = { "rbxassetid://119976013783483", "rbxassetid://104824009436317", "rbxassetid://96030546113266" },
		},
		V10 = {
			Idle = "rbxassetid://92627876774517",
			Mid = "rbxassetid://118663055890439",
			High = "rbxassetid://112755987915206",
			Pops = { "rbxassetid://123041707754865", "rbxassetid://80580256029364", "rbxassetid://136326099903961" },
		},
		V12 = {
			Idle = "rbxassetid://126393686172602",
			Mid = "rbxassetid://115407973724658",
			High = "rbxassetid://103648754384335",
			Pops = { "rbxassetid://106271564493089", "rbxassetid://123546931125807", "rbxassetid://75612614414382" },
		},
	} :: { [string]: { [string]: any } },
	FlameShot = {
		"rbxassetid://105665829591250",
		"rbxassetid://102441842020887",
		"rbxassetid://129196681864081",
	} :: { string }, -- bang + flame whoosh, played with each flame burst (Client/Backfire)
	-- Roadside props (by model name) that cars smash through (Server/Smashables).
	Smashable = {
		LightPole = true,
		StreetLamp = true,
		StreetSign = true,
		TrafficLight = true,
		CrashCushion = true,
		FuelPump = true, -- explodes instead (Server/FuelStations + Smashables)
		TrafficCone = true, -- roadwork (Server/ConstructionZones)
		TrafficBarrel = true,
		RoadWorkSign = true,
		ArrowBoard = true,
		Sawhorse = false, -- Abdur's roadblock props wreck through CrashPhysics instead
	},
	PaintPrice = PAINT_PRICE,
	-- Engines for AI cars, by traffic skin / police kind (quieter, see CarSounds).
	TrafficEngines = { Sedan = "I4", Hatchback = "I4", SUV = "V6", BoxTruck = "V8" },
	-- Police, by the cruiser's "Agency" attribute (Abdur's): County runs old V8s,
	-- Sheriff twin-turbo V6 utilities, State twin-turbo V8 interceptors.
	PoliceEngines = { County = "V8", Sheriff = "V6TT", State = "V8TT" },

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
		-- Emergency vehicles (Server/Traffic): a rare spawn, fast in lane 1 with lights and
		-- siren; traffic makes way. Only spawned once their Blender model is imported.
		Emergency = {
			{ Skin = "Ambulance", Size = Vector3.new(7.6, 4, 18), Weight = 2 },
			{ Skin = "FireTruck", Size = Vector3.new(7.6, 4, 26), Weight = 1 },
		},
		EmergencyChance = 0.025, -- per highway spawn
		EmergencySpeed = 1.3, -- x the fast lane's speed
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

	-- Driving sounds generated for this game (ElevenLabs, audio-raw/elevenlabs/drive).
	-- Empty = that layer is off (Crash falls back to Sounds.Crash). Client/CarSounds.
	DrivingSounds = {
		CrashHeavy = { "rbxassetid://127531372579097", "rbxassetid://105651868726079" } :: { string }, -- metal crunch + glass, impacts over HeavyMph
		CrashLight = { "rbxassetid://91724943358993", "rbxassetid://83393148789042" } :: { string }, -- bumper thump
		HeavyMph = 60,
		Screech = "rbxassetid://78948862715173", -- loop; volume follows sideways slip (drifts, handbrake)
		ScreechVolume = 0.55,
		ScreechSlipMph = { 12, 45 }, -- silent below the first, full at the second
		Scrape = "rbxassetid://71995901942621", -- loop while grinding along a barrier (CarController pings CarSounds.Scrape)
		ScrapeVolume = 0.6,
		Wind = "rbxassetid://90843791117889", -- loop; volume follows speed
		WindVolume = 0.35,
		WindMph = { 70, 220 },
		Horn = { "rbxassetid://89733862363471", "rbxassetid://111123746531299" } :: { string }, -- a traffic car you cut past within HornDistance may honk
		HornChance = 0.35,
		HornDistance = 7,
		Siren = "rbxassetid://105073774455526", -- loop on emergency traffic (Server/Traffic sets the model attribute Siren)
		SirenVolume = 1.2,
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

-- Cash price of taking `stat` from `level - 1` to `level` on a car.
function CarConfig.UpgradePrice(vehicleId: any, level: number): number?
	local price = UPGRADE_LEVEL_PRICES[level]
	if not price then
		return nil
	end
	return price * (CarConfig.GetVehicle(vehicleId).Tier or 1)
end

export type UpgradeLevels = { Engine: number, Grip: number, Armor: number, Nitro: number }

-- Upgrade levels read from a car model's attributes (UpgEngine, UpgGrip, ...).
function CarConfig.ReadUpgrades(car: Instance): UpgradeLevels
	local function level(name: string): number
		local value = car:GetAttribute(`Upg{name}`)
		return if typeof(value) == "number" then math.clamp(math.floor(value), 0, Upgrades.MaxLevel) else 0
	end
	return { Engine = level("Engine"), Grip = level("Grip"), Armor = level("Armor"), Nitro = level("Nitro") }
end

-- Damage multiplier (0.2..1) for a car: base Armor plus Armor upgrades.
function CarConfig.DamageTaken(vehicleId: any, armorLevel: number): number
	local armor = (CarConfig.GetVehicle(vehicleId).Armor or 0) + armorLevel * Upgrades.ArmorPerLevel
	return 1 - math.min(armor, 0.8)
end

return CarConfig
