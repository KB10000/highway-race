--!strict
-- Police / wanted system (server).
--
-- Heat comes from scoring near misses, crashes and speeding. Heat buys stars (1..5) and
-- stars never drop during a chase. Each star level sets how many cruisers chase, how
-- fast they are, whether they ram (3+), roadblocks (4+) and an interceptor (5).
--   Escaped: no unit sees the player for EscapeTime (in range; in the city also a clear line of sight) -> Scoring.Bank + star bonus.
--   Busted:  stopped for BustTime with an armed officer on foot at the car, or fully trapped
--            -> Scoring.LoseRun + Contract.ResetCar.
-- Police cars come from PoliceCarBuilder (Blender skin in CarSkin over an invisible
-- CarChassis box, or a CarSolid block fallback), are server-owned and plane-velocity
-- driven, and are tagged "PoliceCar", so Nafis's crash detection slows a rammed player.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CollectionService = game:GetService("CollectionService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local CarConfig = require(ReplicatedStorage:WaitForChild("Nafis"):WaitForChild("CarConfig"))
local PoliceCarBuilder = require(script.Parent.PoliceCarBuilder)
local PropBuilder = require(script.Parent.PropBuilder)
local NpcRigs = require(script.Parent.NpcRigs)
local PoliceNpcs = require(script.Parent.PoliceNpcs)
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Config = require(AbdurShared.Config)
local Names = require(AbdurShared.Names)
local ShoulderRules = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("ShoulderRules"))
local PoliceMath = require(AbdurShared.PoliceMath)
local PursuitTactics = require(AbdurShared.PursuitTactics)
local CarBoxes = require(AbdurShared.CarBoxes)
local ChaseRewards = require(AbdurShared.ChaseRewards)
local Road = require(AbdurShared.Road)
local Roads = require(ReplicatedStorage.Shared.Roads)
local Scoring = require(script.Parent.Scoring)

local Highway = Contract.Highway
local Units = Contract.Units
local PoliceConfig = Config.Police
local RewardConfig: ChaseRewards.Config = Config.ChaseRewards :: any

local remotes = AbdurShared:WaitForChild("Remotes")
local wantedRemote = remotes:WaitForChild(Names.Remotes.WantedState) :: RemoteEvent
local resultRemote = remotes:WaitForChild(Names.Remotes.ChaseResult) :: RemoteEvent
local eventRemote = remotes:WaitForChild(Names.Remotes.Event) :: RemoteEvent
local megaphoneRemote = remotes:WaitForChild(Names.Remotes.Megaphone) :: RemoteEvent
local random = Random.new()
local Helicopter = require(script.Parent.Helicopter)
local ArmyTank = require(script.Parent.ArmyTank)
local Lethal = require(script.Parent.Lethal)
local PoliceOfficers = require(script.Parent.PoliceOfficers)
local CityPursuit = require(script.Parent.CityPursuit)
local Hideouts = require(script.Parent.Hideouts)
local FadeOut = require(script.Parent.FadeOut)
local SafeZones = require(ReplicatedStorage:WaitForChild("Nafis"):WaitForChild("SafeZones"))

-- Nafis 2026-11-10 (override, logged in docs/conflicts.md): agencies with their own
-- driving skill, star-based tactics (tail -> rear-bumper taps -> PIT takedowns) and
-- megaphone lines. See Config.Police.Agencies.
type AgencyName = "County" | "Sheriff" | "State" | "Swat" | "Army"
local AGENCY_ORDER: { AgencyName } = { "County", "Sheriff", "State", "Swat", "Army" }

-- Per-agency copy of PoliceConfig with the agency's driving numbers swapped in, so the
-- PoliceMath helpers (forwardSpeed, lateralSpeed) drive each agency differently.
local agencyConfigs: { [string]: any } = {}
for _, name in AGENCY_ORDER do
	local agency = PoliceConfig.Agencies[name]
	local merged = table.clone(PoliceConfig)
	merged.MaxLateralSpeed = agency.MaxLateralSpeed
	merged.LateralGain = agency.LateralGain
	merged.CatchUpGain = agency.CatchUpGain
	merged.MaxCatchUp = agency.MaxCatchUp
	agencyConfigs[name] = merged
end

local MEGAPHONE_LINES = {
	Start = {
		"This is the police. Pull over and stop your vehicle!",
		"Driver, pull over to the right shoulder now!",
		"Stop the vehicle. Pull over immediately!",
	},
	Tail = {
		"Turn off the vehicle and put your hands out the window!",
		"Reduce your speed and pull over to the shoulder!",
		"You are not getting away. Pull over!",
		"Stop the car! This is your final warning!",
		"Pull over now, you're putting lives in danger!",
		"Driver, kill the engine and step out of the vehicle!",
	},
	Bump = {
		"Last warning! Stop the vehicle!",
		"Pull over or we will stop you!",
		"Ease off the gas and pull over, now!",
	},
	Pit = {
		"Unit moving in for a PIT, brace!",
		"We are taking the vehicle down!",
		"Hold on, you're going for a spin!",
	},
	SwatUp = {
		"SWAT is rolling, suspect heading {dir}! Box him in!",
		"Tactical units deployed, all cars clear the way for SWAT!",
	},
	ArmyUp = {
		"This is no longer a police matter. The army is taking over!",
		"Military units engaging, suspect fleeing {dir}! Armour is on the road ahead!",
	},
	StarUp = {
		"All units, suspect is fleeing {dir} on I-495!",
		"Requesting backup, suspect is not stopping!",
		"Suspect vehicle is weaving through traffic at high speed!",
	},
	Helicopter = {
		"Air unit overhead. We have eyes on you!",
		"Air one has the suspect in the light!",
	},
	-- Dispatch radio reacting to the chase (see `dispatch` below).
	Drift = {
		"Suspect is sliding the vehicle sideways through traffic!",
		"He's drifting the car, keep your distance!",
	},
	Combo = {
		"Suspect is threading through traffic, near collisions reported!",
		"Multiple near misses, all units use caution!",
	},
	Smoking = {
		"Suspect vehicle is damaged and smoking!",
		"Be advised, suspect vehicle is leaking smoke, it can't last long!",
	},
	UTurn = {
		"Suspect has crossed over and is now {dir}!",
		"He turned around! Suspect now heading {dir}!",
	},
	Rain = {
		"Be advised, roads are wet out there, watch your speed!",
		"Rain on the highway, all units take it easy in the bends!",
	},
	Officers = {
		"Suspect is boxed in! Officers out of the vehicle, take out the tyres!",
		"He keeps slipping out! Units on foot, aim for the tyres!",
	},
	Tank = {
		"Armour on the road ahead, outer lane! Suspect is in its sights!",
		"Tank in position. Firing on the suspect vehicle!",
	},
	LostVisual = {
		"We've lost visual on the suspect, check the side streets!",
		"No eyes on the suspect, units search the area!",
	},
}

local function pickLine(kind: string, direction: string?): string
	local lines = MEGAPHONE_LINES[kind] or MEGAPHONE_LINES.Tail
	local line = lines[random:NextInteger(1, #lines)]
	-- Dispatch names the carriageway the suspect is on (two-way highway).
	return (line:gsub("{dir}", direction or "northbound"))
end

local function megaphone(player: Player, speaker: Model?, kind: string, direction: string?)
	-- speaker = nil is the dispatch radio: off since 2026-12-20 (Config.Police.DispatchRadio).
	if player.Parent and (speaker or PoliceConfig.DispatchRadio) then
		megaphoneRemote:FireClient(player, speaker, pickLine(kind, direction), kind)
	end
end

-- Which agency answers a call at this star level (weighted pick).
local function pickAgency(stars: number, interceptor: boolean): AgencyName
	if interceptor then
		return "State"
	end
	local weights = PoliceConfig.AgencyByStar[math.clamp(stars, 1, PoliceConfig.MaxStars)]
	local total = 0
	for _, w in weights do
		total += w
	end
	local roll = random:NextNumber(0, total)
	for i, w in weights do
		roll -= w
		if roll <= 0 and w > 0 then
			return AGENCY_ORDER[i]
		end
	end
	return "County"
end

local TICK = 0.1
local FLAT = Vector3.new(1, 0, 1)
local STEER = PoliceConfig.Steer
local TACTICS = PoliceConfig.Tactics
local NO_CAR_GIVE_UP = 3 -- seconds without a car before a chase is dropped
local INTERCEPTOR_COLOR = Color3.fromRGB(8, 8, 10)
local ROADBLOCK_COLOR = Color3.fromRGB(235, 235, 235)
local CAR_SIZE = PoliceCarBuilder.Size
local SKINS = {
	Cruiser = "PoliceCruiser",
	Interceptor = "PoliceInterceptor",
	Suv = "PoliceSUV",
}

-- Travel frames (two-way highway): police work in the frame of the carriageway the
-- player is on, so the same chase logic runs northbound and southbound.
type Frame = { sign: number, centre: number, name: string }
local NORTH: Frame = { sign = 1, centre = 0, name = "northbound" }
local SOUTH: Frame = { sign = -1, centre = Highway.GetSouthboundOffset(), name = "southbound" }
local SOUTH_LOOP_ALONG = 400 -- southbound cars loop near the start (Nafis, mail 08:25)
local SAWHORSE_FALLBACK = { size = Vector3.new(6, 3, 0.4), color = Color3.fromRGB(255, 120, 20) }
local SPIKE_FALLBACK = { size = Vector3.new(12.6, 0.3, 1), color = Color3.fromRGB(30, 30, 34) }
local CONE_FALLBACK = { size = Vector3.new(1.2, 2.4, 1.2), color = Color3.fromRGB(255, 90, 10) }
local FLARE_FALLBACK = { size = Vector3.new(0.3, 0.3, 1.4), color = Color3.fromRGB(220, 30, 20) }
local FLARE_COLOR = Color3.fromRGB(255, 70, 30)
local SPIKE_LANE_MARGIN = 1 -- studs outside the lane that still count as running over it
local SPIKE_WARN_COLOR = Color3.fromRGB(255, 225, 40) -- spike strips' warning yellow
-- Car tags whose models must not overlap a newly spawned police car.
local OCCUPYING_TAGS = { Contract.Tags.TrafficCar, Contract.Tags.PlayerCar, Names.Tags.PoliceCar }

type Cruiser = {
	model: Model,
	body: BasePart,
	drive: LinearVelocity,
	slot: number, -- 1..n for regular cruisers, 0 for the interceptor
	interceptor: boolean,
	agency: AgencyName,
	align: AlignOrientation?,
	mode: string, -- "Tail" | "Bump" | "Slam" | "Pit"
	modeUntil: number, -- os.clock() when the current Bump/Pit attempt gives up
	nextAttempt: number, -- os.clock() of the next Bump/Pit attempt
	pitSide: number, -- -1 / 1: which side of the player's rear it attacks
	pushing: boolean, -- PIT / slam: lined up and now going in
	half: PursuitTactics.Size, -- half its width and length (the box that touches other cars)
	hitSpeed: number?, -- studs/s it may hit the player with right now (nil: roll up and stop)
	touchedAt: number?, -- os.clock() when the current attack made contact
	blockedAt: number?, -- os.clock() when the player last ran into it holding the front of a box
	blocking: boolean?, -- the front car of a box: may hold the player up
	lagLateral: number?, -- reaction-delayed target lateral (agency Reaction)
	bornAt: number, -- os.clock() when it spawned (no crash wrecks just after)
	officer: PoliceOfficers.Officer?, -- out of the car shooting (PoliceOfficers)
	officerCooldownUntil: number?,
	-- Car-like driving (PoliceMath.steer, every frame): the police tick sets `want` (the flat
	-- world velocity it would like); steerCruisers drives towards it like a car.
	steer: PoliceMath.SteerState,
	want: Vector3,
	hardStop: boolean, -- stop dead this frame (safe-zone edge, officer out), no braking distance
	stuckFor: number?,
	backedAt: number?, -- os.clock() when it last started to back out of a corner
	backSide: number?, -- seconds it has wanted to move but stood still (then it's replaced)
}

-- Defined further down, used by the cruiser loop (pileups).
local cruiserCrashed: (Player, Cruiser) -> boolean

-- Off the highway (city streets, farm lanes) traps sit on a line across the road: `point` on
-- the road, `direction` the player's way of travel there (Server/PursuitGraph).
type RoadLine = { point: Vector3, direction: Vector3, laterals: { number }? }

type Roadblock = {
	models: { Model },
	along: number,
	spawnedAt: number,
	line: RoadLine?,
}

type SpikeStrip = {
	models: { Model },
	along: number,
	lanes: { [number]: boolean },
	spawnedAt: number,
	hit: boolean,
	line: RoadLine?,
}

-- Missions (Config: Shared/Quests/QuestConfig.Ease): what makes the chase easier to shake.
export type Ease = {
	escape: number, -- the escape timer runs this many times faster out of sight
	arrive: number, -- ... but not before a cop has seen the player, or this many seconds in
	drain: number, -- seconds of progress lost per second in sight (normally all of it at once)
	sight: number, -- factor on how far cruisers see
	speed: number, -- factor on their top speed
	lose: number, -- studs behind at which a cruiser gives up
	cruisers: number, -- at most this many
	airStars: number, -- the helicopter acts as if you had at most this many stars
	maxStars: number, -- the stars can't climb past this
}

type Chase = {
	heat: number,
	stars: number,
	cruisers: { Cruiser },
	roadblocks: { Roadblock },
	spikes: { SpikeStrip },
	unseen: number, -- seconds with no cruiser in sight
	bust: number, -- seconds towards a bust
	respawnAt: number, -- os.clock() when missing cruisers may spawn
	lastRoadblock: number,
	lastSpike: number,
	soon: { [string]: number }, -- "Roadblock" / "Spikes": os.clock() since the player is being warned of one
	lastTank: number, -- os.clock() of the last army tank (7 stars)
	lastHeatGain: number, -- os.clock() of the last AddHeat
	recklessUntil: number, -- os.clock() until which a wanted player counts as reckless
	sight: number?, -- studs the police detect the player within now (PoliceMath.policeRange)
	tailed: number?, -- 0..1: how much that range has grown from a cop on the player's tail
	startedAt: number, -- os.clock() when the current chase reached 1 star
	survived: number, -- chase seconds at the last survival check (milestone bonuses)
	lastHeatSent: number, -- os.clock() of the last heat-bar update while not wanted
	sentHeat: number, -- heat the client last saw while not wanted
	lastAlong: number?, -- player's distance along the highway on the previous tick
	lastPosition: Vector3?, -- player's car position on the previous tick (city spike strips)
	lastWorldAlong: number?, -- world Highway along on the previous tick (loop detection)
	anchor: number?, -- the player's world along, kept continuous across the beltway seam (Road.Unwrap)
	selfShift: Vector3?, -- loop offset the police tick already applied (skip the signal)
	selfShiftAt: number,
	loopedAt: number, -- os.clock() of the last highway loop (lost cruisers are rescued just after)
	bustGraceUntil: number, -- no bust can complete before this (a spike hit gets its moment)
	calmUntil: number, -- after a bust no heat builds before this (the cruisers still on scene)
	noCarTime: number,
	nextMegaphone: number, -- os.clock() of the next random megaphone line
	frame: Frame, -- carriageway the player is on (police and traps work in its coordinates)
	stats: Names.ChaseStats, -- shown on the ESCAPED / BUSTED card
	lastDispatch: number, -- os.clock() of the last dispatch radio line
	saidSmoking: boolean, -- "suspect vehicle is smoking" already said this chase
	saidRain: boolean, -- "roads are wet" already said this chase
	saidLost: boolean, -- "lost visual" said for the current hiding stretch
	saidHidden: boolean?, -- the HIDING banner was shown this chase
	wasOff: boolean?, -- the player was off the beltway on the last tick
	switchedAt: number?, -- os.clock() when they last got on or off it
	saidSafe: boolean?, -- the SAFE ZONE banner was shown this chase
	disguiseReady: number?, -- os.clock() when a repaint can drop stars again
	swarmUntil: number, -- os.clock() until which every cruiser boxes the player in
	tactic: PursuitTactics.State, -- what the cruisers are doing as a team
	target: { player: Player, body: BasePart, half: PursuitTactics.Size }?, -- the player's car, for steerCruisers
	cutOff: Vector3?, -- a point on the road ahead where cruisers cut the player off
	cutOffAt: number,
	hugScore: number, -- seconds of edge hugging (PoliceMath.hugStep)
	shoulderClock: number, -- seconds on the left shoulder while not wanted (ShoulderRules)
	hugging: boolean, -- flagged as hugging the edges / off-road: traps and shots follow them there
	lastPlayerSpeed: number?, -- flat speed on the previous tick (wall-hit test)
	crashedAt: number, -- os.clock() of the player's last Contract.Crash
	-- Missions (Server/Quests/QuestServer):
	floor: number?, -- the chase can't end or fall under this many stars (a tracker)
	ring: { min: number, max: number, untilAt: number }?, -- new cruisers come from out of sight here
	spawnSince: number?, -- os.clock() when a missing city cruiser was first looked for
	ease: Ease?, -- a mission chase: easier to shake
	metCops: boolean?, -- seen by a cop since the ease was set
	fiveSince: number?, -- os.clock() since the player has 5+ stars (stars 6-7 open LateStarsAfter later)
	threatUntil: number?, -- the star row shows until then (sendWanted)
}

-- Dispatch radio line about the chase (kind = MEGAPHONE_LINES key), at most one per
-- DispatchCooldown seconds so the radio doesn't chatter. Returns whether it was said.
-- Blast at `position`: Nafis's Contract.Explode (contract v5: force, damage, effects, chain
-- reactions) when it's implemented, else a plain Roblox explosion with no joint breaking.
local function explodeAt(position: Vector3, radius: number, power: number, source: Player?)
	local explode = (Contract :: any).Explode
	if typeof(explode) == "function" then
		local ok = pcall(explode, position, radius, power, source)
		if ok then
			return
		end
	end
	local blast = Instance.new("Explosion")
	blast.Position = position
	blast.BlastRadius = radius
	blast.BlastPressure = power
	blast.DestroyJointRadiusPercent = 0
	blast.ExplosionType = Enum.ExplosionType.NoCraters
	blast.Parent = workspace
end

-- A wrecked police car burns for a moment, then explodes (the dramatic part of a takedown).
local function explodeWreck(model: Model, source: Player?)
	local primary = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	if not primary then
		return
	end
	local fire = Instance.new("Fire")
	fire.Size = 6
	fire.Heat = 12
	fire.Parent = primary
	local fuse = random:NextNumber(PoliceConfig.WreckFuse[1], PoliceConfig.WreckFuse[2])
	-- Heavy (tough) cruisers mostly just burn out instead of blowing up.
	-- Wrecked by somebody else's blast: CrashPhysics rolled whether the chain goes on.
	local explodes = model:GetAttribute("BlastChain")
	if explodes == nil then
		explodes = not model:GetAttribute("Tough") or random:NextNumber() < PoliceConfig.ToughExplodeChance
	end
	task.delay(fuse, function()
		if model.Parent and primary.Parent then
			if explodes then
				explodeAt(primary.Position, PoliceConfig.WreckBlastRadius, PoliceConfig.WreckBlastPower, source)
			else
				PoliceNpcs.BurnCar(model, false)
			end
			fire.Size = 12
			local smoke = Instance.new("Smoke")
			smoke.Color = Color3.fromRGB(40, 40, 40)
			smoke.Size = 8
			smoke.RiseVelocity = 6
			smoke.Parent = primary
		end
	end)
end

local function dispatch(player: Player, chase: Chase, kind: string): boolean
	local now = os.clock()
	if chase.stars == 0 or now - chase.lastDispatch < PoliceConfig.DispatchCooldown then
		return false
	end
	chase.lastDispatch = now
	megaphone(player, nil, kind, chase.frame.name)
	return true
end

local function newStats(): Names.ChaseStats
	return { topMph = 0, nearMisses = 0, copsWrecked = 0, spiked = false, worstDamage = 0 }
end

local Police = {}

-- Server-side signals for progression (Server/Progression).
local Signal = require(ReplicatedStorage.Shared.Signal)
Police.ChaseEnded = Signal.new() :: Signal.Signal<Player, string, number, number> -- (player, "Escaped" | "Busted", stars, seconds)
Police.StarsChanged = Signal.new() :: Signal.Signal<Player, number> -- (player, stars), when stars go up
Police.ChaseReset = Signal.new() :: Signal.Signal<Player> -- (player), the driver died / lost the car mid-chase
local HUGGING_ATTRIBUTE = "PoliceHugging" -- Player: flagged as hugging the edges / off-road
-- Set by Server/PaintShop (it requires Police, so Police can't require it): opens a free
-- paint crate for an escape drop (Config.ChaseRewards.EscapeCrates) and returns what was won.
Police.OpenEscapeCrate = nil :: ((Player, string) -> Names.ChaseCrate?)?

local chases: { [Player]: Chase } = {}
local started = false

local function getFolder(): Folder
	local root = workspace:FindFirstChild("Abdur")
	if not root then
		root = Instance.new("Folder")
		root.Name = "Abdur"
		root:SetAttribute("Owner", Names.Owner)
		root.Parent = workspace
	end
	local folder = root:FindFirstChild("Police")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Police"
		folder:SetAttribute("Owner", Names.Owner)
		folder.Parent = root
	end
	return folder :: Folder
end

local function getChase(player: Player): Chase
	local chase = chases[player]
	if not chase then
		chase = {
			heat = 0,
			stars = 0,
			cruisers = {},
			roadblocks = {},
			spikes = {},
			unseen = 0,
			bust = 0,
			respawnAt = 0,
			lastRoadblock = 0,
			lastSpike = 0,
			soon = {},
			lastTank = 0,
			lastHeatGain = 0,
			recklessUntil = 0,
			startedAt = 0,
			survived = 0,
			lastHeatSent = 0,
			sentHeat = 0,
			lastAlong = nil,
			lastWorldAlong = nil,
			selfShift = nil,
			selfShiftAt = 0,
			loopedAt = -math.huge,
			bustGraceUntil = 0,
			calmUntil = 0,
			noCarTime = 0,
			nextMegaphone = 0,
			frame = NORTH,
			stats = newStats(),
			lastDispatch = -math.huge,
			saidSmoking = false,
			saidRain = false,
			saidLost = false,
			swarmUntil = 0,
			tactic = PursuitTactics.new(os.clock()),
			target = nil,
			cutOff = nil,
			cutOffAt = 0,
			lastPlayerSpeed = nil,
			crashedAt = -math.huge,
			hugScore = 0,
			hugging = false,
			shoulderClock = 0,
		}
		chases[player] = chase
	end
	return chase
end

local function getPlayerBody(player: Player): (Model?, BasePart?)
	local car = Contract.GetPlayerCar(player)
	local body = car and car.PrimaryPart
	if car and body and car:IsDescendantOf(workspace) then
		return car, body
	end
	return nil, nil
end

local function playerMaxSpeed(car: Model): number
	local vehicle = CarConfig.GetVehicle(car:GetAttribute("VehicleId"))
	return Units.MphToStudsPerSecond(CarConfig.GameTopMph(vehicle.MaxSpeedMph))
end

local function playerMph(car: Model): number
	local speed = car:GetAttribute(Contract.Attributes.Speed)
	return Units.StudsPerSecondToMph(if typeof(speed) == "number" then speed else 0)
end

local AGENCY_RANK = { County = 1, Sheriff = 2, State = 3, Swat = 4, Army = 5 }

-- Display name of the most senior agency among the chasing cruisers, or nil.
local function leadAgency(chase: Chase): string?
	local best, bestRank = nil, 0
	for _, cruiser in chase.cruisers do
		local rank = AGENCY_RANK[cruiser.agency] or 0
		if rank > bestRank then
			best, bestRank = cruiser.agency, rank
		end
	end
	return if best then PoliceConfig.Agencies[best].Name else nil
end

-- Stars 6-7 open once 5 stars were held for a while (Abdur 2026-12-22).
local function lateStarsOpen(chase: Chase): boolean
	local since = chase.fiveSince
	return chase.stars > 5 or since ~= nil and os.clock() - since >= PoliceConfig.LateStarsAfter
end

local function sendWanted(player: Player, chase: Chase)
	local lateStars = lateStarsOpen(chase)
	-- Player attribute AbdurWanted (stars) for other systems: Nafis's menu keeps you from
	-- leaving to the main menu while you're wanted.
	if player:GetAttribute("AbdurWanted") ~= chase.stars then
		player:SetAttribute("AbdurWanted", chase.stars)
	end
	local payload: Names.WantedState = {
		stars = chase.stars,
		nextStarProgress = if chase.stars == 5 and not lateStars
			then 1 -- full: the next star isn't open yet
			else PoliceMath.progressToNextStar(PoliceConfig, chase.heat),
		escapeProgress = math.clamp(chase.unseen / PoliceMath.escapeTime(PoliceConfig, chase.stars), 0, 1),
		bustProgress = math.clamp(chase.bust / PoliceConfig.BustTime, 0, 1),
		agency = leadAgency(chase),
		seconds = if chase.stars > 0 then os.clock() - chase.startedAt else nil,
		threat = chase.stars > 0 and os.clock() < (chase.threatUntil or 0),
		lateStars = lateStars,
	}
	wantedRemote:FireClient(player, payload)
end

-- Can any police unit see the player? On the highway: a cruiser within SightDistance. In
-- the city the cruiser also needs a clear line: a building or wall in between hides the
-- player, so breaking line of sight round corners is how you lose them off the highway.
local sightParams = RaycastParams.new()
sightParams.FilterType = Enum.RaycastFilterType.Exclude
sightParams.RespectCanCollide = true

-- Whether something solid is overhead (a roof, a tunnel, a bridge deck): hiding spots.
local coverParams = RaycastParams.new()
coverParams.FilterType = Enum.RaycastFilterType.Exclude
coverParams.RespectCanCollide = true
local function isUnderCover(car: Model, body: BasePart): boolean
	coverParams.FilterDescendantsInstances = { car }
	local hit = workspace:Raycast(
		body.Position + Vector3.new(0, 4, 0),
		Vector3.new(0, PoliceConfig.CoverHeight, 0),
		coverParams
	)
	return hit ~= nil and hit.Instance.Transparency < 0.9
end

local function policeCanSee(
	player: Player,
	chase: Chase,
	car: Model,
	playerBody: BasePart,
	offHighway: boolean
): (boolean, boolean) -- (seen, hidden but still inside a cruiser's range)
	local playerPosition = playerBody.Position
	if Helicopter.Sees(player, playerPosition, chase.sight or PoliceConfig.HelicopterSightDistance) then
		return true, true
	end
	local sight = chase.sight or PoliceConfig.SightDistance
	local inRange = {}
	for _, cruiser in chase.cruisers do
		if cruiser.model.Parent and (cruiser.body.Position - playerPosition).Magnitude <= sight then
			table.insert(inRange, cruiser)
		end
	end
	if #inRange == 0 then
		return false, false
	end
	if not offHighway then
		return true, true
	end
	-- Ignore every car (they don't hide you), characters and our own props.
	local ignore: { Instance } = { car }
	for _, tag in OCCUPYING_TAGS do
		for _, other in CollectionService:GetTagged(tag) do
			table.insert(ignore, other)
		end
	end
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(ignore, other.Character)
		end
	end
	-- Our props, roads and police kit don't hide you; district buildings and hideouts do
	-- (they used to be ignored with the rest of workspace.Abdur, so only Nafis's city hid you).
	local abdurWorld = workspace:FindFirstChild("Abdur")
	if abdurWorld then
		for _, child in abdurWorld:GetChildren() do
			if child.Name ~= "Districts" then
				table.insert(ignore, child)
			end
		end
	end
	sightParams.FilterDescendantsInstances = ignore
	local lift = Vector3.new(0, PoliceConfig.SightEyeHeight, 0)
	local target = playerPosition + lift
	for _, cruiser in inRange do
		local eye = cruiser.body.Position + lift
		local hit = workspace:Raycast(eye, target - eye, sightParams)
		if not hit then
			return true, true
		end
		local size = hit.Instance.Size
		if math.max(size.X, size.Y, size.Z) < PoliceConfig.SightBlockSize then
			return true, true -- a pole, tree or sign doesn't hide a car
		end
	end
	return false, true
end

-- The range grows with the stars and while a cop sits on the player's tail; reckless drivers
-- get reported from further away. The map (Nafis/Client/MapGui) draws it light red round every
-- unit marked "Hunting" this player, from player attribute "AbdurPoliceRange" (studs).
local function updateRange(player: Player, chase: Chase, nearest: number, now: number)
	chase.tailed =
		PoliceMath.tailStep(PoliceConfig, chase.tailed or 0, nearest <= PoliceConfig.SightTailWithin, TICK)
	local range = PoliceMath.policeRange(PoliceConfig, chase.stars, chase.tailed :: number, now < chase.recklessUntil)
	if chase.ease then
		range *= chase.ease.sight
	end
	chase.sight = range
	local shown = math.round(range / 5) * 5
	if player:GetAttribute("AbdurPoliceRange") ~= shown then
		player:SetAttribute("AbdurPoliceRange", shown)
	end
	for _, cruiser in chase.cruisers do
		if cruiser.model:GetAttribute("Hunting") ~= player.UserId then
			cruiser.model:SetAttribute("Hunting", player.UserId)
		end
	end
end

local function clampLateral(lateral: number): number
	local limit = Highway.GetRoadWidth() / 2 - CAR_SIZE.X / 2 - 1
	return math.clamp(lateral, -limit, limit)
end

local LANE_CENTRES: { number } = {}
for lane = 1, Highway.LaneCount do
	LANE_CENTRES[lane] = (lane - 0.5) * Highway.LaneWidth - Highway.GetRoadWidth() / 2
end
-- Lane centres plus the lines between lanes: where a whitelining car can squeeze.
local LANE_CENTRES_AND_LINES: { number } = table.clone(LANE_CENTRES)
for lane = 1, Highway.LaneCount - 1 do
	table.insert(LANE_CENTRES_AND_LINES, lane * Highway.LaneWidth - Highway.GetRoadWidth() / 2)
end

-- Travel frame helpers (see NORTH / SOUTH near the top). Frame "along" grows the way that
-- traffic drives; frame "lateral" is positive to the driver's right, and LANE_CENTRES are
-- frame laterals on both carriageways (lane 1 next to the median).

-- Positions go through Shared/Road, which is today's straight road or Nafis's beltway loop.
-- On the loop "along" wraps at LoopLength, so world alongs are unwrapped around the player
-- being updated (`anchorAlong`, kept continuous per chase): differences and stored alongs
-- (roadblocks, spikes) stay valid across the seam. On the straight road it changes nothing.
local anchorAlong: number? = nil

local function worldAlongOf(position: Vector3): number
	local raw = Road.Along(position)
	return if anchorAlong then Road.Unwrap(raw, anchorAlong) else raw
end

-- The carriageway closest to `position` (the median sits halfway between the centres).
local function frameFor(position: Vector3): Frame
	return if Road.Lateral(position) < SOUTH.centre / 2 then SOUTH else NORTH
end

local function frameAlong(frame: Frame, position: Vector3): number
	return frame.sign * worldAlongOf(position)
end

local function frameLateral(frame: Frame, position: Vector3): number
	return frame.sign * (Road.Lateral(position) - frame.centre)
end

-- Direction of travel / driver's right on this carriageway at frame "along" (the loop
-- curves, so these depend on where you are).
local function frameDirection(frame: Frame, along: number): Vector3
	return Road.DirectionAt(frame.sign * along) * frame.sign
end

local function frameRight(frame: Frame, along: number): Vector3
	return Road.RightAt(frame.sign * along) * frame.sign
end

-- World point on the road surface at frame coordinates (follows the viaduct height).
local function framePoint(frame: Frame, along: number, lateral: number): Vector3
	local worldAlong, worldLateral = PoliceMath.fromFrame(frame.sign, frame.centre, along, lateral)
	return Road.Point(worldAlong, worldLateral)
end

local function frameLaneCenter(frame: Frame, lane: number, along: number): Vector3
	return framePoint(frame, along, LANE_CENTRES[lane])
end

-- Whether a frame "along" is a safe place to put things (not past either loop point).
local function onHighwayStretch(frame: Frame, along: number): boolean
	if Road.IsLoop() then
		return true -- the beltway has no ends
	end
	local worldAlong = frame.sign * along
	return worldAlong > SOUTH_LOOP_ALONG and worldAlong < Highway.WrapAt - 100
end

-- Traffic as obstacles for police steering, in one frame's coordinates, rebuilt at most
-- once per tick per frame. Only cars on that carriageway count (oncoming traffic on the
-- other side of the median is no obstacle).
local obstacleCache: { [Frame]: { PoliceMath.Obstacle } } = {}
local obstacleCacheAt: { [Frame]: number } = {}
-- Alongs are unwrapped around the chase's anchor, which grows a LoopLength per lap, so a
-- cache built for one player is only reused for chases near the same anchor.
local obstacleCacheAnchor: { [Frame]: number } = {}
local CARRIAGEWAY_HALF = Highway.GetRoadWidth() / 2 + Highway.ShoulderWidth
local TRAFFIC_SIGNAL = "Signal" -- Nafis's traffic lane-change indicator (mail 2026-11-10 21:02)
local RAIN_ATTRIBUTE = "Rain" -- Lighting, 0..1 (Nafis weather, mail 2026-11-10 21:15)

local function getTrafficObstacles(frame: Frame, now: number): { PoliceMath.Obstacle }
	local cachedAnchor = obstacleCacheAnchor[frame]
	if
		obstacleCacheAt[frame] == now
		and (anchorAlong == nil) == (cachedAnchor == nil)
		and (
			anchorAlong == nil
			or math.abs((anchorAlong :: number) - (cachedAnchor :: number)) < Highway.LoopLength / 4
		)
	then
		return obstacleCache[frame]
	end
	obstacleCacheAt[frame] = now
	obstacleCacheAnchor[frame] = anchorAlong :: any
	local obstacles: { PoliceMath.Obstacle } = {}
	for _, traffic in CollectionService:GetTagged(Contract.Tags.TrafficCar) do
		if not traffic:IsA("Model") or not traffic:IsDescendantOf(workspace) then
			continue
		end
		local box, size = traffic:GetBoundingBox()
		local lateral = frameLateral(frame, box.Position)
		if math.abs(lateral) > CARRIAGEWAY_HALF then
			continue
		end
		local speed = traffic:GetAttribute(Contract.Attributes.Speed)
		local halfWidth = math.min(size.X, size.Z) / 2
		-- A car signalling a lane change (Nafis's 'Signal': -1 driver's left, 1 right) also
		-- claims half of the lane it's moving into, so cruisers don't dive into that gap.
		-- Traffic drives with the frame on its own carriageway, so driver's right = +lateral.
		local signal = traffic:GetAttribute(TRAFFIC_SIGNAL)
		if signal == -1 or signal == 1 then
			local reach = Highway.LaneWidth / 2
			lateral += signal * reach / 2
			halfWidth += reach / 2
		end
		table.insert(obstacles, {
			along = frameAlong(frame, box.Position),
			lateral = lateral,
			halfLength = math.max(size.X, size.Z) / 2,
			halfWidth = halfWidth,
			speed = if typeof(speed) == "number" then speed else 0,
		})
		if traffic:GetAttribute(Contract.Attributes.Wrecked) then
			-- A wreck stands still, across the road as often as not.
			local obstacle = obstacles[#obstacles]
			local way = frameDirection(frame, obstacle.along)
			local root = traffic.PrimaryPart
			local across = math.abs((box.LookVector * FLAT):Cross(way).Y)
			obstacle.speed = if root then math.max(root.AssemblyLinearVelocity:Dot(way), 0) else 0
			obstacle.halfWidth = math.max(size.X, size.Z) / 2 * across + math.min(size.X, size.Z) / 2 * (1 - across * 0.5)
		end
	end
	obstacleCache[frame] = obstacles
	return obstacles
end

-- Whether a police car of `halfLength` studs (half its length along the road) placed at
-- `position` would overlap any car already on the road (traffic trucks are 22 long).
local function isClear(position: Vector3, halfLength: number): boolean
	local along, lateral = Road.Locate(position)
	for _, tag in OCCUPYING_TAGS do
		for _, other in CollectionService:GetTagged(tag) do
			if not other:IsA("Model") or not other:IsDescendantOf(workspace) then
				continue
			end
			local box, size = other:GetBoundingBox()
			local reach = math.max(size.X, size.Z) / 2
			local halfWidth = math.min(size.X, size.Z) / 2
			local otherAlong, otherLateral = Road.Locate(box.Position)
			local alongGap = math.abs(Road.Delta(along, otherAlong))
			local lateralGap = math.abs(otherLateral - lateral)
			if
				alongGap < reach + halfLength + PoliceConfig.SpawnClearance
				and lateralGap < halfWidth + CAR_SIZE.X / 2 + 1
			then
				return false
			end
		end
	end
	return true
end

-- A clear lane-centre spot near `along`, trying lanes in random order and small shifts
-- along the road. Nil if every candidate is blocked (the caller retries next tick).
local function findSpawnSpot(frame: Frame, along: number): Vector3?
	local lanes = {}
	for lane = 1, Highway.LaneCount do
		table.insert(lanes, random:NextInteger(1, #lanes + 1), lane)
	end
	for _, shift in { 0, -40, 40, -80 } do
		for _, lane in lanes do
			local position = frameLaneCenter(frame, lane, along + shift)
			if isClear(position, CAR_SIZE.Z / 2) then
				return position
			end
		end
	end
	return nil
end

local SPAWN_HIDDEN_FOR = 6 -- seconds
local function spawnCruiser(chase: Chase, playerBody: BasePart, slot: number, interceptor: boolean)
	local frame = chase.frame
	local playerAlong = frameAlong(frame, playerBody.Position)
	local along = playerAlong - PoliceConfig.SpawnBehind
	if not onHighwayStretch(frame, along) then
		along = playerAlong + PoliceConfig.SpawnBehind -- near a loop point: come from ahead
	end
	local position = findSpawnSpot(frame, along)
	local facing = frameDirection(frame, along)
	-- Nafis 2026-11-10: player in the city -> spawn on a nearby street instead.
	if CityPursuit.PlayerOffHighway(playerBody) then
		local ring = chase.ring
		local cityPosition, cityFacing
		if ring and os.clock() < ring.untilAt then
			cityPosition, cityFacing = CityPursuit.HiddenSpawn(playerBody, ring.min, ring.max)
		else
			-- Out of the player's sight; only after a few seconds without such a place, anywhere.
			local since = chase.spawnSince or os.clock()
			chase.spawnSince = since
			cityPosition, cityFacing = CityPursuit.SpawnPoint(playerBody, os.clock() - since < SPAWN_HIDDEN_FOR)
		end
		position = cityPosition
		facing = cityFacing or facing
		-- Never on top of another car: the next try finds another spot.
		for _, box in if position then CarBoxes.List() else {} do
			if (box.position - position :: Vector3).Magnitude < 26 then
				return
			end
		end
	end
	if not position then
		return
	end
	chase.spawnSince = nil
	-- Face the chosen direction, kept flat (city spawn points can sit on a slope).
	local forward = Vector3.new(facing.X, 0, facing.Z).Unit

	local suv = not interceptor and chase.stars >= PoliceConfig.SuvFromStars and slot % 2 == 0
	local agency = pickAgency(chase.stars, interceptor)
	-- SWAT / Army bring their own vehicle (Agencies[x].Skin); others: cruiser, SUV, interceptor.
	local agencySkin = PoliceConfig.Agencies[agency].Skin
	local skin = if interceptor
		then SKINS.Interceptor
		elseif agencySkin then agencySkin
		elseif suv then SKINS.Suv
		else SKINS.Cruiser
	local agencyColor = PoliceConfig.Agencies[agency].Color
	local car = PoliceCarBuilder.Build(CFrame.lookAt(position, position + forward), {
		skin = skin,
		-- Until the interceptor / SUV / SWAT / Army models are imported, heavy units use
		-- the SUV and the rest the cruiser model.
		fallbackSkin = if agencySkin then SKINS.Suv elseif skin ~= SKINS.Cruiser then SKINS.Cruiser else nil,
		-- Agency livery: the body shell in the agency colour (doors stay white).
		tintSkin = true,
		color = if interceptor
			then INTERCEPTOR_COLOR
			else Color3.fromRGB(agencyColor[1], agencyColor[2], agencyColor[3]),
		driven = true,
		anchored = false,
		outfit = agency,
	})
	local model, body = car.model, car.chassis
	model:SetAttribute(Names.Attributes.Interceptor, interceptor)
	model:SetAttribute(Names.Attributes.Agency, agency)
	-- Army trucks are armoured: blasts don't wreck them and rams must be brutal
	-- (CrashPhysics reads "Armored"; pileups below skip them).
	if agency == "Army" then
		model:SetAttribute("Armored", true)
	end
	-- Door lettering in the agency's name with a unit number (the interceptor is unmarked).
	if not interceptor then
		PoliceCarBuilder.ApplyLivery(model, PoliceConfig.Agencies[agency].Name, random:NextInteger(11, 89))
		-- The SWAT van's mesh has its own white "SWAT" lettering and stripe across the same
		-- panel: two SWAT signs (Abdur 2026-11-26). Keep the blue door lettering only.
		if agency == "Swat" then
			local meshLivery = model:FindFirstChild("Livery", true)
			if meshLivery and meshLivery:IsA("BasePart") and model:FindFirstChild("Doors", true) then
				meshLivery:Destroy()
			end
		end
	end
	model:SetAttribute(Names.Attributes.Mode, "Tail")
	model.Parent = getFolder()
	pcall(body.SetNetworkOwner, body, nil)
	body.AssemblyLinearVelocity = forward * math.max(playerBody.AssemblyLinearVelocity:Dot(forward), 0)
	-- The builder aims Align along Highway.Direction; face this carriageway's way instead.
	local align = body:FindFirstChild("Align") :: AlignOrientation?
	if align then
		align.CFrame = CFrame.lookAt(Vector3.zero, forward)
	end

	local hitbox = model:FindFirstChild("Hitbox")
	local footprint = if hitbox and hitbox:IsA("BasePart") then hitbox.Size else body.Size
	table.insert(chase.cruisers, {
		half = {
			halfWidth = math.min(footprint.X, footprint.Z) / 2,
			halfLength = math.max(footprint.X, footprint.Z) / 2,
		},
		model = model,
		body = body,
		drive = car.drive :: LinearVelocity,
		slot = slot,
		interceptor = interceptor,
		agency = agency,
		align = align,
		mode = "Tail",
		modeUntil = 0,
		nextAttempt = os.clock() + random:NextNumber(2, 4),
		pitSide = if random:NextNumber() < 0.5 then -1 else 1,
		pushing = false,
		lagLateral = nil,
		bornAt = os.clock(),
		steer = {
			yaw = math.atan2(forward.X, forward.Z),
			speed = body.AssemblyLinearVelocity:Dot(forward),
			yawRate = 0,
		},
		want = body.AssemblyLinearVelocity * FLAT,
		hardStop = false,
	})
end

-- A burning road flare lying on the road at `position` (visual only: no collision).
-- Its flame glows orange-red; the client flickers the light (tag Names.Tags.Flare).
local function spawnFlare(position: Vector3, frame: Frame): Model
	local yaw = CFrame.Angles(0, random:NextNumber(-0.6, 0.6), 0) -- not perfectly lined up
	local flare = PropBuilder.Build(
		"RoadFlare",
		CFrame.lookAt(position, position + frameDirection(frame, frameAlong(frame, position))) * yaw,
		"Flat",
		FLARE_FALLBACK
	)
	local flame = flare:FindFirstChild("Flame") or flare.PrimaryPart
	if flame and flame:IsA("BasePart") then
		flame.Material = Enum.Material.Neon
		flame.Color = FLARE_COLOR
		local light = Instance.new("PointLight")
		light.Name = "FlareLight"
		light.Color = FLARE_COLOR
		light.Brightness = 0.7 -- a small glow on the road (play-test: 2 lit the whole road)
		light.Range = 9
		light.Enabled = Lighting:GetAttribute("IsNight") == true -- the client keeps this in sync
		light.Shadows = false
		light.Parent = flame
		local smoke = Instance.new("Smoke")
		smoke.Color = Color3.fromRGB(200, 170, 170)
		smoke.Opacity = 0.08
		smoke.Size = 0.6
		smoke.RiseVelocity = 2
		smoke.Parent = flame
	end
	flare:SetAttribute(Names.Attributes.Roadblock, true)
	CollectionService:AddTag(flare, Names.Tags.Flare)
	flare.Parent = getFolder()
	return flare
end

-- Who mans roadblocks and spike strips: the army at 7 stars, SWAT at 6, else state troopers.
local function guardOutfit(chase: Chase): string
	return if chase.stars >= 7 then "Army" elseif chase.stars >= 6 then "Swat" else "State"
end

-- Traps come with a warning first (Abdur 2027-01-01: "a ui warning before ... then an appropriate
-- grace period"). True once the player has been warned for TrapWarnSeconds.
local function trapWarned(chase: Chase, kind: string, now: number): boolean
	local since = chase.soon[kind]
	if not since then
		chase.soon[kind] = now
		return false
	end
	return now - since >= PoliceConfig.TrapWarnSeconds
end

-- No room for it all this time: drop the warning, and this trap with it.
local function trapExpired(chase: Chase, kind: string, now: number): boolean
	local since = chase.soon[kind]
	if since and now - since > PoliceConfig.TrapWarnSeconds + 6 then
		chase.soon[kind] = nil
		return true
	end
	return false
end

-- How far ahead a trap goes: `least` studs, more for a fast driver.
local function trapAhead(body: BasePart, least: number): number
	local speed = (body.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
	return math.clamp(speed * PoliceConfig.TrapAheadSeconds, least, 1000)
end

-- Client/PoliceRadar shows the warning while this attribute is set, until it sees the trap itself.
local function updateTrapNotice(player: Player, chase: Chase, now: number)
	local notice: string? = nil
	for kind, trap in
		{
			Roadblock = { list = chase.roadblocks :: { any }, from = PoliceConfig.RoadblockFromStars },
			Spikes = { list = chase.spikes :: { any }, from = PoliceConfig.SpikeFromStars },
		}
	do
		local newest = trap.list[#trap.list]
		if chase.stars < trap.from then
			chase.soon[kind] = nil
		elseif chase.soon[kind] or (newest and now - newest.spawnedAt < 3) then
			notice = kind
		end
	end
	if player:GetAttribute("TrapSoon") ~= notice then
		player:SetAttribute("TrapSoon", notice)
	end
end

local function spawnRoadblock(player: Player, chase: Chase, along: number, now: number)
	local frame = chase.frame
	local gapLane = random:NextInteger(1, Highway.LaneCount)
	local models = {}
	for lane = 1, Highway.LaneCount do
		if lane == gapLane then
			continue
		end
		-- A parked car sideways is longer (CarLength) than the lane is wide: the car beside the
		-- gap moves off it, and every second car parks one row back so none overlap.
		local fromGap = lane - gapLane
		local row = if math.abs(fromGap) % 2 == 0 then CAR_SIZE.X + 2 else 0
		local aside = if math.abs(fromGap) == 1 then math.sign(fromGap) * (CAR_SIZE.Z - Highway.LaneWidth) / 2 else 0
		local position = frameLaneCenter(frame, lane, along + row) + frameRight(frame, along + row) * aside
		if not isClear(position, CAR_SIZE.X / 2) then
			continue -- traffic is there right now; leave this lane's car out
		end
		local car = PoliceCarBuilder.Build(CFrame.lookAt(position, position + frameRight(frame, along)), {
			skin = SKINS.Cruiser,
			color = ROADBLOCK_COLOR,
			driven = false,
			anchored = true,
		})
		local model = car.model
		model:SetAttribute(Names.Attributes.Roadblock, true)
		model.Parent = getFolder()
		table.insert(models, model)

		-- A sawhorse in front of the car, boards facing the player; cars can knock it aside.
		local sawhorseAt = frameLaneCenter(frame, lane, along - PoliceConfig.SawhorseLead)
		local sawhorse = PropBuilder.Build(
			"Sawhorse",
			CFrame.lookAt(sawhorseAt, sawhorseAt - frameDirection(frame, along)),
			"Knockable",
			SAWHORSE_FALLBACK
		)
		sawhorse:SetAttribute(Names.Attributes.Roadblock, true)
		sawhorse.Parent = getFolder()
		table.insert(models, sawhorse)

		-- A taper of cones closing the lane, and burning flares, in front of it.
		local laneLateral = LANE_CENTRES[lane]
		for i = 1, PoliceConfig.RoadblockCones do
			local coneAlong = along - PoliceConfig.SawhorseLead - i * PoliceConfig.ConeSpacing
			-- Each cone steps further out of the lane centre, so the taper funnels drivers
			-- towards the gap lane.
			local side = if lane < gapLane then 1 else -1
			local coneAt = framePoint(frame, coneAlong, laneLateral + side * (i - 2) * 2.5)
			local cone = PropBuilder.Build(
				"TrafficCone",
				CFrame.lookAt(coneAt, coneAt - frameDirection(frame, coneAlong)),
				"Knockable",
				CONE_FALLBACK
			)
			cone:SetAttribute(Names.Attributes.Roadblock, true)
			cone.Parent = getFolder()
			table.insert(models, cone)
		end
		for i = 1, PoliceConfig.RoadblockFlares do
			local flareAlong = along - PoliceConfig.SawhorseLead - 4 - i * PoliceConfig.FlareSpacing
			local offset = if i % 2 == 0 then 3 else -3
			table.insert(models, spawnFlare(framePoint(frame, flareAlong, laneLateral + offset), frame))
		end
	end

	-- One officer standing guard just behind the roadblock, on the gap side, facing traffic.
	if PoliceConfig.RoadblockOfficer then
		local guardLane = if gapLane > 1 then gapLane - 1 else gapLane + 1
		local guardAt = framePoint(frame, along + 8, LANE_CENTRES[guardLane])
		local stand = CFrame.lookAt(guardAt, guardAt - frameDirection(frame, along))
		local guard = NpcRigs.Standing(guardOutfit(chase), stand, false)
			or PropBuilder.Build("PoliceOfficerFallback", stand, "Flat", CONE_FALLBACK)
		guard:SetAttribute(Names.Attributes.Roadblock, true)
		guard.Parent = getFolder()
		-- Alive: watches you, opens fire, dodges, can be run over (Server/PoliceNpcs).
		PoliceNpcs.Register(guard, { kind = "Guard", target = player })
		table.insert(models, guard)
	end
	table.insert(chase.roadblocks, { models = models, along = along, spawnedAt = now })
end

-- (A knocked-down guard's body is left to despawn on its own.)
local function destroyRoadblock(roadblock: Roadblock)
	for _, model in roadblock.models do
		PoliceNpcs.Discard(model)
	end
end

local function spawnSpikes(player: Player, chase: Chase, playerBody: BasePart, now: number)
	local frame = chase.frame
	local along = frameAlong(frame, playerBody.Position) + trapAhead(playerBody, PoliceConfig.SpikeAhead)
	if not onHighwayStretch(frame, along) then
		return
	end
	local lanes = PoliceMath.spikeLanes(
		PoliceMath.laneAt(frameLateral(frame, playerBody.Position), Highway.LaneCount, Highway.LaneWidth),
		Highway.LaneCount,
		PoliceConfig.SpikeMaxLanes,
		random:NextNumber() < 0.5
	)
	local models = {}
	local laneSet: { [number]: boolean } = {}
	for _, lane in lanes do
		local position = frameLaneCenter(frame, lane, along)
		local strip = PropBuilder.Build(
			"SpikeStrip",
			CFrame.lookAt(position, position + frameDirection(frame, along)),
			"Flat",
			SPIKE_FALLBACK
		)
		strip:SetAttribute(Names.Attributes.SpikeStrip, true)
		strip.Parent = getFolder()
		table.insert(models, strip)
		laneSet[lane] = true
		-- Easy to spot without a sign: a soft yellow outline on the strip and a stripe across
		-- the lane up ahead (the radar shows the strip as a marker).
		local outline = Instance.new("Highlight")
		outline.FillColor = SPIKE_WARN_COLOR
		outline.FillTransparency = 0.75
		outline.OutlineColor = Color3.new(1, 1, 1)
		outline.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		outline.Parent = strip
		local stripe = Instance.new("Part")
		stripe.Name = "SpikeWarning"
		stripe.Anchored = true
		stripe.CanCollide = false
		stripe.CanQuery = false
		stripe.CanTouch = false
		stripe.Material = Enum.Material.Neon
		stripe.Color = SPIKE_WARN_COLOR
		stripe.Transparency = 0.35
		stripe.Size = Vector3.new(Highway.LaneWidth - 1, 0.2, 5)
		stripe.CFrame = CFrame.lookAt(
			position + Vector3.new(0, 0.25, 0),
			position + Vector3.new(0, 0.25, 0) + frameDirection(frame, along)
		)
		stripe.Parent = getFolder()
		table.insert(models, stripe)
		-- A flare at the lane edge just past the strip, like an officer laid it.
		local flare = spawnFlare(framePoint(frame, along + 6, LANE_CENTRES[lane] + 6), frame)
		flare:SetAttribute(Names.Attributes.Roadblock, nil)
		table.insert(models, flare)
	end

	-- The officer who threw the strip, standing on the shoulder beside it, facing traffic.
	if PoliceConfig.RoadblockOfficer then
		local edge = Highway.GetRoadWidth() / 2 + Highway.ShoulderWidth / 2
		local side = if (lanes[1] or 1) <= Highway.LaneCount / 2 then -1 else 1
		local standAt = framePoint(frame, along + 10, side * edge)
		local stand = CFrame.lookAt(standAt, standAt - frameDirection(frame, along))
		local officer = NpcRigs.Standing(guardOutfit(chase), stand, false)
			or PropBuilder.Build("PoliceOfficerFallback", stand, "Flat", CONE_FALLBACK)
		officer.Parent = getFolder()
		PoliceNpcs.Register(officer, { kind = "Guard", target = player })
		table.insert(models, officer)
	end
	table.insert(chase.spikes, { models = models, along = along, lanes = laneSet, spawnedAt = now, hit = false })
end

local function destroySpikes(spikes: SpikeStrip)
	for _, model in spikes.models do
		PoliceNpcs.Discard(model)
	end
end

-- 2026-11-26 (Abdur: police and "every star level" never came): the rebuilt map is mostly
-- city, farm lanes and freeways, where the highway lane model has no roadblocks or spikes.
-- Off the highway they go on the player's own road ahead (CityPursuit.RoadAhead).
local CITY_BLOCK_SPACING = 22 -- studs between roadblock cars across the road

-- Whether `point` is clear of cars (traffic, players, police) within `radius` studs.
local function clearOfCars(point: Vector3, radius: number): boolean
	for _, box in CarBoxes.List() do
		if math.abs(box.position.Y - point.Y) < 12 and CarBoxes.WayOut(point, radius - 2, box) then
			return false
		end
	end
	return true
end

-- One roadblock car parked across a line at `position` (ground), with a sawhorse and a
-- flare in front of it, facing a player coming along `direction`. Added to `models`.
local function addBlockCar(chase: Chase, position: Vector3, direction: Vector3, models: { Model })
	local right = direction:Cross(Vector3.yAxis)
	if not CityPursuit.HasRoom(CFrame.lookAt(position, position + right), Vector3.new(CAR_SIZE.X, 3, CAR_SIZE.Z)) then
		return -- a wall, a lamp post or another car stands there
	end
	local car = PoliceCarBuilder.Build(CFrame.lookAt(position, position + right), {
		skin = SKINS.Cruiser,
		color = ROADBLOCK_COLOR,
		driven = false,
		anchored = true,
	})
	car.model:SetAttribute(Names.Attributes.Roadblock, true)
	car.model.Parent = getFolder()
	table.insert(models, car.model)
	local sawhorseAt = position - direction * PoliceConfig.SawhorseLead
	local sawhorse =
		PropBuilder.Build("Sawhorse", CFrame.lookAt(sawhorseAt, sawhorseAt - direction), "Knockable", SAWHORSE_FALLBACK)
	sawhorse:SetAttribute(Names.Attributes.Roadblock, true)
	sawhorse.Parent = getFolder()
	table.insert(models, sawhorse)
	local flareAt = sawhorseAt - direction * 6 + right * random:NextNumber(-3, 3)
	table.insert(models, spawnFlare(flareAt, chase.frame))
end

local function spawnCityRoadblock(player: Player, chase: Chase, playerBody: BasePart, now: number): boolean
	local point, direction, asphalt = CityPursuit.RoadAhead(playerBody, trapAhead(playerBody, PoliceConfig.CityRoadblockAhead))
	if not point or not direction or not asphalt or SafeZones.IsSafe(point) then
		return false
	end
	local right = direction:Cross(Vector3.yAxis)
	local slots = math.max(2, math.floor(asphalt / CITY_BLOCK_SPACING))
	local gap = random:NextInteger(1, slots) -- one way through, like the highway roadblocks
	local models = {}
	for slot = 1, slots do
		local lateral = (slot - (slots + 1) / 2) * (asphalt / slots)
		local position = point + right * lateral
		if slot == gap then
			-- The officer stands in the gap's edge, behind the line, facing the player.
			if PoliceConfig.RoadblockOfficer then
				local guardAt = position + direction * 8 + right * (if lateral > 0 then -5 else 5)
				local stand = CFrame.lookAt(guardAt, guardAt - direction)
				local guard = NpcRigs.Standing(guardOutfit(chase), stand, false)
					or PropBuilder.Build("PoliceOfficerFallback", stand, "Flat", CONE_FALLBACK)
				guard:SetAttribute(Names.Attributes.Roadblock, true)
				guard.Parent = getFolder()
				PoliceNpcs.Register(guard, { kind = "Guard", target = player })
				table.insert(models, guard)
			end
			continue
		end
		if not clearOfCars(position, 9) then
			continue
		end
		addBlockCar(chase, position, direction, models)
	end
	table.insert(chase.roadblocks, {
		models = models,
		along = 0,
		spawnedAt = now,
		line = { point = point, direction = direction },
	})
	return true
end

local placeLineSpikes: (Player, Chase, Vector3, Vector3, { number }, number, boolean, number) -> ()

local function spawnCitySpikes(player: Player, chase: Chase, playerBody: BasePart, now: number): boolean
	local point, direction, asphalt = CityPursuit.RoadAhead(playerBody, trapAhead(playerBody, PoliceConfig.CitySpikeAhead))
	if not point or not direction or not asphalt or SafeZones.IsSafe(point) then
		return false
	end
	-- Strips over the player's half of the road (one per lane, at most SpikeMaxLanes), with the
	-- other half open to swerve into. Narrow lanes get a single strip.
	local laneWidth = Highway.LaneWidth
	local lanes = math.clamp(math.floor(asphalt / 2 / laneWidth), 1, PoliceConfig.SpikeMaxLanes)
	local side = if random:NextNumber() < 0.7 then 1 else -1 -- mostly the right-hand side
	local laterals = {}
	for i = 1, lanes do
		local lateral = side * (i - 0.5) * laneWidth
		if asphalt < laneWidth * 2 then
			lateral = 0
		end
		table.insert(laterals, lateral)
	end
	placeLineSpikes(player, chase, point, direction, laterals, side * (asphalt / 2 + 3), false, now)
	return true
end

-- Spike strips across a line (`point` on the ground, players coming along `direction`), one
-- at each of `laterals` (studs to the line's right), and the officer who threw them standing
-- `officerLateral` out. `stripe`: a glowing warning stripe under each strip too.
placeLineSpikes = function(
	player: Player,
	chase: Chase,
	point: Vector3,
	direction: Vector3,
	laterals: { number },
	officerLateral: number,
	stripe: boolean,
	now: number
)
	local right = direction:Cross(Vector3.yAxis)
	local models = {}
	for _, lateral in laterals do
		local position = point + right * lateral
		local strip =
			PropBuilder.Build("SpikeStrip", CFrame.lookAt(position, position + direction), "Flat", SPIKE_FALLBACK)
		strip:SetAttribute(Names.Attributes.SpikeStrip, true)
		strip.Parent = getFolder()
		table.insert(models, strip)
		local outline = Instance.new("Highlight")
		outline.FillColor = SPIKE_WARN_COLOR
		outline.FillTransparency = 0.75
		outline.OutlineColor = Color3.new(1, 1, 1)
		outline.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		outline.Parent = strip
		if stripe then
			local warn = Instance.new("Part")
			warn.Name = "SpikeWarning"
			warn.Anchored = true
			warn.CanCollide = false
			warn.CanQuery = false
			warn.CanTouch = false
			warn.Material = Enum.Material.Neon
			warn.Color = SPIKE_WARN_COLOR
			warn.Transparency = 0.35
			warn.Size = Vector3.new(Highway.LaneWidth - 1, 0.2, 5)
			local lift = position + Vector3.new(0, 0.25, 0)
			warn.CFrame = CFrame.lookAt(lift, lift + direction)
			warn.Parent = getFolder()
			table.insert(models, warn)
		end
		local flare = spawnFlare(position + direction * 6 + right * 6, chase.frame)
		flare:SetAttribute(Names.Attributes.Roadblock, nil)
		table.insert(models, flare)
	end
	if PoliceConfig.RoadblockOfficer then
		local standAt = point + direction * 10 + right * officerLateral
		local stand = CFrame.lookAt(standAt, standAt - direction)
		local officer = NpcRigs.Standing(guardOutfit(chase), stand, false)
			or PropBuilder.Build("PoliceOfficerFallback", stand, "Flat", CONE_FALLBACK)
		officer.Parent = getFolder()
		PoliceNpcs.Register(officer, { kind = "Guard", target = player })
		table.insert(models, officer)
	end
	table.insert(chase.spikes, {
		models = models,
		along = 0,
		lanes = {},
		spawnedAt = now,
		hit = false,
		line = { point = point, direction = direction, laterals = laterals },
	})
end

-- Edge hugging (Config.Police Hug*): traps on the hugging player's own line, on solid ground.
local hugParams = RaycastParams.new()
hugParams.FilterType = Enum.RaycastFilterType.Exclude

local function partOfCar(part: Instance): boolean
	local model = part:FindFirstAncestorWhichIsA("Model")
	while model do
		for _, tag in OCCUPYING_TAGS do
			if CollectionService:HasTag(model, tag) then
				return true
			end
		end
		model = model:FindFirstAncestorWhichIsA("Model")
	end
	return false
end

-- Solid ground under `point`, at most `maxRise` above (30 below) `nearY`; nil over water, a
-- car, a wall top, an overpass, a safe zone or nothing.
local function groundUnder(point: Vector3, nearY: number, maxRise: number, car: Model?): Vector3?
	local ignore: { Instance } = { getFolder() }
	if car then
		table.insert(ignore, car)
	end
	hugParams.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(Vector3.new(point.X, nearY + 30, point.Z), Vector3.new(0, -80, 0), hugParams)
	if not hit or hit.Material == Enum.Material.Water or not hit.Instance.CanCollide or partOfCar(hit.Instance) then
		return nil
	end
	local rise = hit.Position.Y - nearY
	if rise > maxRise or rise < -30 or SafeZones.IsSafe(hit.Position) then
		return nil
	end
	return hit.Position
end

-- Where a trap goes on a hugging player's line, `ahead` studs on: on the highway at their own
-- lateral (edge line, shoulder, verge) further along the carriageway; elsewhere straight
-- ahead of the car. Returns the ground point and the direction of travel there.
local function hugLine(
	player: Player,
	chase: Chase,
	body: BasePart,
	ahead: number,
	offHighway: boolean
): (Vector3?, Vector3?)
	local car = Contract.GetPlayerCar(player)
	if not offHighway then
		local frame = chase.frame
		local along = frameAlong(frame, body.Position) + ahead
		if not onHighwayStretch(frame, along) then
			return nil, nil
		end
		local guess = framePoint(frame, along, frameLateral(frame, body.Position))
		local ground = groundUnder(guess, guess.Y, 2.5, car)
		return ground, if ground then frameDirection(frame, along) else nil
	end
	local velocity = body.AssemblyLinearVelocity * FLAT
	local heading = if velocity.Magnitude > 15 then velocity.Unit else (body.CFrame.LookVector * FLAT).Unit
	local ground = groundUnder(body.Position + heading * ahead, body.Position.Y, 12, car)
	return ground, if ground then heading else nil
end

local function spawnHugSpikes(player: Player, chase: Chase, body: BasePart, now: number, offHighway: boolean): boolean
	local point, direction = hugLine(player, chase, body, trapAhead(body, PoliceConfig.HugSpikeAhead), offHighway)
	if not point or not direction then
		return false
	end
	placeLineSpikes(player, chase, point, direction, { 0 }, 9, true, now)
	return true
end

-- Two cars across the player's line (each on its own patch of ground) and a guard beside them.
local function spawnHugRoadblock(
	player: Player,
	chase: Chase,
	body: BasePart,
	now: number,
	offHighway: boolean
): boolean
	local point, direction = hugLine(player, chase, body, trapAhead(body, PoliceConfig.HugRoadblockAhead), offHighway)
	if not point or not direction then
		return false
	end
	local right = direction:Cross(Vector3.yAxis)
	local car = Contract.GetPlayerCar(player)
	local models: { Model } = {}
	for _, side in { -0.5, 0.5 } do
		local ground = groundUnder(point + right * side * PoliceConfig.HugBlockSpacing, point.Y, 3, car)
		if ground and clearOfCars(ground, 9) then
			addBlockCar(chase, ground, direction, models)
		end
	end
	if #models == 0 then
		return false
	end
	if PoliceConfig.RoadblockOfficer then
		local guardAt = point + direction * 8 + right * PoliceConfig.HugBlockSpacing
		local stand = CFrame.lookAt(guardAt, guardAt - direction)
		local guard = NpcRigs.Standing(guardOutfit(chase), stand, false)
			or PropBuilder.Build("PoliceOfficerFallback", stand, "Flat", CONE_FALLBACK)
		guard:SetAttribute(Names.Attributes.Roadblock, true)
		guard.Parent = getFolder()
		PoliceNpcs.Register(guard, { kind = "Guard", target = player })
		table.insert(models, guard)
	end
	table.insert(chase.roadblocks, {
		models = models,
		along = 0,
		spawnedAt = now,
		line = { point = point, direction = direction },
	})
	return true
end

-- How far past a city trap's line the player is (negative: still before it).
local function pastLine(line: RoadLine, position: Vector3): number
	return ((position - line.point) * FLAT):Dot(line.direction)
end

-- Whether `lateral` (sideways offset from the road centre) is over one of `lanes`.
local function overLanes(lateral: number, lanes: { [number]: boolean }): boolean
	for lane in lanes do
		local left = (lane - 1) * Highway.LaneWidth - Highway.GetRoadWidth() / 2
		if lateral >= left - SPIKE_LANE_MARGIN and lateral <= left + Highway.LaneWidth + SPIKE_LANE_MARGIN then
			return true
		end
	end
	return false
end

-- Spawns, expires and triggers spike strips. Hits are found by the player's chassis
-- crossing a strip's line between two ticks (fast cars move ~17 studs a tick), never by
-- Touched, and only slow the car: Contract.Crash is not fired.
local function updateSpikes(
	player: Player,
	chase: Chase,
	playerBody: BasePart,
	previousAlong: number?,
	now: number,
	offHighway: boolean
)
	local position = playerBody.Position
	local playerAlong = frameAlong(chase.frame, position)
	local lateral = frameLateral(chase.frame, position)
	local previousPosition = chase.lastPosition

	for i = #chase.spikes, 1, -1 do
		local spikes = chase.spikes[i]
		local line = spikes.line
		local crossedStrip = false
		if line then
			-- City strip: crossed its line this tick, over one of its strips.
			if previousPosition and pastLine(line, previousPosition) < 0 and pastLine(line, position) >= 0 then
				local right = line.direction:Cross(Vector3.yAxis)
				local side = ((position - line.point) * FLAT):Dot(right)
				for _, stripLateral in line.laterals or {} do
					if math.abs(side - stripLateral) <= Highway.LaneWidth / 2 + SPIKE_LANE_MARGIN then
						crossedStrip = true
					end
				end
			end
		else
			crossedStrip = previousAlong ~= nil
				and PoliceMath.crossed(previousAlong, playerAlong, spikes.along)
				and overLanes(lateral, spikes.lanes)
		end
		if not spikes.hit and crossedStrip then
			spikes.hit = true
			-- Contract v4: realistic burst tyres (sparks, pull, top speed falls, spin-out
			-- at speed), owned by Nafis's car code. Still no Contract.Crash.
			Contract.BlowTyres(player)
			chase.stats.spiked = true
			Lethal.Note(player, "SPIKES") -- named on the DEATH BY card if it ends in a death
			chase.bustGraceUntil = now + PoliceConfig.SpikeBustGrace
			Scoring.ShowPopup(player, "Spiked")
		end
		local passed = if line then pastLine(line, position) > 150 else playerAlong > spikes.along + 150
		if passed or now - spikes.spawnedAt > PoliceConfig.SpikeLifetime then
			destroySpikes(spikes)
			table.remove(chase.spikes, i)
		end
	end
	chase.lastPosition = position

	local interval = PoliceConfig.SpikeInterval * (if chase.hugging then PoliceConfig.HugTrapIntervalScale else 1)
	if chase.stars >= PoliceConfig.SpikeFromStars and now - chase.lastSpike >= interval - PoliceConfig.TrapWarnSeconds then
		if not trapWarned(chase, "Spikes", now) then
			return
		elseif trapExpired(chase, "Spikes", now) then
			chase.lastSpike = now
			return
		end
		-- Hugging: on their own line (shoulder, verge, grass) when there's ground for it.
		local placed = chase.hugging and spawnHugSpikes(player, chase, playerBody, now, offHighway)
		if not placed and not offHighway then
			spawnSpikes(player, chase, playerBody, now)
			placed = true
		end
		if placed or spawnCitySpikes(player, chase, playerBody, now) then
			chase.lastSpike = now
			chase.soon.Spikes = nil
		else
			chase.lastSpike = now - interval + PoliceConfig.TrapWarnSeconds + 1 -- no road ahead: look again in 1 s
		end
	end
end

-- Removes every police model and resets the player to "not wanted".
local function clearChase(player: Player, chase: Chase, lingerSeconds: number?)
	chase.soon = {}
	player:SetAttribute("TrapSoon", nil)
	for _, cruiser in chase.cruisers do
		if cruiser.officer then
			PoliceOfficers.Remove(cruiser.officer)
			cruiser.officer = nil
		end
		if lingerSeconds and cruiser.model.Parent then
			-- Pull over and stay in view for the BUSTED card, then leave.
			cruiser.drive.PlaneVelocity = Vector2.zero
			CityPursuit.Forget(cruiser.model)
			local model = cruiser.model
			task.delay(lingerSeconds, function()
				FadeOut.Model(model)
			end)
		else
			CityPursuit.Forget(cruiser.model) -- drop its city route
			FadeOut.Model(cruiser.model)
		end
	end
	for _, roadblock in chase.roadblocks do
		destroyRoadblock(roadblock)
	end
	for _, spikes in chase.spikes do
		destroySpikes(spikes)
	end
	table.clear(chase.cruisers)
	table.clear(chase.roadblocks)
	table.clear(chase.spikes)
	Helicopter.Clear(player)
	ArmyTank.Clear(player)
	chase.heat = 0
	chase.sentHeat = 0
	chase.stars = 0
	chase.unseen = 0
	chase.bust = 0
	chase.recklessUntil = 0
	chase.sight = nil
	chase.tailed = nil
	player:SetAttribute("AbdurPoliceRange", nil)
	chase.noCarTime = 0
	chase.saidHidden = nil
	chase.saidSafe = nil
	chase.hugScore = 0
	chase.hugging = false
	chase.lastPosition = nil
	chase.lastAlong = nil
	chase.ring = nil
	chase.spawnSince = nil
	chase.fiveSince = nil
	chase.threatUntil = nil
	if player.Parent then
		player:SetAttribute(HUGGING_ATTRIBUTE, nil)
		sendWanted(player, chase)
	end
end

-- Died, or wrecked and lost the car (Abdur 2026-12-02: "once player dies everything
-- respawns"): every police and army threat of the chase goes at once (cruisers, roadblocks,
-- spikes, tanks, helicopter; Escalation drops the UFO on ChaseReset) and the next run
-- starts from 0 stars.
local function resetAfterDeath(player: Player)
	local chase = chases[player]
	if not chase then
		return
	end
	local wanted = chase.stars > 0 or #chase.roadblocks > 0 or #chase.spikes > 0 or ArmyTank.Count(player) > 0
	clearChase(player, chase)
	chase.lastSpike = 0
	chase.lastRoadblock = 0
	chase.lastTank = 0
	chase.noCarTime = 0
	if wanted then
		Scoring.LoseRun(player) -- as when caught: a wreck must not keep the chase's score for the next clean combo
		Police.ChaseReset:Fire(player)
	end
end

-- The cops take a small, capped share of the player's cash on a bust (Config.ChaseRewards,
-- ChaseRewards.bustCash). Returns the amount taken (0 if the save isn't loaded or nothing is owed).
local function takeBustCash(player: Player, stars: number): number
	local ok, cash = pcall(Contract.GetCash, player)
	if not ok or typeof(cash) ~= "number" or cash <= 0 then
		return 0
	end
	local owed = ChaseRewards.bustCash(RewardConfig, stars, cash)
	if owed <= 0 then
		return 0
	end
	local paid, spent = pcall(Contract.SpendCash, player, owed)
	return if paid and spent == true then owed else 0
end

local function busted(player: Player, chase: Chase)
	local stars = chase.stars
	local lost = Scoring.LoseRun(player)
	local taken = takeBustCash(player, stars)
	-- The arrest: an officer steps up to the driver's door, gun raised, while the BUSTED card
	-- shows. They wear the uniform of the nearest cruiser's agency and are alive like the rest
	-- (Server/PoliceNpcs).
	local _, playerBody = getPlayerBody(player)
	if playerBody then
		local at = playerBody.Position - playerBody.CFrame.RightVector * 6.5
		local ground = Vector3.new(at.X, playerBody.Position.Y - PoliceCarBuilder.Size.Y / 2, at.Z)
		local stand = CFrame.lookAt(ground, Vector3.new(playerBody.Position.X, ground.Y, playerBody.Position.Z))
		local outfit, nearest = guardOutfit(chase), math.huge
		for _, cruiser in chase.cruisers do
			local distance = (cruiser.body.Position - playerBody.Position).Magnitude
			if distance < nearest then
				outfit, nearest = cruiser.agency, distance
			end
		end
		local officer = NpcRigs.Standing(outfit, stand, true)
			or PropBuilder.Build("PoliceOfficerFallback", stand, "Flat", CONE_FALLBACK)
		officer.Name = "ArrestingOfficer"
		officer.Parent = getFolder()
		PoliceNpcs.Register(officer, { kind = "Officer", target = player })
		task.delay(PoliceConfig.BustLinger, function()
			PoliceNpcs.Discard(officer)
		end)
	end
	clearChase(player, chase, PoliceConfig.BustLinger)
	-- The cruisers that made the bust linger and may still nudge the car: that must not
	-- start a new chase straight away.
	chase.calmUntil = os.clock() + PoliceConfig.BustLinger + 1.5
	local payload: Names.ChaseResult = {
		result = "Busted",
		stars = stars,
		cash = 0,
		lost = lost,
		taken = taken,
		seconds = os.clock() - chase.startedAt,
		stats = chase.stats,
		breakdown = Scoring.TakeBreakdown(player),
	}
	resultRemote:FireClient(player, payload)
	Police.ChaseEnded:Fire(player, payload.result, stars, payload.seconds)
	-- The arrest scene (Client/Aftermath) pulls the camera back from the held car, then the respawn.
	local car = Contract.GetPlayerCar(player)
	local body = car and car.PrimaryPart
	if not car or not body then
		Contract.ResetCar(player)
		return
	end
	body.AssemblyLinearVelocity = Vector3.zero
	body.AssemblyAngularVelocity = Vector3.zero
	body.Anchored = true
	task.delay(PoliceConfig.BustScene, function()
		-- Died, changed car or went to the menu meanwhile: that already respawned them.
		if player.Parent and Contract.GetPlayerCar(player) == car then
			Contract.ResetCar(player)
		end
	end)
end

local function escaped(player: Player, chase: Chase)
	local floor = chase.floor
	if floor and floor > 0 then
		-- A tracker is on: the stars fall to its floor and the timer waits just short of the end.
		if chase.stars > floor then
			chase.stars = floor
			chase.heat = PoliceConfig.StarHeat[floor]
		end
		chase.unseen = PoliceMath.escapeTime(PoliceConfig, chase.stars) * 0.9
		sendWanted(player, chase)
		return
	end
	local stars = chase.stars
	local seconds = os.clock() - chase.startedAt
	local cash = Scoring.Bank(player, ChaseRewards.escapeCash(RewardConfig, stars, seconds))
	clearChase(player, chase)
	-- Sometimes a free paint crate on a high-star escape.
	local crate: Names.ChaseCrate? = nil
	local crateId = ChaseRewards.escapeCrate(RewardConfig, stars, random:NextNumber())
	local openCrate = Police.OpenEscapeCrate
	if crateId and openCrate and seconds >= ChaseRewards.FullPaySeconds then
		local ok, won = pcall(openCrate, player, crateId)
		if ok then
			crate = won
		else
			warn(`[Police] escape crate failed for {player.Name}: {won}`)
		end
	end
	local payload: Names.ChaseResult = {
		result = "Escaped",
		stars = stars,
		cash = cash,
		xp = ChaseRewards.escapeXp(RewardConfig, stars, seconds),
		crate = crate,
		lost = 0,
		seconds = seconds,
		stats = chase.stats,
		breakdown = Scoring.TakeBreakdown(player),
	}
	resultRemote:FireClient(player, payload)
	Police.ChaseEnded:Fire(player, payload.result, stars, payload.seconds)
end

-- Spawns any cruisers the current star level wants that are missing.
local function topUpCruisers(chase: Chase, playerBody: BasePart, now: number)
	if now < chase.respawnAt then
		return
	end
	local wanted = PoliceMath.cruiserCount(PoliceConfig, chase.stars)
	if chase.ease then
		wanted = math.min(wanted, chase.ease.cruisers)
	end
	local usedSlots: { [number]: boolean } = {}
	local hasInterceptor = false
	for _, cruiser in chase.cruisers do
		if cruiser.interceptor then
			hasInterceptor = true
		else
			usedSlots[cruiser.slot] = true
		end
	end
	for slot = 1, wanted do
		if not usedSlots[slot] then
			spawnCruiser(chase, playerBody, slot, false)
		end
	end
	if PoliceMath.hasInterceptor(PoliceConfig, chase.stars) and not hasInterceptor then
		spawnCruiser(chase, playerBody, 0, true)
	end
end

-- Drives every cruiser towards its target; returns the distance to the nearest one.
local function driveCruisers(player: Player, chase: Chase, car: Model, playerBody: BasePart, now: number): number
	-- Everything below is in the player's travel frame (works both ways on the highway).
	local frame = chase.frame
	local playerPosition = playerBody.Position
	local playerAlong = frameAlong(frame, playerPosition)
	local frameForward, frameSide = frameDirection(frame, playerAlong), frameRight(frame, playerAlong)
	local playerLateral = frameLateral(frame, playerPosition)
	local offHighway = CityPursuit.PlayerOffHighway(playerBody)
	-- Just on or off the beltway: units left behind on the other road are replaced quickly.
	if chase.wasOff ~= offHighway then
		chase.wasOff = offHighway
		chase.switchedAt = now
	end
	local flatVelocity = playerBody.AssemblyLinearVelocity * FLAT
	local flatSpeed = flatVelocity.Magnitude
	local look = playerBody.CFrame.LookVector * FLAT
	-- The way the player is going: the road's on the highway, their own anywhere else.
	local ahead = frameForward
	if offHighway then
		ahead = if flatSpeed > 15 then flatVelocity.Unit elseif look.Magnitude > 0.1 then look.Unit else frameForward
	end
	local across = ahead:Cross(Vector3.yAxis)
	local playerSpeed = playerBody.AssemblyLinearVelocity:Dot(ahead)
	local playerSideways = playerBody.AssemblyLinearVelocity:Dot(frameSide)
	local maxPlayer = playerMaxSpeed(car)
	-- When the player (nearly) stops, every cruiser boxes them in close enough to bust.
	local boxIn = playerSpeed < Units.MphToStudsPerSecond(PoliceConfig.BustMph * 2)
	local nearest = math.huge
	local playerSize = car:GetExtentsSize()
	local playerHalfLength = math.max(playerSize.X, playerSize.Z) / 2
	local playerWidth = car:GetAttribute("Width")
	local playerHalfWidth = (if typeof(playerWidth) == "number" then playerWidth else 7) / 2
	local playerHalf = { halfWidth = playerHalfWidth, halfLength = playerHalfLength }
	chase.target = { player = player, body = playerBody, half = playerHalf }

	-- Swarm (Config.Police.SwarmFromStars): the player slowed, spun, drifted out or hit
	-- a wall, so every nearby cruiser goes for a box slot round them at once.
	local slipAngle = 0
	if flatSpeed > PoliceConfig.SwarmSlipMinSpeed and look.Magnitude > 0.1 then
		slipAngle = math.deg(math.acos(math.clamp(look.Unit:Dot(flatVelocity.Unit), -1, 1)))
	end
	local hitWall = chase.lastPlayerSpeed ~= nil and chase.lastPlayerSpeed - flatSpeed > PoliceConfig.SwarmSpeedDrop
	chase.lastPlayerSpeed = flatSpeed
	if
		chase.stars >= PoliceConfig.SwarmFromStars
		and (
			playerSpeed < Units.MphToStudsPerSecond(PoliceConfig.SwarmMph)
			or math.abs(playerBody.AssemblyAngularVelocity.Y) > PoliceConfig.SwarmSpinRate
			or slipAngle > PoliceConfig.SwarmSlipAngle
			or hitWall
			or now - chase.crashedAt < 0.5
		)
	then
		chase.swarmUntil = now + PoliceConfig.SwarmTime
	end
	-- Knocked about but still fast: keep chasing and hitting. Only a slow car gets pinned.
	local slow = boxIn
		or (now < chase.swarmUntil and flatSpeed < Units.MphToStudsPerSecond(PoliceConfig.SwarmMph * 1.4))
	if player:GetAttribute("PoliceSwarm") ~= slow then
		player:SetAttribute("PoliceSwarm", slow) -- for play-tests / the HUD
	end

	-- The team (Shared/PursuitTactics): who is close enough to take part, and where they are in
	-- the player's own frame (x to the right, y ahead).
	local team: { Cruiser }, spots: { { number } } = {}, {}
	local place: { [Cruiser]: { number } } = {}
	local attackers = 0
	for _, other in chase.cruisers do
		if not other.model.Parent or other.officer or other.model:GetAttribute(Contract.Attributes.Wrecked) then
			continue
		end
		local offset = other.body.Position - playerPosition
		local spot = { offset:Dot(across), offset:Dot(ahead) }
		if
			(offset * FLAT).Magnitude < TACTICS.Reach
			and math.abs(offset.Y) < 7
			and (not offHighway or CityPursuit.ClearLine(other.body.Position, playerPosition))
		then
			place[other] = spot
			table.insert(team, other)
			table.insert(spots, spot)
			if other.mode ~= "Tail" then
				attackers += 1
			end
		end
	end
	-- Which side they could slip out of, and whether a car fits there at all.
	local roomRight, roomLeft
	if offHighway then
		roomRight = CityPursuit.OpenRoom(playerPosition, across, 24)
		roomLeft = CityPursuit.OpenRoom(playerPosition, -across, 24)
	else
		local edge = Highway.GetRoadWidth() / 2
		roomRight, roomLeft = edge - playerLateral, edge + playerLateral
	end
	local openSide = if roomRight > roomLeft + 1 then 1 elseif roomLeft > roomRight + 1 then -1 else 0
	if openSide == 0 then
		openSide = if spots[1] and spots[1][1] < 0 then -1 else 1
	end
	-- On the player's own screen they are a little further on than the server sees.
	local lead = flatSpeed * math.min(player:GetNetworkPing() + 0.03, 0.2)
	local tactic = chase.tactic
	local teamSlot: { [Cruiser]: PursuitTactics.Slot } = {}
	local function fillSlots(): (number, boolean)
		table.clear(teamSlot)
		if #team == 0 then
			return 0, false
		end
		local copHalf = { halfWidth = CAR_SIZE.X / 2, halfLength = CAR_SIZE.Z / 2 }
		local needed = playerHalfWidth + CAR_SIZE.X + 1.5
		local slots: { PursuitTactics.Slot } = {}
		for _, slot in PursuitTactics.slots(TACTICS, tactic.phase, 6, playerHalf, copHalf, openSide, lead) do
			local room = if slot.x > 1 then roomRight elseif slot.x < -1 then roomLeft else math.huge
			if #slots < #team and room >= needed then
				table.insert(slots, slot)
			end
		end
		local placed, frontPlaced = 0, false
		for i, j in PursuitTactics.assign(spots, slots) do
			local slot = slots[j]
			local cop = team[i]
			teamSlot[cop] = slot
			if PursuitTactics.ready(TACTICS, slot, spots[i][1], spots[i][2]) then
				placed += 1
				frontPlaced = frontPlaced or slot.role == "Front"
			end
		end
		return placed, frontPlaced
	end
	local placed, frontPlaced = 0, false
	if tactic.phase ~= "Chase" then
		placed, frontPlaced = fillSlots()
	end
	local phaseBefore = tactic.phase
	PursuitTactics.step(TACTICS, tactic, now, chase.stars, #team, placed, frontPlaced, slow, playerSpeed)
	if tactic.phase ~= phaseBefore then
		if tactic.phase == "Chase" then
			table.clear(teamSlot)
		else
			fillSlots()
		end
		player:SetAttribute("PoliceTactic", tactic.phase) -- for play-tests
	end
	-- The front car's top speed while it holds the player up.
	local holdSpeed = if tactic.phase == "Squeeze"
		then PursuitTactics.boxSpeed(TACTICS, tactic, now)
		elseif tactic.phase == "Pin" then math.max(playerSpeed * 0.5, 0)
		else math.huge

	-- Off the highway: a point on their road a few seconds ahead, for cutting them off.
	if not offHighway or flatSpeed < Units.MphToStudsPerSecond(TACTICS.CutOffMinMph) then
		chase.cutOff = nil
	elseif now - chase.cutOffAt > 0.6 then
		chase.cutOffAt = now
		local range = TACTICS.CutOffRange
		local point = CityPursuit.RoadAhead(playerBody, math.clamp(flatSpeed * TACTICS.CutOffLead, range[1], range[2]))
		chase.cutOff = if point and not SafeZones.IsSafe(point) then point else nil
	end

	-- Officers on foot (PoliceOfficers).
	local officersAllowed = chase.stars >= PoliceConfig.OfficersFromStars
	local officersMax = PoliceConfig.OfficerMax[math.clamp(chase.stars, 1, #PoliceConfig.OfficerMax)]
	local officersOut = 0
	for _, other in chase.cruisers do
		if other.officer then
			officersOut += 1
		end
	end

	for i = #chase.cruisers, 1, -1 do
		local cruiser = chase.cruisers[i]
		local body = cruiser.body
		-- Wrecked (Contract.WreckCar): crash physics owns it; forget it, send a new one later.
		if cruiser.model:GetAttribute(Contract.Attributes.Wrecked) then
			CityPursuit.Forget(cruiser.model)
			if cruiser.officer then
				PoliceOfficers.Remove(cruiser.officer)
				cruiser.officer = nil
			end
			table.remove(chase.cruisers, i)
			chase.stats.copsWrecked += 1
			chase.respawnAt = math.max(chase.respawnAt, now + PoliceConfig.RespawnDelay * 0.5)
			-- Takedown: the player who's being chased gets the credit when they were close.
			if (body.Position - playerPosition).Magnitude <= PoliceConfig.TakedownCreditDistance then
				Scoring.Takedown(player, if cruiser.interceptor then "Interceptor" else cruiser.agency)
				Police.AddHeat(player, PoliceConfig.HeatPerCopTakedown)
			end
			explodeWreck(cruiser.model, player)
			continue
		end
		-- Above 3 stars the cruisers are "Tough" (CrashPhysics: harder to wreck, blasts shove
		-- them; explodeWreck: they mostly burn out). Army trucks keep their own rules.
		cruiser.model:SetAttribute(
			"Tough",
			if chase.stars >= PoliceConfig.ToughFromStars and not cruiser.model:GetAttribute("Armored")
				then true
				else nil
		)
		-- Pileup: slammed into traffic / a roadblock / another cruiser. Both wreck; the
		-- branch above scores it as a takedown on the next tick.
		if now - cruiser.bornAt > PoliceConfig.CruiserCrashGrace and cruiserCrashed(player, cruiser) then
			continue
		end
		local distance = if cruiser.model.Parent then (body.Position - playerPosition).Magnitude else math.huge
		local fellOff = body.Position.Y < Highway.Origin.Y - 50
		if (distance > PoliceConfig.LoseDistance or fellOff) and now - chase.loopedAt < PoliceConfig.LoopRescueTime then
			-- Just after a highway loop a cruiser can end up past the loop point or off the
			-- road (seen in 1 of 3 southbound runs). Put it back behind the player instead
			-- of losing it, so the loop is never a free escape.
			local spot = findSpawnSpot(frame, playerAlong - PoliceConfig.FollowDistance - 20)
			if spot then
				cruiser.model:PivotTo(CFrame.lookAt(spot, spot + frameForward))
				body.AssemblyLinearVelocity = frameForward * math.max(playerSpeed, 0)
				body.AssemblyAngularVelocity = Vector3.zero
				nearest = math.min(nearest, (spot - playerPosition).Magnitude)
				continue
			end
		end
		if distance > (if chase.ease then chase.ease.lose else PoliceConfig.LoseDistance) or fellOff then
			CityPursuit.Forget(cruiser.model) -- drop its city route
			FadeOut.Model(cruiser.model)
			table.remove(chase.cruisers, i)
			local soon = not chase.ease and now - (chase.switchedAt or -math.huge) < 30
			chase.respawnAt = math.max(chase.respawnAt, now + (if soon then 2 else PoliceConfig.RespawnDelay))
			continue
		end
		-- Stuck (wedged on a kerb, a wall, a building corner): it wants to drive but hasn't moved
		-- for StuckTime while still away from the player. Fade it out and send a fresh unit.
		local cruiserSpeed = (body.AssemblyLinearVelocity * FLAT).Magnitude
		if
			distance > PoliceConfig.StuckMinDistance
			and cruiser.want.Magnitude > 20
			and cruiserSpeed < 4
			and not cruiser.officer
		then
			cruiser.stuckFor = (cruiser.stuckFor or 0) + TICK
		else
			cruiser.stuckFor = 0
		end
		if (cruiser.stuckFor or 0) >= PoliceConfig.StuckTime then
			CityPursuit.Forget(cruiser.model)
			FadeOut.Model(cruiser.model)
			table.remove(chase.cruisers, i)
			chase.respawnAt = math.max(chase.respawnAt, now + 1)
			continue
		end
		nearest = math.min(nearest, distance)
		-- Wedged: back out with the wheels turned, like a driver would, before giving up on the car.
		if (cruiser.stuckFor or 0) >= 0.8 and now - (cruiser.backedAt or -math.huge) > 5 then
			cruiser.backedAt = now
			cruiser.backSide = -(cruiser.backSide or 1)
		end
		if now - (cruiser.backedAt or -math.huge) < 1.5 and not cruiser.officer then
			local look = (body.CFrame.LookVector * FLAT).Unit
			cruiser.want = (-look + look:Cross(Vector3.yAxis) * (cruiser.backSide or 1) * 0.45).Unit * 32
			continue
		end

		-- Safe zones: police never drive in; they wait at the edge.
		if SafeZones.IsSafe(body.Position + body.AssemblyLinearVelocity * 0.6) then
			cruiser.want = Vector3.zero
			cruiser.hardStop = true
			continue
		end

		-- Officers on foot: parked while one is out shooting; gets back in and drives on.
		if cruiser.officer then
			-- A car that stopped gets arrested, not shot to bits, until the chase is a big one.
			local mayShoot = chase.stars >= PoliceConfig.OfficersShootFromStars
				and (
					chase.stars >= PoliceConfig.OfficersShootStoppedFromStars
					or Units.StudsPerSecondToMph(playerBody.AssemblyLinearVelocity.Magnitude) >= PoliceConfig.BustMph
				)
			if PoliceOfficers.Update(cruiser.officer, player, playerBody, now, mayShoot) then
				cruiser.want = Vector3.zero
				cruiser.hardStop = true
				continue
			end
			PoliceOfficers.Remove(cruiser.officer)
			cruiser.officer = nil
			cruiser.officerCooldownUntil = now + PoliceConfig.OfficerCooldown
		elseif
			flatSpeed < Units.MphToStudsPerSecond(PoliceConfig.BustMph) -- stopped, not just slow
			and officersAllowed
			and not cruiser.interceptor
			and distance < PoliceConfig.OfficerDeployDistance
			and now >= (cruiser.officerCooldownUntil or 0)
			and officersOut < officersMax
		then
			officersOut += 1
			cruiser.want = Vector3.zero
			cruiser.hardStop = true
			cruiser.officer = PoliceOfficers.Deploy(cruiser.model, playerPosition, getFolder(), now, player)
			dispatch(player, chase, "Officers")
			continue
		end

		local agency = PoliceConfig.Agencies[cruiser.agency]
		local config = agencyConfigs[cruiser.agency]
		local position = body.Position
		local spot = place[cruiser]
		local slot = teamSlot[cruiser]

		-- Attacks: one or two cars at a time come in for a bumper tap, a side slam or a PIT while
		-- the others hold their places; each hit lands once and then it backs off.
		if cruiser.mode == "Tail" then
			if
				spot
				and tactic.phase == "Chase"
				and now >= cruiser.nextAttempt
				and attackers < TACTICS.Attackers[math.clamp(chase.stars, 1, #TACTICS.Attackers)]
			then
				local attack = PursuitTactics.pickAttack(TACTICS, chase.stars, random:NextNumber())
				if attack then
					attackers += 1
					cruiser.mode = attack
					cruiser.pushing = false
					cruiser.touchedAt = nil
					-- From the side with more road, towards the wall.
					cruiser.pitSide = openSide
					cruiser.modeUntil = now + (if attack == "Bump" then PoliceConfig.BumpTime else PoliceConfig.PitTime)
				end
			end
		elseif
			now > cruiser.modeUntil
			or slot
			or not spot
			or (cruiser.touchedAt and now - cruiser.touchedAt > TACTICS.HitHold)
		then
			local interval = if cruiser.mode == "Pit" then agency.PitInterval else agency.BumpInterval
			cruiser.mode = "Tail"
			cruiser.pushing = false
			cruiser.touchedAt = nil
			cruiser.nextAttempt = now + interval * random:NextNumber(0.8, 1.3)
		end
		local mode = if slot then "Box" else cruiser.mode
		cruiser.blocking = slot ~= nil and slot.role == "Front" and tactic.phase ~= "Form"
		cruiser.hitSpeed = nil
		-- Where it wants to be, in the player's frame (nil: out of range, or simply chasing).
		local aimX: number?, aimY: number? = nil, nil
		if spot and slot then
			aimX, aimY = PursuitTactics.approach(spot[1], spot[2], slot.x, slot.y, playerHalf, cruiser.half)
			-- The box has closed and they still roll: the sides and the rear shunt them, again and again.
			if
				(tactic.phase == "Squeeze" or tactic.phase == "Pin")
				and slot.role ~= "Front"
				and playerSpeed > 12
				and PursuitTactics.ready(TACTICS, slot, spot[1], spot[2])
			then
				cruiser.hitSpeed = TACTICS.PressClosing
				if cruiser.touchedAt and now - cruiser.touchedAt > TACTICS.PressEvery then
					cruiser.touchedAt = nil
				end
				if slot.role == "Side" then
					aimX -= math.sign(slot.x) * 5
				else
					aimY += 5
				end
			end
		elseif spot and mode ~= "Tail" then
			local x, y, lined = PursuitTactics.attack(
				mode,
				cruiser.pushing,
				cruiser.pitSide,
				spot[1],
				spot[2],
				playerHalf,
				cruiser.half
			)
			if not cruiser.pushing then
				-- Go round the player to get there, not through them.
				if mode ~= "Bump" then
					x, y = PursuitTactics.approach(spot[1], spot[2], x, y, playerHalf, cruiser.half)
				end
				if lined and mode ~= "Bump" then
					cruiser.pushing = true
					cruiser.modeUntil = math.min(cruiser.modeUntil, now + 1.1)
				end
			end
			aimX, aimY = x, y
			if mode == "Bump" then
				cruiser.hitSpeed = TACTICS.BumpClosing
			elseif cruiser.pushing then
				cruiser.hitSpeed = agency.PitPush + (if mode == "Slam" then TACTICS.SlamExtra else 0)
			end
		end
		if cruiser.model:GetAttribute(Names.Attributes.Mode) ~= mode then
			cruiser.model:SetAttribute(Names.Attributes.Mode, mode)
		end

		-- The player is on the beltway and this car is not (or on the other side of it): it takes the
		-- roads there, up the ramp they took (Server/PursuitGraph).
		if not offHighway and CityPursuit.Carriageway(position) ~= frame.sign then
			cruiser.mode = "Tail"
			cruiser.want = CityPursuit.Velocity(cruiser.model, body, playerBody, cruiser.agency, now) * FLAT
			continue
		end
		-- Off the highway (ramps, city streets, fields): the same team work in the player's own
		-- frame when close, the road graph when not (Server/CityPursuit).
		if offHighway then
			if not spot then
				local cutsOff = cruiser.interceptor or cruiser.slot % 2 == 0
				local goal = if cutsOff then chase.cutOff else nil
				cruiser.want = CityPursuit.Velocity(cruiser.model, body, playerBody, cruiser.agency, now, goal) * FLAT
				continue
			end
			if not aimX or not aimY then
				local rank = if cruiser.interceptor then 2 else math.max(cruiser.slot, 1)
				local formation = PoliceConfig.Formation[(rank - 1) % #PoliceConfig.Formation + 1]
				aimX, aimY = formation[2] * 11, formation[1] - 6
				local wobble = agency.Wobble or 0
				if wobble > 0 then
					aimX += math.sin(now * (agency.WobbleRate or 0.9) + cruiser.slot * 1.7) * wobble
				end
			end
			local errorX, errorY = aimX :: number - spot[1], aimY :: number - spot[2]
			local top = CityPursuit.TopSpeed(cruiser.agency, playerSpeed)
			if slot then
				top = math.max(top, playerSpeed * 1.2) -- has to get round them
			end
			if chase.ease then
				top *= chase.ease.speed
			end
			local speed = playerSpeed + math.clamp(errorY * config.CatchUpGain, -config.MaxCatchUp, config.MaxCatchUp)
			speed = math.clamp(speed, if slow then -PoliceConfig.BoxInReverseSpeed else 0, top)
			if slot and PursuitTactics.parked(slot.x - spot[1], slot.y - spot[2], playerSpeed) then
				cruiser.want = Vector3.zero
				continue
			end
			if cruiser.blocking and PursuitTactics.inFront(spot[1], spot[2], playerHalf, cruiser.half) then
				speed = math.min(speed, holdSpeed)
			end
			local push = if cruiser.pushing then cruiser.hitSpeed or 0 else config.MaxLateralSpeed
			local slide = math.clamp(errorX * 2, -push, push)
			local slideLimit = math.abs(speed) * 0.7 + STEER.SlipMax
			local want = ahead * speed + across * math.clamp(slide, -slideLimit, slideLimit)
			-- Room between police cars.
			for _, other in team do
				if other ~= cruiser then
					local offset = (position - other.body.Position) * FLAT
					local gap = offset.Magnitude
					if gap > 0.01 and gap < 17 then
						want += offset / gap * (17 - gap) * 1.6
					end
				end
			end
			cruiser.want = if cruiser.pushing then want else CityPursuit.Avoid(body, want, 110)
			continue
		end

		local along = frameAlong(frame, position)
		local lateral = frameLateral(frame, position)
		local targetAlong: number, targetLateral: number
		local maxSideways = config.MaxLateralSpeed
		if aimX and aimY then
			targetAlong = playerAlong + aimY
			targetLateral = playerLateral + aimX
			if slot then
				maxSideways *= 1.4
			elseif mode == "Bump" then
				targetLateral += playerSideways * 0.15
			elseif cruiser.pushing then
				maxSideways = cruiser.hitSpeed or maxSideways
			end
		else
			-- Loose pursuit formation behind and beside the player (Config.Police.Formation).
			local rank = if cruiser.interceptor then 2 else math.max(cruiser.slot, 1)
			local formation = PoliceConfig.Formation[(rank - 1) % #PoliceConfig.Formation + 1]
			local row = math.floor((rank - 1) / #PoliceConfig.Formation) -- a 7th car starts a new row
			targetAlong = playerAlong + formation[1] - row * PoliceConfig.FollowSpacing * 4
			targetLateral = playerLateral + formation[2] * Highway.LaneWidth
		end
		-- Skill by tier (County easy, Sheriff normal, State hard; SWAT/Army on top):
		-- good drivers aim where you're swerving to (Predict), sloppy ones weave (Wobble)
		-- and react late (Reaction). PIT pushes and box-ins stay precise.
		if not slot and not cruiser.pushing and mode ~= "Pit" and mode ~= "Slam" then
			targetLateral += playerSideways * (agency.Predict or 0)
			local wobble = agency.Wobble or 0
			if wobble > 0 then
				targetLateral += math.sin(now * (agency.WobbleRate or 0.9) + cruiser.slot * 1.7) * wobble
			end
			local reaction = agency.Reaction or 0
			if reaction > 0 then
				local lag = cruiser.lagLateral or targetLateral
				lag += (targetLateral - lag) * math.clamp(TICK / reaction, 0, 1)
				cruiser.lagLateral = lag
				targetLateral = lag
			end
		else
			cruiser.lagLateral = nil
		end
		-- Spacing: push away from cruisers that are too close (half as hard in a box-in,
		-- where the slots already keep them apart).
		local sepAlong, sepLateral = 0, 0
		-- Adaptive cruise: never close on a cruiser in its path faster than it can stop
		-- behind it (play-test 2026-11-25: a cop catching up at full speed rear-ended one
		-- holding formation and both wrecked).
		local followCap = math.huge
		for _, other in chase.cruisers do
			if other ~= cruiser and other.body.Parent then
				local offset = (position - other.body.Position) * FLAT
				local gap = offset.Magnitude
				if gap > 0.01 and gap < PoliceConfig.SeparationRadius then
					local weight = (1 - gap / PoliceConfig.SeparationRadius) / gap
					sepAlong += offset:Dot(frameForward) * weight
					sepLateral += offset:Dot(frameSide) * weight
				end
				local ahead = -offset:Dot(frameForward)
				if
					ahead > 0
					and ahead < PoliceConfig.FollowCheck
					and math.abs(offset:Dot(frameSide)) < CAR_SIZE.X + 1.5
				then
					local clear = ahead - CAR_SIZE.Z - PoliceConfig.FollowGap
					local otherSpeed = other.body.AssemblyLinearVelocity:Dot(frameForward)
					local cap = otherSpeed + math.max(clear, 0) * PoliceConfig.FollowCloseRate
					-- Heading for another lane (round it to a box slot): may creep on past it,
					-- or a queue of cruisers behind a stopped one never gets round.
					if math.abs(targetLateral - lateral) > CAR_SIZE.X * 0.6 then
						cap = math.max(cap, otherSpeed + PoliceConfig.FollowCreep)
					end
					followCap = math.min(followCap, cap)
				end
			end
		end
		local spacing = if slot then 0.5 else 1
		targetLateral += sepLateral * PoliceConfig.SeparationLateral * spacing
		targetLateral = clampLateral(targetLateral)

		local maxSpeed = PoliceMath.cruiserMaxSpeed(
			PoliceConfig,
			chase.stars,
			maxPlayer,
			cruiser.interceptor,
			playerSpeed,
			playerAlong - along
		)
		if not cruiser.interceptor then
			maxSpeed *= agency.SpeedFactor
		end
		if slot then
			maxSpeed = math.max(maxSpeed * PoliceConfig.SwarmSpeedBoost, playerSpeed * 1.2) -- has to get round them
		end
		maxSpeed = PoliceMath.withCatchUpFloor(
			PoliceConfig,
			chase.stars,
			maxSpeed,
			maxPlayer,
			playerSpeed,
			playerAlong - along
		)
		if chase.ease then
			maxSpeed *= chase.ease.speed
		end
		-- Boxing in a stopped player, a cruiser may turn back towards them (drives the wrong
		-- way for a moment, like real police blocking a car).
		local minSpeed = if boxIn then -PoliceConfig.BoxInReverseSpeed else 0
		local forward = PoliceMath.forwardSpeed(config, playerSpeed, along, targetAlong, maxSpeed, minSpeed)
		forward += sepAlong * PoliceConfig.SeparationSpeed * spacing
		forward = math.min(forward, math.max(followCap, minSpeed))
		if slot and spot and PursuitTactics.parked(slot.x - spot[1], slot.y - spot[2], playerSpeed) then
			cruiser.want = Vector3.zero
			continue
		end
		if cruiser.blocking and spot and PursuitTactics.inFront(spot[1], spot[2], playerHalf, cruiser.half) then
			forward = math.min(forward, holdSpeed)
		end

		-- Steer around traffic. State troopers think they're thinner and also try the
		-- lane lines, so they whiteline between cars; County cops wait for big gaps.
		local mover: PoliceMath.Mover = {
			along = along,
			lateral = lateral,
			halfLength = CAR_SIZE.Z / 2,
			halfWidth = agency.HalfWidth,
		}
		local candidates = if agency.Whiteline then LANE_CENTRES_AND_LINES else LANE_CENTRES
		local steerTo, blocker =
			PoliceMath.dodge(mover, targetLateral, getTrafficObstacles(frame, now), candidates, agency.DodgeLookAhead)
		if blocker then
			local gap = blocker.along - blocker.halfLength - (along + mover.halfLength)
			local allowed = blocker.speed + math.max(gap - PoliceConfig.DodgeBrakeGap, 0) * config.CatchUpGain
			forward = math.min(forward, math.max(allowed, 0))
			-- Stopped behind somebody: roll and steer out into the free lane (keepApart keeps it off them).
			if math.abs(steerTo - lateral) > 3 and forward < 24 and playerSpeed > 40 then
				forward = 24
			end
		end

		-- Pure pursuit: aim at the target lane a speed-scaled distance up the road, so lane
		-- changes are smooth curves. Never ask for more sideways than the forward speed
		-- allows (a crawling car slides over a little, it doesn't turn 90 degrees).
		local lookAhead = math.clamp(
			math.abs(forward) * PoliceConfig.LookAheadTime,
			PoliceConfig.LookAheadMin,
			PoliceConfig.LookAheadMax
		)
		local sideways = (clampLateral(steerTo) - lateral) * math.max(math.abs(forward), 20) / lookAhead
		local sideLimit = math.min(maxSideways, math.abs(forward) * 0.7 + STEER.SlipMax)
		sideways = math.clamp(sideways, -sideLimit, sideLimit)
		-- Road axes at the cruiser itself (the beltway curves); steerCruisers turns this
		-- into the Drive constraint's world plane velocity every frame.
		local ownForward, ownSide = frameDirection(frame, along), frameRight(frame, along)
		cruiser.want = ownForward * forward + ownSide * sideways
	end

	return nearest
end

-- A police car has hit the player's (Abdur 2026-12-31: "ram into the player to try and stop him from
-- moving"): the knock and spin-out of a crash between two players (Client/CarController), and a little damage.
local function ram(player: Player, shove: Vector3, spin: number, mph: number, from: Vector3)
	local remote = ReplicatedStorage.Nafis.Remotes:FindFirstChild("Nafis_PvpCrash")
	if remote and not SafeZones.IsSafe(from) then
		remote:FireClient(player, shove, spin, mph)
		Lethal.Hurt(player, TACTICS.RamDamage, "POLICE", from)
	end
end

-- Cars are solid (Abdur 2026-12-23): a cruiser rolls up to the player and stops there, or lands
-- a hit at the speed its attack allows and keeps its foot down for HitHold. The front car of a box may be
-- slower than the player, only its own movement towards them is limited.
local function limitContact(chase: Chase, cruiser: Cruiser, velocity: Vector3): Vector3
	local target = chase.target
	local body = target and target.body
	if not target or not body or not body.Parent then
		return velocity
	end
	local offset = cruiser.body.Position - body.Position
	local look = body.CFrame.LookVector * FLAT
	if offset.Magnitude > 60 or math.abs(offset.Y) > 5 or look.Magnitude < 0.1 then
		return velocity
	end
	look = look.Unit
	local right = look:Cross(Vector3.yAxis)
	local own = cruiser.body.CFrame.LookVector
	local yaw = math.atan2(own:Dot(right), own:Dot(look))
	local gap, nx, ny = PursuitTactics.gap(offset:Dot(right), offset:Dot(look), yaw, target.half, cruiser.half)
	if cruiser.hitSpeed and gap < 0.5 and not cruiser.touchedAt then
		cruiser.touchedAt = os.clock()
		local mode = cruiser.model:GetAttribute(Names.Attributes.Mode)
		local side = if offset:Dot(right) >= 0 then 1 else -1
		ram(
			target.player,
			-(right * nx + look * ny) * cruiser.hitSpeed * TACTICS.RamShove
				- body.AssemblyLinearVelocity * FLAT * TACTICS.RamSlow,
			-side * (TACTICS.RamSpin[mode] or 0.4),
			math.clamp(Units.StudsPerSecondToMph(cruiser.hitSpeed) * 1.5, 25, 60),
			cruiser.body.Position
		)
	elseif cruiser.blocking and ny > 0 and gap < 1.5 and os.clock() - (cruiser.blockedAt or 0) > TACTICS.BlockEvery then
		-- They run into the car holding the front of the box.
		local closing = (body.AssemblyLinearVelocity - cruiser.body.AssemblyLinearVelocity):Dot(look)
		if closing > 6 then
			cruiser.blockedAt = os.clock()
			ram(target.player, -look * closing * 0.9, 0, math.clamp(closing, 25, 60), cruiser.body.Position)
		end
	end
	local out = right * nx + look * ny
	local relative = if ny > 0 then velocity else velocity - body.AssemblyLinearVelocity * FLAT
	local closing = -relative:Dot(out)
	local allowed = PursuitTactics.closingLimit(
		TACTICS,
		gap,
		if cruiser.touchedAt and os.clock() - cruiser.touchedAt > TACTICS.HitHold then nil else cruiser.hitSpeed
	)
	return if closing > allowed then velocity + out * (closing - allowed) else velocity
end

-- Police cars leave every other car braking room (Abdur 2026-12-24: they used to look out for their
-- own team only and drove through traffic to get to the player). Their own team keeps formation
-- distance; the chased player is limitContact's.
local TRAFFIC_BRAKING = 110 -- studs/s^2 they can shed coming up to traffic
local function keepApart(chase: Chase, cruiser: Cruiser, velocity: Vector3): Vector3
	local body = cruiser.body
	local look = (body.CFrame.LookVector * FLAT).Unit
	local right = look:Cross(Vector3.yAxis)
	local target = chase.target and chase.target.body
	for _, other in CarBoxes.List() do
		if other.model == cruiser.model or (target and other.model.PrimaryPart == target) then
			continue
		end
		local offset = other.position - body.Position
		if offset.Magnitude > 90 or math.abs(offset.Y) > 5 then
			continue
		end
		local heading = other.look
		local yaw = math.atan2(heading:Dot(right), heading:Dot(look))
		local gapX, gapY, sideX, sideY =
			PursuitTactics.gaps(offset:Dot(right), offset:Dot(look), yaw, cruiser.half, other :: any)
		-- A car in the next lane is passed, not braked for (Abdur 2026-12-29: police stood still beside
		-- ordinary traffic): it only limits how far this one may move over.
		local beside = gapX > 0.25 or gapX > gapY
		if beside and gapY > 6 then
			continue
		end
		local gap = if beside then gapX else gapY
		local towards = if beside then right * sideX else look * sideY
		local closing = (velocity - other.velocity):Dot(towards)
		-- (Room to pull out round a car that has stopped.)
		local room = math.max(gap - (if beside then 0.25 elseif other.kind == "Police" then 1 else 7), 0)
		local allowed = if gap < 0
			then math.max(gap * 4, -12) -- pressed into each other: ease out
			elseif other.kind == "Police" and not beside then room * TACTICS.CopClosing
			else math.sqrt(2 * TRAFFIC_BRAKING * room)
		if closing > allowed then
			velocity -= towards * (closing - allowed)
		end
	end
	return velocity
end

-- Every frame: each cruiser drives towards its `want` velocity like a car
-- (PoliceMath.steer): its nose turns with a speed-limited turning circle and the Drive
-- constraint pushes it along that heading, plus a little sideways slide for lane holding.
local function steerCruisers(dt: number)
	for _, chase in chases do
		for _, cruiser in chase.cruisers do
			local body = cruiser.body
			if not body.Parent or cruiser.model:GetAttribute(Contract.Attributes.Wrecked) then
				continue
			end
			local state = cruiser.steer
			if cruiser.hardStop then
				cruiser.hardStop = false
				state.speed = 0
				state.yawRate = 0
			end
			-- Knocked round (a PIT, a crash): carry on from where it points now.
			local look = body.CFrame.LookVector
			if math.abs(look.Y) < 0.8 then
				local actual = math.atan2(look.X, look.Z)
				if math.abs(PoliceMath.wrapAngle(actual - state.yaw)) > STEER.KnockAngle then
					state.yaw = actual
					state.yawRate = 0
					state.speed = body.AssemblyLinearVelocity:Dot((look * FLAT).Unit)
				end
			end
			-- Blown aside by a blast (CrashPhysics): it slides until the driver has it back.
			local blown = os.clock() < (cruiser.model:GetAttribute("BlownUntil") or 0)
			cruiser.drive.Enabled = not blown
			if blown then
				state.speed = body.AssemblyLinearVelocity:Dot((look * FLAT).Unit)
				continue
			end
			local want = cruiser.want
			PoliceMath.steer(STEER, state, want.X, want.Z, dt)
			local heading = Vector3.new(math.sin(state.yaw), 0, math.cos(state.yaw))
			local slide = want - heading * want:Dot(heading)
			if slide.Magnitude > STEER.SlipMax then
				slide = slide.Unit * STEER.SlipMax
			end
			local velocity = keepApart(chase, cruiser, heading * state.speed + slide)
			velocity = limitContact(chase, cruiser, velocity)
			velocity = CityPursuit.StopAtWalls(body, velocity, dt)
			CityPursuit.Climb(body, velocity)
			cruiser.drive.PlaneVelocity = Vector2.new(velocity:Dot(Highway.Direction), velocity:Dot(Highway.GetRight()))
			if cruiser.align then
				cruiser.align.CFrame = CFrame.lookAt(Vector3.zero, heading)
			end
		end
	end
end

-- Is a traffic car on top of, or too close to stop for, a roadblock put at `along` right now?
local ROADBLOCK_PATIENCE = 4 -- seconds to wait for a break in the traffic before it goes up anyway
local function trafficArriving(frame: Frame, along: number): boolean
	for _, box in CarBoxes.List() do
		if box.kind == "Traffic" and math.abs(frameLateral(frame, box.position)) < Highway.GetRoadWidth() / 2 + 2 then
			local ahead = Road.Delta(Road.Locate(box.position), frame.sign * along) * frame.sign
			if ahead > -30 and ahead < 40 + box.speed then
				return true
			end
		end
	end
	return false
end

local function updateRoadblocks(player: Player, chase: Chase, playerBody: BasePart, now: number, offHighway: boolean)
	local playerAlong = frameAlong(chase.frame, playerBody.Position)
	for i = #chase.roadblocks, 1, -1 do
		local roadblock = chase.roadblocks[i]
		local line = roadblock.line
		local passed = if line then pastLine(line, playerBody.Position) > 150 else playerAlong > roadblock.along + 150
		if passed or now - roadblock.spawnedAt > PoliceConfig.RoadblockLifetime then
			destroyRoadblock(roadblock)
			table.remove(chase.roadblocks, i)
		end
	end

	if chase.stars < PoliceConfig.RoadblockFromStars then
		return
	end
	local interval = PoliceConfig.RoadblockInterval * (if chase.hugging then PoliceConfig.HugTrapIntervalScale else 1)
	if now - chase.lastRoadblock < interval - PoliceConfig.TrapWarnSeconds or not trapWarned(chase, "Roadblock", now) then
		return
	elseif trapExpired(chase, "Roadblock", now) then
		chase.lastRoadblock = now
		return
	end
	-- Hugging the edges / off-road: across the player's own line.
	if chase.hugging and spawnHugRoadblock(player, chase, playerBody, now, offHighway) then
		chase.lastRoadblock = now
		chase.soon.Roadblock = nil
		return
	end
	-- Off the highway (city streets, farm lanes, freeways): on the player's road ahead.
	if offHighway then
		if spawnCityRoadblock(player, chase, playerBody, now) then
			chase.lastRoadblock = now
			chase.soon.Roadblock = nil
		else
			chase.lastRoadblock = now - interval + PoliceConfig.TrapWarnSeconds + 1 -- look again in 1 s
		end
		return
	end
	local along = playerAlong + trapAhead(playerBody, PoliceConfig.RoadblockAhead)
	if onHighwayStretch(chase.frame, along) then
		if now - chase.lastRoadblock < interval + ROADBLOCK_PATIENCE and trafficArriving(chase.frame, along) then
			return
		end
		chase.lastRoadblock = now
		chase.soon.Roadblock = nil
		spawnRoadblock(player, chase, along, now)
	end
end

-- Moves every police unit and trap of a chase by `offset` (the highway loop jump), so
-- they keep their place around the player. Works for both loop directions.
local function shiftChase(chase: Chase, offset: Vector3)
	for _, cruiser in chase.cruisers do
		cruiser.model:PivotTo(cruiser.model:GetPivot() + offset)
	end
	local frameShift = chase.frame.sign * offset:Dot(Highway.Direction)
	for _, roadblock in chase.roadblocks do
		for _, model in roadblock.models do
			model:PivotTo(model:GetPivot() + offset)
		end
		roadblock.along += frameShift
		if roadblock.line then
			roadblock.line.point += offset
		end
	end
	for _, spikes in chase.spikes do
		for _, model in spikes.models do
			model:PivotTo(model:GetPivot() + offset)
		end
		spikes.along += frameShift
		if spikes.line then
			spikes.line.point += offset
		end
	end
	chase.lastPosition = nil -- the jump must not cross a line strip
	chase.loopedAt = os.clock()
	-- The jump itself must not count as driving over anything, or as another loop.
	chase.lastAlong = nil
	chase.lastWorldAlong = nil
end

-- Whether a jump in world "along" between two ticks is the highway loop (either way).
local function isLoopJump(delta: number): boolean
	return PoliceMath.isLoopJump(delta, Highway.WrapDistance)
end

-- 7 stars: an army tank parks in the outer lane ahead and shells the road in front of the
-- player (telegraphed; Server/ArmyTank). One at a time, every TankInterval seconds.
local function updateTanks(player: Player, chase: Chase, body: BasePart, now: number, offHighway: boolean)
	local frame = chase.frame
	ArmyTank.Update(player, body, now, function(position)
		return frameAlong(frame, position)
	end, explodeAt, chase.hugging)
	if
		chase.stars < PoliceConfig.TankFromStars
		or now - chase.lastTank < PoliceConfig.TankInterval
		or ArmyTank.Count(player) >= PoliceConfig.TankMax
	then
		return
	end
	if offHighway then
		-- City / countryside: rolls in on the player's road ahead (or any road nearby), facing them.
		local position, direction = CityPursuit.RoadAhead(body, PoliceConfig.TankAhead)
		local facing = if direction then -direction else nil
		if not position then
			position, facing = CityPursuit.SpawnPoint(body)
		end
		if not position or not facing or SafeZones.IsSafe(position) or not clearOfCars(position, 14) then
			chase.lastTank = now - PoliceConfig.TankInterval + 1 -- look again in 1 s
			return
		end
		chase.lastTank = now
		ArmyTank.Spawn(player, position, facing, getFolder())
		eventRemote:FireClient(player, "Tank")
		dispatch(player, chase, "Tank")
		return
	end
	local along = frameAlong(frame, body.Position) + PoliceConfig.TankAhead
	if not onHighwayStretch(frame, along) then
		return
	end
	local position = frameLaneCenter(frame, Highway.LaneCount, along)
	if not isClear(position, 10) then
		return -- traffic in the way right now; try again next tick
	end
	chase.lastTank = now
	ArmyTank.Spawn(player, position, -frameDirection(frame, along), getFolder())
	eventRemote:FireClient(player, "Tank") -- Client/Events: TANK AHEAD banner + camera kick
	dispatch(player, chase, "Tank")
end

-- Velocity of another car: physics, or for server-moved (anchored) cars their Speed
-- attribute along their heading (same as Nafis's CrashPhysics).
local function carVelocity(model: Model, primary: BasePart): Vector3
	if primary.Anchored then
		local speed = model:GetAttribute(Contract.Attributes.Speed)
		return model:GetPivot().LookVector * (if typeof(speed) == "number" then speed else 0)
	end
	return primary.AssemblyLinearVelocity
end

-- The car / roadblock model a touched part belongs to (traffic, police, roadblock parts).
local function crashTarget(part: BasePart, own: Model): Model?
	local node: Instance? = part
	while node and node ~= workspace do
		if node:IsA("Model") and node ~= own then
			if
				CollectionService:HasTag(node, Contract.Tags.TrafficCar)
				or CollectionService:HasTag(node, Names.Tags.PoliceCar)
				or node:GetAttribute(Names.Attributes.Roadblock)
			then
				return node
			end
		end
		node = node.Parent
	end
	return nil
end

local crashParams = OverlapParams.new()
crashParams.FilterType = Enum.RaycastFilterType.Include

-- Did this cruiser just slam into something hard enough to wreck? Wrecks both (the
-- other one credited to the chased player, like a crash they caused) and returns true.
cruiserCrashed = function(player: Player, cruiser: Cruiser): boolean
	local body = cruiser.body
	local velocity = body.AssemblyLinearVelocity
	if Contract.Units.StudsPerSecondToMph(velocity.Magnitude) < PoliceConfig.CruiserCrashMph then
		return false -- too slow to wreck anything, whatever it touches
	end
	if cruiser.model:GetAttribute("Armored") then
		return false -- army trucks plough through traffic and keep chasing
	end
	local include: { Instance } = {}
	for _, tag in { Contract.Tags.TrafficCar, Names.Tags.PoliceCar } do
		for _, model in CollectionService:GetTagged(tag) do
			if model ~= cruiser.model then
				table.insert(include, model)
			end
		end
	end
	local folder = workspace:FindFirstChild("Abdur")
	local policeFolder = folder and folder:FindFirstChild("Police")
	if policeFolder then
		table.insert(include, policeFolder) -- roadblocks and sawhorses
	end
	crashParams.FilterDescendantsInstances = include
	local box, size = cruiser.model:GetBoundingBox()
	for _, part in workspace:GetPartBoundsInBox(box, size + Vector3.new(0.6, 0, 0.6), crashParams) do
		local other = crashTarget(part, cruiser.model)
		local primary = other and (other.PrimaryPart or other:FindFirstChildWhichIsA("BasePart", true))
		if other and primary then
			local relative = velocity - carVelocity(other, primary)
			if Contract.Units.StudsPerSecondToMph(relative.Magnitude) >= PoliceConfig.CruiserCrashMph then
				other:SetAttribute("BlastSource", player.UserId)
				cruiser.model:SetAttribute("BlastSource", player.UserId)
				if not other:GetAttribute(Contract.Attributes.Wrecked) and not other:GetAttribute("Armored") then
					Contract.WreckCar(other, velocity)
				end
				Contract.WreckCar(cruiser.model, velocity * 0.6)
				return true
			end
		end
	end
	return false
end

local KEEP_ON_TURN = 260 -- studs: cruisers this close follow the player onto another carriageway
local trapParams = RaycastParams.new()
trapParams.FilterType = Enum.RaycastFilterType.Exclude
trapParams.RespectCanCollide = true

-- Is something solid close in front of the car and close behind it?
local function trapped(car: Model): boolean
	local mine: CarBoxes.Box? = nil
	for _, box in CarBoxes.List() do
		if box.model == car then
			mine = box
		end
	end
	if not mine then
		return false
	end
	trapParams.FilterDescendantsInstances = { car }
	local gap = PoliceConfig.TrappedGap
	for _, way in { 1, -1 } do
		local blocked = workspace:Raycast(mine.position, mine.look * way * (mine.halfLength + gap), trapParams) ~= nil
		for _, box in CarBoxes.List() do
			blocked = blocked
				or box ~= mine
					and math.abs(box.position.Y - mine.position.Y) < 7
					and CarBoxes.Overlaps(mine.position + mine.look * way * gap, mine.look, mine.halfWidth * 0.8, mine.halfLength, box)
		end
		if not blocked then
			return false
		end
	end
	return true
end

-- The arrest meter fills only for a real arrest: an armed officer on foot beside the car, or no way out.
local function beingArrested(chase: Chase, car: Model, nearest: number): boolean
	for _, cruiser in chase.cruisers do
		if cruiser.officer and cruiser.officer.atCar then
			return true
		end
	end
	return nearest <= PoliceConfig.BustDistance and trapped(car)
end

local function updatePlayer(player: Player, chase: Chase, now: number)
	local car, body = getPlayerBody(player)
	if not car or not body then
		chase.lastAlong = nil
		chase.lastWorldAlong = nil
		if chase.stars > 0 then
			chase.noCarTime += TICK
			if chase.noCarTime >= NO_CAR_GIVE_UP then
				resetAfterDeath(player) -- wrecked / car gone: a fresh run
			end
		end
		return
	end
	chase.noCarTime = 0
	-- Safe havens (spawn lobbies, Nafis's SafeZones): the HUD shows a SAFE ZONE pill.
	-- Not with a supply crate on the roof: parking in one would open it in seconds.
	local safe = SafeZones.IsSafe(body.Position) and not player:GetAttribute("AbdurCrate")
	if player:GetAttribute(Names.Attributes.InSafeZone) ~= safe then
		player:SetAttribute(Names.Attributes.InSafeZone, safe)
	end
	-- Everything this tick measures "along" around the player (continuous across the
	-- beltway seam; on the straight road this is just the plain along).
	local rawAlong = Road.Along(body.Position)
	chase.anchor = if chase.anchor then Road.Unwrap(rawAlong, chase.anchor) else rawAlong
	anchorAlong = chase.anchor

	-- Changing carriageway (U-turn through a gap, exit and re-entry): the traps were placed for
	-- the other direction, so they go. Cruisers right with the player drive on after them (Abdur
	-- 2026-12-24: they all used to vanish at once); those left behind a wall are replaced.
	-- Only on the highway itself: in the city (streets on both sides of it) CityPursuit
	-- drives the cruisers, and the frame keeps its last highway value.
	local offHighway = CityPursuit.PlayerOffHighway(body)
	local frame = if offHighway then chase.frame else frameFor(body.Position)
	if frame ~= chase.frame then
		chase.frame = frame
		chase.lastAlong = nil
		if chase.stars > 0 then
			local left = false
			for i = #chase.cruisers, 1, -1 do
				local cruiser = chase.cruisers[i]
				CityPursuit.Forget(cruiser.model) -- drop its city route
				cruiser.lagLateral = nil
				local offset = cruiser.body.Position - body.Position
				if
					offset.Magnitude > KEEP_ON_TURN
					or math.abs(offset.Y) > 9
					or not CityPursuit.ClearLine(cruiser.body.Position, body.Position)
				then
					left = true
					if cruiser.officer then
						PoliceOfficers.Remove(cruiser.officer)
						cruiser.officer = nil
					end
					FadeOut.Model(cruiser.model)
					table.remove(chase.cruisers, i)
				end
			end
			for _, roadblock in chase.roadblocks do
				destroyRoadblock(roadblock)
			end
			for _, spikes in chase.spikes do
				destroySpikes(spikes)
			end
			table.clear(chase.roadblocks)
			table.clear(chase.spikes)
			chase.respawnAt = math.max(chase.respawnAt, now + 2)
			ArmyTank.Clear(player)
			if left then
				dispatch(player, chase, "UTurn")
			end
		end
	end
	-- Highway loop: if the player jumped by the wrap distance since the last tick, move
	-- the police with them now. The CarTeleported signal can arrive a tick later, and by
	-- then the cruisers would already look "lost" (far beyond LoseDistance) and be
	-- removed, ending the chase as a free escape (found by Nafis's AI, southbound loop).
	-- (The beltway has no wrap teleport, so this only runs on the straight road.)
	local worldAlong = Highway.GetDistanceAlong(body.Position)
	local previousWorld = chase.lastWorldAlong
	chase.lastWorldAlong = worldAlong
	if not Road.IsLoop() and previousWorld and isLoopJump(worldAlong - previousWorld) then
		local offset = Highway.Direction * (worldAlong - previousWorld)
		shiftChase(chase, offset)
		chase.lastWorldAlong = worldAlong
		chase.selfShift = offset
		chase.selfShiftAt = now
	end

	local previousAlong = chase.lastAlong
	chase.lastAlong = frameAlong(frame, body.Position)

	local mph = playerMph(car)
	if chase.stars > 0 and mph > chase.stats.topMph then
		chase.stats.topMph = mph
	end
	if chase.stars > 0 then
		local damage = tonumber(car:GetAttribute(Names.ReadAttributes.Damage)) or 0
		chase.stats.worstDamage = math.max(chase.stats.worstDamage, damage)
		if damage >= PoliceConfig.DispatchSmokingDamage and not chase.saidSmoking then
			chase.saidSmoking = dispatch(player, chase, "Smoking")
		end
		local rain = tonumber(Lighting:GetAttribute(RAIN_ATTRIBUTE)) or 0
		if rain >= PoliceConfig.DispatchRain and not chase.saidRain then
			chase.saidRain = dispatch(player, chase, "Rain")
		end
	end
	if mph > PoliceConfig.SpeedingMph then
		Police.AddHeat(player, PoliceConfig.HeatPerSecondSpeeding * TICK)
	end
	if chase.stars == 0 then
		-- Riding the left shoulder past the traffic gets noticed (Shared/ShoulderRules).
		local riding = mph > ShoulderRules.MinMph and ShoulderRules.IsOn(body.Position)
		chase.shoulderClock = ShoulderRules.Step(chase.shoulderClock, riding, TICK)
		if riding and chase.shoulderClock >= ShoulderRules.Grace then
			Police.AddHeat(player, ShoulderRules.HeatPerSecond * TICK)
			if chase.stars > 0 then
				return -- (the first star: the chase takes over from the next tick)
			end
		end
		-- Not wanted: heat slowly cools, and the HUD heat bar is kept up to date.
		chase.heat = PoliceMath.coolHeat(PoliceConfig, chase.heat, 0, now - chase.lastHeatGain, TICK)
		if chase.heat ~= chase.sentHeat and now - chase.lastHeatSent >= PoliceConfig.HeatSendInterval then
			chase.lastHeatSent = now
			chase.sentHeat = chase.heat
			sendWanted(player, chase)
		end
		return
	end

	-- Edge hugging: sustained time on the lane edge, the shoulder or off any road (not a
	-- brief swerve) flags the player; the traps and the guns then follow them there.
	local onEdge
	if offHighway then
		onEdge = Roads.FindNearestLane(body.Position, PoliceConfig.HugCityLaneReach) == nil
	else
		onEdge = PoliceMath.isEdge(
			frameLateral(frame, body.Position),
			Highway.GetRoadWidth() / 2,
			PoliceConfig.HugEdgeMargin
		)
	end
	local wasHugging = chase.hugging
	chase.hugScore, chase.hugging = PoliceMath.hugStep(
		chase.hugScore,
		chase.hugging,
		onEdge and mph >= PoliceConfig.HugMinMph and not safe,
		TICK,
		PoliceConfig.HugSeconds,
		PoliceConfig.HugDecay
	)
	if chase.hugging ~= wasHugging then
		player:SetAttribute(HUGGING_ATTRIBUTE, chase.hugging)
		if chase.hugging then
			-- Bring the next trap forward so it lands on their line now.
			chase.lastSpike = math.min(chase.lastSpike, now - PoliceConfig.SpikeInterval + 1)
			chase.lastRoadblock = math.min(chase.lastRoadblock, now - PoliceConfig.RoadblockInterval + 2)
		end
	end

	topUpCruisers(chase, body, now)
	local nearest = driveCruisers(player, chase, car, body, now)
	updateRange(player, chase, nearest, now)
	updateRoadblocks(player, chase, body, now, offHighway)
	updateSpikes(player, chase, body, previousAlong, now, offHighway)
	updateTrapNotice(player, chase, now)
	updateTanks(player, chase, body, now, offHighway)
	local airStars = if chase.ease then math.min(chase.stars, chase.ease.airStars) else chase.stars
	Helicopter.Update(player, airStars, body, chase.unseen > 0.5)
	chase.fiveSince = if chase.stars >= 5 then chase.fiveSince or now else nil
	if
		nearest <= PoliceConfig.StarsShowWithin
		or Helicopter.Sees(player, body.Position, PoliceConfig.StarsShowWithin)
		or ArmyTank.Count(player) > 0
		or player:GetAttribute("AbdurUfo") == true
	then
		chase.threatUntil = now + PoliceConfig.StarsShowHold
	end

	-- Megaphone: after you crash, a cruiser right beside you sometimes shouts one order.
	if now >= chase.nextMegaphone and now - chase.crashedAt <= PoliceConfig.MegaphoneAfterCrash then
		local closest, closestDistance = nil, PoliceConfig.MegaphoneRange
		for _, cruiser in chase.cruisers do
			local d = (cruiser.body.Position - body.Position).Magnitude
			if d < closestDistance then
				closest, closestDistance = cruiser, d
			end
		end
		if closest then
			if random:NextNumber() < PoliceConfig.MegaphoneChance then
				local range = PoliceConfig.MegaphoneInterval
				chase.nextMegaphone = now + random:NextNumber(range[1], range[2])
				megaphone(player, closest.model, "Tail")
			else
				chase.nextMegaphone = now + PoliceConfig.MegaphoneRetry
			end
		end
	end

	-- GTA-style safe zones (play-test 2026-11-16: "a safe zone or garage zone that is
	-- safe"): inside one you can't be busted, the cops hold at the edge, and the heat
	-- dies down fast (faster still out of sight). No more ducking into the main menu.
	if chase.stars > 0 and safe then
		chase.bust = 0
		local seen = policeCanSee(player, chase, car, body, offHighway)
		chase.unseen += TICK * (if seen then PoliceConfig.SafeZoneEscapeRateSeen else PoliceConfig.SafeZoneEscapeRate)
		if not chase.saidSafe then
			chase.saidSafe = true
			eventRemote:FireClient(player, "SafeZone")
		end
		if chase.unseen >= PoliceMath.escapeTime(PoliceConfig, chase.stars) then
			escaped(player, chase)
			return
		end
		sendWanted(player, chase)
		return
	end

	if mph < PoliceConfig.ArrestMph and beingArrested(chase, car, nearest) then
		chase.bust += TICK
	else
		chase.bust = math.max(chase.bust - TICK * PoliceConfig.BustRecoverRate, 0)
	end
	if chase.bust >= PoliceConfig.BustTime and now >= chase.bustGraceUntil then
		busted(player, chase)
		return
	end

	local seenNow, inRange = policeCanSee(player, chase, car, body, offHighway)
	if not seenNow then
		-- Hiding: stopped (or crawling) under cover (a garage, a tunnel, a bridge, a car
		-- park) the escape timer runs HideEscapeRate times faster (play-test 2026-11-16).
		-- In a drive-in hideout (Server/Hideouts) you're hiding at any speed, and faster.
		local inHideout = Hideouts.Contains(body.Position)
		local hiding = inHideout or mph < PoliceConfig.HideMaxMph and isUnderCover(car, body)
		local rate = if inHideout
			then PoliceConfig.HideoutEscapeRate
			elseif hiding then PoliceConfig.HideEscapeRate
			elseif now < chase.recklessUntil then PoliceConfig.RecklessEscapeRate
			elseif inRange then PoliceConfig.ZoneEscapeRate
			else 1
		local ease = chase.ease
		if ease then
			local begun = chase.metCops or now - chase.startedAt > ease.arrive
			rate *= if begun then ease.escape else 0
		end
		chase.unseen += TICK * rate
		if hiding and not chase.saidHidden then
			chase.saidHidden = true
			eventRemote:FireClient(player, "Hidden")
		end
		if offHighway and chase.unseen >= PoliceConfig.DispatchLostVisualAfter and not chase.saidLost then
			chase.saidLost = dispatch(player, chase, "LostVisual")
		end
	else
		-- (A mission chase keeps some of the progress when a cop catches a glimpse.)
		chase.metCops = true
		chase.unseen = if chase.ease then math.max(chase.unseen - TICK * chase.ease.drain, 0) else 0
		chase.saidLost = false
	end
	if chase.unseen >= PoliceMath.escapeTime(PoliceConfig, chase.stars) then
		escaped(player, chase)
		return
	end

	-- Survival milestones: "SURVIVED 1:00" pays into the combo.
	local seconds = now - chase.startedAt
	local mark = PoliceMath.survivalMilestone(PoliceConfig.SurvivalMilestones, chase.survived, seconds)
	chase.survived = seconds
	if mark then
		Scoring.Survived(player, mark, mark * PoliceConfig.SurvivalPointsPerSecond)
		-- High wanted levels pay real money (and XP: Progression gives the same amount on
		-- SurviveScored) the longer you last.
		if chase.stars >= PoliceConfig.SurvivalCashFromStars then
			local cash = math.floor(mark * chase.stars * PoliceConfig.SurvivalCashPerStarSecond)
			local xp = math.floor(mark * chase.stars * Config.Progress.XpPerSurvivalStarSecond)
			Contract.AwardCash(player, cash, "earned")
			eventRemote:FireClient(
				player,
				"SurvivalReward",
				{ time = PoliceMath.formatClock(mark), cash = cash, xp = xp }
			)
		end
	end

	sendWanted(player, chase)
end

-- Disguise (play-test 2026-11-16: "disguise yourself"): repainting your car while no cop
-- has eyes on you (for DisguiseUnseen seconds) drops DisguiseStars stars; at low stars
-- that's a clean escape. Server/PaintShop calls this when a paint is put on.
function Police.Disguise(player: Player): boolean
	local chase = chases[player]
	local now = os.clock()
	if not chase or chase.stars == 0 then
		return false
	end
	if chase.unseen < PoliceConfig.DisguiseUnseen or now < (chase.disguiseReady or 0) then
		return false
	end
	chase.disguiseReady = now + PoliceConfig.DisguiseCooldown
	local newStars = chase.stars - PoliceConfig.DisguiseStars
	eventRemote:FireClient(player, "Disguised")
	if newStars <= 0 then
		escaped(player, chase)
	else
		chase.stars = newStars
		chase.heat = PoliceConfig.StarHeat[newStars]
		sendWanted(player, chase)
	end
	return true
end

-- Adds heat; raising the star level spawns the extra police straight away.
-- A crash or a walker hit while wanted: witnesses call it in, and the escape timer
-- loses RecklessSetback seconds. Does nothing while not wanted.
function Police.Witnessed(player: Player)
	local chase = chases[player]
	if not chase or chase.stars == 0 then
		return
	end
	chase.unseen = math.max(chase.unseen - PoliceConfig.RecklessSetback, 0)
	chase.recklessUntil = os.clock() + PoliceConfig.RecklessWindow
end

function Police.AddHeat(player: Player, amount: number)
	if amount ~= amount or amount <= 0 then
		return
	end
	local chase = getChase(player)
	local now = os.clock()
	if now < chase.calmUntil then
		return
	end
	chase.heat += amount
	local cap = chase.ease and chase.stars > 0 and PoliceConfig.StarHeat[chase.ease.maxStars + 1]
	if cap then
		chase.heat = math.min(chase.heat, math.max(cap - 1, PoliceConfig.StarHeat[chase.stars]))
	end
	if not lateStarsOpen(chase) then
		-- Up to halfway to star 6 until it opens.
		chase.heat = math.min(chase.heat, (PoliceConfig.StarHeat[5] + PoliceConfig.StarHeat[6]) / 2)
	end
	chase.lastHeatGain = now
	if chase.stars > 0 then
		chase.recklessUntil = now + PoliceConfig.RecklessWindow
	end
	local stars = PoliceMath.starsForHeat(PoliceConfig, chase.heat)
	if stars > chase.stars then
		if chase.stars == 0 then
			chase.unseen = 0
			chase.bust = 0
			chase.lastRoadblock = now
			chase.lastSpike = now
			chase.lastTank = now
			chase.startedAt = now
			chase.survived = 0
			chase.stats = newStats()
			chase.saidSmoking = false
			chase.saidRain = false
			chase.saidLost = false
		end
		local previous = chase.stars
		chase.stars = stars
		Police.StarsChanged:Fire(player, stars)
		chase.respawnAt = now
		-- A trap type that just unlocked comes soon, not a full interval later (play-test
		-- 2026-11-10: at 5 stars, flooring it escaped in 10 s before any trap appeared).
		if previous < PoliceConfig.RoadblockFromStars and stars >= PoliceConfig.RoadblockFromStars then
			chase.lastRoadblock =
				PoliceMath.firstTrapClock(now, PoliceConfig.RoadblockInterval, PoliceConfig.FirstTrapDelay)
		end
		if previous < PoliceConfig.SpikeFromStars and stars >= PoliceConfig.SpikeFromStars then
			chase.lastSpike = PoliceMath.firstTrapClock(now, PoliceConfig.SpikeInterval, PoliceConfig.FirstTrapDelay)
		end
		if previous < PoliceConfig.TankFromStars and stars >= PoliceConfig.TankFromStars then
			chase.lastTank = PoliceMath.firstTrapClock(now, PoliceConfig.TankInterval, PoliceConfig.FirstTrapDelay)
		end
		sendWanted(player, chase)
		if previous > 0 then
			-- dispatch radio (always said); SWAT and the army get their own call-outs
			local kind = if stars >= 7 then "ArmyUp" elseif stars >= 6 then "SwatUp" else "StarUp"
			megaphone(player, nil, kind, chase.frame.name)
			chase.lastDispatch = os.clock()
		end
	end
end

-- Whether the player is flagged as hugging the edges / driving off-road (Escalation's UFO).
function Police.IsHugging(player: Player): boolean
	local chase = chases[player]
	return chase ~= nil and chase.stars > 0 and chase.hugging
end

function Police.GetStars(player: Player): number
	local chase = chases[player]
	return if chase then chase.stars else 0
end

function Police.GetHeat(player: Player): number
	local chase = chases[player]
	return if chase then chase.heat else 0
end

-- 0..1: how close the police are to busting the player right now (0 when not wanted).
-- Server/Unstick refuses a reset while this is above 0, so a reset can't dodge a bust.
function Police.GetBustProgress(player: Player): number
	local chase = chases[player]
	return if chase then math.clamp(chase.bust / PoliceConfig.BustTime, 0, 1) else 0
end

-- Raises the player straight to `stars` (never lowers it). For Studio testing.
function Police.SetStars(player: Player, stars: number): number
	local target = math.clamp(math.floor(stars), 0, PoliceConfig.MaxStars)
	if target > 5 then
		getChase(player).fiveSince = -math.huge
	end
	if target > 0 then
		local needed = PoliceConfig.StarHeat[target] - Police.GetHeat(player)
		if needed > 0 then
			Police.AddHeat(player, needed)
		end
	end
	return Police.GetStars(player)
end

-- Missions: while `stars` is set the player can't get rid of the last `stars` stars (nil = off).
function Police.SetFloor(player: Player, stars: number?)
	local chase = if stars then getChase(player) else chases[player]
	if chase then
		chase.floor = stars
	end
end

-- Missions: cruisers sent in the next `seconds` start `min`..`max` studs away, out of sight.
function Police.SetSpawnRing(player: Player, min: number, max: number, seconds: number)
	getChase(player).ring = { min = min, max = max, untilAt = os.clock() + seconds }
end

-- Missions: how much easier this player's chases are (nil = normal). Stays through escapes.
function Police.SetEase(player: Player, ease: Ease?)
	local chase = if ease then getChase(player) else chases[player]
	if chase then
		chase.ease = ease
		chase.metCops = nil
	end
end

-- Missions: no heat at all for `seconds`, whatever the player does (0 = over).
function Police.SetCalm(player: Player, seconds: number)
	local chase = if seconds > 0 then getChase(player) else chases[player]
	if chase then
		chase.calmUntil = os.clock() + seconds
	end
end

-- Missions: is any police car (anyone's) within `range` of the player's car? With `needSight`
-- it also needs a clear line to it.
function Police.CopNear(player: Player, range: number, needSight: boolean): boolean
	local car, body = getPlayerBody(player)
	if not car or not body then
		return false
	end
	local near = {}
	for _, model in CollectionService:GetTagged(Names.Tags.PoliceCar) do
		local primary = model:IsA("Model") and model.PrimaryPart
		if
			primary
			and model:IsDescendantOf(workspace)
			and not model:GetAttribute(Contract.Attributes.Wrecked)
			and (primary.Position - body.Position).Magnitude <= range
		then
			if not needSight then
				return true
			end
			table.insert(near, { model = model, body = primary })
		end
	end
	return #near > 0 and policeCanSee(player, { cruisers = near, recklessUntil = 0 } :: any, car, body, true)
end

-- Ends a chase with no result (no bank, no bust). For dev tools and edge cases.
function Police.EndChase(player: Player)
	local chase = chases[player]
	if chase then
		clearChase(player, chase)
	end
end

function Police.Start()
	if started then
		return
	end
	started = true

	-- Heat bonus: stunts pay more while wanted (Scoring cannot require Police).
	Scoring.SetStarsSource(Police.GetStars)

	-- Contract v3: Nafis's garage asks this before swapping cars, so a car swap can't be
	-- used to escape a chase.
	Contract.Implement("IsWanted", function(player: Player): boolean
		return Police.GetStars(player) > 0
	end)

	Scoring.ComboCashed:Connect(function(player, _total, count)
		local chase = chases[player]
		if chase and count >= PoliceConfig.DispatchComboCount then
			dispatch(player, chase, "Combo")
		end
	end)
	Scoring.DriftScored:Connect(function(player, points)
		local chase = chases[player]
		if chase and points >= PoliceConfig.DispatchDriftPoints then
			dispatch(player, chase, "Drift")
		end
	end)
	Scoring.NearMissScored:Connect(function(player, points)
		local chase = chases[player]
		if chase and chase.stars > 0 then
			chase.stats.nearMisses += 1
		end
		Police.AddHeat(player, points * PoliceConfig.HeatPerNearMissPoint)
	end)
	Scoring.Crashed:Connect(function(player, kind)
		Police.AddHeat(player, PoliceConfig.HeatPerCrash[kind] or 0)
		Police.Witnessed(player)
	end)

	-- Police on foot are living NPCs (Server/PoliceNpcs). Guards only fire at wanted
	-- players; knocking one down (decided on the server) is a takedown and heat.
	PoliceNpcs.SetWantedCheck(function(player)
		return Police.GetStars(player) > 0
	end)
	PoliceNpcs.Killed:Connect(function(player, _model, _kind)
		if not player.Parent then
			return
		end
		Scoring.Takedown(player, "Officer")
		Police.AddHeat(player, PoliceConfig.HeatPerOfficer)
		Police.Witnessed(player)
	end)
	PoliceNpcs.Start()

	ArmyTank.Destroyed:Connect(function(player)
		local chase = chases[player]
		if chase then
			chase.lastTank = os.clock() -- a full TankInterval before the next
		end
	end)

	-- The highway loop moves the player back; move their police with them.
	-- The police tick may notice the loop jump first (it shifts the police itself, see
	-- updatePlayer); then this signal must not shift them a second time.
	Contract.CarTeleported:Connect(function(player, offset)
		local chase = chases[player]
		if not chase then
			return
		end
		local selfShift = chase.selfShift
		chase.selfShift = nil
		if selfShift and os.clock() - chase.selfShiftAt < 3 and (selfShift - offset).Magnitude < 200 then
			return -- already moved with the player
		end
		shiftChase(chase, offset)
	end)

	Players.PlayerRemoving:Connect(function(player)
		local chase = chases[player]
		if chase then
			clearChase(player, chase)
			chases[player] = nil
		end
	end)

	-- A death resets the chase right away (the no-car timeout in updatePlayer is the backstop).
	local function watchDeaths(player: Player)
		local function onCharacter(character: Model)
			local humanoid = character:WaitForChild("Humanoid", 10)
			if humanoid and humanoid:IsA("Humanoid") then
				humanoid.Died:Connect(function()
					resetAfterDeath(player)
				end)
			end
		end
		player.CharacterAdded:Connect(onCharacter)
		if player.Character then
			task.spawn(onCharacter, player.Character)
		end
	end
	Players.PlayerAdded:Connect(watchDeaths)
	for _, player in Players:GetPlayers() do
		watchDeaths(player)
	end

	-- Wall hits and crashes set the swarm off (driveCruisers).
	Contract.Crash:Connect(function(player)
		local chase = chases[player]
		if chase then
			chase.crashedAt = os.clock()
		end
	end)

	local elapsed = 0
	local solidsAt = -math.huge
	RunService.Heartbeat:Connect(function(dt)
		if os.clock() - solidsAt > 0.5 then
			solidsAt = os.clock()
			CityPursuit.RefreshSolids()
		end
		steerCruisers(dt)
		elapsed += dt
		if elapsed < TICK then
			return
		end
		elapsed = 0
		local now = os.clock()
		for _, player in Players:GetPlayers() do
			updatePlayer(player, getChase(player), now)
		end
	end)
end

return Police
