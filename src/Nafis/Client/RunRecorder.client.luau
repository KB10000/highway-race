--!strict
-- Studio-only run recorder: logs every play-test to the Output with the tag "[RunLog]",
-- so the AI can read the run back afterwards (Studio MCP get_console_output) and improve
-- the game from it. Nothing runs in live servers.
--   * a sample every 2 s while driving: mph, along / lateral position, nitro, damage, stars;
--   * events: star changes, score callouts, chase results, wrecks, speed anomalies;
--   * a running summary every 30 s and when the run ends (back to the menu).
-- The server side ("[Contract]" lines from DevLog) covers near misses, crashes, smashes.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

if not RunService:IsStudio() then
	return
end

local Contract = require(ReplicatedStorage.Shared.Contract)
local Highway = Contract.Highway
local Units = Contract.Units

local player = Players.LocalPlayer
local SAMPLE_EVERY, SUMMARY_EVERY = 2, 30
local ANOMALY_MPH = 300 -- above any car's top speed with nitro

local run = {
	started = os.clock(),
	samples = 0,
	topMph = 0,
	mphSum = 0,
	maxStars = 0,
	wrecks = 0,
	popups = 0,
	anomalies = 0,
	startAlong = nil :: number?,
	lastAlong = nil :: number?,
	distance = 0,
}
local stars = 0

local function log(kind: string, text: string)
	print(`[RunLog] t={string.format("%.0f", os.clock() - run.started)} {kind} {text}`)
end

local function compact(value: any): string
	local ok, json = pcall(HttpService.JSONEncode, HttpService, value)
	return if ok then string.sub(json, 1, 160) else tostring(value)
end

local function summary(reason: string)
	if run.samples == 0 then
		return
	end
	log(
		"SUMMARY",
		`({reason}) time={string.format("%.0f", os.clock() - run.started)}s top={math.floor(run.topMph)}mph avg={math.floor(
			run.mphSum / run.samples
		)}mph dist={math.floor(run.distance)}studs maxStars={run.maxStars} wrecks={run.wrecks} callouts={run.popups} anomalies={run.anomalies}`
	)
end

local function reset()
	run.started = os.clock()
	run.samples, run.topMph, run.mphSum, run.maxStars = 0, 0, 0, 0
	run.wrecks, run.popups, run.anomalies, run.distance = 0, 0, 0, 0
	run.startAlong, run.lastAlong = nil, nil
end

-- Abdur's remotes (stars, callouts, chase results).
task.spawn(function()
	local abdur = ReplicatedStorage:WaitForChild("Abdur", 30)
	local remotes = abdur and abdur:WaitForChild("Remotes", 30)
	if not remotes then
		return
	end
	local function listen(name: string, fn: (any) -> ())
		local remote = remotes:WaitForChild(name, 30)
		if remote and remote:IsA("RemoteEvent") then
			remote.OnClientEvent:Connect(fn)
		end
	end
	listen("Abdur_WantedState", function(state)
		local s = if type(state) == "table" and type(state.stars) == "number" then state.stars else 0
		if s ~= stars then
			log("STARS", `{stars} -> {s} agency={state.agency or "-"}`)
			stars = s
			run.maxStars = math.max(run.maxStars, s)
		end
	end)
	listen("Abdur_ScorePopup", function(popup)
		run.popups += 1
		log("CALLOUT", compact(popup))
	end)
	listen("Abdur_ChaseResult", function(result)
		log("CHASE_END", compact(result))
	end)
end)

-- Run boundaries: entering the menu ends a run, leaving it starts one.
player:GetAttributeChangedSignal("InMenu"):Connect(function()
	if player:GetAttribute("InMenu") then
		summary("back to menu")
	else
		reset()
		log("RUN_START", "")
	end
end)

local wreckedSeen = false
local parkedSeen = false
local sinceSample, sinceSummary = 0, 0
RunService.Heartbeat:Connect(function(dt)
	sinceSample += dt
	sinceSummary += dt
	if sinceSample < SAMPLE_EVERY then
		return
	end
	sinceSample = 0
	local car = Contract.GetPlayerCar(player)
	if not car or player:GetAttribute("InMenu") then
		return
	end
	local body = car.PrimaryPart
	if not body then
		return
	end
	local speed = car:GetAttribute(Contract.Attributes.Speed)
	local mph = Units.StudsPerSecondToMph(if type(speed) == "number" then speed else 0)
	local rawMph = Units.StudsPerSecondToMph(body.AssemblyLinearVelocity.Magnitude)
	local along = Highway.GetDistanceAlong(body.Position)
	local lateral = Highway.GetLateralOffset(body.Position)
	local wrecked = car:GetAttribute(Contract.Attributes.Wrecked) == true
	if wrecked and not wreckedSeen then
		run.wrecks += 1
		log("WRECK", `at along={math.floor(along)} lateral={math.floor(lateral)} mph={math.floor(mph)}`)
	end
	wreckedSeen = wrecked
	-- Getting out / back in (Client/CarDoor): the server parks the car while you're out.
	local parked = car:GetAttribute("Parked") == true
	if parked ~= parkedSeen then
		log(if parked then "EXIT" else "ENTER", `at along={math.floor(along)} lateral={math.floor(lateral)}`)
	end
	parkedSeen = parked
	if mph > ANOMALY_MPH or rawMph > ANOMALY_MPH * 1.5 then
		run.anomalies += 1
		log("ANOMALY", `speed attr {math.floor(mph)} mph, raw velocity {math.floor(rawMph)} mph, wrecked={wrecked}`)
	end
	run.samples += 1
	run.topMph = math.max(run.topMph, mph)
	run.mphSum += mph
	if run.lastAlong and math.abs(along - run.lastAlong) < 2000 then
		run.distance += math.abs(along - run.lastAlong)
	end
	run.lastAlong = along
	log(
		"S",
		`mph={math.floor(mph)} along={math.floor(along)} lat={math.floor(lateral)} nitro={string.format(
			"%.2f",
			tonumber(car:GetAttribute("Nitro")) or 0
		)} dmg={string.format("%.2f", tonumber(car:GetAttribute("Damage")) or 0)} stars={stars}`
	)
	if sinceSummary >= SUMMARY_EVERY then
		sinceSummary = 0
		summary("running")
	end
end)
