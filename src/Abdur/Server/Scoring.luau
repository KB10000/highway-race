--!strict
-- Near-miss scoring (server-authoritative).
--
-- Listens to Contract.NearMiss / Contract.Crash (fired by Nafis's traffic and car code),
-- builds combos, and keeps each player's unbanked run score. Police calls Bank() on
-- an escape and LoseRun() on a bust. Clients only receive state for the HUD.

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

local Highway = Contract.Highway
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

type LastMiss = {
	time: number,
	side: number, -- -1 = traffic car was on the left, 1 = on the right
	car: Model,
}

type PlayerState = {
	runScore: number,
	comboPoints: number,
	comboCount: number,
	comboExpiresAt: number,
	lastMiss: LastMiss?,
}

local Scoring = {}

-- Server-side signals for police heat and other Abdur systems.
Scoring.NearMissScored = Signal.new() :: Signal.Signal<Player, number, number> -- (player, points, mph)
Scoring.ComboCashed = Signal.new() :: Signal.Signal<Player, number, number> -- (player, total, comboCount)
Scoring.Crashed = Signal.new() :: Signal.Signal<Player, CrashKind> -- (player, what was hit)

local states: { [Player]: PlayerState } = {}
local started = false

local function getState(player: Player): PlayerState
	local state = states[player]
	if not state then
		state = {
			runScore = 0,
			comboPoints = 0,
			comboCount = 0,
			comboExpiresAt = 0,
			lastMiss = nil,
		}
		states[player] = state
	end
	return state
end

local function sendState(player: Player, state: PlayerState)
	local payload: Names.ScoreState = {
		runScore = state.runScore,
		comboPoints = state.comboPoints,
		comboCount = state.comboCount,
		multiplier = ScoreMath.multiplier(ScoringConfig, state.comboCount),
		comboTimeLeft = math.max(state.comboExpiresAt - os.clock(), 0),
		comboWindow = ScoringConfig.ComboWindow,
	}
	scoreStateRemote:FireClient(player, payload)
end

local function sendPopup(player: Player, kind: Names.PopupKind, points: number, labels: { string }?)
	local payload: Names.ScorePopup = { kind = kind, points = points, labels = labels or {} }
	scorePopupRemote:FireClient(player, payload)
end

local function clearCombo(state: PlayerState)
	state.comboPoints = 0
	state.comboCount = 0
	state.comboExpiresAt = 0
	state.lastMiss = nil
end

-- Adds the active combo (with its multiplier) to the run score.
local function cashInCombo(player: Player, state: PlayerState)
	if state.comboCount == 0 then
		return
	end
	local total = ScoreMath.comboTotal(ScoringConfig, state.comboPoints, state.comboCount)
	local count = state.comboCount
	state.runScore += total
	clearCombo(state)
	if count > 1 then
		sendPopup(player, "Combo", total, { `COMBO x{count}` })
	end
	sendState(player, state)
	Scoring.ComboCashed:Fire(player, total, count)
end

-- Which side of the player's car a traffic car is on: -1 left, 1 right.
local function sideOf(playerCar: Model, trafficCar: Model): number
	local offset = Highway.GetLateralOffset(trafficCar:GetPivot().Position)
		- Highway.GetLateralOffset(playerCar:GetPivot().Position)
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

local function onNearMiss(player: Player, trafficCar: Model, distance: number)
	local playerCar = Contract.GetPlayerCar(player)
	if not playerCar or not trafficCar.Parent then
		return
	end

	local speed = playerCar:GetAttribute(Contract.Attributes.Speed)
	local mph = Units.StudsPerSecondToMph(if typeof(speed) == "number" then speed else 0)
	if mph < ScoringConfig.MinMph then
		return
	end

	local state = getState(player)
	local now = os.clock()
	local side = sideOf(playerCar, trafficCar)

	local lastMiss = state.lastMiss
	local laneSplit = lastMiss ~= nil
		and now - lastMiss.time <= ScoringConfig.LaneSplitWindow
		and lastMiss.side ~= side
		and lastMiss.car ~= trafficCar

	local lane = Highway.GetLane(trafficCar:GetPivot().Position)
	local oncoming = lane ~= nil and Highway.IsOncomingLane(lane)

	local points, labels =
		ScoreMath.nearMissPoints(ScoringConfig, mph, distance, { laneSplit = laneSplit, oncoming = oncoming })
	if points <= 0 then
		return
	end

	-- A combo that already timed out (but the loop hasn't seen yet) cashes in first.
	if state.comboCount > 0 and now >= state.comboExpiresAt then
		cashInCombo(player, state)
	end

	state.comboCount += 1
	state.comboPoints += points
	state.comboExpiresAt = now + ScoringConfig.ComboWindow
	state.lastMiss = { time = now, side = side, car = trafficCar }

	sendPopup(player, "NearMiss", points, labels)
	sendState(player, state)
	Scoring.NearMissScored:Fire(player, points, mph)
end

local function onCrash(player: Player, hitPart: BasePart)
	local kind = classifyHit(hitPart)
	local state = getState(player)
	if state.comboCount > 0 then
		local lost = state.comboPoints
		clearCombo(state)
		sendPopup(player, "ComboLost", lost, { "CRASH" })
		sendState(player, state)
	end
	Scoring.Crashed:Fire(player, kind)
end

-- Unbanked score for this run (not counting the active combo).
-- Shows a one-off callout on the player's HUD (e.g. "Spiked" from police).
function Scoring.ShowPopup(player: Player, kind: Names.PopupKind, points: number?, labels: { string }?)
	sendPopup(player, kind, points or 0, labels)
end

function Scoring.GetRunScore(player: Player): number
	local state = states[player]
	return if state then state.runScore else 0
end

-- Whether the player has an active combo.
function Scoring.HasCombo(player: Player): boolean
	local state = states[player]
	return state ~= nil and state.comboCount > 0
end

-- Banks the run (active combo included) as cash, plus `bonusCash`. Called by police on
-- an escape. Returns the cash awarded.
function Scoring.Bank(player: Player, bonusCash: number?): number
	local state = getState(player)
	cashInCombo(player, state)
	local cash = ScoreMath.scoreToCash(ScoringConfig, state.runScore) + math.floor(bonusCash or 0)
	local banked = state.runScore
	state.runScore = 0
	sendState(player, state)
	if cash > 0 then
		Contract.AwardCash(player, cash)
		sendPopup(player, "Banked", cash, { `BANKED {banked}` })
	end
	return cash
end

-- Throws away the unbanked run and the active combo. Called by police on a bust.
-- Returns the score that was lost.
function Scoring.LoseRun(player: Player): number
	local state = getState(player)
	local lost = state.runScore + state.comboPoints
	state.runScore = 0
	clearCombo(state)
	sendState(player, state)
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

	Players.PlayerAdded:Connect(function(player)
		sendState(player, getState(player))
	end)
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
	end)

	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		for player, state in states do
			if state.comboCount > 0 and now >= state.comboExpiresAt then
				cashInCombo(player, state)
			end
		end
	end)
end

return Scoring
