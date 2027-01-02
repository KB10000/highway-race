--!strict
-- Tuning numbers for Abdur's systems (scoring, police, HUD). Pure data, no requires,
-- so it can also be loaded by Lune tests.

local Config = {}

Config.Scoring = {
	-- A pass only scores at or above this speed.
	MinMph = 60,
	-- Points for a near miss at exactly MinMph, before any bonus.
	BasePoints = 100,
	-- Passing at or under this edge-to-edge gap (studs, from Contract.NearMiss: 0..8, a
	-- centred pass in the next lane is 7) is a "Close Call".
	CloseDistance = 3,
	CloseMultiplier = 2,
	-- Two near misses on opposite sides within this many seconds is a "Lane Split".
	LaneSplitWindow = 0.4,
	LaneSplitMultiplier = 1.5,
	-- Passing a car in an oncoming lane (Highway.IsOncomingLane).
	OncomingMultiplier = 2,
	-- Near misses at or above this speed get a "Top Speed" bonus.
	TopSpeedMph = 150,
	TopSpeedMultiplier = 1.25,

	-- Seconds after a near miss before the combo cashes in.
	ComboWindow = 3,
	-- Each near miss after the first adds this much to the combo multiplier.
	MultiplierStep = 0.5,
	MaxMultiplier = 10,

	-- Heat bonus: while wanted, every stunt (near miss, drift, smash, air, boom) pays more:
	-- x(1 + stars * HeatBonusPerStar), e.g. 3 stars = x1.6, 7 stars = x2.4. Staying in the
	-- chase is worth the risk.
	HeatBonusPerStar = 0.2,

	-- Banked score is converted to cash at this rate (score per 1 cash).
	ScorePerCash = 9, -- 2026-11-23: 10 -> 9 (+11% banked cash; prices unchanged)

	-- Drifting (ScoreMath.stepDrift): a slide of DriftMinAngle..DriftMaxAngle degrees
	-- between facing and moving, at DriftMinMph+. A finished drift joins the combo.
	DriftMinMph = 30,
	DriftMinAngle = 10, -- Nafis AI 2026-11-10 23:16: 8 would score ordinary hard cornering
	DriftMaxAngle = 80, -- beyond this it's a spin, not a drift
	DriftPointsPerSecond = 60, -- at DriftMinMph and DriftMinAngle (play-test: 150 gave 2,000 for a 2.5 s drift, ~10 near misses)
	DriftMaxAngleBonus = 3, -- wider slides score up to this many times more
	DriftGrace = 0.5, -- seconds of grip before the drift ends
	DriftMinTime = 0.8, -- shorter slides score nothing (Nafis reworked drifts: they now last as long as held)
	DriftSampleRate = 10, -- server checks per second

	-- Cop takedowns (Police wrecks): points by who you took down; they join the combo.
	TakedownPoints = {
		County = 400,
		Sheriff = 500,
		State = 650,
		Interceptor = 1000,
		Swat = 900,
		Army = 1500,
		Officer = 300,
		Helicopter = 1200,
	},
	-- Cash paid at once for each takedown (a cop car wrecked or an officer knocked down),
	-- on top of the points; multi-takedown chains multiply it too.
	TakedownCash = { Default = 150, Officer = 75, Interceptor = 300, Swat = 250, Army = 400 },
	ExplosionPoints = 250, -- a traffic car the player blew up (Contract.CarExploded)
	-- Nitro refills (fraction of a full tank) through Contract.AddNitro.
	NitroPerNearMiss = 0.06,

	-- SLINGSHOT: a near miss within SlingshotWindow s of being in a car's wake (Nafis's
	-- slipstream: SlipstreamMinGap..SlipstreamMaxGap studs straight ahead, within
	-- SlipstreamOffLine studs of our line, above SlipstreamMinMph) pays x SlingshotMultiplier.
	-- Detected on the server with the same numbers (his "Slipstream" attribute is client-set).
	SlipstreamMinMph = 70,
	SlipstreamMinGap = 8,
	SlipstreamMaxGap = 50,
	SlipstreamOffLine = 3.5,
	SlingshotWindow = 1.5,
	SlingshotMultiplier = 1.5,
	NitroPerDriftPoint = 0.0003, -- a 1,000-point drift = 30% (capped at 35%)
	NitroPerTakedown = 0.25, -- a BOOM! gives half
	-- Multi-takedowns: another police car wrecked within MultiTakedownWindow s of the last
	-- pays more: DOUBLE x1.5, TRIPLE x2, then PILEUP x2.5.
	MultiTakedownWindow = 4,
	MultiTakedownMultipliers = { 1, 1.5, 2, 2.5 },
	-- Smashy stuff (contract v5.1): street props and jumps.
	SmashPoints = 60, -- per street prop (light pole, sign, traffic light...)
	PedestrianPoints = 200, -- knocking a walker flying (cartoon, no gore)
	DemolitionPoints = 400, -- nitro: blasting straight through a traffic car (NitroDemolition)
	FuelPumpPoints = 1500, -- hitting a fuel pump (it explodes, Nafis's fuel stations): a BOOM!
	AirPointsPerSecond = 400, -- big air = this x airTime^1.5 (0.7 s ~ 230, 2 s ~ 1130)
	NitroPerSmash = 0.03,
	NitroPerJump = 0.12,
}

-- Progression (Server/Progression, maths in ProgressMath): XP and levels, 3 daily
-- missions, one-time achievements. Saved in Nafis's Abdur save slot (contract v5).
Config.Progress = {
	-- Car tiers by player level (2026-11-23, Abdur). A car needs the level of the highest gate
	-- at or below its rarity (ProgressMath.carLevelNeed). Common cars (the starting cars) are
	-- always open. Mythic and Calamity follow Legendary (level 20).
	--   Rare (entry) L5 | Epic (performance) L10 | Legendary (super) L15 | Mythic (hyper) L20
	CarLevelGates = { Rare = 5, Epic = 10, Legendary = 15, Mythic = 20 },
	-- Legacy aliases read by Nafis's Garage.server (levelNeeded) until it switches to CarLevelGates:
	-- they keep the server's check at the hyper gate (L20) for Legendary and above.
	EliteDriveLevel = 20,
	EliteFromRarity = "Mythic",
	XpPerSurvivalStarSecond = 1, -- XP for surviving high wanted levels (Police SurvivalCash*)
	-- XP from play
	XpPerBankedScore = 0.1, -- banked run score x this
	-- Escape XP: Config.ChaseRewards.EscapeXp (by star level).
	XpPerTakedown = 40,
	XpPerDriftPoint = 0.05,
	XpPerNearMiss = 3,
	XpPerSmash = 5,
	XpPerAirSecond = 25,
	-- Levels: level n -> n+1 needs LevelBaseXp * n^LevelGrowth XP. From LevelSteepFrom on the
	-- exponent is LevelGrowthSteep instead, so the early levels stay gentle and each next
	-- level costs more as you climb (2026-11-23).
	LevelBaseXp = 300, -- level 10 at ~25k XP (~10-15 good runs)
	LevelGrowth = 1.35,
	LevelSteepFrom = 10,
	LevelGrowthSteep = 1.5,
	MaxLevel = 60,
	LevelUpCashPerLevel = 200, -- cash on reaching level n = n x this
	-- Daily missions (new set every UTC day; picked from day + player id)
	MissionsPerDay = 3,
	Missions = {
		{
			Id = "NearMiss",
			Stat = "NearMiss",
			Goals = { 25, 40, 60 },
			Text = "Near-miss {goal} cars",
			Cash = 600,
			Xp = 150,
		},
		{
			Id = "Drift",
			Stat = "DriftPoints",
			Goals = { 1500, 3000, 5000 },
			Text = "Score {goal} drift points",
			Cash = 700,
			Xp = 180,
		},
		{
			Id = "Takedowns",
			Stat = "Takedowns",
			Goals = { 2, 4, 6 },
			Text = "Take down {goal} police cars",
			Cash = 900,
			Xp = 220,
		},
		{
			Id = "Escape",
			Stat = "Escapes",
			Goals = { 1, 2, 3 },
			Text = "Escape the police {goal} times",
			Cash = 800,
			Xp = 200,
		},
		{
			Id = "EscapeStars",
			Stat = "EscapeStars",
			Goals = { 3, 4, 5 },
			Text = "Escape a {goal}-star chase",
			Cash = 1200,
			Xp = 300,
		},
		{
			Id = "ReachStars",
			Stat = "ReachStars",
			Goals = { 4, 5, 6 },
			Text = "Reach {goal} wanted stars",
			Cash = 700,
			Xp = 160,
		},
		{
			Id = "TopSpeed",
			Stat = "TopSpeed",
			Goals = { 120, 150, 180 },
			Text = "Hit {goal} mph",
			Cash = 500,
			Xp = 120,
		},
		{
			Id = "Combo",
			Stat = "ComboSize",
			Goals = { 5, 8, 12 },
			Text = "Chain a x{goal} near-miss combo",
			Cash = 800,
			Xp = 200,
		},
		{
			Id = "Bank",
			Stat = "CashBanked",
			Goals = { 2000, 5000, 10000 },
			Text = "Bank ${goal} from runs",
			Cash = 700,
			Xp = 180,
		},
		{
			Id = "Smash",
			Stat = "Smashes",
			Goals = { 10, 20, 35 },
			Text = "Smash {goal} street props",
			Cash = 600,
			Xp = 150,
		},
		{
			Id = "Miles",
			Stat = "Miles",
			Goals = { 5, 10, 20 },
			Text = "Drive {goal} miles",
			Cash = 600,
			Xp = 150,
		},
		{
			Id = "StarterNearMiss",
			Stat = "StarterNearMiss",
			Goals = { 15, 25, 40 },
			Text = "Near-miss {goal} cars in a Starter or Entry car",
			Cash = 800,
			Xp = 200,
		},
		{ Id = "Jumps", Stat = "Jumps", Goals = { 3, 5, 8 }, Text = "Land {goal} big jumps", Cash = 700, Xp = 180 },
		{
			Id = "Survive",
			Stat = "ChaseTime",
			Goals = { 60, 120, 180 },
			Text = "Stay wanted for {goal} seconds in one chase",
			Cash = 900,
			Xp = 220,
		},
	},
	-- One-time achievements (cash on unlock)
	Achievements = {
		{ Id = "FirstEscape", Stat = "Escapes", Goal = 1, Name = "Clean Getaway", Cash = 500 },
		{ Id = "Escape25", Stat = "Escapes", Goal = 25, Name = "Ghost Rider", Cash = 5000 },
		{ Id = "FiveStar", Stat = "EscapeStars", Goal = 5, Name = "Most Wanted", Cash = 4000 },
		{ Id = "SwatEscape", Stat = "EscapeStars", Goal = 6, Name = "Tactical Retreat", Cash = 8000 },
		{ Id = "ArmyEscape", Stat = "EscapeStars", Goal = 7, Name = "Enemy of the State", Cash = 15000 },
		{ Id = "Army", Stat = "ReachStars", Goal = 7, Name = "Call in the Army", Cash = 3000 },
		{ Id = "Takedown1", Stat = "Takedowns", Goal = 1, Name = "Cop Crusher", Cash = 300 },
		{ Id = "Takedown50", Stat = "Takedowns", Goal = 50, Name = "Demolition Derby", Cash = 6000 },
		{ Id = "Pileup3", Stat = "TakedownChain", Goal = 3, Name = "Pileup", Cash = 4000 },
		{ Id = "NearMiss500", Stat = "NearMiss", Goal = 500, Name = "Threading the Needle", Cash = 3000 },
		{ Id = "Speed200", Stat = "TopSpeed", Goal = 200, Name = "Two Hundred Club", Cash = 2500 },
		{ Id = "Combo20", Stat = "ComboSize", Goal = 20, Name = "Combo King", Cash = 4000 },
		{ Id = "Drift20k", Stat = "DriftPoints", Goal = 20000, Name = "Sideways Specialist", Cash = 3000 },
		{ Id = "Smash100", Stat = "Smashes", Goal = 100, Name = "Wrecking Ball", Cash = 3000 },
		{ Id = "Air2", Stat = "BestAir", Goal = 2, Name = "Frequent Flyer", Cash = 2500 },
		{ Id = "Chase300", Stat = "ChaseTime", Goal = 300, Name = "Long Haul", Cash = 3000 },
		{ Id = "Chase600", Stat = "ChaseTime", Goal = 600, Name = "Fugitive", Cash = 8000 },
		{ Id = "Tier2", Stat = "CarTier", Goal = 2, Name = "Moving Up", Cash = 1500 },
		{ Id = "Tier3", Stat = "CarTier", Goal = 3, Name = "Performance Club", Cash = 4000 },
		{ Id = "Tier4", Stat = "CarTier", Goal = 4, Name = "Supercar Owner", Cash = 10000 },
		{ Id = "Tier5", Stat = "CarTier", Goal = 5, Name = "Hypercar Royalty", Cash = 25000 },
	},
}

-- City ambience (Client/CityAudio). Licensed audio by Nafis; "" = skip that sound.
Config.CityAudio = {
	ClubHouse = "rbxassetid://70395806214132", -- 124 BPM tech house loop (clubs with an odd Index)
	ClubHipHop = "rbxassetid://116405607095076", -- 95 BPM hip hop loop (even Index)
	ClubQueueCrowd = "rbxassetid://73836896333130", -- excited queue murmur at the rope
	CafeAmbience = "rbxassetid://86632331066330", -- terrace chatter + cups + espresso
	CafeJazz = "rbxassetid://83647730179052", -- quiet jazz trio from the doorway
}

Config.Audio = {
	-- Looping siren on chasing police cars (client). Empty string = no siren.
	-- 4832498807 "Wail Police Siren": a public upload (no licensed siren loop exists),
	-- tested loading in this experience by Nafis's AI (mail 2026-11-10 03:02). If it's ever
	-- made private or removed, the siren just stays silent; swap the id here.
	SirenSoundId = "rbxassetid://4832498807",
	-- UFO arrival (Client/Events). Licensed audio only: put an original bell / hum id here.
	UfoSoundId = "",
	SirenVolume = 0.45,
	SirenRollOffMin = 25, -- studs at full volume
	SirenRollOffMax = 420,
}

-- Mystery box: spin for a random car by rarity (rules in Shared/BoxMath, Lune-tested).
-- Odds are weights out of 100 and are shown on the box screen. Cash and separately keyed tiers.
-- Robux game pass that lets a player skip the box/crate spin (Client/MysteryBox).
-- 0 = no pass yet: nobody can skip. Create the pass on the Creator Hub (Monetization >
-- Passes) and put its id here. Skipping is cosmetic only: the server has already rolled.
Config.SkipSpinPassId = 2113644495

Config.MysteryBox = {
	Ranks = {
		{ Id = "Common", Name = "Common", Color = { 170, 176, 186 } },
		{ Id = "Uncommon", Name = "Uncommon", Color = { 76, 205, 110 } },
		{ Id = "Rare", Name = "Rare", Color = { 62, 140, 255 } },
		{ Id = "Epic", Name = "Epic", Color = { 170, 85, 255 } },
		{ Id = "Legendary", Name = "Legendary", Color = { 255, 190, 40 } },
		{ Id = "Mythic", Name = "Mythic", Color = { 255, 60, 130 } },
		{ Id = "Calamity", Name = "CALAMITY", Color = { 210, 20, 40 } },
		-- Project EXOTIC (Abdur 2026-12-13): the four special cars, above Calamity. Available through eligible
		-- boxes, playtime rolls or the Singularity Key pass; each win is a random one of the
		-- four the player does not own yet (Shared/ExoticMath). Shift = the colour the client cycles to.
		{ Id = "Singularity", Name = "SINGULARITY", Color = { 150, 90, 255 }, Shift = { 80, 230, 255 } },
	},
	Boxes = {
		{
			Id = "Standard",
			Name = "Street Box",
			Price = 25000,
			Odds = { Common = 55, Rare = 25, Epic = 12, Legendary = 5.5, Mythic = 2.5 },
		},
		{
			Id = "Premium",
			Name = "Midnight Box",
			Price = 150000,
			-- 2026-11-17 balance (Dev/EconomySim): was Uncommon 45 / Rare 32 / Epic 15 / Legendary 6
			-- / Mythic 1.8 / Calamity 0.2, which made this 6x dearer box a WORSE way to a Legendary
			-- than the Street Box ($1.87M vs $0.99M per Legendary+). Now ~$0.94M and $30M per Calamity.
			Odds = {
				Rare = 37.96,
				Epic = 30,
				Legendary = 16,
				Mythic = 16,
				Singularity = 0.04, -- 1 in 2,500 Midnight spins
			},
		},
		-- Price zero denotes a paid key, never a free roll.
		{ Id = "ApexBox", Name = "Apex Box", Price = 450000, Odds = { Epic = 26, Legendary = 34, Mythic = 39.8, Singularity = 0.2 } },
		{ Id = "CrownBox", Name = "Crown Box", Price = 0, Odds = { Mythic = 98, Singularity = 2 } },
		{ Id = "ZenithBox", Name = "Zenith Box", Price = 0, Odds = { Mythic = 90, Singularity = 10 } },
	},
	-- Pity: after this many spins in a row without a rank at or above Rank, the next spin is
	-- at least that rank. Counters are per player and saved.
	Pity = {
		{ Rank = "Legendary", Spins = 40 },
		{ Rank = "Mythic", Spins = 100 },
		-- Box-scoped: only Midnight Box spins count, and only the Midnight Box can pay it out.
		{ Rank = "Singularity", Spins = 2000, Box = "Premium" },
	},
	-- A car you already own pays back this fraction of its price. 2026-11-17 balance: 0.4 ->
	-- 0.3 alongside the tier 3-5 car price rise (CarConfig), so a Street Box spin with a full
	-- garage still pays back ~55% of its price, not ~72% (near-free Calamity hunting).
	DuplicateRefund = 0.3,
	AnnounceFrom = "Legendary", -- server-wide message for this rank and above
	-- A car's rarity is its garage class: starter, entry, performance, super, hyper. The garage, the
	-- menu and the boxes all read this one list, so a car can never show two different rarities
	-- (Abdur 2026-12-22: a super car was purple "Epic" in the box and gold in the garage).
	-- Every car keeps the chance it had before; only the names and colours moved.
	TierRarity = { "Common", "Rare", "Epic", "Legendary", "Mythic" },
	CalamityPrice = 5000000, -- direct buy for a Calamity car (besides the box)
}

-- Ranks for paints and nitro crates: everything up to Calamity (SINGULARITY is cars only).
Config.ItemRanks = {}
for _, rank in Config.MysteryBox.Ranks do
	if rank.Id ~= "Singularity" then
		table.insert(Config.ItemRanks, rank)
	end
end

-- Rare paints (Server/PaintShop, Client/PaintFX): won from paint crates, owned per player,
-- put on any of your cars. Finish = how the paint catches light; Effect = an animated
-- look on the road (Client/PaintFX). Colours are { r, g, b }.
Config.Paints = {
	-- Common
	{ Id = "SolidWhite", Name = "Arctic White", Rank = "Common", Color = { 240, 240, 236 }, Finish = "Gloss" },
	{ Id = "SolidBlack", Name = "Piano Black", Rank = "Common", Color = { 18, 18, 20 }, Finish = "Gloss" },
	{ Id = "Silver", Name = "Silver Mist", Rank = "Common", Color = { 170, 174, 180 }, Finish = "Metallic" },
	{ Id = "RaceRed", Name = "Race Red", Rank = "Common", Color = { 200, 24, 30 }, Finish = "Gloss" },
	{ Id = "SkyBlue", Name = "Sky Blue", Rank = "Common", Color = { 70, 150, 230 }, Finish = "Gloss" },
	-- Uncommon
	{ Id = "Gunmetal", Name = "Gunmetal Gray", Rank = "Uncommon", Color = { 72, 76, 82 }, Finish = "Metallic" },
	{ Id = "MatteBlack", Name = "Matte Black", Rank = "Uncommon", Color = { 24, 24, 26 }, Finish = "Matte" },
	{ Id = "Forest", Name = "Forest Green", Rank = "Uncommon", Color = { 30, 90, 50 }, Finish = "Metallic" },
	{ Id = "Sunset", Name = "Sunset Orange", Rank = "Uncommon", Color = { 255, 110, 20 }, Finish = "Gloss" },
	-- Rare
	{ Id = "RoyalPurple", Name = "Royal Purple", Rank = "Rare", Color = { 92, 36, 168 }, Finish = "Metallic" },
	{ Id = "Lavender", Name = "Lavender", Rank = "Rare", Color = { 181, 160, 230 }, Finish = "Pearl" },
	{ Id = "Midnight", Name = "Midnight Blue", Rank = "Rare", Color = { 16, 30, 84 }, Finish = "Metallic" },
	{ Id = "PearlWhite", Name = "Pearl White", Rank = "Rare", Color = { 244, 240, 228 }, Finish = "Pearl" },
	-- Epic
	{ Id = "CandyRed", Name = "Candy Apple", Rank = "Epic", Color = { 176, 8, 24 }, Finish = "Candy" },
	{ Id = "RoseGold", Name = "Rose Gold", Rank = "Epic", Color = { 214, 150, 130 }, Finish = "Metallic" },
	{
		Id = "NeonLime",
		Name = "Toxic Lime",
		Rank = "Epic",
		Color = { 170, 255, 40 },
		Finish = "Gloss",
		Effect = "Glow",
	},
	{ Id = "MatteLavender", Name = "Matte Lavender", Rank = "Epic", Color = { 160, 140, 205 }, Finish = "Matte" },
	-- Legendary
	{ Id = "Chrome", Name = "Liquid Chrome", Rank = "Legendary", Color = { 210, 214, 220 }, Finish = "Chrome" },
	{ Id = "SatinGold", Name = "Satin Gold", Rank = "Legendary", Color = { 212, 170, 60 }, Finish = "Metallic" },
	{
		Id = "IcePearl",
		Name = "Ice Blue Pearl",
		Rank = "Legendary",
		Color = { 170, 220, 255 },
		Finish = "Pearl",
		Effect = "Glow",
	},
	-- Mythic
	{
		Id = "Chameleon",
		Name = "Chameleon",
		Rank = "Mythic",
		Color = { 90, 40, 160 },
		Finish = "Pearl",
		Effect = "Chameleon",
		Color2 = { 20, 200, 120 },
	},
	{ Id = "Galaxy", Name = "Galaxy", Rank = "Mythic", Color = { 36, 18, 76 }, Finish = "Metallic", Effect = "Galaxy" },
	{
		Id = "Inferno",
		Name = "Inferno",
		Rank = "Mythic",
		Color = { 255, 80, 0 },
		Finish = "Candy",
		Effect = "Chameleon",
		Color2 = { 200, 10, 10 },
	},
	-- CALAMITY
	{ Id = "VoidBlack", Name = "Void", Rank = "Calamity", Color = { 6, 4, 10 }, Finish = "Matte", Effect = "Void" },
	{
		Id = "Prismatic",
		Name = "Prismatic",
		Rank = "Calamity",
		Color = { 255, 255, 255 },
		Finish = "Chrome",
		Effect = "Rainbow",
	},

	-- Prism collection, available with cash from the Prism Crate.
	{ Id = "LunarQuartz", Name = "Lunar Quartz", Rank = "Epic", Color = { 222, 210, 251 }, Finish = "Pearl", Crate = "PrismCrate" },
	{ Id = "RoseCopper", Name = "Rose Copper", Rank = "Epic", Color = { 216, 98, 64 }, Finish = "Metallic", Crate = "PrismCrate" },
	{ Id = "AmberPrism", Name = "Solar Amber", Rank = "Legendary", Color = { 253, 173, 32 }, Finish = "Candy", Crate = "PrismCrate", Effect = "Chameleon", Color2 = { 255, 47, 20 } },
	{ Id = "DeepAurora", Name = "Deep Aurora", Rank = "Legendary", Color = { 10, 194, 180 }, Finish = "Pearl", Crate = "PrismCrate", Effect = "Chameleon", Color2 = { 47, 30, 191 } },
	{ Id = "Sundown", Name = "Afterglow", Rank = "Mythic", Color = { 115, 19, 199 }, Finish = "Pearl", Crate = "PrismCrate", Effect = "Chameleon", Color2 = { 254, 88, 43 } },
	{ Id = "NeonTide", Name = "Tidal Shift", Rank = "Calamity", Color = { 38, 248, 234 }, Finish = "Chrome", Crate = "PrismCrate", Effect = "Chameleon", Color2 = { 238, 25, 166 } },

	-- ROYAL VAULT exclusives (Crate = "VaultCrate"): only ever drop from the Royal Vault,
	-- never sold, never from other crates. The vault drops nothing else.
	-- Rare
	{
		Id = "TealPearl",
		Name = "Lagoon Pearl",
		Rank = "Rare",
		Color = { 0, 150, 150 },
		Finish = "Pearl",
		Crate = "VaultCrate",
	},
	{
		Id = "Burgundy",
		Name = "Bordeaux",
		Rank = "Rare",
		Color = { 110, 16, 40 },
		Finish = "Metallic",
		Crate = "VaultCrate",
	},
	{
		Id = "Champagne",
		Name = "Champagne",
		Rank = "Rare",
		Color = { 230, 205, 160 },
		Finish = "Pearl",
		Crate = "VaultCrate",
	},
	{
		Id = "SageMatte",
		Name = "Sage Matte",
		Rank = "Rare",
		Color = { 130, 150, 120 },
		Finish = "Matte",
		Crate = "VaultCrate",
	},
	-- Epic
	{
		Id = "CobaltCandy",
		Name = "Cobalt Candy",
		Rank = "Epic",
		Color = { 20, 60, 220 },
		Finish = "Candy",
		Crate = "VaultCrate",
	},
	{
		Id = "ElectricMint",
		Name = "Electric Mint",
		Rank = "Epic",
		Color = { 60, 255, 190 },
		Finish = "Gloss",
		Effect = "Glow",
		Crate = "VaultCrate",
	},
	{
		Id = "EmberMatte",
		Name = "Ember Matte",
		Rank = "Epic",
		Color = { 210, 70, 20 },
		Finish = "Matte",
		Crate = "VaultCrate",
	},
	-- Legendary
	{
		Id = "SapphireChrome",
		Name = "Sapphire Chrome",
		Rank = "Legendary",
		Color = { 40, 90, 220 },
		Finish = "Chrome",
		Crate = "VaultCrate",
	},
	{
		Id = "Amethyst",
		Name = "Royal Amethyst",
		Rank = "Legendary",
		Color = { 130, 50, 220 },
		Finish = "Pearl",
		Effect = "Glow",
		Crate = "VaultCrate",
	},
	{
		Id = "ObsidianGold",
		Name = "Obsidian Gold",
		Rank = "Legendary",
		Color = { 40, 34, 20 },
		Finish = "Metallic",
		Crate = "VaultCrate",
	},
	{
		Id = "RoseChrome",
		Name = "Rose Chrome",
		Rank = "Legendary",
		Color = { 235, 140, 160 },
		Finish = "Chrome",
		Crate = "VaultCrate",
	},
	-- Mythic
	{
		Id = "Aurora",
		Name = "Aurora",
		Rank = "Mythic",
		Color = { 40, 220, 160 },
		Finish = "Pearl",
		Effect = "Chameleon",
		Color2 = { 140, 60, 255 },
		Crate = "VaultCrate",
	},
	{
		Id = "SolarFlare",
		Name = "Solar Flare",
		Rank = "Mythic",
		Color = { 255, 200, 0 },
		Finish = "Candy",
		Effect = "Chameleon",
		Color2 = { 255, 40, 0 },
		Crate = "VaultCrate",
	},
	-- CALAMITY
	{
		Id = "Eclipse",
		Name = "Eclipse",
		Rank = "Calamity",
		Color = { 12, 8, 22 },
		Finish = "Chrome",
		Effect = "Void",
		Crate = "VaultCrate",
	},
}

-- Nitro looks (Server/NitroShop, Client/BoostFX): one equipped at a time, shown to everyone
-- while you boost. 2026-12-23 (Abdur): nitro is a high-end system in three tiers, like the
-- cars, and every look belongs to the car (exhaust, wheels, bodywork, air off the tail).
-- Client/NitroSpecials draws them: LOOKS[Id] there says how each one is put together.
-- Look = the line on its card. Core = inside of the flame, Edge = outside, Color2 = a second
-- colour some looks blend to.
-- How to get one (Shared/NitroUnlocks; Lune-tested):
--   every one can be bought in the NITRO tab at its rank's NitroPrices
--   Crate  = true: drops from the nitro canisters (Config.NitroCrates)
--   Level  = unlocked on reaching that player level (tier 1 only)
--   Escape = unlocked by escaping the police at that many stars or more (tier 1 only)
--   Drop   = true: a rare drop on a 4+ star escape (Config.NitroDrops)
-- Ids are saved: never rename one. To take one out, add it to NitroRetired below.
Config.NitroTiers = {
	{ Name = "TIER 1", Line = "Street nitro", Ranks = { "Common", "Uncommon", "Rare" } },
	{ Name = "TIER 2", Line = "The car itself changes", Ranks = { "Epic", "Legendary" } },
	{ Name = "TIER 3", Line = "Nothing on the road looks like it", Ranks = { "Mythic", "Calamity", "Singularity" } },
}
-- A good player earns about $67k an hour, an expert about $260k.
Config.NitroPrices = {
	Common = 60000,
	Uncommon = 120000,
	Rare = 250000,
	Epic = 600000,
	Legendary = 1400000,
	Mythic = 3000000,
	Calamity = 6000000,
	Singularity = 15000000,
}
Config.BoostColors = {
	-- Common
	{
		Id = "Stock",
		Name = "Stock Blue",
		Rank = "Common",
		Price = 0,
		Look = "A short clean blue flame",
		Core = { 210, 235, 255 },
		Edge = { 40, 120, 255 },
	},
	{
		Id = "Crimson",
		Name = "Crimson",
		Rank = "Common",
		Crate = true,
		Look = "Long streaks from your tail lights",
		Core = { 255, 210, 200 },
		Edge = { 230, 20, 30 },
	},
	{
		Id = "Skyline",
		Name = "Skyline Cyan",
		Rank = "Common",
		Crate = true,
		Look = "Turbo jets and glowing rims",
		Core = { 225, 255, 255 },
		Edge = { 20, 210, 255 },
	},
	{
		Id = "Inferno",
		Name = "Inferno",
		Rank = "Common",
		Crate = true,
		Look = "Big rolling exhaust fire",
		Core = { 255, 240, 160 },
		Edge = { 255, 90, 10 },
	},
	-- Uncommon
	{
		Id = "Toxic",
		Name = "Toxic",
		Rank = "Uncommon",
		Crate = true,
		Look = "Slime on the road, fumes off the tyres",
		Core = { 230, 255, 180 },
		Edge = { 90, 255, 30 },
	},
	{
		Id = "Seafoam",
		Name = "Seafoam",
		Rank = "Uncommon",
		Level = 5,
		Crate = true,
		Look = "Silk air down both sides",
		Core = { 220, 255, 240 },
		Edge = { 40, 230, 170 },
	},
	{
		Id = "Smolder",
		Name = "Smolder",
		Rank = "Uncommon",
		Escape = 3,
		Crate = true,
		Drop = true,
		Look = "Red-hot cracked tyre tracks",
		Core = { 255, 200, 120 },
		Edge = { 200, 60, 10 },
	},
	-- Rare
	{
		Id = "Bloodline",
		Name = "Bloodline",
		Rank = "Rare",
		Escape = 5,
		Look = "Burning rear tyres",
		Core = { 255, 200, 200 },
		Edge = { 220, 0, 20 },
	},
	{
		Id = "Static",
		Name = "Static Shock",
		Rank = "Rare",
		Level = 10,
		Crate = true,
		Look = "Sparks round the wheels and body",
		Core = { 255, 255, 230 },
		Edge = { 255, 230, 60 },
	},
	{
		Id = "Frost",
		Name = "Frostbite",
		Rank = "Rare",
		Crate = true,
		Drop = true,
		Look = "Frozen tracks and cold mist",
		Core = { 235, 250, 255 },
		Edge = { 90, 180, 255 },
	},
	{
		Id = "Spectre",
		Name = "Spectre",
		Rank = "Rare",
		Crate = true,
		Look = "Pale ghosts of your car",
		Core = { 230, 245, 255 },
		Edge = { 150, 200, 255 },
	},
	-- Epic
	{
		Id = "Plasma",
		Name = "Plasma Pink",
		Rank = "Epic",
		Crate = true,
		Look = "Two-colour energy over the car",
		Core = { 255, 230, 250 },
		Edge = { 255, 40, 180 },
		Color2 = { 120, 60, 255 },
	},
	{
		Id = "Thunder",
		Name = "Thunderstrike",
		Rank = "Epic",
		Crate = true,
		Look = "Lightning crawling over the body",
		Core = { 245, 235, 255 },
		Edge = { 160, 90, 255 },
	},
	{
		Id = "Wildfire",
		Name = "Wildfire",
		Rank = "Epic",
		Crate = true,
		Look = "All four tyres and the road on fire",
		Core = { 255, 250, 200 },
		Edge = { 255, 120, 0 },
	},
	{
		Id = "Wraith",
		Name = "Wraith",
		Rank = "Epic",
		Crate = true,
		Drop = true,
		Look = "Green ghosts torn out of the car",
		Core = { 210, 255, 220 },
		Edge = { 40, 255, 140 },
	},
	-- Legendary
	{
		Id = "GoldRush",
		Name = "Gold Rush",
		Rank = "Legendary",
		Crate = true,
		Look = "The whole car turns to gold",
		Core = { 255, 250, 210 },
		Edge = { 255, 190, 30 },
		Color2 = { 255, 120, 0 },
	},
	{
		Id = "Hellfire",
		Name = "Hellfire",
		Rank = "Legendary",
		Crate = true,
		Look = "Black car, burning ghosts and tyres",
		Core = { 255, 120, 40 },
		Edge = { 120, 0, 0 },
	},
	{
		Id = "AbsoluteZero",
		Name = "Absolute Zero",
		Rank = "Legendary",
		Crate = true,
		Look = "The car freezes over",
		Core = { 255, 255, 255 },
		Edge = { 60, 120, 255 },
	},
	{
		Id = "Overdrive",
		Name = "Overdrive",
		Rank = "Legendary",
		Crate = true,
		Look = "Red shock rings and glowing wheels",
		Core = { 255, 230, 220 },
		Edge = { 255, 50, 40 },
	},
	-- Mythic
	{
		Id = "Rainbow",
		Name = "Rainbow Road",
		Rank = "Mythic",
		Crate = true,
		Look = "A rainbow road and ghosts in every colour",
		Core = { 255, 255, 255 },
		Edge = { 255, 0, 0 },
	},
	{
		Id = "Galaxy",
		Name = "Galaxy",
		Rank = "Mythic",
		Crate = true,
		Look = "Starlit body, a nebula behind you",
		Core = { 230, 210, 255 },
		Edge = { 90, 40, 220 },
		Color2 = { 255, 80, 200 },
	},
	{
		Id = "Tempest",
		Name = "Tempest",
		Rank = "Mythic",
		Crate = true,
		Look = "A thunderstorm dragged behind the car",
		Core = { 250, 235, 255 },
		Edge = { 170, 60, 255 },
	},
	{
		Id = "Phoenix",
		Name = "Phoenix",
		Rank = "Mythic",
		Crate = true,
		Look = "Burning ghosts rise off the car",
		Core = { 255, 240, 160 },
		Edge = { 255, 90, 0 },
	},
	{
		Id = "Hyperdrive",
		Name = "Hyperdrive",
		Rank = "Mythic",
		Crate = true,
		Look = "Light speed: the car stretches out",
		Core = { 230, 255, 255 },
		Edge = { 0, 230, 255 },
	},
	-- Calamity
	{
		Id = "Void",
		Name = "Void Burn",
		Rank = "Calamity",
		Crate = true,
		Look = "Your shadow comes loose, edged in red",
		Core = { 10, 0, 6 },
		Edge = { 255, 20, 40 },
	},
	{
		Id = "EventHorizon",
		Name = "Event Horizon",
		Rank = "Calamity",
		Crate = true,
		Look = "Every wheel is a burning black hole",
		Core = { 255, 230, 160 },
		Edge = { 255, 110, 20 },
	},
	{
		Id = "Supernova",
		Name = "Supernova",
		Rank = "Calamity",
		Crate = true,
		Look = "A beating star with solar wind",
		Core = { 255, 255, 240 },
		Edge = { 255, 200, 60 },
	},
	-- Singularity
	{
		Id = "Singularity",
		Name = "Singularity",
		Rank = "Singularity",
		Look = "Space itself bends round the car",
		Core = { 235, 245, 255 },
		Edge = { 130, 60, 255 },
		Color2 = { 60, 230, 255 },
	},
}
-- Price and Tier of every nitro follow from its rank (Stock Blue is free, on every car).
for _, variant in Config.BoostColors :: { any } do
	for tier, info in Config.NitroTiers do
		if table.find(info.Ranks, variant.Rank) then
			variant.Tier = tier
		end
	end
	variant.Price = variant.Price or Config.NitroPrices[variant.Rank]
end

-- Looks taken out on 2026-12-23. Whoever owned one gets the nitro in To, or, if they have
-- that already, cash: NitroRefunds of its old Rank (Server/NitroShop, once).
Config.NitroRetired = {
	Lime = { To = "Toxic", Rank = "Common" },
	Sunbeam = { To = "Inferno", Rank = "Common" },
	Bubblegum = { To = "Seafoam", Rank = "Uncommon" },
	Amethyst = { To = "Spectre", Rank = "Rare" },
	Glacier = { To = "AbsoluteZero", Rank = "Epic" },
	Biohazard = { To = "Wraith", Rank = "Epic" },
	IonStorm = { To = "Thunder", Rank = "Epic" },
	Comet = { To = "Plasma", Rank = "Epic" },
	Stormcaller = { To = "Overdrive", Rank = "Legendary" },
	Thunderbolt = { To = "GoldRush", Rank = "Legendary" },
	IcePhoenix = { To = "AbsoluteZero", Rank = "Legendary" },
	StardustComet = { To = "Hellfire", Rank = "Legendary" },
	Nebula = { To = "Galaxy", Rank = "Mythic" },
	Abyss = { To = "EventHorizon", Rank = "Calamity" },
}
Config.NitroRefunds = {
	Common = 5000,
	Uncommon = 15000,
	Rare = 40000,
	Epic = 100000,
	Legendary = 350000,
	Mythic = 1000000,
	Calamity = 2000000,
}

-- Nitro canisters (Server/NitroShop, same rules as the paint crates: Shared/BoxMath). They drop
-- the BoostColors with Crate = true. Cash and separately keyed tiers.
Config.NitroCrates = {
	Ranks = Config.ItemRanks,
	Boxes = {
		{
			Id = "NitroCan",
			Name = "Nitro Canister",
			Price = 90000,
			Odds = { Common = 48, Uncommon = 28, Rare = 14, Epic = 6.5, Legendary = 2.8, Mythic = 0.6, Calamity = 0.1 },
		},
		{
			Id = "OverdriveCan",
			Name = "Overdrive Canister",
			Price = 350000,
			Odds = { Common = 0, Uncommon = 30, Rare = 33, Epic = 20, Legendary = 11, Mythic = 4.8, Calamity = 1.2 },
		},
		-- Price zero denotes a paid key, never a free roll.
		{ Id = "PulseCan", Name = "Pulse Canister", Price = 900000, Odds = { Rare = 21, Epic = 34, Legendary = 29, Mythic = 12, Calamity = 4 } },
		{ Id = "CrownCan", Name = "Crown Canister", Price = 0, Odds = { Legendary = 72, Mythic = 23, Calamity = 5 }, Retired = true },
		{ Id = "ZenithCan", Name = "Zenith Canister", Price = 0, Odds = { Legendary = 38, Mythic = 44, Calamity = 18 }, Retired = true },
		-- One Robux key per nitro tier (Abdur 2026-12-23): 99 / 299 / 599 (Shared/BoxTiers). Each key
		-- gives a random nitro of that tier the player does not own yet.
		{
			Id = "NitroTier1",
			Name = "Tier 1 Chest",
			Price = 0,
			Floor = "Common",
			Line = "Common, Uncommon or Rare",
			Odds = { Common = 40, Uncommon = 35, Rare = 25 },
		},
		{
			Id = "NitroTier2",
			Name = "Tier 2 Chest",
			Price = 0,
			Floor = "Epic",
			Line = "Epic or Legendary",
			Odds = { Epic = 65, Legendary = 35 },
		},
		{
			Id = "NitroTier3",
			Name = "Tier 3 Chest",
			Price = 0,
			Floor = "Mythic",
			Line = "Mythic or Calamity",
			Odds = { Mythic = 75, Calamity = 25 },
		},
	},
	Pity = {
		{ Rank = "Epic", Spins = 20 },
		{ Rank = "Legendary", Spins = 90 },
	},
	DuplicateRefund = 0.35, -- a nitro you already own refunds this share of the canister price
	AnnounceFrom = "Legendary",
	CalamityPrice = 0,
}

-- Rare nitro drops from chase rewards (Server/NitroShop): escaping at Chance's star level
-- (or more) may drop one BoostColors entry with Drop = true that you don't own yet, picked
-- by Weights (rarer = less likely).
Config.NitroDrops = {
	Chance = { [4] = 0.03, [5] = 0.05, [6] = 0.07, [7] = 0.1 },
	Weights = { Common = 40, Uncommon = 30, Rare = 18, Epic = 9, Legendary = 3, Mythic = 0.8, Calamity = 0.2 },
}

-- Paint crates (same rules as the mystery box: Shared/BoxMath). Cash and separately keyed tiers.
Config.PaintCrates = {
	Ranks = Config.ItemRanks,
	Boxes = {
		{
			Id = "SprayCrate",
			Name = "Spray Crate",
			Price = 12000,
			Odds = { Common = 50, Uncommon = 28, Rare = 14, Epic = 5.5, Legendary = 2, Mythic = 0.45, Calamity = 0.05 },
		},
		{
			Id = "NeonCrate",
			Name = "Neon Crate",
			Price = 60000,
			-- 2026-11-17 balance: Mythic 2.2 -> 2.5, Calamity 0.3 -> 0.5 (Uncommon 40 -> 39.5), so
			-- each dearer crate is the cheaper road to a Mythic+ paint (was a tie with the Spray).
			Odds = { Common = 0, Uncommon = 39.5, Rare = 34, Epic = 17, Legendary = 6.5, Mythic = 2.5, Calamity = 0.5 },
		},
		{
			Id = "VoidCrate",
			Name = "Void Crate",
			-- 2026-11-17 balance: was $350k with Rare 40 / Mythic 7, i.e. $3.9M per Mythic+, the
			-- WORST crate for top paints. Now $250k and ~$1.9M per Mythic+, ~$8M per Calamity.
			Price = 250000,
			Odds = { Common = 0, Uncommon = 0, Rare = 35, Epic = 35, Legendary = 17, Mythic = 10, Calamity = 3 },
		},
		{
			-- The chase crate: very expensive, drops only its own exclusive paints
			-- (Config.Paints entries with Crate = "VaultCrate").
			Id = "VaultCrate",
			Name = "Royal Vault",
			Price = 1500000,
			-- 2026-11-17 balance: Rare 42 -> 40, Mythic 6.5 -> 7.5, Calamity 1.5 -> 2.5. One open
			-- is still ~16 h for a good player; the Calamity vault paint went from ~67 opens
			-- ($100M, out of reach) to ~40 ($60M): the very long chase, not an impossible one.
			Odds = { Common = 0, Uncommon = 0, Rare = 40, Epic = 32, Legendary = 18, Mythic = 7.5, Calamity = 2.5 },
		},
		-- Price zero denotes a paid key, never a free roll.
		{ Id = "PrismCrate", Name = "Prism Crate", Price = 2250000, Odds = { Epic = 35, Legendary = 38, Mythic = 21, Calamity = 6 } },
		{ Id = "CrownCrate", Name = "Crown Crate", Price = 0, Odds = { Legendary = 72, Mythic = 23, Calamity = 5 } },
		{ Id = "ZenithCrate", Name = "Zenith Crate", Price = 0, Odds = { Legendary = 38, Mythic = 44, Calamity = 18 } },
	},
	Pity = {
		{ Rank = "Epic", Spins = 25 },
		{ Rank = "Legendary", Spins = 120 },
	},
	DuplicateRefund = 0.35, -- a paint you already own refunds this share of the crate price
	AnnounceFrom = "Legendary",
	CalamityPrice = 0,
}

-- Calamity cars (Server/Abilities + Client/Abilities): each has one signature ability on
-- the ABILITY key (F / gamepad Y / touch button). Nafis's CarConfig marks the car with
-- attribute Perk = one of these ids when it spawns.
Config.Abilities = {
	Teleport = { Name = "RIFT JUMP", Cooldown = 6, Distance = 150 },
	Flight = { Name = "SKY DRIVE", Cooldown = 10, Duration = 5, Lift = 1.25 },
	Terrorizer = { Name = "TERRORIZE", Cooldown = 0, Passive = true, MinMph = 15 },
	Laser = { Name = "LASER", Cooldown = 1.1, Range = 450 },
	Phase = { Name = "PHASE", Cooldown = 9, Duration = 4 },
}

-- Uniforms for the police / SWAT / army people (Server/NpcRigs: normal Roblox R15
-- characters). Shirt / Pants = body colours { r, g, b }; Gear = cap / helmet / vest colour.
-- Optional catalog ids (Shirt / Pants clothing, a hat accessory): 0 = colours only.
Config.NpcOutfits = {
	County = { Shirt = { 32, 48, 96 }, Pants = { 22, 28, 52 }, Gear = { 18, 24, 48 }, Badge = true },
	Sheriff = { Shirt = { 176, 146, 98 }, Pants = { 74, 58, 40 }, Gear = { 92, 70, 44 }, Badge = true },
	State = { Shirt = { 128, 134, 146 }, Pants = { 34, 40, 52 }, Gear = { 30, 34, 44 }, Badge = true },
	Swat = { Shirt = { 30, 30, 34 }, Pants = { 26, 26, 30 }, Gear = { 16, 16, 18 }, Helmet = true, Vest = true },
	Army = { Shirt = { 88, 98, 62 }, Pants = { 72, 80, 52 }, Gear = { 62, 70, 44 }, Helmet = true, Vest = true },
}
for _, outfit in Config.NpcOutfits do
	outfit.ShirtId = outfit.ShirtId or 0
	outfit.PantsId = outfit.PantsId or 0
	outfit.HatId = outfit.HatId or 0
end

-- Weapons in players' hands (Server/Combat; Abdur 2026-12-31: "the higher the stars the harder they are").
Config.Combat = {
	MinLevel = 5, -- players below this level can't be hurt by other players' weapons, nor hurt them
	-- Turret bullets a target takes at 1, 2, 3 ... wanted stars.
	Hits = {
		Traffic = { 5 },
		Officer = { 1, 1, 1, 2, 2, 3, 4 },
		Police = { 10, 10, 13, 16, 19, 22, 25 },
		Swat = { 35, 35, 38, 40, 42, 45, 55 }, -- SWAT vans and army trucks
		Tank = { 80, 80, 80, 80, 80, 80, 90 }, -- 21 to 22 s with two overheats
		Ufo = { 75, 75, 75, 75, 75, 75, 80 }, -- 16 to 21 s; it leaves after about 23 s
		PlayerCar = { 35 }, -- before its armour
		Helicopter = { 30, 30, 30, 34, 38, 42, 45 }, -- 5 to 8 s of fire
		Player = { 5 }, -- on foot
	},
	-- The roof turret (Nafis's Server/Turret + Client/Turret; heat rules in Shared/CombatMath).
	Turret = {
		Interval = 0.16,
		FillSeconds = 6,
		CoolDelay = 0.5,
		CoolSeconds = 3.5,
		LockSeconds = 4,
		Range = 450,
		Spread = 0.03, -- radians (about 3 studs at 100)
		SightSpread = 0.012, -- the gunner looking through the sight
	},
	-- Powers, in turret bullets. HAVOC's weapons have their damage in ExoticConfig (100 = 35 bullets).
	PrismLaser = 25,
	Phase = { Power = 18, Radius = 9 }, -- NULL, on what it passes through
	Shockwave = { Power = 14, Radius = 28 }, -- AETHER landing
	Pulse = { Power = 14, Radius = 30 }, -- CHRONOS arriving
}

-- UFO pursuit. Roll once after both clocks qualify, only on the open highway.
Config.Aliens = {
	ChaseTime = 150, -- seconds since the first wanted star
	Delay = 30, -- uninterrupted seconds at maximum stars
	Chance = 0.25, -- one chance per chase, never per tick
	MinSpeed = 75, -- studs/s at arrival
	Duration = 25, -- evasion window, no repeat visit during this chase
	CoverTime = 1.35, -- cover cancels a shot immediately, a tunnel breaks pursuit
	HoverHeight = 55,
	BlinkEvery = { 4, 7 },
	BeamDelay = 5.5,
	BeamEvery = 8, -- recovery plus two staggered laser shots
	TrackTime = 1,
	BeamTime = 1.85, -- fixed aim, full control until impact
	BeamSpeedKeep = 0.82, -- applied once on first capture
	Lift = 1.08,
	AbductRadius = 10.5,
	AbductTime = 1.4,
	LaserVolley = 2,
	LaserGap = 1.9,
	LaserTelegraph = 1.35,
	LaserRadius = 9,
	LaserDamage = 0.25,
}

Config.Police = {
	-- Heat needed for each star (index = stars). Stars never drop during a chase.
	-- Option B (decision from Nafis, 2026-11-10): roughly doubles the time from 2 to 5 stars.
	StarHeat = { 100, 350, 800, 1400, 2200, 3300, 4800 }, -- 6 = SWAT, 7 = ARMY
	MaxStars = 7,
	-- Stars 6-7 stay hidden and locked until the player has held 5 stars this long (seconds).
	LateStarsAfter = 60,
	-- The star row shows only with a threat on the player: police within this many studs (or a
	-- helicopter, tank or UFO), and for a moment after the last one is gone.
	StarsShowWithin = 700,
	StarsShowHold = 3,

	-- Heat sources.
	HeatPerNearMissPoint = 0.2, -- a 100-point near miss = 20 heat
	HeatPerCrash = { TrafficCar = 40, PlayerCar = 30, PoliceCar = 80, Barrier = 15, Other = 10 },
	HeatPerPedestrian = 60, -- two walkers hit is a star
	SpeedingMph = 130, -- above this speed, heat builds every second
	HeatPerSecondSpeeding = 6,
	HeatCoolPerSecond = 3, -- while NOT wanted, heat drains this fast (stars never drop)
	HeatCoolDelay = 4, -- seconds after the last heat gain before cooling starts
	HeatSendInterval = 0.5, -- seconds between heat-bar updates while not wanted

	-- Cruisers chasing the player at each star level (index = stars).
	-- (Abdur 2026-12-23: one more at most levels; it takes two to block a car in, four to box it.)
	CruisersPerStar = { 2, 3, 3, 4, 4, 5, 5 },
	-- Cruiser top speed as a fraction of the player's car top speed, or of the player's real
	-- speed when that's higher (nitro, tuning) (index = stars). Flat out you can still pull
	-- away at 1 star; from 2 stars cops match you, from 3 they're faster.
	CruiserSpeedFactor = { 0.97, 1.0, 1.05, 1.08, 1.1, 1.13, 1.16 },
	-- A cruiser that falls this far behind (studs) gets a burst to close back in.
	PursuitBoostFromStars = 2,
	PursuitBoostGap = 120,
	PursuitBoost = 1.12,
	-- From PursuitBoostFromStars, any cruiser more than CatchUpFloorGap studs behind can
	-- always reach CatchUpFloor x the player's speed, so every agency can close to bumper /
	-- PIT range (slow agencies used to sit ~120 studs back for ever).
	CatchUpFloor = 1.06,
	CatchUpFar = 1.3, -- ... and this much of it when they have fallen CatchUpFarGap studs behind
	CatchUpFarGap = 150,
	CatchUpFloorGap = 10,
	RamFromStars = 3, -- from this level, cruisers aim into the player instead of tailing
	RoadblockFromStars = 4,
	InterceptorFromStars = 5, -- adds one extra, faster car
	InterceptorSpeedFactor = 1.2,
	SuvFromStars = 4, -- from this level, tailing (even-slot) cruisers are heavier PoliceSUVs

	-- Cruiser driving.
	-- Collision box (studs). Plain numbers so this file stays pure for Lune tests.
	CarWidth = 8,
	CarHeight = 2.6,
	CarLength = 20,
	FollowDistance = 30, -- studs behind the player while tailing
	FollowSpacing = 22, -- extra studs between tailing cruisers
	RamLead = 4, -- ramming cruisers aim this far past the player's centre
	RamPredictTime = 0.35, -- seconds of the player's sideways motion ramming cruisers aim ahead of
	BoxInDistance = 21, -- studs behind a stopped player (inside BustDistance, even one lane over)
	BoxInReverseSpeed = 45, -- studs/s a cruiser ahead of a stopped player may drive back towards them
	CatchUpGain = 1.5, -- extra studs/s per stud of along-road error
	MaxCatchUp = 60, -- studs/s above the player's speed while catching up
	LateralGain = 2,
	MaxLateralSpeed = 28, -- studs/s sideways
	DodgeLookAhead = 45, -- studs ahead a cruiser checks for traffic to steer around
	DodgeBrakeGap = 12, -- studs behind blocking traffic where a cruiser matches its speed
	-- Car-like driving (Abdur 2026-11-25: "they spin in circles in place and crash into each
	-- other"). Police.driveCruisers decides where each cruiser wants to go; PoliceMath.steer
	-- then drives it there like a car every frame: limited acceleration and braking, a
	-- minimum turning circle (no turning on the spot), smoothed steering, slowing into
	-- sharp turns and backing up (not U-turning) when the goal is just behind.
	Steer = {
		Accel = 90, -- studs/s per second
		Brake = 150,
		Grip = 95, -- studs/s^2 of cornering: at speed it only turns in wide curves
		TurnRadius = 24, -- studs: the tightest circle at speed (yaw rate = speed / radius)
		MaxYawRate = 1.9, -- radians/s cap
		MinYawRate = 0.25, -- radians/s it may still turn while crawling
		SteerGain = 2.2, -- steering lock per radian of heading error (capped at full lock)
		SteerResponse = 6, -- 1/s: how fast the wheel follows (smooth, no snapping)
		ReverseMaxSpeed = 40, -- goals behind it and slower than this are reached in reverse
		CornerSlow = 0.35, -- speed fraction left when the goal is far round a corner
		SlipMax = 3, -- studs/s of sideways slide allowed on top (fine lane holding)
		KnockAngle = 1.0, -- radians: knocked further off its heading than this (a PIT, a
		-- crash), it drives on from where it points instead of fighting back
	},
	LookAheadTime = 0.45, -- pure pursuit: seconds of travel ahead it aims at ...
	LookAheadMin = 16, -- ... at least this many studs
	LookAheadMax = 70,
	-- Spacing: cruisers within SeparationRadius push apart (sideways and along the road), so
	-- they hold a loose formation instead of stacking into each other.
	SeparationRadius = 27,
	SeparationLateral = 7, -- studs of sideways target shift at full overlap
	SeparationSpeed = 35, -- studs/s of along-road speed change at full overlap
	FollowCheck = 70, -- studs ahead a cruiser looks for another cruiser in its path ...
	FollowGap = 5, -- ... keeps this many studs clear behind it ...
	FollowCloseRate = 2.5, -- ... closing at most this many studs/s per stud of clear road
	FollowCreep = 14, -- studs/s past it when it is pulling out to another lane
	-- Tail formation by rank: { studs along (negative = behind), lanes across }.
	Formation = {
		{ -30, 0 },
		{ -14, -1 },
		{ -14, 1 },
		{ -52, -0.5 },
		{ -52, 0.5 },
		{ -74, 0 },
	},
	-- Swarm (Abdur 2026-11-25: "when the player drifts out, spins, slows or hits a wall,
	-- nearby police immediately swarm and box the car in"). Any of these, from
	-- SwarmFromStars, sends every cruiser to a box slot (rear, both sides, front, then the
	-- rear corners) for SwarmTime seconds, nearest cruiser to each slot first.
	SwarmFromStars = 1,
	SwarmTime = 3,
	SwarmMph = 40, -- slower than this
	SwarmSpinRate = 2.6, -- radians/s of yaw (a spin-out)
	SwarmSlipAngle = 38, -- degrees between where the car points and where it's going (drift-out)
	SwarmSlipMinSpeed = 30, -- studs/s: no drift-out test below this
	SwarmSpeedDrop = 55, -- studs/s lost in one police tick (0.1 s): hit a wall
	SwarmSpeedBoost = 1.15, -- top speed factor while swarming
	SwarmSideGap = 1.2, -- studs between the player's side and a side-box cruiser
	-- Working together (Shared/PursuitTactics), on every road and at every star level.
	Tactics = {
		BoxEvery = { 10, 8, 7, 6, 5, 4, 4 }, -- index = stars: seconds of chasing between rolling boxes
		FormTime = 7, -- seconds they try to get round the player before giving up
		SqueezeTime = 6, -- seconds a rolling box closes in before it breaks up
		BoxBrake = 26, -- studs/s the front car loses per second while squeezing
		BoxMinSpeed = 18, -- ... down to this
		FormFrontGap = 16, -- studs of air between bumpers and doors while forming up ...
		FormSideGap = 4,
		FormRearGap = 8,
		TightFrontGap = 2.5, -- ... and once the box closes
		TightSideGap = 0.9,
		TightRearGap = 2,
		ReadyWithin = 9, -- this close to its slot counts as in place
		HoldClosing = 4, -- studs/s of closing speed per stud of gap when it is not an attack
		CopClosing = 2, -- the same between two police cars: room to brake
		BumpClosing = 34, -- studs/s a ram from behind lands with
		HitHold = 0.35, -- seconds it keeps its foot down once it has hit
		RamShove = 0.5, -- share of a hit's speed that goes into the player's car
		RamSlow = 0.1, -- share of the player's own speed a hit costs them
		RamSpin = { Bump = 0.6, Box = 0.4, Slam = 0.8, Pit = 1.7 }, -- radians/s it turns their car
		RamDamage = 0.02, -- of a fresh car's health, before armour
		BlockEvery = 0.4, -- seconds between knocks against the front car of a box
		PressClosing = 16, -- studs/s the sides and rear of a closed box shunt a moving player with ...
		PressEvery = 1, -- ... once a second
		SlamExtra = 8, -- studs/s a side slam lands with on top of the agency's PitPush
		Attackers = { 1, 2, 2, 3, 3, 4, 4 }, -- index = stars: cars attacking at once
		BumpFromStars = 1,
		SlamFromStars = 2,
		PitFromStars = 3,
		Reach = 170, -- off the highway: closer than this with a clear line they work as a team
		CutOffLead = 3.2, -- seconds of the player's travel ahead where a cruiser cuts them off
		CutOffRange = { 150, 480 }, -- studs
		CutOffMinMph = 35,
	},
	SpawnBehind = 180, -- studs behind the player where cruisers appear
	LoseDistance = 700, -- a cruiser this far from the player is removed
	StuckTime = 2.5, -- a cruiser that wants to drive but stands still this long is replaced
	StuckMinDistance = 60, -- ...unless it is this close to the player (boxing in, busting)
	RespawnDelay = 15, -- seconds before lost cruisers are replaced (longer than the 1-star EscapeTime)

	-- Escape: no cruiser within SightDistance for EscapeTime seconds.
	SightDistance = 300,
	-- In the city a cruiser also needs a clear line of sight: a building or wall (a part at
	-- least SightBlockSize studs in its biggest dimension) between it and the player hides
	-- the player. The night helicopter sees everything within HelicopterSightDistance.
	SightEyeHeight = 3.5, -- studs above each car's centre the sight ray runs between
	SightBlockSize = 14,
	HelicopterSightDistance = 450,
	-- How far the police detect a wanted player (Abdur 2026-12-24: a range that grows with the
	-- stars and while they tail you, drawn light red on the map): SightDistance x SightByStars,
	-- up to SightTailed times more after SightTailSeconds with a cop within SightTailWithin
	-- studs (it fades over SightTailFade seconds once you shake them), never over SightMax.
	-- Behind a building but still inside the range the escape timer runs at ZoneEscapeRate.
	SightByStars = { 0.85, 1, 1.17, 1.37, 1.57, 1.77, 1.97 },
	SightTailed = 1.25,
	SightTailWithin = 120,
	SightTailSeconds = 30,
	SightTailFade = 15,
	SightMax = 650, -- under LoseDistance, so an escape is always possible
	ZoneEscapeRate = 0.6,
	EscapeTime = 10, -- at 1 star
	EscapeTimePerStar = 2, -- extra seconds per star above 1 (5 stars: 18 s)
	-- Reckless driving makes escaping harder (Nafis 2026-11-24: "too easy to escape ... make
	-- it a little harder if players are being reckless"). While wanted, any heat gain (a
	-- near miss, a crash, speeding over SpeedingMph, hitting a walker) marks the player
	-- reckless for RecklessWindow seconds. While reckless: cruisers see RecklessSightFactor
	-- times further (witnesses phone it in) and the out-of-sight escape timer runs at
	-- RecklessEscapeRate. A crash or a walker hit while wanted also knocks
	-- RecklessSetback seconds off the escape timer. Hideouts and safe zones are unaffected.
	RecklessWindow = 5,
	RecklessSightFactor = 1.2,
	RecklessEscapeRate = 0.5,
	RecklessSetback = 3,
	FirstTrapDelay = 3, -- seconds after reaching 4 / 5 stars before the first roadblock / spikes
	-- Escape cash / XP / crates and the bust fine: Config.ChaseRewards (end of this file).
	-- Survival: staying wanted this long (seconds since the first star) pays a bonus into the
	-- combo, SurvivalPointsPerSecond x the milestone ("SURVIVED 1:00 +600"). The HUD shows the
	-- chase clock left of the stars.
	SurvivalMilestones = { 30, 60, 120, 180, 300, 420, 600 },
	SurvivalPointsPerSecond = 10,

	-- Bust (2027-01-01: a police car beside you is not enough): under ArrestMph for BustTime while an
	-- armed officer on foot has reached the car, or while it is fully trapped (blocked in front and
	-- behind, a cruiser within BustDistance). BustMph: how slow counts as stopped for the officers.
	BustMph = 10,
	ArrestMph = 5,
	ArrestReach = 5, -- studs from the car's side to the officer
	TrappedGap = 4, -- studs of room in front and behind: less than this on both ends is trapped
	BustDistance = 27, -- the same bumper gap as before with the 20-stud police cars (2026-12-20)
	BustTime = 5,
	BustRecoverRate = 2, -- bust timer drains this many times faster than it fills
	BustScene = 4.2, -- seconds the arrest camera holds on the car before the respawn
	TotalledDies = true, -- a hard wreck in a car already at 100% damage blows it up (Server/Lethal)
	BustLinger = 4.4, -- seconds the cruisers stay (stopped) after a bust before they despawn

	-- Roadblocks (from RoadblockFromStars).
	TrapWarnSeconds = 4, -- "ROADBLOCK AHEAD" / "SPIKES AHEAD" shows this long before one is put down
	TrapAheadSeconds = 3.5, -- and it goes down at least this many seconds of driving ahead
	RoadblockInterval = 18, -- seconds between roadblocks
	RoadblockAhead = 650, -- studs ahead of the player
	CityRoadblockAhead = 360, -- off the highway: studs ahead along the player's road (Server/PursuitGraph)
	RoadblockLifetime = 40,
	SawhorseLead = 10, -- studs in front of each roadblock car (towards the player)
	-- Roadblock dressing (Blender: TrafficCone, RoadFlare, PoliceOfficerStanding).
	RoadblockCones = 3, -- cones in a taper in front of each blocked lane
	ConeSpacing = 9, -- studs between them, starting just in front of the sawhorse
	RoadblockFlares = 2, -- burning flares per blocked lane
	FlareSpacing = 14,
	RoadblockOfficer = true, -- one officer standing behind each roadblock

	-- Spike strips (from SpikeFromStars). A hit calls Contract.BlowTyres (contract v4);
	-- the burst-tyre handling is Nafis's. No Crash.
	SpikeFromStars = 5,
	SpikeInterval = 12, -- seconds between strips
	SpikeAhead = 600, -- studs ahead of the player (far enough to see and steer around them)
	CitySpikeAhead = 300, -- off the highway: studs ahead along the player's road
	SpikeMaxLanes = 2, -- never more than this many lanes (and never all of them)
	SpikeLifetime = 25,
	-- Edge hugging (Abdur 2026-12-02: players stayed off the main road, on the shoulders and
	-- the grass, to dodge the traps). A wanted car whose centre stays within HugEdgeMargin of
	-- the lane edge (or past it: shoulder, verge, grass, off any road) for HugSeconds is
	-- flagged; a brief swerve isn't. Back on the lanes the score drains HugDecay times as fast
	-- and the flag clears at 0. While flagged, spikes and roadblocks go on the player's own
	-- line (raycast onto solid ground), sooner, and tanks and the UFO fire there.
	HugEdgeMargin = 3, -- studs inside the lane edge that already count as hugging
	HugSeconds = 3,
	HugDecay = 1.5,
	HugMinMph = 25, -- slower than this doesn't count (parked on the shoulder: the bust handles it)
	HugCityLaneReach = 14, -- off the highway: further than this from any road lane = off-road
	HugSpikeAhead = 280, -- studs ahead on the player's line
	HugRoadblockAhead = 340,
	HugTrapIntervalScale = 0.6, -- spike and roadblock intervals while flagged
	HugBlockSpacing = 22, -- studs between the two roadblock cars across the player's line
	HugTankFireScale = 0.6, -- tank fire interval while flagged
	-- Heavy police (more than 3 stars: "Tough" cruisers). Hard to wreck by ramming and only
	-- wreck from a close blast; a wreck often burns out instead of exploding.
	ToughFromStars = 4,
	ToughExplodeChance = 0.4, -- chance a wrecked tough cruiser explodes (else it just burns)
	-- Blown tyres (spike strips): repair them from the HUD prompt, below TyreRepairMaxMph.
	TyreRepairCost = 150000,
	TyreRepairMaxMph = 10,
	SpikeBustGrace = 3, -- seconds after a spike hit before a bust can complete (see "SPIKED!")
	LoopRescueTime = 4, -- seconds after a highway loop when lost cruisers are put back

	-- Spawning: keep this many studs clear of other cars (traffic trucks are 22 long).
	SpawnClearance = 6,

	-- Cabin interiors + officer drivers in skinned police cars (visual only). Turn off to
	-- save parts on weak devices.
	Interiors = true,

	-- Agencies (Nafis 2026-11-10): County = easy, Sheriff = normal, State = hard ("demons":
	-- fast, look far ahead, whiteline between cars). Each overrides the driving numbers
	-- above for its cars. HalfWidth is how wide the car thinks it is when picking gaps.
	-- Which agency answers depends on the star level (AgencyByStar: weights per agency).
	Agencies = {
		County = {
			Name = "County Police",
			Color = { 235, 235, 235 },
			SpeedFactor = 0.95, -- easy, but no longer hopeless
			MaxLateralSpeed = 16,
			LateralGain = 1.4,
			DodgeLookAhead = 35,
			CatchUpGain = 1.2,
			MaxCatchUp = 45,
			HalfWidth = 4.2,
			Whiteline = false,
			BumpInterval = 4,
			PitInterval = 6,
			PitPush = 14, -- studs/s sideways during a PIT push
			-- EASY: weaves in its lane, reacts late, no anticipation.
			Wobble = 3.5, -- studs of side-to-side weave
			WobbleRate = 0.9,
			Reaction = 0.9, -- seconds to follow a change of target
			Predict = 0, -- seconds of the player's sideways motion it aims ahead of
		},
		Sheriff = {
			Name = "Sheriff's Office",
			Color = { 92, 74, 46 },
			SpeedFactor = 1.0,
			MaxLateralSpeed = 28,
			LateralGain = 2,
			DodgeLookAhead = 50,
			CatchUpGain = 1.5,
			MaxCatchUp = 60,
			HalfWidth = 3.5,
			Whiteline = false,
			BumpInterval = 3,
			PitInterval = 4,
			PitPush = 20,
			-- NORMAL
			Wobble = 1.2,
			WobbleRate = 1.1,
			Reaction = 0.45,
			Predict = 0.2,
		},
		State = {
			Name = "State Police",
			Color = { 32, 44, 70 },
			SpeedFactor = 1.12,
			MaxLateralSpeed = 44,
			LateralGain = 3.2,
			DodgeLookAhead = 85,
			CatchUpGain = 2.2,
			MaxCatchUp = 85,
			HalfWidth = 2.9,
			Whiteline = true,
			BumpInterval = 2.2,
			PitInterval = 2.8,
			PitPush = 28,
			-- HARD: tight line, quick, aims where you're swerving to.
			Wobble = 0,
			Reaction = 0.12,
			Predict = 0.5,
		},
		-- 6 stars: heavy armoured vans that ram hard and box you in.
		Swat = {
			Name = "SWAT",
			Color = { 22, 26, 34 },
			Skin = "SwatVan", -- Blender model (Assets/Abdur/Vehicles); cruiser model until imported
			SpeedFactor = 1.04,
			MaxLateralSpeed = 40,
			LateralGain = 3.0,
			DodgeLookAhead = 80,
			CatchUpGain = 2.0,
			MaxCatchUp = 80,
			HalfWidth = 4.3,
			Whiteline = false,
			BumpInterval = 1.8,
			PitInterval = 2.2,
			PitPush = 36,
			Wobble = 0,
			Reaction = 0.2,
			Predict = 0.4,
		},
		-- 7 stars: military trucks (plus the tank ahead and a helicopter day or night).
		Army = {
			Name = "Army",
			Color = { 74, 84, 52 },
			Skin = "ArmyTruck",
			SpeedFactor = 1.1, -- always on you (Abdur's play test 2026-11-17)
			MaxLateralSpeed = 42,
			LateralGain = 3.0,
			DodgeLookAhead = 90,
			CatchUpGain = 3.2,
			MaxCatchUp = 140,
			HalfWidth = 3.6,
			Whiteline = false,
			BumpInterval = 1.5,
			PitInterval = 2,
			PitPush = 42,
			Wobble = 0.6,
			WobbleRate = 0.7,
			Reaction = 0.25,
			Predict = 0.35,
		},
	},
	-- index = stars: { County, Sheriff, State } weights
	AgencyByStar = {
		-- columns: County, Sheriff, State, Swat, Army
		{ 1, 0, 0, 0, 0 },
		{ 2, 1, 0, 0, 0 },
		{ 1, 2, 0, 0, 0 },
		-- 4-5 stars: SWAT rolls in to surround you (play-test 2026-11-16: "at 4 stars SWAT
		-- tries to surround"); 6: SWAT + army; 7: the army.
		{ 0, 1, 1, 2, 0 },
		{ 0, 0, 1, 3, 0 },
		{ 0, 0, 0, 2, 1 },
		{ 0, 0, 0, 1, 2 },
	},
	BumpFromStars = 2, -- rear-bumper taps that slow the player
	PitFromStars = 3, -- takedown attempts (push into the rear corner to spin the car)
	BumpTime = 3, -- seconds a bump attempt lasts before backing off
	PitTime = 3.5, -- seconds a PIT attempt lasts
	-- Police rarely speak (Abdur 2026-12-20): only a cruiser right next to you just after you
	-- crash, and even then only now and then.
	MegaphoneAfterCrash = 6, -- seconds after a crash a cruiser may speak
	MegaphoneRange = 40, -- studs: how close it must be
	MegaphoneChance = 0.3, -- chance per crash that it says something
	MegaphoneRetry = 15, -- seconds before the next chance when it stayed quiet
	MegaphoneInterval = { 90, 150 }, -- seconds of silence after a line
	DispatchRadio = false, -- dispatch call-outs (text + voice) during a chase
	-- Dispatch radio reacting to the chase (drift, big combo, smoking car, U-turn, hiding).
	DispatchCooldown = 6, -- seconds between these lines
	DispatchDriftPoints = 700, -- a drift scoring this much gets a call-out (about a 2 s drift)
	DispatchComboCount = 6, -- a cashed combo of this many near misses gets one
	DispatchSmokingDamage = 0.45, -- car Damage that makes the car smoke (Nafis CarDamage)
	DispatchLostVisualAfter = 3, -- seconds hidden in the city before "lost visual"
	DispatchRain = 0.5, -- Lighting "Rain" (Nafis weather) that gets a "roads are wet" call, once per chase
	-- Takedowns: a wrecked police car burns, then explodes; the chased player scores it
	-- (Config.Scoring.TakedownPoints) when they were within TakedownCreditDistance.
	TakedownCreditDistance = 90,
	-- Pileups: a cruiser that slams into traffic, a roadblock or another cruiser at a
	-- relative CruiserCrashMph+ wrecks (and wrecks what it hit): cops caught out by your
	-- driving count as takedowns. Not in their first CruiserCrashGrace seconds (spawning).
	CruiserCrashMph = 45,
	CruiserCrashGrace = 2.5,
	WreckFuse = { 1.2, 2.6 }, -- seconds the wreck burns before it explodes
	WreckBlastRadius = 26, -- studs: shoves the cars round it, wrecks the ones within about 14
	WreckBlastPower = 60000, -- Roblox BlastPressure (fallback) / power for Contract.Explode
	HelicopterFromStars = 3, -- at night only (searchlight sweeps when you're out of sight)
	HelicopterRespawn = 25, -- seconds until the next one comes after yours was shot down
	SearchlightSweep = 38, -- studs the beam sweeps around you while searching
	SearchlightWobble = 3, -- studs of wobble while it has you
	HelicopterMaxSpeed = 150, -- studs/s: a fast car on the open highway can outrun it
	HelicopterDayFromStars = 3, -- 3+ stars: a helicopter tracks you day and night (play-test 2026-11-16)

	-- Army tank (7 stars, Server/ArmyTank): parks in the outer lane ahead and shells the road
	-- where the player is heading. A red ring marks each landing spot ShellTelegraph seconds
	-- before the blast, so a lane change dodges it.
	TankFromStars = 6, -- tanks shell the road (and your cover) from 6 stars
	TankInterval = 14, -- seconds between tank arrivals
	TankMax = 2, -- tanks chasing one player at once (they stay until the chase ends)
	TankAhead = 340, -- studs ahead of the player where a tank rolls in (close enough to see it)
	TankRange = 280, -- fires while the player is this close and in its line of sight (was 480: shots
	-- came from tanks too far away to see, Abdur 2026-11-26)
	-- Tanks drive after the player (Server/ArmyTank drive()):
	TankFollow = 38, -- studs behind the player it aims for (far enough to keep shelling them)
	TankMaxSpeed = 235, -- studs/s cap (160 mph)
	TankAccel = 80, -- studs/s per second
	TankBrake = 110,
	TankTurnRate = 1.3, -- radians/s
	TankRegroupDistance = 900, -- further than this it gives up and comes back on a road behind you
	TankFirstShotDelay = 1.5,
	TankFireInterval = { 2.2, 3.4 },
	-- Shells are guided missiles (Abdur 2026-11-25): one flies from the barrel to a red circle
	-- that shrinks as it comes in; it leads the car (aims where it will be at impact
	-- plus ShellLeadExtra seconds more of its velocity).
	ShellTelegraph = 1.3, -- seconds of flight (the warning time)
	ShellLeadExtra = 0.15,
	ShellArcHeight = 40, -- studs the missile climbs above the straight line
	ShellRingStart = 2.2, -- the red target circle starts this many times the blast size and shrinks to 1
	ShellBlastRadius = 12,
	ShellBlastPower = 80000,
	ShellHitSpeedKeep = 0.45, -- a direct hit keeps this fraction of the speed (Contract.SlowCar)
	-- Car damage from weapons (Server/Lethal; 1 = totalled = the car blows up, driver dies;
	-- the car's armour reduces it). Never inside safe zones.
	ShellDirectDamage = 1.5, -- inside half the blast radius: dead unless heavily armoured
	ShellSplashDamage = 0.4,
	OfficerHitDamage = 0.065, -- per rifle bullet (about 15 hits on a fresh car)
	HelicopterHeight = 110,

	-- Officers on foot (Server/PoliceOfficers): when the police have you boxed in, an
	-- officer gets out of a parked cruiser and shoots at the car. From OfficersFromStars;
	-- below OfficersShootFromStars they only walk up to make the arrest.
	OfficersFromStars = 1,
	OfficersShootFromStars = 2,
	OfficersShootStoppedFromStars = 4, -- a stopped car is only shot at from here
	ArrestReachBlocked = 14, -- studs, when other cars leave them no way closer
	ArrestWalkTime = 12, -- seconds on foot before that longer reach counts anyway

	-- Escaping (play-test 2026-11-16: "hide in garages, tunnels, disguise yourself").
	HideMaxMph = 12, -- stopped or crawling ...
	CoverHeight = 70, -- ... with something solid this close overhead = hiding
	HideEscapeRate = 2.5, -- the escape timer runs this much faster while hiding
	-- Inside a drive-in hideout (Server/Hideouts: garages, warehouses, underpasses ...) you
	-- count as hiding at any speed, and the timer runs faster still while no cop sees you.
	HideoutEscapeRate = 4,
	-- Safe zones / garages (Nafis's SafeZones): no bust inside, cops wait at the edge, and the
	-- escape timer runs this much faster (out of sight / still seen).
	SafeZoneEscapeRate = 6,
	SafeZoneEscapeRateSeen = 3,
	DisguiseUnseen = 2, -- seconds out of sight before a repaint counts as a disguise
	DisguiseStars = 2, -- stars a disguise removes (0 left = escaped)
	DisguiseCooldown = 60,
	-- Survival pay: at SurvivalCashFromStars+ each survival milestone also pays cash
	-- (milestone seconds x stars x this) and the same in XP (Config.Progress).
	SurvivalCashFromStars = 4,
	-- 2026-11-17 balance: 3 -> 2. Holding 6-7 stars was over half of a good or expert
	-- player's cash (one action carrying the economy); now about a third. XP unchanged.
	SurvivalCashPerStarSecond = 2,
	-- Escaping at these star levels (or more) unlocks paints once (Server/PaintShop). Nitro
	-- escape unlocks come from Config.BoostColors Escape (Server/NitroShop); the Boost keys
	-- here mirror them for TradeConfig (Lune-tested that they agree).
	EscapeUnlocks = {
		[3] = { Boost = "Smolder" },
		[5] = { Boost = "Bloodline" },
		[6] = { Paint = "Galaxy" },
		[7] = { Paint = "Prismatic" },
	},
	OfficerMax = { 1, 2, 2, 3, 3, 4, 4 }, -- index = stars: officers out at once
	OfficerDeployDistance = 29, -- a cruiser this close (bumper to bumper) to a stopped player deploys one
	OfficerFirstShotDelay = 0.9, -- seconds: getting out and aiming
	OfficerShotInterval = { 0.55, 0.9 },
	OfficerRange = 160,
	OfficerHitChance = 0.7, -- rifles, standing still, point blank
	OfficerMinHitChance = 0.25,
	OfficerHitSpeedKeep = 0.94, -- each hit (Contract.SlowCar)
	OfficerTyreChance = 0.5, -- chance that an officer shoots your tyres out (rolled once each)
	OfficerTyreShot = { 4, 9 }, -- which of their shots does it (they fire about 15)
	OfficerTyreMaxMph = 60, -- never on a car faster than this: they wait for a slower moment
	-- Pistols (county, sheriff, state; SWAT and army carry rifles): most shots land.
	PistolHitChance = 0.7, -- standing still, point blank (falls with speed and range)
	PistolMinHitChance = 0.25,
	PistolMissSpread = 5, -- studs a miss goes wide (rifles: 6)
	PistolHitDamage = 0.06, -- a little under a rifle's: they hit more often
	OfficerGiveUpDistance = 220, -- gets back in when you are this far away
	OfficerRejoinMph = 20, -- or when you drive off faster than this ...
	OfficerRejoinDistance = 40, -- ... and are this far away: straight back behind the wheel
	OfficerMaxTime = 12, -- seconds out of the car at most
	OfficerCooldown = 4, -- seconds before that cruiser can deploy again

	-- Police on foot are living NPCs (Server/PoliceNpcs): roadblock and spike guards and
	-- officers out of their cars idle, turn to face you, aim, dive aside or run from a car
	-- speeding at them, and are knocked flying (ragdoll) when hit, by the car, the laser,
	-- the roof turret or any blast. All checks are on the server.
	NpcMax = 20, -- living police NPCs at once (more stand still as plain figures)
	NpcBodyMax = 16, -- ragdolls lying around at once (oldest go first)
	NpcBodyLifetime = 12, -- seconds a body stays at least; after that until nobody is near
	NpcBodyRange = 300, -- studs: a body with a player's car this close stays down on the road
	NpcRunOverMph = 12, -- a car at least this fast knocks an officer down (as with the walkers)
	NpcDodgeChance = 0.65, -- chance an officer gets out of the way of a car speeding at them
	NpcFleeChance = 0.35, -- of those, how many run instead of diving
	NpcReactTime = 1.1, -- seconds before impact they react
	NpcGuardRange = 130, -- roadblock / spike guards open fire inside this
	NpcGuardShotInterval = { 0.9, 1.6 },
	NpcGuardHitChance = 0.7, -- rifles, standing still, point blank (falls with speed and range)
	NpcGuardHitDamage = 0.028, -- a roadblock has several guns: more hits, less each
	NpcBlastKillRadius = 1.1, -- x the blast radius: officers inside are blown away
	HeatPerOfficer = 120, -- heat for knocking an officer down (a pedestrian is 60)
	HeatPerCopTakedown = 150, -- heat for wrecking a cop car: fighting the police raises stars fast
}

-- Chase economy (2026-11-24, Abdur: gaining money should be easier than losing it).
-- The maths is Shared/ChaseRewards (Lune spec: Dev/tests/ChaseRewards.spec.luau). Each list
-- is indexed by the star level the chase ended at (1..Police.MaxStars).
Config.ChaseRewards = {
	-- ESCAPED: cash on top of the banked run score, and XP. Grows faster than the stars, so
	-- a high-star escape is clearly worth more than a low one.
	EscapeCash = { 300, 600, 1000, 1600, 2500, 4000, 6500 },
	EscapeXp = { 60, 150, 300, 500, 800, 1200, 1800 },
	-- A free paint crate (Config.PaintCrates id) opens on some high-star escapes (Chance 0..1).
	-- None below 3 stars. Duplicates refund like a bought crate (PaintCrates.DuplicateRefund).
	-- Kept occasional: an expert escapes 7 stars ~3 times an hour (EconomySim), so 25% Neon
	-- is ~$45k/h of crates on ~$315k/h (a Void here would have doubled their paint income).
	EscapeCrates = {
		[3] = { Chance = 0.03, Crate = "SprayCrate" },
		[4] = { Chance = 0.08, Crate = "SprayCrate" },
		[5] = { Chance = 0.15, Crate = "SprayCrate" },
		[6] = { Chance = 0.2, Crate = "NeonCrate" },
		[7] = { Chance = 0.25, Crate = "NeonCrate" },
	},
	-- BUSTED: the cops take BustShareBase + BustSharePerStar x stars of the wallet, never
	-- more than BustMaxShare of it and never more than BustCap[stars]. Wallets under
	-- BustMinWallet are left alone (new players). The unbanked run score is lost as before.
	BustShareBase = 0.01,
	BustSharePerStar = 0.005,
	BustMaxShare = 0.05,
	BustCap = { 150, 300, 500, 800, 1200, 2000, 3000 },
	BustMinWallet = 1000,
	-- Normal driving income, cash per minute (EconomySim steady rate: casual ~$16k/h, good
	-- ~$79k/h), for the "minutes to earn a bust back" figures.
	CashPerMinute = { Casual = 270, Good = 1300 },
}

return Config
