--!strict
-- Project EXOTIC tuning (Abdur 2026-12-13). Server reads it as the authority; the client only
-- uses it for HUD numbers. Starting values from the brief's VehicleConfig.lua (art/reference/
-- Abdur/Exotic_Production), speeds in studs/s (1 mph = 0.44704 m/s x 4 studs/m).
-- No requires: Lune tests load it.

local MPH = 0.44704 * 4

local ExoticConfig = {}

-- Game vehicle ids (art/export/Abdur/Exotic/<id>/). Not in Nafis's CarConfig yet (hook H1): until
-- they are, drops stay off and the service never activates in the live game.
ExoticConfig.Ids = { "AetherX01", "HavocX02", "NullX03", "ChronosX04" }
ExoticConfig.Brief = { AetherX01 = "AETHER", HavocX02 = "HAVOC", NullX03 = "NULL", ChronosX04 = "CHRONOS" }
ExoticConfig.DisplayNames = {
	AetherX01 = "AETHER X-01",
	HavocX02 = "HAVOC X-02",
	NullX03 = "NULL X-03",
	ChronosX04 = "CHRONOS X-04",
}
ExoticConfig.Rank = "Singularity"

-- How the cars are won (Abdur 2026-12-13: Midnight Box, playtime, game pass; random car each).
ExoticConfig.Drops = {
	-- Midnight Box: the SINGULARITY odds slot and its box-scoped pity live in Config.MysteryBox.
	Playtime = {
		RollEverySeconds = 8 * 3600, -- of real driving (seated in your car, moving)
		MinSpeedMph = 20, -- slower than this does not count (no parking AFK)
		WinChance = 0.05, -- per earned roll
		TickSeconds = 15,
	},
	-- Robux game pass "Singularity Key": one guaranteed SINGULARITY car (random among the four,
	-- 25% each, shown before purchase). 0 = no pass yet: disabled. Never invent an id.
	KeyPassId = 0,
	DuplicateCash = 2500000, -- a win when you already own all four
}

ExoticConfig.Cars = {
	AetherX01 = {
		hp = 65,
		road = 230 * MPH,
		flight = 320 * MPH,
		energy = 100,
		flightDrain = 8,
		groundRegen = 10,
		flightCooldown = 7,
		ceiling = 350,
		ceilingBand = 25,
		climb = 70,
		descent = 55,
		turnRate = math.rad(62),
		maxBank = math.rad(32),
		maxPitch = math.rad(16),
		maxNetAccel = 190,
		responseTime = 0.45,
		emergencyDescent = 32,
		landingSpeed = 12,
		deployTime = 0.8,
		lowEnergyWarn = 20,
	},
	HavocX02 = {
		hp = 140,
		road = 140 * MPH,
		heatMax = 100,
		coolRate = 18,
		overheatRelease = 35,
		modes = { "Laser", "Missile", "Raygun" },
		Laser = { damage = 8, interval = 0.35, heat = 9, range = 220, muzzles = { "LaserL", "LaserR" } },
		Missile = {
			damage = 32,
			interval = 5,
			heat = 30,
			range = 260,
			radius = 13,
			speed = 170,
			lifetime = 2.0,
			ammo = 3,
			reload = 16,
			muzzles = { "MissileL", "MissileR" },
		},
		Raygun = { damage = 4, interval = 0.18, heat = 7, range = 150, muzzles = { "RayMuzzle" } },
		-- Muzzle offsets in studs from the skin bounding-box bottom centre (nose -Z, up +Y), from
		-- art/export/Abdur/Exotic/HavocX02/attachments.json.
		muzzleOffsets = {
			LaserL = { -2.2, 2.88, -10.5 },
			LaserR = { 2.2, 2.88, -10.5 },
			MissileL = { -2.76, 4.014, 5.62 },
			MissileR = { 2.76, 4.014, 5.62 },
			RayMuzzle = { 0, 6.28, -0.74 },
		},
		fireLock = 0.12, -- shared lock between any two shots, all modes
		modeSwitchLock = 0.4, -- holding the trigger through a mode switch can't skip cooldown
		maxProjectilesPerCar = 3,
		maxProjectilesServer = 40,
		aimArcDeg = 170, -- turret yaw either side of straight ahead
		pitchDeg = { -12, 75 },
		slewDegPerSec = 180,
	},
	NullX03 = {
		hp = 40,
		road = 500 * MPH,
		phase = 950 * MPH,
		energy = 100,
		phaseDuration = 2.5,
		cooldown = 20,
		regen = 5,
		chargeTime = 0.65,
		minEntrySpeed = 250 * MPH,
		phaseAccel = 950,
		phaseBrake = 360,
		phaseYawRate = math.rad(7),
		maxStep = 12,
		maxSteps = 24,
		exitSpeed = 220 * MPH,
		denyLock = 1.5,
	},
	ChronosX04 = {
		hp = 80,
		road = 205 * MPH,
		rewindAge = 3,
		rewindWindow = { 2.75, 3.25 },
		historySeconds = 5,
		sampleInterval = 0.1,
		maxSamples = 51,
		cooldown = 24,
		failLock = 2,
		maxReturnDistance = 500,
		returnSpeed = 90 * MPH,
		stabilization = 0.3,
	},
}

ExoticConfig.MPH = MPH
ExoticConfig.TickRate = 30 -- Hz, one central fixed-step loop on the server
ExoticConfig.MaxCatchUpSteps = 3 -- never more than this many fixed steps per frame (no spiral)
ExoticConfig.InputTimeout = 0.5 -- seconds without fresh held input = inputs read as released
ExoticConfig.ActionRate = 20 -- max actions per second per player (excess dropped)

return ExoticConfig
