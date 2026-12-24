-- Tuning for vehicles, traffic, near misses, crashes and the car camera.
-- Speeds are in mph; scripts convert with Shared.Units.

export type Vehicle = {
	DisplayName: string,
	Seats: number?, -- real seating (driver included); the rest are passenger seats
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
	Tier: number?, -- 1..5, scales upgrade prices (default 1)
	Armor: number?, -- 0..1 base crash/blast damage reduction (default 0)
	Skin: string?, -- Blender skin to use (Assets/Nafis/Vehicles/<Skin>); default = the car's id
	Blurb: string?, -- one line for the shop card
	Real: { [string]: any }?, -- stock specs shown in the garage (Hp, Torque, ZeroTo60, TopMph, Drive, EngineName, Induction)
	Stars: number?, -- 1..7 rating
	Rarity: string?, -- box rank override (else from Tier); "Singularity" = Project EXOTIC
	NotForSale: boolean?, -- never in the garage shop unless owned; Buy refused
	NotInBox: boolean?, -- left out of the mystery box car pool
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
-- Every car the player can drive (docs/car-roster.md, Nafis 2026-11-12): real stock specs of
-- real-world cars under parody names. Game handling comes straight from the real numbers
-- (makeCar) -- no arcade inflation, so a 130 mph limited sedan tops out at 130 for real. Nitro
-- (Client/CarController NITRO_SPEED/NITRO_ACCEL) is the one deliberate exception: it boosts a
-- car above its real-world stats while the tank lasts.
--   MaxSpeedMph = real top speed, unchanged
--   AccelMph    = 60 / real 0-60 time -- real-world mph/s to reach 60 (2.4 s hypercar 25, 6.0 s sedan 10)
-- Real = the stock numbers shown in the garage; Stars = 1..7 rating.
type RealSpecs = {
	Hp: number,
	Torque: number, -- lb-ft
	ZeroTo60: number, -- seconds
	TopMph: number,
	Drive: string, -- "FWD" | "RWD" | "AWD"
	EngineName: string, -- shown in the garage, e.g. "2.0L turbo I4"
	Induction: string, -- "NA" | "Turbo" | "TwinTurbo" | "Supercharged" | "QuadTurbo"
}

local TIER_BRAKE = { 135, 145, 150, 160, 170 }
local TIER_GRIP = { 380, 395, 410, 430, 450 }
local BODY_SIZE = {
	SportSedan = Vector3.new(7.1, 2.4, 14.5),
	HotHatch = Vector3.new(6.9, 2.4, 13),
	Coupe = Vector3.new(7.2, 2.2, 15),
	Muscle = Vector3.new(7.2, 2.6, 16),
	Supercar = Vector3.new(7.4, 2.0, 15.5),
	GT = Vector3.new(7.5, 2.0, 16),
	Hypercar = Vector3.new(7.4, 1.9, 15.5),
	Armored = Vector3.new(7.8, 3.4, 17),
}

local function makeCar(spec: {
	Name: string,
	Tier: number,
	Price: number,
	Stars: number,
	Engine: string,
	Skin: string,
	Real: RealSpecs,
	Blurb: string,
	Armor: number?,
	Rarity: string?,
	NotForSale: boolean?,
	NotInBox: boolean?,
}): Vehicle
	local real = spec.Real
	local tier = math.clamp(spec.Tier, 1, 5)
	local drive = real.Drive
	local heavy = spec.Skin == "Armored"
	return {
		DisplayName = spec.Name,
		Price = spec.Price,
		Size = BODY_SIZE[spec.Skin] or BODY_SIZE.SportSedan,
		MaxSpeedMph = real.TopMph,
		ReverseMph = 25,
		AccelMph = math.floor(60 / real.ZeroTo60 + 0.5),
		BrakeMph = if heavy then 125 else TIER_BRAKE[tier],
		CoastMph = 10,
		SteerRateLow = if heavy then 1.9 elseif drive == "RWD" then 2.4 else 2.3,
		SteerRateHigh = if heavy then 0.72 elseif drive == "RWD" then 0.88 else 0.95,
		SteerFullMph = if heavy then 20 else 18,
		StraightenRate = if heavy then 0.9 elseif drive == "AWD" then 1.1 else 1,
		GripAccel = if heavy then 360 else TIER_GRIP[tier],
		Engine = spec.Engine,
		Tier = spec.Tier,
		Armor = spec.Armor,
		Skin = spec.Skin,
		Rarity = spec.Rarity,
		NotForSale = spec.NotForSale,
		NotInBox = spec.NotInBox,
		Blurb = spec.Blurb,
		Real = real,
		Stars = spec.Stars,
	} :: any
end

local Vehicles: { [string]: Vehicle } = {
	-- Tier 1: starters (new players get $15,000, enough for any of these)
	TLS = makeCar({
		Name = "Akura TLS A-Spec",
		Tier = 1,
		Price = 12900,
		Stars = 2,
		Engine = "I4",
		Skin = "SportSedan",
		Blurb = "Turbo-four sport sedan with all-wheel grip.",
		Real = {
			Hp = 272,
			Torque = 280,
			ZeroTo60 = 5.9,
			TopMph = 130,
			Drive = "AWD",
			EngineName = "2.0L turbo I4",
			Induction = "Turbo",
		},
	}),
	ElantisN = makeCar({
		Name = "Hyundra Elantis N",
		Tier = 1,
		Price = 8600,
		Stars = 2,
		Engine = "I4",
		Skin = "SportSedan",
		Blurb = "Loud, light and quick to turn. Cheap thrills.",
		Real = {
			Hp = 276,
			Torque = 289,
			ZeroTo60 = 5.1,
			TopMph = 155,
			Drive = "FWD",
			EngineName = "2.0L turbo I4",
			Induction = "Turbo",
		},
	}),
	CivixR = makeCar({
		Name = "Hondo Civix Type-RS",
		Tier = 1,
		Price = 11500,
		Stars = 3,
		Engine = "I4",
		Skin = "HotHatch",
		Blurb = "The front-drive benchmark. Sharp and hungry for revs.",
		Real = {
			Hp = 315,
			Torque = 310,
			ZeroTo60 = 5.0,
			TopMph = 169,
			Drive = "FWD",
			EngineName = "2.0L turbo I4",
			Induction = "Turbo",
		},
	}),
	MercC3 = makeCar({
		Name = "Mersedez C3",
		Tier = 1,
		Price = 12100,
		Stars = 2,
		Engine = "I4",
		Skin = "SportSedan",
		Blurb = "Smooth rear-drive luxury with a turbo four.",
		Real = {
			Hp = 255,
			Torque = 295,
			ZeroTo60 = 6.0,
			TopMph = 130,
			Drive = "RWD",
			EngineName = "2.0L turbo I4",
			Induction = "Turbo",
		},
	}),
	-- Tier 2: entry level
	AvdiS5 = makeCar({
		Name = "Avdi S5",
		Tier = 2,
		Price = 18000,
		Stars = 3,
		Engine = "V6SC",
		Skin = "Coupe",
		Blurb = "Supercharged V6 whine, quattro grip.",
		Real = {
			Hp = 333,
			Torque = 325,
			ZeroTo60 = 4.7,
			TopMph = 155,
			Drive = "AWD",
			EngineName = "3.0L supercharged V6",
			Induction = "Supercharged",
		},
	}),
	BmvM44 = makeCar({
		Name = "BMV M44 Gran",
		Tier = 2,
		Price = 22000,
		Stars = 3,
		Engine = "V6TT",
		Skin = "Coupe",
		Blurb = "Silky turbo straight-six in a four-door coupe.",
		Real = {
			Hp = 386,
			Torque = 398,
			ZeroTo60 = 4.3,
			TopMph = 155,
			Drive = "AWD",
			EngineName = "3.0L turbo I6",
			Induction = "Turbo",
		},
	}),
	KamriTRS = makeCar({
		Name = "Toyoda Kamri TRS",
		Tier = 2,
		Price = 16000,
		Stars = 3,
		Engine = "V6",
		Skin = "SportSedan",
		Blurb = "The sleeper. Big naturally aspirated V6.",
		Real = {
			Hp = 301,
			Torque = 267,
			ZeroTo60 = 5.8,
			TopMph = 135,
			Drive = "FWD",
			EngineName = "3.5L V6",
			Induction = "NA",
		},
	}),
	NissonZed = makeCar({
		Name = "Nisson Zed",
		Tier = 2,
		Price = 24000,
		Stars = 4,
		Engine = "V6TT",
		Skin = "Coupe",
		Blurb = "Twin-turbo V6, rear drive, made to drift.",
		Real = {
			Hp = 400,
			Torque = 350,
			ZeroTo60 = 4.3,
			TopMph = 155,
			Drive = "RWD",
			EngineName = "3.0L twin-turbo V6",
			Induction = "TwinTurbo",
		},
	}),
	-- Tier 3
	Stallion = makeCar({
		Name = "Fjord Stallion 5.0",
		Tier = 3,
		Price = 42000, -- was 32000 (2026-11-17 economy pass, see Abdur/Dev/EconomySim)
		Stars = 4,
		Engine = "V8",
		Skin = "Muscle",
		Blurb = "Naturally aspirated 5.0 V8. Pure muscle.",
		Real = {
			Hp = 480,
			Torque = 415,
			ZeroTo60 = 4.3,
			TopMph = 155,
			Drive = "RWD",
			EngineName = "5.0L V8",
			Induction = "NA",
		},
	}),
	BmvM3 = makeCar({
		Name = "BMV M3 Comp",
		Tier = 3,
		Price = 58000, -- was 45000 (2026-11-17 economy pass, see Abdur/Dev/EconomySim)
		Stars = 5,
		Engine = "V6TT",
		Skin = "SportSedan",
		Blurb = "Twin-turbo six super-sedan. Brutal and precise.",
		Real = {
			Hp = 503,
			Torque = 479,
			ZeroTo60 = 3.8,
			TopMph = 180,
			Drive = "RWD",
			EngineName = "3.0L twin-turbo I6",
			Induction = "TwinTurbo",
		},
	}),
	Suprema = makeCar({
		Name = "Toyoda Suprema R91",
		Tier = 3,
		Price = 52000, -- was 40000 (2026-11-17 economy pass, see Abdur/Dev/EconomySim)
		Stars = 4,
		Engine = "V6TT",
		Skin = "Coupe",
		Blurb = "Carbon-kitted coupe. Turbo straight-six built to be tuned.",
		Real = {
			Hp = 382,
			Torque = 368,
			ZeroTo60 = 3.9,
			TopMph = 177,
			Drive = "RWD",
			EngineName = "3.0L turbo I6",
			Induction = "Turbo",
		},
	}),
	MercK63Coupe = makeCar({
		Name = "Mersedez K63 Coupe",
		Tier = 4,
		Price = 120000,
		Stars = 6,
		Engine = "V8TT",
		Skin = "Coupe",
		Blurb = "503 hp, a twin-turbo V8 and rear-wheel drive in a four-seat coupe.",
		Real = {
			Hp = 503,
			Torque = 516,
			ZeroTo60 = 3.8,
			TopMph = 180,
			Drive = "RWD",
			EngineName = "4.0L twin-turbo V8",
			Induction = "TwinTurbo",
		},
	}),
	AvdiRS3 = makeCar({
		Name = "Avdi RS3",
		Tier = 3,
		Price = 50000, -- was 38000 (2026-11-17 economy pass, see Abdur/Dev/EconomySim)
		Stars = 5,
		Engine = "I5",
		Skin = "SportSedan",
		Blurb = "Five-cylinder warble, all-wheel launch.",
		Real = {
			Hp = 401, -- US rating (EU: 400 PS = 394 hp)
			Torque = 369,
			ZeroTo60 = 3.6,
			TopMph = 180,
			Drive = "AWD",
			EngineName = "2.5L turbo I5",
			Induction = "Turbo",
		},
	}),
	-- Tier 4
	Porshe991 = makeCar({
		Name = "Porshe 992 Turbo S",
		Tier = 4,
		Price = 190000, -- was 155000 (2026-12-20, 992 Turbo S)
		Stars = 6,
		Engine = "V6TT",
		Skin = "Coupe",
		Blurb = "640 hp twin-turbo flat-six, all four wheels clawing.",
		Real = {
			Hp = 640,
			Torque = 590,
			ZeroTo60 = 2.6,
			TopMph = 205,
			Drive = "AWD",
			EngineName = "3.8L twin-turbo flat-6",
			Induction = "TwinTurbo",
		},
	}),
	CorvettZR1 = makeCar({
		Name = "Corvett Z06",
		Tier = 4,
		Price = 145000, -- was 105000 (2026-11-17 economy pass, see Abdur/Dev/EconomySim)
		Stars = 6,
		Engine = "V8",
		Skin = "Supercar",
		Blurb = "5.5 flat-plane NA V8 that screams to 8,600 rpm.",
		Real = {
			Hp = 670,
			Torque = 460,
			ZeroTo60 = 2.6,
			TopMph = 195,
			Drive = "RWD",
			EngineName = "5.5L NA flat-plane V8",
			Induction = "NA",
		},
	}),
	NissonGTX = makeCar({
		Name = "Nisson GT-X",
		Tier = 4,
		Price = 140000, -- was 100000 (2026-11-17 economy pass, see Abdur/Dev/EconomySim)
		Stars = 6,
		Engine = "V6TT",
		Skin = "Coupe",
		Blurb = "Godzilla. Twin-turbo V6, all-wheel launch.",
		Real = {
			Hp = 565,
			Torque = 467,
			ZeroTo60 = 2.9,
			TopMph = 196,
			Drive = "AWD",
			EngineName = "3.8L twin-turbo V6",
			Induction = "TwinTurbo",
		},
	}),
	AvdiR8 = makeCar({
		Name = "Avdi R8 V10",
		Tier = 4,
		Price = 180000, -- was 130000 (2026-11-17 economy pass, see Abdur/Dev/EconomySim)
		Stars = 6,
		Engine = "V10",
		Skin = "Supercar",
		Blurb = "Naturally aspirated V10 screaming to 8,700 rpm.",
		Real = {
			Hp = 602,
			Torque = 413,
			ZeroTo60 = 3.1,
			TopMph = 205,
			Drive = "AWD",
			EngineName = "5.2L V10",
			Induction = "NA",
		},
	}),
	-- Tier 5: hyper
	Hurricane = makeCar({
		Name = "Lamborgo Hurricane STO",
		Tier = 5,
		Price = 450000, -- was 300000 (2026-11-17 economy pass, see Abdur/Dev/EconomySim)
		Stars = 7,
		Engine = "V10",
		Skin = "Hypercar",
		Blurb = "Race-bred V10 wedge. Spits flames.",
		Real = {
			Hp = 631,
			Torque = 417,
			ZeroTo60 = 2.8,
			TopMph = 193,
			Drive = "RWD",
			EngineName = "5.2L V10",
			Induction = "NA",
		},
	}),
	Ferrara812 = makeCar({
		Name = "Ferrara 812 Superveloce",
		Tier = 5,
		Price = 480000, -- was 320000 (2026-11-17 economy pass, see Abdur/Dev/EconomySim)
		Stars = 7,
		Engine = "V12",
		Skin = "GT",
		Blurb = "Front-mid V12, 789 hp of Italian opera.",
		Real = {
			Hp = 789,
			Torque = 529,
			ZeroTo60 = 2.8,
			TopMph = 211,
			Drive = "RWD",
			EngineName = "6.5L V12",
			Induction = "NA",
		},
	}),
	McLaronP1 = makeCar({
		Name = "McLaron P-1",
		Tier = 5,
		Price = 650000, -- was 450000 (2026-11-17 economy pass, see Abdur/Dev/EconomySim)
		Stars = 7,
		Engine = "V8TT",
		Skin = "Hypercar",
		Blurb = "Hybrid twin-turbo V8 hypercar.",
		Real = {
			Hp = 903,
			Torque = 664,
			ZeroTo60 = 2.8,
			TopMph = 217,
			Drive = "RWD",
			EngineName = "3.8L twin-turbo V8 hybrid",
			Induction = "TwinTurbo",
		},
	}),
	Chyron = makeCar({
		Name = "Bugatto Chyron",
		Tier = 5,
		Price = 1000000, -- was 750000 (2026-11-17 economy pass, see Abdur/Dev/EconomySim)
		Stars = 7,
		Engine = "V8TT",
		Skin = "Hypercar",
		Blurb = "Quad-turbo W16. Nothing on the road is faster.",
		Real = {
			Hp = 1479,
			Torque = 1180,
			ZeroTo60 = 2.4,
			TopMph = 261,
			Drive = "AWD",
			EngineName = "8.0L quad-turbo W16",
			Induction = "QuadTurbo",
		},
	}),
	-- Special: the most expensive car (roof machine gun: Abdur's turret, 2 seats)
	Bastion = makeCar({
		Name = "Bastion Armoured SUV",
		Tier = 5,
		Price = 1400000, -- was 1000000 (2026-11-17 economy pass, see Abdur/Dev/EconomySim)
		Stars = 5,
		Engine = "V8",
		Skin = "Armored",
		Armor = 0.6,
		Blurb = "Armoured, supercharged, roof-mounted gun for a second player.",
		Real = {
			Hp = 650,
			Torque = 650,
			ZeroTo60 = 4.5,
			TopMph = 150,
			Drive = "AWD",
			EngineName = "6.2L supercharged V8",
			Induction = "Supercharged",
		},
	}),
	-- Project EXOTIC (Abdur 2026-12-13): the four SINGULARITY cars. Not sold (NotForSale: the
	-- garage hides them until owned and refuses Buy); won only from the Midnight Box, playtime
	-- rolls or the Singularity Key pass (Abdur/Server/Exotic/ExoticDrops). Price is only the
	-- duplicate-refund base. Abilities: Abdur/Server/Exotic/ExoticService.
	AetherX01 = makeCar({
		Name = "AETHER X-01",
		Tier = 5,
		Price = 2500000,
		Stars = 7,
		Engine = "V12",
		Skin = "Hypercar",
		Rarity = "Singularity",
		NotForSale = true,
		NotInBox = true, -- the box gives them through its SINGULARITY slot, not the car pool
		Blurb = "SINGULARITY. Wings out, lift on: flies inside flight zones.",
		Real = {
			Hp = 1340,
			Torque = 1100,
			ZeroTo60 = 2.3,
			TopMph = 230,
			Drive = "AWD",
			EngineName = "Twin-core electric + lift fans",
			Induction = "NA",
		},
	}),
	HavocX02 = makeCar({
		Name = "HAVOC X-02",
		Tier = 5,
		Price = 2500000,
		Stars = 6,
		Engine = "V8TT",
		Skin = "Armored",
		Armor = 0.45,
		Rarity = "Singularity",
		NotForSale = true,
		NotInBox = true, -- the box gives them through its SINGULARITY slot, not the car pool
		Blurb = "SINGULARITY. Turret, lasers and missiles, in the arena only.",
		Real = {
			Hp = 1050,
			Torque = 1250,
			ZeroTo60 = 3.4,
			TopMph = 140,
			Drive = "AWD",
			EngineName = "5.2L twin-turbo V8",
			Induction = "TwinTurbo",
		},
	}),
	NullX03 = makeCar({
		Name = "NULL X-03",
		Tier = 5,
		Price = 2500000,
		Stars = 7,
		Engine = "V10",
		Skin = "Hypercar",
		Rarity = "Singularity",
		NotForSale = true,
		NotInBox = true, -- the box gives them through its SINGULARITY slot, not the car pool
		Blurb = "SINGULARITY. Phase burst: slips through phase gates at speed.",
		Real = {
			Hp = 1600,
			Torque = 1180,
			ZeroTo60 = 2.1,
			TopMph = 500,
			Drive = "AWD",
			EngineName = "Phase-core hybrid V10",
			Induction = "QuadTurbo",
		},
	}),
	ChronosX04 = makeCar({
		Name = "CHRONOS X-04",
		Tier = 5,
		Price = 2500000,
		Stars = 6,
		Engine = "V12",
		Skin = "GT",
		Rarity = "Singularity",
		NotForSale = true,
		NotInBox = true, -- the box gives them through its SINGULARITY slot, not the car pool
		Blurb = "SINGULARITY. Rewinds three seconds of the road it just drove.",
		Real = {
			Hp = 1150,
			Torque = 960,
			ZeroTo60 = 2.6,
			TopMph = 205,
			Drive = "RWD",
			EngineName = "Chrono-coil 6.5L V12",
			Induction = "NA",
		},
	}),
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
	GripSteer = 0.045, -- +4.5% steering rates (Grip also sharpens the steering feel: CarConfig.Steering)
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

-- Real seating of each car's real counterpart, driver included (Haiku research 2026-11-27,
-- side-session-notes/car-seat-counts.md; GT-R as Nissan lists it, 2+2). Other players can ride
-- along in the passenger seats (Client/CarDoor "Ride along", Server/PlayerCars).
local SEATS: { [string]: number } = {
	TLS = 5, -- Acura TLX A-Spec, 2+3
	ElantisN = 5, -- Hyundai Elantra N, 2+3
	CivixR = 4, -- Honda Civic Type R FL5, 2+2 (Honda lists 4)
	MercC3 = 5, -- Mercedes C300 W206, 2+3
	AvdiS5 = 4, -- Audi S5 coupe B8.5, 2+2
	BmvM44 = 4, -- BMW M440i Gran Coupe, 2+2 (Nafis)
	KamriTRS = 5, -- Toyota Camry TRD, 2+3
	NissonZed = 2, -- Nissan Z, 2
	Stallion = 2, -- Mustang GT coupe, 2 (Nafis)
	BmvM3 = 5, -- BMW M3 Competition sedan, 2+3
	Suprema = 2, -- 2-seater
	MercK63Coupe = 4, -- K63 S coupe, 2+2

	AvdiRS3 = 5, -- Audi RS3 sedan, 2+3
	Porshe991 = 4, -- 992 Turbo S, 2+2
	CorvettZR1 = 2, -- Corvette Z06 C8, 2
	NissonGTX = 4, -- Nissan GT-R R35, 2+2
	AvdiR8 = 2, -- Audi R8 V10, 2
	Hurricane = 2, -- Huracan STO, 2
	Ferrara812 = 2, -- 812 Superfast, 2
	McLaronP1 = 2, -- McLaren P1, 2
	Chyron = 2, -- Bugatti Chiron, 2
	Bastion = 7, -- armoured SUV (Nafis): 2 front, 4 rear (2 rows of 2), 1 roof gunner
}
for id, vehicle in Vehicles do
	(vehicle :: any).Seats = SEATS[id] or 4
end

local CarConfig = {
	DefaultVehicle = "ElantisN", -- fallback only; new players buy their first car with StartingCash
	StartingCash = 15000,
	Vehicles = Vehicles,
	Engines = Engines,
	Upgrades = Upgrades,
	Paints = Paints,
	-- Per-car STOCK engine sound (Nafis's spec, 2026-11-12): real idle / redline rpm, the
	-- 3,000 rpm cruise loop (Cruise), an idle loop (Idle) and a cold-start one-shot (Start),
	-- all ElevenLabs takes Nafis picked (docs/plan-cars-tuning.md). When Cruise is set the car
	-- uses it instead of EngineSamples: pitch = rpm / reference rpm (0.5..2.0), equal-power
	-- crossfade Idle -> Cruise. StockPops = crackle chance on lift-off for cars that pop from the
	-- factory; the tuning shop (SndLoud / SndRaw / SndPops attributes) adds on top.
	StockSounds = {
		TLS = {
			IdleRpm = 750,
			RedlineRpm = 6800,
			StockPops = 0,
			Idle = "rbxassetid://125302378454921",
			Cruise = "rbxassetid://117679613258594",
			Start = "rbxassetid://83179051492177",
		},
		ElantisN = {
			IdleRpm = 750,
			RedlineRpm = 6750,
			StockPops = 0.35,
			Idle = "rbxassetid://80586509351801",
			Cruise = "rbxassetid://85257609753094",
			Start = "rbxassetid://79634996502933",
		},
		CivixR = {
			IdleRpm = 800,
			RedlineRpm = 7000,
			StockPops = 0.05,
			Idle = "rbxassetid://85676490921655",
			Cruise = "rbxassetid://82330052078499",
			Start = "rbxassetid://135626099804588",
		},
		MercC3 = {
			IdleRpm = 650,
			RedlineRpm = 6200,
			StockPops = 0,
			Idle = "rbxassetid://77384322015747",
			Cruise = "rbxassetid://72734914472987",
			Start = "rbxassetid://78871913978708",
		},
		AvdiS5 = {
			IdleRpm = 700,
			RedlineRpm = 6800,
			StockPops = 0.05,
			Idle = "rbxassetid://122017094916717",
			Cruise = "rbxassetid://85650127708077",
			Start = "rbxassetid://117844892518797",
		},
		BmvM44 = {
			IdleRpm = 650,
			RedlineRpm = 7000,
			StockPops = 0.1,
			Idle = "rbxassetid://128369363126354",
			Cruise = "rbxassetid://138488508164215",
			Start = "rbxassetid://90700582205381",
		},
		KamriTRS = {
			IdleRpm = 650,
			RedlineRpm = 6600,
			StockPops = 0,
			Idle = "rbxassetid://115996931194349",
			Cruise = "rbxassetid://139097564811484",
			Start = "rbxassetid://106713602770760",
		},
		NissonZed = {
			IdleRpm = 700,
			RedlineRpm = 7000,
			StockPops = 0.05,
			Idle = "rbxassetid://113339295562972",
			Cruise = "rbxassetid://111749646132056",
			Start = "rbxassetid://127513398310734",
		},
		Stallion = {
			IdleRpm = 650,
			RedlineRpm = 7500,
			StockPops = 0.1,
			Idle = "rbxassetid://78788050865644",
			Cruise = "rbxassetid://140567239978648",
			Start = "rbxassetid://113763836695003",
		},
		BmvM3 = {
			IdleRpm = 700,
			RedlineRpm = 7200,
			StockPops = 0.15,
			Idle = "rbxassetid://94552785720796",
			Cruise = "rbxassetid://86687412262000",
			Start = "rbxassetid://110881527228810",
		},
		Suprema = {
			IdleRpm = 700,
			RedlineRpm = 6800,
			StockPops = 0,
			Idle = "rbxassetid://118215574149471",
			Cruise = "rbxassetid://98422446160035",
			Start = "rbxassetid://71203873698581",
		},
		MercK63Coupe = {
			IdleRpm = 700,
			RedlineRpm = 7200,
			StockPops = 0.35,
			Idle = "rbxassetid://123747834364694",
			Cruise = "rbxassetid://94411490626014",
			Start = "rbxassetid://125940760305831",
		},
		AvdiRS3 = {
			IdleRpm = 750,
			RedlineRpm = 7000,
			StockPops = 0.3,
			Idle = "rbxassetid://131594785785098",
			Cruise = "rbxassetid://81670605240877",
			Start = "rbxassetid://123514377509949",
		},
		Porshe991 = {
			IdleRpm = 750,
			RedlineRpm = 7500,
			StockPops = 0.1,
			Idle = "rbxassetid://115332985019877",
			Cruise = "rbxassetid://83931453240728",
			Start = "rbxassetid://137756498521686",
		},
		CorvettZR1 = {
			IdleRpm = 800,
			RedlineRpm = 8600,
			StockPops = 0.1,
			Idle = "rbxassetid://80009511015968",
			Cruise = "rbxassetid://131285818782628",
			Start = "rbxassetid://72289588231596",
		},
		NissonGTX = {
			IdleRpm = 700,
			RedlineRpm = 7100,
			StockPops = 0.05,
			Idle = "rbxassetid://133815755183418",
			Cruise = "rbxassetid://102493201595130",
			Start = "rbxassetid://128540446410470",
		},
		AvdiR8 = {
			IdleRpm = 900,
			RedlineRpm = 8700,
			StockPops = 0.1,
			Idle = "rbxassetid://89984302870001",
			Cruise = "rbxassetid://99023435977788",
			Start = "rbxassetid://104732757389052",
		},
		Hurricane = {
			IdleRpm = 900,
			RedlineRpm = 8500,
			StockPops = 0.4,
			Idle = "rbxassetid://85220307985037",
			Cruise = "rbxassetid://95869024794822",
			Start = "rbxassetid://107593395588548",
		},
		Ferrara812 = {
			IdleRpm = 900,
			RedlineRpm = 8900,
			StockPops = 0.1,
			Idle = "rbxassetid://130666182261912",
			Cruise = "rbxassetid://114811969438860",
			Start = "rbxassetid://124033347809182",
		},
		McLaronP1 = {
			IdleRpm = 950,
			RedlineRpm = 8500,
			StockPops = 0.15,
			Idle = "rbxassetid://120602120595334",
			Cruise = "rbxassetid://119529045923913",
			Start = "rbxassetid://121667584140753",
		},
		Chyron = {
			IdleRpm = 800,
			RedlineRpm = 6700,
			StockPops = 0,
			Idle = "rbxassetid://140161881906859",
			Cruise = "rbxassetid://94690052645206",
			Start = "rbxassetid://105063352181739",
		},
		Bastion = {
			IdleRpm = 650,
			RedlineRpm = 6200,
			StockPops = 0,
			Idle = "rbxassetid://90397342711773",
			Cruise = "rbxassetid://78622403451864",
			Start = "rbxassetid://120565824471164",
		},
	} :: {
		[string]: {
			IdleRpm: number,
			RedlineRpm: number,
			StockPops: number,
			Idle: string?,
			Cruise: string?,
			Start: string?,
		},
	},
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
	-- The cars in the opening's garage and the colour each stands there in (index into Paints). A first
	-- car bought there keeps it, free (Server/Garage, Client/Opening/StarterGarage).
	StarterPaint = { ElantisN = 2, CivixR = 1, TLS = 6, MercC3 = 9 } :: { [string]: number },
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
			-- Abdur's traffic kit (art/blender/Abdur/TrafficKit.py -> art/export/Abdur/<Skin>.fbx,
			-- import to Assets/Nafis/Traffic/<Skin>). NeedsSkin: never spawned as grey blocks,
			-- only once the model is imported. Paint = fixed colour of the part named "Body".
			-- Hazard = model attribute "Hazard" (Abdur's Server/Hazards blows up "Explosive").
			{
				Skin = "OilTanker",
				Size = Vector3.new(7.6, 4, 26),
				Weight = 0.7,
				Lanes = { 3, 4 },
				NeedsSkin = true,
				Hazard = "Explosive",
				Paint = Color3.fromRGB(200, 204, 212),
			},
			{
				Skin = "CityBus",
				Size = Vector3.new(8, 4, 28),
				Weight = 0.8,
				Lanes = { 3, 4 },
				NeedsSkin = true,
				Paint = Color3.fromRGB(242, 244, 247),
			},
			{
				Skin = "SchoolBus",
				Size = Vector3.new(7.6, 4, 24),
				Weight = 0.6,
				Lanes = { 3, 4 },
				NeedsSkin = true,
				Paint = Color3.fromRGB(255, 184, 0),
			},
			{
				Skin = "GarbageTruck",
				Size = Vector3.new(7.8, 4, 22),
				Weight = 0.6,
				Lanes = { 3, 4 },
				NeedsSkin = true,
				Paint = Color3.fromRGB(26, 115, 38),
			},
			{
				Skin = "CementMixer",
				Size = Vector3.new(7.8, 4, 22),
				Weight = 0.6,
				Lanes = { 3, 4 },
				NeedsSkin = true,
				Paint = Color3.fromRGB(217, 217, 209),
			},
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
		GlobalMax = 240, -- highway + city traffic cars in the whole server (12 players spread out)
		SpawnAhead = 1400, -- studs ahead of the player where new cars appear
		DespawnAhead = 1700,
		DespawnBehind = 500,
		-- "Player approaching" boost (Server/Traffic): a player within ApproachRange studs of a
		-- carriageway centre line, moving above ApproachMinMph, gets ApproachExtra more cars in
		-- the window ahead of them (their direction of travel, either way along the road).
		ApproachRange = 350,
		ApproachMinMph = 40,
		ApproachExtra = 14, -- on top of PerPlayer (26 -> 40 cars in the window)
		ApproachOncomingShare = 0.5, -- boosted spawns: share on the oncoming carriageway (normal 0.4)
		ApproachGlobalMax = 200, -- boost stops spawning here, under GlobalMax, leaving room for city traffic
		MinGap = 76, -- studs between cars in the same lane (was 70; real-size cars are ~5 studs longer)
		PlayerClearance = 96, -- never spawn this close to a player car (was 90; real-size cars)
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
		WreckMph = 110, -- head-on closing speed at which a crash becomes a full physics wreck (task 4b)
		BarrierScrapeKeep = 0.985, -- per-touch speed kept while scraping a barrier
		-- Glancing hits (closing speed under GlanceMph): keep most speed and turn the nose
		-- back along the obstacle instead of spinning into it (car physics pass 2026-11-17).
		GlanceMph = 25,
		GlanceLossPerMph = 0.006, -- 20 mph straight in keeps 88%
		GlanceMinKeep = 0.85,
		DeflectGain = 6, -- rad/s of nose turn per unit of "pointing into it" (sin of the angle)
		DeflectMaxRate = 1.6, -- rad/s
		DeflectTime = 0.22, -- seconds the deflection steers
	},

	-- Drift model (Client/CarController + Shared/CarPhysicsMath). Angles in degrees.
	Drift = {
		MaxSlipDeg = 42, -- slip angle at full lock (x1.5 on the handbrake)
		GrowRate = 1.9, -- rad/s steering into the slide builds the angle
		CatchRate = 2.6, -- rad/s counter-steer pulls it back
		HoldDecay = 0.35, -- rad/s it bleeds with the wheel centred and the throttle on
		LiftDecay = 1.1, -- same, off the throttle
		ExitRate = 2.6, -- rad/s it eases out after the drift key is released
		FlickShare = 0.35, -- a held counter-steer only swings it this share of full lock the other way
		SlipPath = 0.6, -- how much of the path's turn comes from the slide vs the wheel
		SteerDeadZone = 0.08,
		PowerOver = 1.1, -- full throttle lets the angle grow 10% further
		PathRate = 1.15, -- path turn rate while drifting (x normal steering)
		HandbrakePathRate = 1.8,
		MinMph = 15,
		AfterGrip = 0.45, -- sideways grip just after a drift (x normal), back to 1 over AfterTime
		AfterTime = 0.6,
		Drag = 0.7, -- extra speed lost per second x sin(slip angle) while drifting (30 deg at 100 mph: -35 mph/s)
	},

	-- In the air (ramps, crests). The car keeps its arc: little grip, a little steering,
	-- and it levels itself gently so it lands on its wheels.
	Air = {
		Grace = 0.15, -- seconds off the ground before it counts as flying (bumps don't)
		Grip = 0.06, -- share of the drive force while flying
		Steer = 0.3, -- share of the steering rate while flying
		LevelRate = 2.5, -- rad/s per radian of tilt the car rights itself at
		MaxLevelRate = 2,
	},

	-- Step-up assist (Client/CarController): the car's collision body is a flat box held
	-- level, so any vertical lip (road edge, verge, kerb, field plate, ground seam) stopped it
	-- dead and cars got stuck on the grass (play test 2026-11-21). Probes just ahead of the
	-- bumper find a flat-topped step up to MaxStep high and hop the car onto it.
	StepUp = {
		MaxStep = 1.1, -- studs: higher than this is a wall
		MinStep = 0.015, -- smaller lips are ignored (road over verge is 0.03)
		Clearance = 0.12, -- studs the hop clears the step by
		Lead = 0.08, -- seconds of travel ahead the probes look (plus 1.5 frames and 0.4 studs)
		MinFlatNormal = 0.8, -- the step's top must be about this flat (Normal.Y)
	},

	-- Body motion on your own car (Client/CarBodyMotion, local only): the body squats,
	-- dives and rolls on springs over the planted wheels and bounces on landings.
	BodyMotion = {
		PitchPerAccel = 2.2 / 60, -- degrees of nose-up per stud/s^2 of acceleration (- = dive)
		MaxPitchDeg = 2.6,
		RollPerAccel = 3 / 70, -- degrees of roll per stud/s^2 of cornering
		MaxRollDeg = 4.6, -- 3.5 until 2026-12-23: more lean, so a hard cut shows its weight
		Stiffness = 140, -- spring (higher = quicker)
		Damping = 0.42, -- 1 = no overshoot; lower = more bounce
		LandingKick = 0.022, -- studs/s of heave per stud/s falling speed at touchdown
		MaxLandingSpeed = 90, -- studs/s falling speed counted
		MaxHeave = 0.55, -- studs the body may sink / rise
		RoadBuzz = 0.025, -- studs of fine vibration at top speed
		SteerDeg = 24, -- front wheel steer angle at full lock (cars with separate wheels)
	},

	-- Steering feel (Client/CarController, Nafis 2026-12-09). Keyboard steering used to jump
	-- straight to full lock and the yaw rate jumped with it, so maxed cars (5.0 Stallion,
	-- Grip 5) were twitchy. Now the wheel turns in and returns at a rack speed, the car's yaw
	-- builds with a short tyre/chassis lag, and the rack slows at speed. The Grip upgrade sets
	-- the quality: stock (level 0) = slower rack, softer lag; level 5 = quick, crisp, precise.
	Steering = {
		-- Loosened 2026-12-13 (play test: "too stiff and slow, even with upgrades"): leans back toward
		-- the original instant steering while keeping the smoothing and the Grip-level scaling.
		-- Loosened again 2026-12-23 (Abdur, cutting through traffic: "too stiff"): A / D bites about a
		-- third sooner and turns harder at speed, and the tyres let the body slide a little behind
		-- the nose (SlideRecover), which is where the weight comes from.
		RateScale = 0.92, -- every car's yaw rates (CarConfig vehicles) x this
		InRate = { Stock = 8.0, Max = 10.0 }, -- full locks per second turning in
		OutRate = { Stock = 8.0, Max = 10.5 }, -- full locks per second returning / reversing
		Lag = { Stock = 0.08, Max = 0.05 }, -- seconds: yaw response time constant
		-- Cornering grip limit: yaw rate can't exceed LatAccel / speed (like tyres running out
		-- of grip), so steering calms down as speed rises instead of staying at the low-speed
		-- rate until near top speed. mph per second of sideways acceleration (1 g = 22); game
		-- cars corner harder than real ones. Tuning-shop grip raises it at 3/4 strength.
		-- Drifts are not limited (they slide on purpose).
		LatAccel = { Stock = 115, Max = 135 },
		TuneLatShare = 0.75,
		HighSpeedRack = 0.92, -- share of the rack speed at top speed (calmer flat out)
		Expo = 1.1, -- >1: the first part of the wheel's travel steers gently (keyboard + pad)
		-- Weight: how fast sideways slide dies away with normal grip, per second (was 9). Lower =
		-- the car carries its momentum through a cut; much under 5 feels like ice.
		SlideRecover = 6.5,
		-- Share of the car's sideways momentum it keeps while the nose turns (0 = on rails, as it
		-- was: the drive cancelled all of it every frame; 1 = heavy and loose).
		Weight = 0.6,
		SkidFrom = 24, -- studs/s of sideways slide before the tyres smoke (a normal cut is ~20)
		DriftRack = 1.25, -- 1.8 until the rack above got faster (2026-12-23): same drift feel -- rack speed x this while drifting, so counter-steer stays quick
	},

	-- Highway accidents (Server/Accidents, Client/AccidentWarning; Nafis 2026-12-13). Now and
	-- then, ahead of a player on the beltway or a local freeway, an accident: two burning wrecks
	-- across one or two lanes, people screaming beside them or already out on the shoulder, one
	-- police car and an ambulance on standby. Pre-existing scenes give a CAR ACCIDENT warning as
	-- you close in; a live crash (two traffic cars crashing just ahead) comes with no warning.
	Accidents = {
		CheckEvery = 20, -- seconds between rolls for each player
		Chance = 0.10, -- per roll: about one accident every 3-4 minutes of highway driving
		PlayerCooldown = 150, -- seconds after a player's accident before another for them
		LiveShare = 0.35, -- share of accidents that happen live in front of the player
		MinPlayerMph = 30, -- the player must be driving at least this fast
		AheadMin = 1000, -- studs ahead a pre-existing scene is placed (out of view)
		AheadMax = 1500,
		LiveAheadMin = 200, -- studs ahead of the two traffic cars that crash live
		LiveAheadMax = 480,
		WarnFrom = 1100, -- studs ahead the CAR ACCIDENT warning shows
		WarnUntil = 70, -- ... and stops (you're there)
		Lifetime = 300, -- seconds before a scene clears (once nobody is near)
		ClearRange = 1800, -- a scene with no player this close clears early
		MaxScenes = 4, -- at once, server-wide
		ResponderDelay = 20, -- live crash: seconds before police and ambulance are on scene
		ExitMargin = 450, -- no scenes this close (along) to a beltway exit or on-ramp
		FireSound = "rbxassetid://111280053910468", -- fire burning loop
		Screams = { "rbxassetid://9125652432", "rbxassetid://9119446673" }, -- Pro Sound Effects
	},

	-- Touch (phones / tablets): thumbstick steering curve.
	Touch = {
		SteerDeadZone = 0.12,
		SteerExpo = 1.5, -- >1: small thumb moves steer gently, full lock still reachable
		HighSpeedSteer = 0.8, -- steering share at top speed on touch (less twitchy flat out)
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
		-- Longer cars sit further back in the outside views (2026-12-16: Abdur's real-size cars are
		-- ~19 studs long, the views were set up for ~14). Length from the car's Hitbox.
		LengthRef = 14, -- studs: cars this long or shorter use the numbers above as they are
		LengthDistance = 0.7, -- extra studs of camera distance per stud of length over LengthRef
		LengthHeight = 0.15, -- extra studs of camera height per stud over LengthRef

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
		SlideFollow = 0.55, -- chase views: 0 = aim along the nose, 1 = along the direction of travel (drifts)
		-- Nitro (car attribute NitroActive / AbdurBoosting): the chase views pull back and rise a
		-- little and the FOV widens, so the car shoots forward in the frame and the road rushes
		-- by. Eases in over ~0.4 s and back out over ~0.8 s. Interior views get the FOV only.
		-- (Nafis 2026-12-24: it has to feel really fast, in every view. The first second punches: the car
		-- leaps away from the camera and the road stretches; then it settles on the smaller numbers, because
		-- a wide view held for long made the car tiny, play-test 2026-11-26.)
		NitroFov = 8,
		NitroPullback = 3, -- studs
		NitroPunchFov = 17, -- on top, gone again after about a second
		NitroPunchPullback = 7, -- studs, the same
		NitroPunchTime = 0.75, -- seconds it takes to calm down
		NitroBlur = 7, -- a blink of blur as it kicks in
		NitroLift = 1, -- studs
		NitroShake = 0.13, -- studs of extra shake at full boost
	},
}

-- Flames and pops from the factory: only a V10 and bigger has them. Every other car gets them in the
-- tuning shop (exhaust parts, pop tune, flame kit). Nafis, 2026-12-24.
-- Set car by car: the engine alone decides nothing. (Today: every V10, V12 and the W16.)
local FACTORY_FIRE: { [string]: boolean } = {
	AvdiR8 = true, Hurricane = true, Ferrara812 = true, Chyron = true, AetherX01 = true, NullX03 = true, ChronosX04 = true,
}
function CarConfig.FactoryFire(id: any): boolean
	return Vehicles[id] ~= nil and FACTORY_FIRE[id] == true
end

-- Stats for a vehicle id, falling back to the default car for unknown ids.
function CarConfig.GetVehicle(id: any): Vehicle
	return Vehicles[id] or Vehicles[CarConfig.DefaultVehicle]
end

-- The body model name for a car: its own Blender model (Assets/Nafis/Vehicles/<id>) once
-- imported, otherwise the shared skin it borrows. So importing a car is all it takes.
function CarConfig.SkinFor(id: any): string
	local vehicle = CarConfig.GetVehicle(id)
	local assets = game:GetService("ReplicatedStorage"):FindFirstChild("Assets")
	local folder = assets and assets:FindFirstChild("Nafis")
	folder = folder and folder:FindFirstChild("Vehicles")
	if typeof(id) == "string" and Vehicles[id] and folder and folder:FindFirstChild(id) then
		return id
	end
	return vehicle.Skin or (if typeof(id) == "string" then id else CarConfig.DefaultVehicle)
end

-- Cash price of taking `stat` from `level - 1` to `level` on a car.
function CarConfig.UpgradePrice(vehicleId: any, level: number): number?
	local price = UPGRADE_LEVEL_PRICES[level]
	if not price then
		return nil
	end
	return price * (CarConfig.GetVehicle(vehicleId).Tier or 1)
end

-- Top-speed limiter (Abdur 2026-12-02: "cars are driving too fast", max-tuned cars clipped
-- under the tank). Every speed a player car can reach -- stock, Engine upgrades, tuning
-- stages, nitro and slipstream all multiplied together -- goes through GameTopMph. Up to
-- KneeMph it is unchanged; above it only Slope of each extra mph counts, and nothing passes
-- CeilingMph. The curve only ever rises, so a faster car or a bigger tune is still faster.
CarConfig.SpeedLimit = {
	KneeMph = 140,
	Slope = 0.5,
	CeilingMph = 230,
}

function CarConfig.GameTopMph(mph: number): number
	local limit = CarConfig.SpeedLimit
	if mph <= limit.KneeMph then
		return mph
	end
	return math.min(limit.KneeMph + (mph - limit.KneeMph) * limit.Slope, limit.CeilingMph)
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

-- Calling your car back while on foot (Server/PlayerCars "Summon", Client/CarDoor): free for an
-- undamaged car; a damaged one pays a repair fee by the car's tier, scaled by how damaged it is
-- (a wreck counts as fully damaged). Abdur 2026-11-27: "a good chunk, not too much ... based off
-- the tiers and how much the game earns you". Set against Abdur's Config.ChaseRewards: escapes
-- pay $300 (1 star) .. $6,500 (7 stars), daily missions $600-900, busts take at most $150-3,000,
-- and normal driving earns ~$270-1,300 a minute. So a full wreck costs about one low-star escape
-- for a tier-1 car and one 4-star escape for a tier-5 car.
CarConfig.RecallByTier = { 300, 500, 800, 1200, 1800 } -- full damage, by car tier 1..5
CarConfig.RecallMin = 100
function CarConfig.RecallCost(vehicleId: any, damage: number, wrecked: boolean?): number
	local d = if wrecked then 1 else math.clamp(tonumber(damage) or 0, 0, 1)
	if d < 0.02 then
		return 0
	end
	local tier = math.clamp(tonumber(CarConfig.GetVehicle(vehicleId).Tier) or 1, 1, #CarConfig.RecallByTier)
	local cost = math.max(CarConfig.RecallMin, CarConfig.RecallByTier[math.floor(tier)] * d)
	return math.floor(cost / 25 + 0.5) * 25
end

-- Damage multiplier (0.2..1) for a car: base Armor plus Armor upgrades.
function CarConfig.DamageTaken(vehicleId: any, armorLevel: number): number
	local armor = (CarConfig.GetVehicle(vehicleId).Armor or 0) + armorLevel * Upgrades.ArmorPerLevel
	return 1 - math.min(armor, 0.8)
end

return CarConfig
