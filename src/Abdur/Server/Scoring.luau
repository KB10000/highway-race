--!strict
-- Near-miss scoring (server-authoritative).
--
-- Listens to Contract.NearMiss / Contract.Crash (fired by Nafis's traffic and car code),
-- builds combos, and keeps each player's unbanked run score. Police calls Bank() on
-- an escape and LoseRun() on a bust. Clients only receive state for the HUD.
-- The run rules themselves (combo, lane split, bank, bust) live in ScoreMath so Lune
-- can test them; this module wires them to Roblox events and remotes.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local Signal = require(ReplicatedStorage.Shared.Signal)
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Config = require(AbdurShared.Config)
local Names = require(AbdurShared.Names)
local ScoreMath = require(AbdurShared.ScoreMath)
local PoliceMath = require(AbdurShared.PoliceMath)

local Highway = Contract.Highway
local Road = require(AbdurShared.Road)
local ShoulderRules = require(AbdurShared:WaitForChild("ShoulderRules"))
local Units = Contract.Units
local ScoringConfig = Config.Scoring

local remotes = AbdurShared:WaitForChild("Remotes")
local scoreStateRemote = remotes:WaitForChild(Names.Remotes.ScoreState) :: RemoteEvent
local scorePopupRemote = remotes:WaitForChild(Names.Remotes.ScorePopup) :: RemoteEvent

export type CrashKind = "TrafficCar" | "PoliceCar" | "PlayerCar" | "Barrier" | "Other"

-- Checked in order; the first tag found on the hit part or an ancestor wins.
local CRASH_TAGS: { { tag: string, kind: CrashKind } } = {
	{ tag = Names.Tags.PoliceCar, kind = "PoliceCar" },
	{ tag = Contract.Tags.TrafficCar, kind = "TrafficCar" },
	{ tag = Contract.Tags.PlayerCar, kind = "PlayerCar" },
	{ tag = Names.ReadTags.Barrier, kind = "Barrier" },
}

local Scoring = {}

-- Server-side signals for police heat and other Abdur systems.
Scoring.NearMissScored = Signal.new() :: Signal.Signal<Player, number, number> -- (player, points, mph)
Scoring.ComboCashed = Signal.new() :: Signal.Signal<Player, number, number> -- (player, total, comboCount)
Scoring.Crashed = Signal.new() :: Signal.Signal<Player, CrashKind> -- (player, what was hit)
Scoring.DriftScored = Signal.new() :: Signal.Signal<Player, number> -- (player, points of a finished drift)
Scoring.TakedownScored = Signal.new() :: Signal.Signal<Player, number, string, number> -- (player, points, kind, chain length)
Scoring.Banked = Signal.new() :: Signal.Signal<Player, number, number> -- (player, cash, score banked)
Scoring.SmashScored = Signal.new() :: Signal.Signal<Player> -- (player) a street prop smashed
Scoring.JumpScored = Signal.new() :: Signal.Signal<Player, number> -- (player, air time s)
Scoring.SurviveScored = Signal.new() :: Signal.Signal<Player, number> -- (player, chase seconds milestone)

local runs: { [Player]: ScoreMath.RunState } = {}

-- Base points this run by source (NearMiss, Drift, Takedown, Boom, Smash, Air), for the
-- end-of-chase breakdown. Police takes (and clears) it when a chase ends.
local breakdowns: { [Player]: { [string]: number } } = {}
local function tally(player: Player, kind: string, points: number)
	local entry = breakdowns[player] or {}
	breakdowns[player] = entry
	entry[kind] = (entry[kind] or 0) + points
end
local started = false

local function getRun(player: Player): ScoreMath.RunState
	local run = runs[player]
	if not run then
		run = ScoreMath.newRun()
		-- Late signals for a player who already left get a throwaway run (no leak).
		if player.Parent then
			runs[player] = run
		end
	end
	return run
end

-- Drifts in progress, per player (see sampleDrifts).
local drifts: { [Player]: ScoreMath.DriftState } = {}

-- Points of the drift in progress once it's long enough to count, else 0 (live HUD).
local function liveDriftPoints(player: Player): number
	local drift = drifts[player]
	if drift and drift.active and drift.time >= ScoringConfig.DriftMinTime then
		return math.floor(drift.points)
	end
	return 0
end

local function sendState(player: Player, run: ScoreMath.RunState)
	local payload: Names.ScoreState = {
		driftPoints = liveDriftPoints(player),
		runScore = run.runScore,
		comboPoints = run.comboPoints,
		comboCount = run.comboCount,
		multiplier = ScoreMath.multiplier(ScoringConfig, run.comboCount),
		comboTimeLeft = math.max(run.comboExpiresAt - os.clock(), 0),
		comboWindow = ScoringConfig.ComboWindow,
	}
	scoreStateRemote:FireClient(player, payload)
end

-- Heat bonus: Police hands over its star lookup (Scoring can't require Police, which
-- requires Scoring). Stunts pay x(1 + stars * HeatBonusPerStar) while wanted.
local getStars: ((Player) -> number)? = nil
function Scoring.SetStarsSource(source: (Player) -> number)
	getStars = source
end

-- `points` with the heat bonus, and `labels` with "WANTED xN" added when it applies.
local function heated(player: Player, points: number, labels: { string }?): (number, { string })
	local out = if labels then table.clone(labels) else {}
	local stars = if getStars then getStars(player) else 0
	local bonus, label = ScoreMath.applyHeat(ScoringConfig, points, stars)
	if label then
		table.insert(out, label)
	end
	return bonus, out
end

local function sendPopup(player: Player, kind: Names.PopupKind, points: number, labels: { string }?)
	local payload: Names.ScorePopup = { kind = kind, points = points, labels = labels or {} }
	scorePopupRemote:FireClient(player, payload)
end

-- Refills the player's nitro (contract v5, Nafis N4) as a reward for risky driving.
local function addNitro(player: Player, amount: number)
	if amount > 0 then
		pcall(Contract.AddNitro, player, amount)
	end
end

-- Announces a combo that just cashed in (popup for real combos, signal for police).
local function announceCombo(player: Player, total: number, count: number)
	if count == 0 then
		return
	end
	if count > 1 then
		sendPopup(player, "Combo", total, { `COMBO x{count}` })
	end
	Scoring.ComboCashed:Fire(player, total, count)
end

-- Which side of the player's car a traffic car is on: -1 left, 1 right.
local function sideOf(playerCar: Model, trafficCar: Model): number
	local offset = Road.Lateral(trafficCar:GetPivot().Position) - Road.Lateral(playerCar:GetPivot().Position)
	return if offset < 0 then -1 else 1
end

local function classifyHit(hitPart: Instance): CrashKind
	local current: Instance? = hitPart
	while current and current ~= workspace do
		for _, entry in CRASH_TAGS do
			if CollectionService:HasTag(current, entry.tag) then
				return entry.kind
			end
		end
		current = current.Parent
	end
	return "Other"
end

-- SLINGSHOT: when each player was last in another car's wake (Nafis's slipstream, same
-- geometry as his CarController; his "Slipstream" attribute is client-set, so the server
-- checks for itself). Sampled with the drifts.
local lastWake: { [Player]: number } = {}
local WAKE_TAGS = { Contract.Tags.TrafficCar, Names.Tags.PoliceCar }

local function sampleWake(player: Player, body: BasePart, mph: number, now: number)
	if mph <= ScoringConfig.SlipstreamMinMph then
		return
	end
	local look = body.CFrame.LookVector
	for _, tag in WAKE_TAGS do
		for _, other in CollectionService:GetTagged(tag) do
			local otherBody = other:IsA("Model") and other.PrimaryPart
			if otherBody then
				local offset = otherBody.Position - body.Position
				local ahead = offset:Dot(look)
				if ScoreMath.inWake(ScoringConfig, ahead, (offset - look * ahead).Magnitude, mph) then
					lastWake[player] = now
					return
				end
			end
		end
	end
end

-- Seconds each player has been riding the left shoulder (Shared/ShoulderRules).
local shoulderClock: { [Player]: number } = {}

local function onNearMiss(player: Player, trafficCar: Model, distance: number)
	local playerCar = Contract.GetPlayerCar(player)
	if not playerCar or not trafficCar.Parent then
		return
	end
	if (shoulderClock[player] or 0) >= ShoulderRules.Grace then
		return -- no points for passing everybody on the shoulder
	end

	local speed = playerCar:GetAttribute(Contract.Attributes.Speed)
	local mph = Units.StudsPerSecondToMph(if typeof(speed) == "number" then speed else 0)
	if mph < ScoringConfig.MinMph then
		return
	end

	local run = getRun(player)
	local now = os.clock()
	local side = sideOf(playerCar, trafficCar)
	local lane = Highway.GetLane(trafficCar:GetPivot().Position)
	local flags = {
		laneSplit = ScoreMath.isLaneSplit(ScoringConfig, run, now, side, trafficCar),
		oncoming = lane ~= nil and Highway.IsOncomingLane(lane),
	}

	local points, labels = ScoreMath.nearMissPoints(ScoringConfig, mph, distance, flags)
	if points <= 0 then
		return
	end
	-- Slung out of a slipstream into this pass.
	if ScoreMath.isSlingshot(ScoringConfig, lastWake[player], now) then
		lastWake[player] = nil -- one SLINGSHOT per draft
		points = math.floor(points * ScoringConfig.SlingshotMultiplier / 10 + 0.5) * 10
		table.insert(labels, "SLINGSHOT")
	end

	local scored, shown = heated(player, points, labels)
	local cashedTotal, cashedCount = ScoreMath.addNearMiss(ScoringConfig, run, now, scored, side, trafficCar)
	tally(player, "NearMiss", scored)
	announceCombo(player, cashedTotal, cashedCount)
	sendPopup(player, "NearMiss", scored, shown)
	sendState(player, run)
	Scoring.NearMissScored:Fire(player, points, mph)
	addNitro(player, ScoringConfig.NitroPerNearMiss)
end

-- Drifting: the server samples each player's car (its replicated velocity) a few times
-- a second; a finished drift scores a popup and joins the near-miss combo.
local DRIFT_STEP = 1 / ScoringConfig.DriftSampleRate
local driftClock = 0
local driftShown: { [Player]: boolean } = {} -- the HUD is showing a live drift counter

local function sampleDrifts(now: number)
	for _, player in Players:GetPlayers() do
		local drift = drifts[player]
		if not drift then
			drift = ScoreMath.newDrift()
			drifts[player] = drift
		end
		local car = Contract.GetPlayerCar(player)
		local body = car and car.PrimaryPart
		local ended, points = false, 0
		if not car or not body or car:GetAttribute(Contract.Attributes.Wrecked) then
			ScoreMath.loseDrift(drift)
		else
			local localVelocity = body.CFrame:VectorToObjectSpace(body.AssemblyLinearVelocity)
			local mph = Units.StudsPerSecondToMph(Vector2.new(localVelocity.X, localVelocity.Z).Magnitude)
			local slip = ScoreMath.slipAngle(localVelocity.X, -localVelocity.Z)
			ended, points = ScoreMath.stepDrift(ScoringConfig, drift, DRIFT_STEP, now, mph, slip)
			sampleWake(player, body, mph, now)
			shoulderClock[player] = ShoulderRules.Step(
				shoulderClock[player] or 0,
				mph > ShoulderRules.MinMph and ShoulderRules.IsOn(body.Position),
				DRIFT_STEP
			)
		end
		local run = getRun(player)
		if ended and points > 0 then
			local scored, shown = heated(player, points)
			local cashedTotal, cashedCount = ScoreMath.addDrift(ScoringConfig, run, now, scored)
			tally(player, "Drift", scored)
			announceCombo(player, cashedTotal, cashedCount)
			sendPopup(player, "Drift", scored, shown)
			Scoring.DriftScored:Fire(player, points)
			addNitro(player, math.min(points * ScoringConfig.NitroPerDriftPoint, 0.35))
		end
		-- Live counter: update the HUD every sample while a drift counts, and once more
		-- when it stops showing.
		local showing = liveDriftPoints(player) > 0
		if showing or driftShown[player] or (ended and points > 0) then
			sendState(player, run)
		end
		driftShown[player] = showing
	end
end

local function onCrash(player: Player, hitPart: BasePart)
	local kind = classifyHit(hitPart)
	local drift = drifts[player]
	if drift then
		ScoreMath.loseDrift(drift)
	end
	local run = getRun(player)
	if run.comboCount > 0 then
		local lost = ScoreMath.crash(run)
		sendPopup(player, "ComboLost", lost, { "CRASH" })
		sendState(player, run)
	end
	Scoring.Crashed:Fire(player, kind)
end

-- A police car the player wrecked (called by Police). `kind` = agency, "Interceptor",
-- "Swat" or "Army" (Config.Scoring.TakedownPoints). Joins the combo like a drift.
-- Multi-takedown chains: { at = os.clock() of the last takedown, chain = its length }.
local takedownChains: { [Player]: { at: number, chain: number } } = {}

function Scoring.Takedown(player: Player, kind: string)
	local run = getRun(player)
	local now = os.clock()
	local last = takedownChains[player]
	local chain, multiplier, chainLabel =
		ScoreMath.takedownChain(ScoringConfig, last and last.at, if last then last.chain else 0, now)
	takedownChains[player] = { at = now, chain = chain }
	local points = math.floor((ScoringConfig.TakedownPoints[kind] or 500) * multiplier / 10 + 0.5) * 10
	local cashedTotal, cashedCount = ScoreMath.addBonus(ScoringConfig, run, now, points)
	tally(player, "Takedown", points)
	announceCombo(player, cashedTotal, cashedCount)
	sendPopup(player, "Takedown", points, { chainLabel or string.upper(kind) })
	sendState(player, run)
	-- A cash bounty at once (decided on the server: Police / PoliceNpcs call this).
	local bounty = ScoringConfig.TakedownCash[kind] or ScoringConfig.TakedownCash.Default
	if bounty > 0 then
		Contract.AwardCash(player, math.floor(bounty * multiplier), "earned")
	end
	Scoring.TakedownScored:Fire(player, points, kind, chain)
	addNitro(player, ScoringConfig.NitroPerTakedown)
end

-- The player's car knocked a walker flying (Client/CityLife reports it, Main.server checks
-- it). Scores like a street prop: joins the combo, popup "PEDESTRIAN".
function Scoring.PedestrianHit(player: Player)
	local run = getRun(player)
	local points, labels = heated(player, ScoringConfig.PedestrianPoints, { "PEDESTRIAN" })
	local cashedTotal, cashedCount = ScoreMath.addBonus(ScoringConfig, run, os.clock(), points)
	tally(player, "Smash", points)
	announceCombo(player, cashedTotal, cashedCount)
	sendPopup(player, "Smash", points, labels)
	sendState(player, run)
	addNitro(player, ScoringConfig.NitroPerSmash)
	Scoring.SmashScored:Fire(player)
end

-- Nitro demolition (Server/NitroDemolition): blasted straight through a traffic car.
-- A big BOOM popup (screen flash + bass on the client), joins the combo.
function Scoring.Demolished(player: Player)
	local run = getRun(player)
	local points, labels = heated(player, ScoringConfig.DemolitionPoints, { "DEMOLITION" })
	local cashedTotal, cashedCount = ScoreMath.addBonus(ScoringConfig, run, os.clock(), points)
	tally(player, "Boom", points)
	announceCombo(player, cashedTotal, cashedCount)
	sendPopup(player, "Boom", points, labels)
	sendState(player, run)
	Scoring.SmashScored:Fire(player)
end

-- Base points per source since the last call (and clears them): the chase card breakdown.
-- Police: the player has stayed wanted for `seconds` (a survival milestone).
function Scoring.Survived(player: Player, seconds: number, basePoints: number)
	local run = getRun(player)
	local points, shown = heated(player, basePoints, { PoliceMath.formatClock(seconds) })
	local cashedTotal, cashedCount = ScoreMath.addBonus(ScoringConfig, run, os.clock(), points)
	tally(player, "Survive", points)
	announceCombo(player, cashedTotal, cashedCount)
	sendPopup(player, "Survive", points, shown)
	Scoring.SurviveScored:Fire(player, seconds)
	sendState(player, run)
end

function Scoring.TakeBreakdown(player: Player): { [string]: number }
	local entry = breakdowns[player] or {}
	breakdowns[player] = nil
	return entry
end

-- Shows a one-off callout on the player's HUD (e.g. "Spiked" from police).
function Scoring.ShowPopup(player: Player, kind: Names.PopupKind, points: number?, labels: { string }?)
	sendPopup(player, kind, points or 0, labels)
end

-- Unbanked score for this run (not counting the active combo).
function Scoring.GetRunScore(player: Player): number
	local run = runs[player]
	return if run then run.runScore else 0
end

-- Whether the player has an active combo.
function Scoring.HasCombo(player: Player): boolean
	local run = runs[player]
	return run ~= nil and run.comboCount > 0
end

-- Banks the run (active combo included) as cash, plus `bonusCash`. Called by police on
-- an escape. Returns the cash awarded.
function Scoring.Bank(player: Player, bonusCash: number?): number
	local run = getRun(player)
	local cash, banked, comboTotal, comboCount = ScoreMath.bank(ScoringConfig, run, bonusCash)
	announceCombo(player, comboTotal, comboCount)
	sendState(player, run)
	if cash > 0 then
		Contract.AwardCash(player, cash, "earned")
		sendPopup(player, "Banked", cash, { `BANKED {banked}` })
		Scoring.Banked:Fire(player, cash, banked)
	end
	return cash
end

-- Throws away the unbanked run and the active combo. Called by police on a bust.
-- Returns the score that was lost.
function Scoring.LoseRun(player: Player): number
	local run = getRun(player)
	local lost = ScoreMath.loseRun(run)
	sendState(player, run)
	if lost > 0 then
		sendPopup(player, "RunLost", lost)
	end
	return lost
end

function Scoring.Start()
	if started then
		return
	end
	started = true

	Contract.NearMiss:Connect(onNearMiss)
	Contract.Crash:Connect(onCrash)
	-- Contract v5: a traffic car the player blew up (wreck fire, chain explosion) scores
	-- "BOOM!" into the combo. Police explosions score as takedowns instead (Police).
	-- Contract v5.1: smashing street props and big jumps score into the combo too.
	Contract.PropSmashed:Connect(function(player: Player, prop: Model)
		if not player.Parent then
			return
		end
		-- A fuel pump (Nafis's fuel stations) blows up: a big BOOM instead of a smash.
		local pump = typeof(prop) == "Instance" and prop.Name == "FuelPump"
		local run = getRun(player)
		local points, shown = heated(player, if pump then ScoringConfig.FuelPumpPoints else ScoringConfig.SmashPoints)
		local cashedTotal, cashedCount = ScoreMath.addBonus(ScoringConfig, run, os.clock(), points)
		tally(player, if pump then "Boom" else "Smash", points)
		announceCombo(player, cashedTotal, cashedCount)
		sendPopup(player, if pump then "Boom" else "Smash", points, shown)
		sendState(player, run)
		addNitro(player, if pump then ScoringConfig.NitroPerTakedown else ScoringConfig.NitroPerSmash)
		Scoring.SmashScored:Fire(player)
	end)
	Contract.CarJumped:Connect(function(player: Player, airTime: number, distance: number)
		if not player.Parent or typeof(airTime) ~= "number" or airTime ~= airTime then
			return
		end
		local seconds = math.clamp(airTime, 0, 6)
		local points = math.floor(ScoringConfig.AirPointsPerSecond * seconds ^ 1.5 / 10 + 0.5) * 10
		if points <= 0 then
			return
		end
		local run = getRun(player)
		local shown
		points, shown = heated(player, points, { string.format("%.1f s", seconds), string.format("%d m traveled", math.round(distance * 0.28)) })
		local cashedTotal, cashedCount = ScoreMath.addBonus(ScoringConfig, run, os.clock(), points)
		tally(player, "Air", points)
		announceCombo(player, cashedTotal, cashedCount)
		sendPopup(player, "Air", points, shown)
		sendState(player, run)
		addNitro(player, ScoringConfig.NitroPerJump)
		Scoring.JumpScored:Fire(player, seconds)
	end)
	Contract.CarExploded:Connect(function(model: Model, source: Player?)
		if
			typeof(source) == "Instance"
			and source:IsA("Player")
			and source.Parent
			and not CollectionService:HasTag(model, Names.Tags.PoliceCar)
		then
			local run = getRun(source)
			local points, shown = heated(source, ScoringConfig.ExplosionPoints)
			local cashedTotal, cashedCount = ScoreMath.addBonus(ScoringConfig, run, os.clock(), points)
			tally(source, "Boom", points)
			announceCombo(source, cashedTotal, cashedCount)
			sendPopup(source, "Boom", points, shown)
			addNitro(source, ScoringConfig.NitroPerTakedown * 0.5)
			sendState(source, run)
		end
	end)

	Players.PlayerAdded:Connect(function(player)
		sendState(player, getRun(player))
	end)
	Players.PlayerRemoving:Connect(function(player)
		runs[player] = nil
		breakdowns[player] = nil
		shoulderClock[player] = nil
		drifts[player] = nil
		lastWake[player] = nil
		takedownChains[player] = nil
		driftShown[player] = nil
	end)

	RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		driftClock += dt
		if driftClock >= DRIFT_STEP then
			driftClock = math.min(driftClock - DRIFT_STEP, DRIFT_STEP)
			sampleDrifts(now)
		end
		for player, run in runs do
			if ScoreMath.comboExpired(run, now) then
				local total, count = ScoreMath.cashInCombo(ScoringConfig, run)
				announceCombo(player, total, count)
				-- No police on you: a clean combo is cash at once. In a chase it stays at risk.
				if getStars and getStars(player) == 0 and not player:GetAttribute("Prologue") then
					Scoring.Bank(player)
				else
					sendState(player, run)
				end
			end
		end
	end)
end

return Scoring
