-- Car sounds (client).
--   * Engines: every player car, traffic car and police cruiser gets an engine built from
--     its CarConfig.Engines profile (inline-4 up to V12, NA / turbo / twin-turbo /
--     supercharged): the licensed engine loop layered at harmonic pitch ratios and shaped
--     with EQ, distortion and chorus, plus turbo spool whistle and blow-off, or a
--     supercharger whine. Pitch follows the gearbox RPM for the local car and speed for
--     everyone else. Heard positionally; AI cars are quieter and only run near the camera.
--   * The local car also gets a whoosh when it passes close to traffic, and a crash sound
--     (CarController calls CarSounds.Crash).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local Highway = Contract.Highway
local Units = Contract.Units
local CarConfig = require(ReplicatedStorage.Nafis.CarConfig)
local EngineBanks = require(ReplicatedStorage.Nafis.EngineBanks)
local NoiseEvents = require(ReplicatedStorage.Shared.NoiseEvents)

local S = CarConfig.Sounds
local D = CarConfig.DrivingSounds
local updateDriving: (BasePart?, number) -> ()
local player = Players.LocalPlayer

local CarSounds = {}

local AI_RANGE = 220 -- AI engines run only this close to the camera
local AI_VOLUME = 0.45 -- AI engines relative to a player car
local LOUD_DB = 16 -- dB a fully straight-piped car (SndLoud = 1) adds over stock
local CABIN_VIEWS: { [any]: boolean } = { FirstPerson = true, Dashboard = true }
local POP_GAIN = 2.5 -- pops / bangs / pop-tune cracks over the engine (Nafis: "very loud")
-- Player engines fade over distance like a real loud car: full volume out to this many studs
-- (more with a loud exhaust), then InverseTapered down to SndRange. Was a flat 15 studs, so a
-- friend two car lengths away already heard the car at a third of its volume.
local PLAYER_MIN_DIST = 35
local AI_MAX_SPEED = Units.MphToStudsPerSecond(90) -- speed that counts as "redline" for AI cars
local AI_BUILDS_PER_FRAME = 2 -- spread engine starts out so spawn bursts don't flood sound loading
local buildsThisFrame = 0
-- Other players: only the REMOTE_MAX nearest within REMOTE_RANGE run an engine (picked twice a second).
local REMOTE_MAX = 5
local REMOTE_RANGE = 700
local remoteAllowed: { [Model]: boolean } = {}
local remotePickAt = 0

-- Send the local car's revs / throttle / gear to the server (Server/EngineNet) ~10x a second so
-- other players hear the real engine; skipped while nothing changes.
local engineRemote: RemoteEvent? = nil
local lastSendAt, lastSent = 0, ""
local function sendEngineState(car: Model, ratio: number, throttle: number)
	local now = os.clock()
	if now - lastSendAt < 0.1 then
		return
	end
	if not engineRemote then
		local remotes = ReplicatedStorage.Nafis:FindFirstChild("Remotes")
		-- lihfolk-ignore: findfirstchild-chain (remotes is nil-checked first)
		engineRemote = remotes and remotes:FindFirstChild("Nafis_EngineState") :: RemoteEvent?
		if not engineRemote then
			return
		end
	end
	local gear = car:GetAttribute("Gear")
	local off = car:GetAttribute("EngineOff") == true
	local key = string.format("%.2f|%.1f|%s|%s", ratio, throttle, tostring(gear), tostring(off))
	if key == lastSent and now - lastSendAt < 1 then
		return
	end
	lastSendAt, lastSent = now, key
	local remote = engineRemote :: RemoteEvent
	remote:FireServer(ratio, throttle, gear, off)
end

-- The gear the engine should sound in: our own car's live gear, the server copy for others.
local function gearOf(car: Model, isMine: boolean): any
	if isMine then
		return car:GetAttribute("Gear")
	end
	local net = car:GetAttribute("NetGear")
	return if net ~= nil then net else car:GetAttribute("Gear")
end

-- kind / rpm are set in bank mode: "idle" | "on" | "off" | "rasp" | "burble" | "drone".
type Layer = { sound: Sound, ratio: number, volume: number, kind: string?, rpm: number?, spec: { [string]: any }? }

-- Piecewise-linear curve { { x, y }, ... } (x ascending) at x.
local function curveAt(points: { { number } }, x: number): number
	if x <= points[1][1] then
		return points[1][2]
	end
	for i = 2, #points do
		local a, b = points[i - 1], points[i]
		if x <= b[1] then
			return a[2] + (b[2] - a[2]) * (x - a[1]) / math.max(b[1] - a[1], 1e-6)
		end
	end
	return points[#points][2]
end
type EngineState = {
	car: Model,
	body: BasePart,
	profile: CarConfig.Engine,
	layers: { Layer },
	whine: Sound?, -- turbo whistle / supercharger whine
	maxSpeed: number,
	ai: boolean,
	running: boolean,
	boost: number, -- 0..1 turbo boost (lags the throttle)
	lastThrottle: number,
	lastGear: any,
	engineKey: string, -- CarConfig.Engines key ("V8TT"...)
	sampled: boolean, -- playing the recorded set (CarConfig.EngineSamples)
	vehicleId: string?, -- player cars only
	stock: { [string]: any }?, -- CarConfig.StockSounds entry with clips (player cars)
	rpm: number, -- smoothed rpm (stock mode)
	tuneEqs: { EqualizerSoundEffect }, -- rawness EQ on player-car layers (Tuning SndRaw)
	induction: string?, -- stock mode: "Turbo" | "Supercharged" | nil (NA), from the real car
	bank: { [string]: any }?, -- EngineBanks.Banks entry (player cars, bank mode)
	load: number, -- bank mode: smoothed throttle 0..1 (on-load vs off-load loops)
	nextLimiter: number, -- bank mode: os.clock() when the limiter one-shot may play again
	whineSampled: boolean, -- the whine is the recorded spool / supercharger loop (shared sheet)
	nextEngage: number, -- bank mode: os.clock() when the gear-engage clunk may play again
	popUntil: number?, -- pop tune: os.clock() until which the overrun map keeps firing
	popNext: number?, -- pop tune: os.clock() of the next crack
	popHeat: number?, -- pop tune: 0.5..1.3, how hard the last lift was (rpm when lifting)
	popRare: number?, -- "Clean": os.clock() before which it stays quiet
	popLeft: number?, -- "Burst": cracks still to come in this run of 4 to 7
	cabin: number?, -- 0..1: heard from the driver's seat
	nextRev: number?, -- os.clock() of the next "rev" noise event (NoiseEvents)
	engineOff: boolean?, -- last seen EngineOff (nil until first seen)
	range: number, -- bank mode: RollOffMaxDistance applied to the layers (from SndRange)
}

local engines: { [Model]: EngineState } = {}
local passState: { [Model]: number } = {}
local started = false

-- Car sounds play through the shared volume groups that Abdur's settings menu
-- controls: SoundService.HighwayAudio (master) > Engine / Effects. Created here
-- if the menu hasn't made them yet; both sides reuse groups with these names.
local function soundGroup(name: string): SoundGroup
	local master = SoundService:FindFirstChild("HighwayAudio")
	if not master then
		master = Instance.new("SoundGroup")
		master.Name = "HighwayAudio"
		master.Parent = SoundService
	end
	local group = master:FindFirstChild(name)
	if not group then
		group = Instance.new("SoundGroup")
		group.Name = name
		group.Parent = master
	end
	return group :: SoundGroup
end

-- `group` forces a channel; by default loops are Engine and one-shots Effects. Every sound the
-- car itself makes (pops, bangs, shifts, start / shutdown, flames, blow-off) goes on Engine:
-- on Effects a lowered Effects slider made the pops near silent (Nafis 2026-11-26).
local function makeSound(id: string, volume: number, parent: Instance, looped: boolean, group: string?): Sound
	local sound = Instance.new("Sound")
	sound.SoundGroup = soundGroup(group or (if looped then "Engine" else "Effects"))
	sound.SoundId = id
	sound.Volume = volume
	sound.Looped = looped
	sound.RollOffMinDistance = 15
	sound.RollOffMaxDistance = 300
	sound.Parent = parent
	return sound
end

local function shape(sound: Sound, low: number, mid: number, high: number, distortion: number, chorus: boolean?)
	local eq = Instance.new("EqualizerSoundEffect")
	eq.LowGain = low
	eq.MidGain = mid
	eq.HighGain = high
	eq.Priority = 1
	eq.Parent = sound
	if distortion > 0 then
		local dist = Instance.new("DistortionSoundEffect")
		dist.Level = distortion
		dist.Priority = 2
		dist.Parent = sound
	end
	if chorus then
		local ch = Instance.new("ChorusSoundEffect")
		ch.Depth = 0.25
		ch.Mix = 0.45
		ch.Rate = 3
		ch.Priority = 3
		ch.Parent = sound
	end
end

local function engineFor(car: Model): (string, boolean)
	if CollectionService:HasTag(car, Contract.Tags.PlayerCar) then
		local vehicle = CarConfig.GetVehicle(car:GetAttribute("VehicleId"))
		return vehicle.Engine or "I4", false
	elseif CollectionService:HasTag(car, "PoliceCar") then
		local agency = car:GetAttribute("Agency")
		return CarConfig.PoliceEngines[agency] or "V8", true
	end
	local kind = car:GetAttribute("TrafficType")
	return CarConfig.TrafficEngines[kind] or "I4", true
end

-- Recorded engine set for this engine, or nil while its ids aren't filled in.
local function samplesFor(state: EngineState): { [string]: any }?
	local set = CarConfig.EngineSamples[state.engineKey]
	return if set and type(set.Idle) == "string" and set.Idle ~= "" then set else nil
end

-- Sample mode: Idle / Mid / High loops crossfaded by RPM (bands centred at these ratios).
local BANDS = { { key = "Idle", centre = 0.05 }, { key = "Mid", centre = 0.5 }, { key = "High", centre = 0.95 } }
local BAND_WIDTH = 0.5

local function buildSamples(state: EngineState, set: { [string]: any })
	local volume = (if state.ai then AI_VOLUME else 1) * 0.9
	for _, band in BANDS do
		local id = set[band.key]
		if type(id) == "string" and id ~= "" then
			local sound = makeSound(id, 0, state.body, true)
			table.insert(state.layers, { sound = sound, ratio = band.centre, volume = volume })
		end
	end
	if type(set.Whine) == "string" and set.Whine ~= "" then
		state.whine = makeSound(set.Whine, 0, state.body, true)
	end
	for _, layer in state.layers do
		layer.sound.TimePosition = math.random() * 2
		layer.sound:Play()
	end
	if state.whine then
		state.whine:Play()
	end
	state.sampled = true
	state.running = true
end

local function playOneShot(id: string, volume: number, parent: Instance, pitch: number, group: string?)
	local sound = makeSound(id, volume, parent, false, group)
	sound.PlaybackSpeed = pitch
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	sound:Play()
end

-- Stock clips for this player car, or nil while its Cruise take isn't uploaded yet.
local function stockFor(vehicleId: string?): { [string]: any }?
	local entry = vehicleId and CarConfig.StockSounds[vehicleId]
	return if entry and type(entry.Cruise) == "string" and entry.Cruise ~= "" then entry else nil
end

-- Stock mode: Idle + 3,000 rpm Cruise loops, pitched by rpm / reference rpm.
local CRUISE_RPM = 3000
local function buildStock(state: EngineState, stock: { [string]: any })
	local volume = 0.9
	if type(stock.Idle) == "string" and stock.Idle ~= "" then
		table.insert(
			state.layers,
			{ sound = makeSound(stock.Idle, 0, state.body, true), ratio = stock.IdleRpm, volume = volume }
		)
	end
	table.insert(
		state.layers,
		{ sound = makeSound(stock.Cruise, 0, state.body, true), ratio = CRUISE_RPM, volume = volume }
	)
	for _, layer in state.layers do
		layer.sound.TimePosition = math.random() * 2
		layer.sound:Play()
	end
	-- Turbo whistle / supercharger whine on top of the recording (louder with tuning stages).
	local real = (CarConfig.GetVehicle(state.vehicleId) :: any).Real
	local ind = real and real.Induction or "NA"
	state.induction = if ind == "Supercharged" then "Supercharged" elseif ind == "NA" then nil else "Turbo"
	if state.induction then
		local whine = makeSound(S.Engine, 0, state.body, true)
		shape(whine, -40, -18, 8, 0)
		state.whine = whine
		whine:Play()
	end
	if type(stock.Start) == "string" and stock.Start ~= "" and state.car == Contract.GetPlayerCar(player) then
		playOneShot(stock.Start, 0.9, state.body, 1, "Engine")
	end
	state.rpm = stock.IdleRpm
	state.sampled = true
	state.running = true
end

-- Bank mode (task 2, 2026-11-15): one ElevenLabs bank per engine family (EngineBanks.luau):
-- idle + on-load loops at several rpm points + off-load loops, crossfaded equal-power by rpm and
-- blended on/off by throttle, with rasp / burble / drone layers and one-shots on top.
-- Each family is one uploaded sheet; a layer is a { start, stop } window of it (seconds).
-- A car's own approved pack (EngineBanks.CarBanks) wins over its engine family's bank.
local function usable(bank: { [string]: any }?): boolean
	return bank ~= nil
		and type(bank.Sheet) == "string"
		and bank.Sheet ~= ""
		and bank.Idle ~= nil
		and (#bank.On > 0 or (bank.Layers ~= nil and #bank.Layers > 0))
end

local function bankFor(vehicleId: string?): { [string]: any }?
	local own = vehicleId and EngineBanks.CarBanks and EngineBanks.CarBanks[vehicleId]
	if usable(own) then
		return own
	end
	local family = vehicleId and EngineBanks.Cars[vehicleId]
	local bank = family and EngineBanks.Banks[family]
	return if usable(bank) then bank else nil
end

local function hasId(region: any): boolean
	return type(region) == "table" and #region == 2
end

-- A Sound that plays only `region` of the bank's sheet (looping inside it when looped).
local function regionSound(
	bank: { [string]: any },
	region: { number },
	volume: number,
	parent: Instance,
	looped: boolean
): Sound
	local sound = makeSound(bank.Sheet, volume, parent, looped, "Engine")
	local range = NumberRange.new(region[1], region[2])
	sound.PlaybackRegionsEnabled = true
	sound.PlaybackRegion = range
	if looped then
		sound.LoopRegion = range
	end
	return sound
end

local function playRegion(bank: { [string]: any }, region: { number }, volume: number, parent: Instance, pitch: number)
	local sound = regionSound(bank, region, volume, parent, false)
	sound.PlaybackSpeed = pitch
	-- Pops, bangs and shift cracks carry: others hear them from down the road.
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance = PLAYER_MIN_DIST * 1.5
	sound.RollOffMaxDistance = 700
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	-- Belt and braces: some clients don't fire Ended at a region's end.
	task.delay((region[2] - region[1]) / pitch + 0.5, function()
		if sound.Parent then
			sound:Destroy()
		end
	end)
	sound:Play()
end

local function buildBank(state: EngineState, bank: { [string]: any }, isMine: boolean)
	local function add(region: { number }, kind: string, rpm: number)
		local sound = regionSound(bank, region, 0, state.body, true)
		table.insert(state.layers, { sound = sound, ratio = 1, volume = 0.9, kind = kind, rpm = rpm })
		-- Start each loop somewhere inside its window so the layers aren't in phase.
		sound.TimePosition = region[1] + math.random() * math.max(region[2] - region[1] - 0.5, 0)
		sound:Play()
	end
	add(bank.Idle, "idle", bank.IdleRpm)
	-- v4 layered packs: every layer loops at once, shaped per frame by its Gain / Speed curves.
	for _, spec in bank.Layers or {} do
		add(spec.Region, "layer", 0)
		state.layers[#state.layers].spec = spec
	end
	for _, point in bank.On do
		add(point.Region, "on", point.Rpm)
	end
	for _, point in bank.Off do
		add(point.Region, "off", point.Rpm)
	end
	if hasId(bank.Rasp) then
		add(bank.Rasp, "rasp", 0)
	end
	if hasId(bank.Burble) then
		add(bank.Burble, "burble", 0)
	end
	if isMine and hasId(bank.Drone) then
		add(bank.Drone, "drone", 0)
	end
	-- Shared sheet layers for the local car: intake roar, idle valve tick, drivetrain hum,
	-- boost hiss (turbo cars) and reverse whine.
	local shared = EngineBanks.Shared
	local hasShared = type(shared.Sheet) == "string" and shared.Sheet ~= ""
	local function addShared(region: any, kind: string)
		if hasShared and hasId(region) then
			local sound = regionSound(shared, region, 0, state.body, true)
			table.insert(state.layers, { sound = sound, ratio = 1, volume = 0.9, kind = kind, rpm = 0 })
			sound.TimePosition = region[1] + math.random() * math.max(region[2] - region[1] - 0.5, 0)
			sound:Play()
		end
	end
	local real = (CarConfig.GetVehicle(state.vehicleId) :: any).Real
	-- The fitted induction kit (tuning shop) beats the factory type: TuneInduction attribute.
	local kitAttr = state.car:GetAttribute("TuneInduction")
	local ind = if kitAttr == "SingleTurbo"
		then "Turbo"
		elseif kitAttr == "TwinTurbo" then "TwinTurbo"
		elseif kitAttr == "Supercharger" then "Supercharged"
		elseif kitAttr == "NA" then "NA"
		else real and real.Induction or "NA"
	if isMine then
		addShared(shared.IntakeRoar, "intake")
		addShared(shared.ValveTick, "tick")
		addShared(shared.DiffHum, "diff")
		addShared(shared.ReverseWhine, "reverse")
		if ind ~= "NA" and ind ~= "Supercharged" then
			addShared(shared.BoostHiss, "hiss")
		end
	end
	state.induction = if ind == "Supercharged" then "Supercharged" elseif ind == "NA" then nil else "Turbo"
	if state.induction then
		local region = if ind == "Supercharged"
			then shared.ScWhine
			elseif ind == "Turbo" then shared.Spool
			else shared.SpoolTwin
		local own = state.induction == "Turbo" and hasId(bank.Spool) -- this car's own turbos
		if own or hasShared and hasId(region) then
			-- Recorded spool / supercharger whine from the shared sheet.
			local whine = regionSound(if own then bank else shared, if own then bank.Spool else region, 0, state.body, true)
			state.whine = whine
			state.whineSampled = true
			whine:Play()
		else
			local whine = makeSound(S.Engine, 0, state.body, true)
			shape(whine, -40, -18, 8, 0)
			state.whine = whine
			whine:Play()
		end
	end
	if isMine and hasId(bank.Start) then
		playRegion(bank, bank.Start, 0.9, state.body, 1)
	end
	local stock = CarConfig.StockSounds[state.vehicleId :: string]
	state.rpm = if stock then stock.IdleRpm else bank.IdleRpm
	state.bank = bank
	state.sampled = true
	state.running = true
end

-- Equal-power weights over rpm points (sorted ascending): adds gain * weight to out[layer].
local function pointWeights(points: { Layer }, rpm: number, gain: number, out: { [Layer]: number })
	local n = #points
	if n == 0 then
		return
	end
	if rpm <= (points[1].rpm :: number) then
		out[points[1]] = (out[points[1]] or 0) + gain
		return
	end
	if rpm >= (points[n].rpm :: number) then
		out[points[n]] = (out[points[n]] or 0) + gain
		return
	end
	for i = 1, n - 1 do
		local a, b = points[i], points[i + 1]
		if rpm < (b.rpm :: number) then
			local t = (rpm - (a.rpm :: number)) / math.max((b.rpm :: number) - (a.rpm :: number), 1)
			out[a] = (out[a] or 0) + gain * math.cos(t * math.pi / 2)
			out[b] = (out[b] or 0) + gain * math.sin(t * math.pi / 2)
			return
		end
	end
end

-- Tuning shop rawness: an EQ on every layer of a player car (gains set each frame).
local function addTuneEqs(state: EngineState)
	table.clear(state.tuneEqs)
	if state.ai then
		return
	end
	for _, layer in state.layers do
		local eq = Instance.new("EqualizerSoundEffect")
		eq.Name = "TuneEQ"
		eq.Priority = 0
		eq.Parent = layer.sound
		table.insert(state.tuneEqs, eq)
	end
end

local function build(state: EngineState)
	local trial = if state.car:GetAttribute("SndTrial") == true then (EngineBanks :: any).Trial[state.vehicleId] else nil
	local bank = if state.ai then nil elseif usable(trial) then trial else bankFor(state.vehicleId)
	if bank then
		buildBank(state, bank, state.car == Contract.GetPlayerCar(player))
		addTuneEqs(state)
		return
	end
	local stock = if state.ai then nil else stockFor(state.vehicleId)
	if stock then
		state.stock = stock
		buildStock(state, stock)
		addTuneEqs(state)
		return
	end
	local set = samplesFor(state)
	if set then
		buildSamples(state, set)
		addTuneEqs(state)
		return
	end
	local profile = state.profile
	local volume = profile.Volume * (if state.ai then AI_VOLUME else 1)
	local main = makeSound(S.Engine, volume, state.body, true)
	shape(main, profile.Low, profile.Mid, profile.High, profile.Distortion, profile.Chorus)
	table.insert(state.layers, { sound = main, ratio = 1, volume = volume })
	-- AI cars get the main layer (+ whine) only: a burst of police spawns building every
	-- harmonic layer hit the client's sound-load rate limit.
	for _, layer in (if state.ai then {} else profile.Layers) :: { { Ratio: number, Volume: number } } do
		local v = volume * layer.Volume
		local sound = makeSound(S.Engine, v, state.body, true)
		shape(sound, profile.Low, profile.Mid, profile.High, profile.Distortion * 0.6, profile.Chorus)
		table.insert(state.layers, { sound = sound, ratio = layer.Ratio, volume = v })
	end
	if profile.Induction ~= "NA" then
		-- The engine loop pitched far up and stripped of its body = a whistle / whine.
		local whine = makeSound(S.Engine, 0, state.body, true)
		shape(whine, -40, -18, 8, 0)
		state.whine = whine
	end
	for _, layer in state.layers do
		layer.sound.TimePosition = math.random() * 2 -- layers out of phase
		layer.sound:Play()
	end
	if state.whine then
		state.whine:Play()
	end
	addTuneEqs(state)
	state.running = true
end

local function stop(state: EngineState)
	for _, layer in state.layers do
		layer.sound:Destroy()
	end
	table.clear(state.layers)
	if state.whine then
		state.whine:Destroy()
		state.whine = nil
	end
	table.clear(state.tuneEqs)
	state.stock = nil
	state.bank = nil
	state.whineSampled = false
	state.range = 0
	state.running = false
	state.sampled = false
end

local function onCarAdded(car: Instance)
	if not car:IsA("Model") or engines[car] then
		return
	end
	-- Streaming can deliver the model before its parts: keep waiting while the car exists
	-- (giving up left other players' cars silent for the whole session).
	local body: Instance? = nil
	while car.Parent and not engines[car] do
		body = car.PrimaryPart or car:FindFirstChild("Body") or car:FindFirstChild("Chassis")
		if body and body:IsA("BasePart") then
			break
		end
		task.wait(0.5)
	end
	if not body or not body:IsA("BasePart") or not car.Parent or engines[car] then
		return
	end
	-- Police get their agency a moment after spawning.
	if CollectionService:HasTag(car, "PoliceCar") and not car:GetAttribute("Agency") then
		task.wait(0.5)
	end
	local engineName, ai = engineFor(car)
	local profile = CarConfig.Engines[engineName] or CarConfig.Engines.I4
	local maxSpeed = if ai
		then AI_MAX_SPEED
		else Units.MphToStudsPerSecond(
			CarConfig.GameTopMph(CarConfig.GetVehicle(car:GetAttribute("VehicleId")).MaxSpeedMph)
		)
	engines[car] = {
		car = car,
		body = body :: BasePart,
		profile = profile,
		layers = {},
		whine = nil,
		maxSpeed = maxSpeed,
		ai = ai,
		running = false,
		boost = 0,
		lastThrottle = 0,
		lastGear = nil,
		engineKey = engineName,
		sampled = false,
		vehicleId = if ai then nil else car:GetAttribute("VehicleId"),
		stock = nil,
		rpm = 0,
		tuneEqs = {},
		induction = nil,
		bank = nil,
		load = 0,
		nextLimiter = 0,
		whineSampled = false,
		nextEngage = 0,
		range = 0,
	}
	car:SetAttribute("EngineName", profile.DisplayName)
end

local function onCarRemoved(car: Instance)
	local state = engines[car :: Model]
	if state then
		stop(state)
		engines[car :: Model] = nil
	end
end

local function localCar(): Model?
	return Contract.GetPlayerCar(player)
end

local function blowOff(state: EngineState, strength: number)
	local hiss = makeSound(S.Whoosh, S.WhooshVolume * 0.55 * strength, state.body, false, "Engine")
	hiss.PlaybackSpeed = if state.profile.Induction == "TwinTurbo" then 1.9 else 2.2
	local eq = Instance.new("EqualizerSoundEffect")
	eq.LowGain = -30
	eq.MidGain = -6
	eq.HighGain = 6
	eq.Parent = hiss
	hiss.Ended:Once(function()
		hiss:Destroy()
	end)
	hiss:Play()
end

-- Forced induction on stock / bank engines: whistle or whine, stronger with tuning stages,
-- and a blow-off when lifting or shifting with boost built up.
local function stockInduction(
	state: EngineState,
	ratio: number,
	throttle: number,
	lifted: boolean,
	isMine: boolean,
	dt: number
)
	local whine = state.whine
	if not whine then
		return
	end
	local car = state.car
	local stages = (tonumber(car:GetAttribute("TuneTurbo")) or 0)
		+ (tonumber(car:GetAttribute("TuneSupercharger")) or 0)
	local stageGain = 1 + 0.35 * math.clamp(stages, 0, 4)
	local sampled = state.whineSampled
	if state.induction == "Supercharged" then
		-- Locked to engine speed, no lag.
		whine.PlaybackSpeed = if sampled then 0.7 + 0.7 * ratio else 2.6 + 2.6 * ratio
		whine.Volume = (
			if sampled
				then 0.06 + 0.3 * ratio * (0.4 + 0.6 * throttle)
				else 0.03 + 0.18 * ratio * (0.4 + 0.6 * throttle)
		) * stageGain
		return
	end
	local boostTarget = throttle * math.clamp((ratio - 0.15) / 0.5, 0, 1)
	local rate = if boostTarget > state.boost then 1.6 + 0.3 * stages else 6
	state.boost += (boostTarget - state.boost) * math.min(rate * dt, 1)
	local bank = state.bank
	local own = sampled and bank ~= nil and hasId(bank.Spool)
	-- (its own: the wheel really spins up, further with revs than with boost alone)
	whine.PlaybackSpeed = if own
		then 0.5 + 0.55 * state.boost + 0.25 * ratio * state.boost
		elseif sampled then 0.75 + 0.45 * state.boost
		else 3.2 + 2.2 * state.boost
	whine.Volume = (if sampled then 0.32 else 0.16) * state.boost * stageGain * (1 + 0.8 * (state.cabin or 0))
	local gear = gearOf(car, isMine)
	local shifted = state.lastGear ~= nil and gear ~= state.lastGear and throttle > 0.5
	if (lifted or shifted) and state.boost > 0.45 then
		local shared = EngineBanks.Shared
		local strength = math.min(state.boost * stageGain, 1.8)
		if sampled and hasId(shared.Bov) then
			-- Stock: blow-off valve. Tuned turbo (stage 2+): compressor flutter; stage 4 adds wastegate.
			local region = if stages >= 2 and hasId(shared.Flutter) then shared.Flutter else shared.Bov
			if own and bank and bank.Bovs then
				playRegion(bank, bank.Bovs[math.random(#bank.Bovs)], 0.4 * strength, state.body, 0.92 + math.random() * 0.14)
			else
				playRegion(shared, region, 0.45 * strength, state.body, 0.95 + math.random() * 0.1)
			end
			if stages >= 4 and hasId(shared.Wastegate) then
				playRegion(shared, shared.Wastegate, 0.35 * strength, state.body, 1)
			end
		else
			blowOff(state, strength)
		end
		state.boost *= 0.35
	end
	state.lastGear = gear
end

-- Audible distance of a player car (SndRange, studs: a straight-piped V12 carries for blocks):
-- full volume out to the min distance (further with a loud exhaust), then InverseTapered.
local function applyRange(state: EngineState)
	local car = state.car
	local range = tonumber(car:GetAttribute("SndRange")) or 300
	if range == state.range then
		return
	end
	state.range = range
	local minDist = PLAYER_MIN_DIST * (1 + 2 * math.sqrt(math.clamp(tonumber(car:GetAttribute("SndLoud")) or 0, 0, 1)))
	local maxDist = math.max(range, minDist * 4)
	local function spread(sound: Sound)
		sound.RollOffMode = Enum.RollOffMode.InverseTapered
		sound.RollOffMinDistance = minDist
		sound.RollOffMaxDistance = maxDist
	end
	for _, layer in state.layers do
		spread(layer.sound)
	end
	if state.whine then
		spread(state.whine)
	end
end

-- Pop tune (Shared/Tuning PopTune, replicated attributes): after a lift the overrun map fires its
-- pattern for PopDuration seconds while the revs are inside the tuned window. Bank cars use their
-- own pops / backfire; stock-clip cars use the shared ignition-cut crack (big = pitched down).
local function popTune(
	state: EngineState,
	bank: { [string]: any }?,
	ratio: number,
	throttle: number,
	liftedNow: boolean,
	volumeScale: number
)
	local car = state.car
	local pattern = car:GetAttribute("PopPattern")
	if typeof(pattern) ~= "string" then
		return
	end
	local now = os.clock()
	if pattern == "Clean" then
		-- Anti-lag, but only now and then (Nafis, 2026-12-24: "clean, not obnoxious, every once in a
		-- while"): off a hard lift or a flat-out upshift, two to four deep cracks with a flame each, and then
		-- nothing for PopEvery seconds.
		local shifted = state.lastGear ~= nil and gearOf(car, true) ~= state.lastGear and throttle > 0.6 and ratio > 0.4
		if (liftedNow and ratio > 0.5 or shifted) and now >= (state.popRare or 0) and bank then
			local every = tonumber(car:GetAttribute("PopEvery")) or 8
			state.popRare = now + every * (0.8 + math.random() * 0.7)
			state.popLeft = math.random(2, 4)
			state.popNext = now + 0.03
		end
		if bank and (state.popLeft or 0) > 0 and now >= (state.popNext or 0) then
			local left = (state.popLeft or 1) - 1
			state.popLeft = left
			state.popNext = now + 0.085 + math.random() * 0.06
			local region = if left == 0 and hasId(bank.Backfire) then bank.Backfire else bank.Pops
			if hasId(region) then
				local at = region[1] + math.random() * math.max(region[2] - region[1] - 0.3, 0)
				playRegion(bank, if left == 0 then region else { at, math.min(at + 0.22, region[2]) }, 0.5 * POP_GAIN * volumeScale, state.body, 0.8 + math.random() * 0.14)
			end
			NoiseEvents.Emit({ car = car, position = state.body.Position, kind = "bang", loudness = if left == 0 then 0.75 else 0.5 })
		end
		return
	end
	local aggr = math.clamp(tonumber(car:GetAttribute("PopAggr")) or 0.6, 0, 1)
	if liftedNow then
		state.popUntil = now + (tonumber(car:GetAttribute("PopDuration")) or 1.5)
		-- The first crack lands right on the lift, so every tune is heard at once.
		state.popNext = now
		-- The higher the revs when you lift (a neutral rev to the limiter most of all), the
		-- more often and the harder it cracks (Nafis 2026-11-26).
		state.popHeat = 0.5 + 0.8 * math.clamp(ratio, 0, 1)
	end
	local minRpm = tonumber(car:GetAttribute("PopMinRpm")) or 0.3
	local maxRpm = tonumber(car:GetAttribute("PopMaxRpm")) or 0.9
	local offThrottle = throttle < (if pattern == "AntiLag" then 0.35 else 0.15)
	if not (now < (state.popUntil or 0) and offThrottle and ratio >= minRpm - 0.08 and ratio <= maxRpm + 0.05) then
		return
	end
	if now < (state.popNext or 0) then
		return
	end
	if pattern == "Burst" then
		-- Runs of four to seven, 40 to 70 ms apart, a breath, and perhaps another (Nafis's reference).
		local left = state.popLeft or 0
		if liftedNow or left <= 0 then
			left = math.random(4, 7)
		end
		left -= 1
		state.popLeft = left
		local shared, hot = EngineBanks.Shared, state.popHeat or 1
		local vol = (0.45 + 0.75 * aggr) * (0.65 + math.random() * 0.6) * POP_GAIN * volumeScale * hot
		if bank and hasId(bank.Pops) then
			-- One crack out of the recording, a different one each time.
			local from, long = bank.Pops[1], bank.Pops[2] - bank.Pops[1]
			local at = from + math.random() * math.max(long - 0.16, 0)
			playRegion(bank, { at, math.min(at + 0.16, bank.Pops[2]) }, vol, state.body, 0.82 + math.random() * 0.3)
		elseif hasId(shared.CutPop) then
			playRegion(shared, shared.CutPop, vol, state.body, 0.8 + math.random() * 0.3)
		end
		state.popNext = now + (if left > 0 then 0.04 + math.random() * 0.03 else 0.28 + math.random() * 0.5 / math.max(aggr, 0.2))
		NoiseEvents.Emit({ car = car, position = state.body.Position, kind = "pop", loudness = math.clamp(0.4 + 0.5 * hot * math.random(), 0.2, 1) })
		return
	end
	local rate = (
		if pattern == "Crackle" then 9 elseif pattern == "Bangs" then 1.6 elseif pattern == "AntiLag" then 5 else 3
	)
		* (0.4 + 0.6 * aggr)
		* (state.popHeat or 1)
	-- Next crack after a jittered gap (rate per second); random-per-frame missed whole lifts.
	state.popNext = now + (0.5 + math.random()) / rate
	local big = pattern == "Bangs" or pattern == "AntiLag"
	local vol = (if big then 1.1 + 0.9 * aggr elseif pattern == "Crackle" then 0.6 + 0.6 * aggr else 0.7 + 0.7 * aggr)
		* POP_GAIN
		* volumeScale
		* (state.popHeat or 1)
	local pitch = if pattern == "Crackle" then 1.05 + math.random() * 0.25 else 0.9 + math.random() * 0.2
	local shared = EngineBanks.Shared
	local region = if bank then (if big and hasId(bank.Backfire) then bank.Backfire else bank.Pops) else nil
	if bank and hasId(region) then
		playRegion(bank, region, vol, state.body, pitch)
	elseif hasId(shared.CutPop) then
		playRegion(shared, shared.CutPop, vol, state.body, if big then pitch * 0.7 else pitch)
	end
	if pattern == "AntiLag" and math.random() < 0.3 and hasId(shared.Flutter) then
		playRegion(shared, shared.Flutter, 0.4 * aggr, state.body, 0.95 + math.random() * 0.1)
	end
	-- Flames (Client/Backfire) and the people on the street (CityLife) react to it.
	NoiseEvents.Emit({
		car = car,
		position = state.body.Position,
		kind = if big then "bang" else "pop",
		loudness = math.clamp(vol / (2 * POP_GAIN), 0.2, 1),
	})
end

local bankWeights: { [Layer]: number } = {}
local onPoints: { Layer } = {}
local offPoints: { Layer } = {}

local function updateBank(
	state: EngineState,
	bank: { [string]: any },
	ratio: number,
	throttle: number,
	load: number,
	sndRaw: number,
	popChance: number,
	isMine: boolean,
	dt: number
)
	local car = state.car
	local stock = CarConfig.StockSounds[state.vehicleId :: string]
	local idleRpm = if stock then stock.IdleRpm else bank.IdleRpm
	local redline = if stock then stock.RedlineRpm else bank.RedlineRpm
	-- rpm from the gearbox (fraction of redline), smoothed ~80 ms; throttle smoothed ~100 ms.
	local target = math.max(idleRpm, redline * ratio)
	state.rpm += (target - state.rpm) * math.min(dt / 0.08, 1)
	state.load += (throttle - state.load) * math.min(dt / 0.1, 1)
	local rpm, onLoad = state.rpm, state.load
	-- Audible distance from the exhaust (SndRange, studs): a straight-piped V12 carries for blocks.
	applyRange(state)
	local atLimiter = ratio > 0.97 and throttle > 0.8

	-- Core loops: idle is the bottom point of both the on-load and off-load sets.
	table.clear(bankWeights)
	table.clear(onPoints)
	table.clear(offPoints)
	for _, layer in state.layers do
		if layer.kind == "idle" then
			table.insert(onPoints, layer)
			table.insert(offPoints, layer)
		elseif layer.kind == "on" then
			table.insert(onPoints, layer)
		elseif layer.kind == "off" then
			table.insert(offPoints, layer)
		end
	end
	local onGain = math.sqrt(onLoad)
	local offGain = math.sqrt(1 - onLoad) * (if #offPoints > 1 then 0.85 else 0)
	if #offPoints <= 1 then
		onGain = 1 -- no off-load takes: the on-load loops carry the coast too
	end
	pointWeights(onPoints, rpm, onGain, bankWeights)
	pointWeights(offPoints, rpm, offGain, bankWeights)

	local volumeScale = load / (0.75 + 0.35 * throttle) -- keep only the SndLoud boost from `load`
	local stutter = atLimiter and math.floor(os.clock() * 14) % 2 == 0
	-- v4 layered packs: t = 0 at idle .. 1 at redline; the idle loop hands over to the layers
	-- in the first ~15% of the rev range.
	local layered = bank.Layers ~= nil and #bank.Layers > 0
	local t = math.clamp((rpm - idleRpm) / math.max(redline - idleRpm, 1), 0, 1)
	local idleShare = if layered then 1 - math.clamp(t / 0.15, 0, 1) else 0
	local cruising = math.clamp(1 - math.abs(onLoad - 0.35) / 0.35, 0, 1)
	local climb = math.clamp(tonumber(car:GetAttribute("SndClimb")) or 0, 0, 0.4)
	for _, layer in state.layers do
		local kind = layer.kind
		local sound = layer.sound
		if layered and kind == "idle" then
			sound.PlaybackSpeed = math.clamp(rpm / idleRpm, 0.8, 1.6)
			sound.Volume = layer.volume * (0.15 + 0.85 * idleShare) * volumeScale
		elseif kind == "layer" then
			local spec = layer.spec :: { [string]: any }
			local mode = spec.Mode
			local modeGain = if mode == "on"
				then math.sqrt(onLoad) * (1 - 0.5 * cruising)
				elseif mode == "off" then math.sqrt(1 - onLoad) * 0.85
				elseif mode == "cruise" then cruising * 0.8
				else 1
			-- (SndClimb: how much further the note climbs by redline, for a pack recorded too low)
			sound.PlaybackSpeed = (spec.Speed[1] + (spec.Speed[2] - spec.Speed[1]) * t) * (1 + climb * t)
			sound.Volume = layer.volume
				* 0.75
				* curveAt(spec.Gain, t)
				* modeGain
				* (1 - 0.85 * idleShare)
				* volumeScale
				* (if stutter and mode == "on" then 0.5 else 1)
		elseif kind == "idle" or kind == "on" or kind == "off" then
			local w = math.min(bankWeights[layer] or 0, 1)
			sound.PlaybackSpeed = math.clamp(rpm / (layer.rpm :: number), 0.55, 1.8)
			sound.Volume = layer.volume * w * volumeScale * (if stutter and kind == "on" then 0.5 else 1)
		elseif kind == "rasp" then
			-- High-rpm rasp on throttle; straight pipes / deletes (SndRaw) bring it right up.
			local band = math.clamp((rpm - 0.4 * redline) / (0.5 * redline), 0, 1)
			sound.PlaybackSpeed = math.clamp(rpm / (0.75 * redline), 0.7, 1.4)
			sound.Volume = layer.volume * (0.12 + 1.1 * sndRaw) * band * onLoad * volumeScale
		elseif kind == "burble" then
			-- Low-rpm gurgle off throttle; louder when the car crackles (stock or tuned).
			local band = 1 - math.clamp((rpm - 0.35 * redline) / (0.25 * redline), 0, 1)
			sound.PlaybackSpeed = math.clamp(rpm / 2500, 0.7, 1.4)
			sound.Volume = layer.volume * (0.1 + 1.2 * popChance) * POP_GAIN * band * (1 - onLoad) * volumeScale
		elseif kind == "drone" then
			-- Cabin drone at a steady cruise (part throttle, 1,500-3,500 rpm).
			local cruise = math.clamp(1 - math.abs(onLoad - 0.4) / 0.4, 0, 1)
			local band = math.clamp(1 - math.abs(rpm - 2500) / 1500, 0, 1)
			sound.PlaybackSpeed = math.clamp(rpm / 2500, 0.7, 1.4)
			sound.Volume = layer.volume * 0.35 * cruise * band
		elseif kind == "intake" then
			-- Induction roar under heavy throttle, climbing with rpm.
			sound.PlaybackSpeed = math.clamp(0.75 + 0.6 * rpm / redline, 0.7, 1.4)
			sound.Volume = layer.volume * 0.4 * onLoad * math.clamp(rpm / redline, 0.3, 1) * (1 + 0.9 * (state.cabin or 0))
		elseif kind == "tick" then
			-- Valvetrain tick, only audible around idle.
			sound.Volume = layer.volume * 0.18 * (1 - math.clamp((rpm - idleRpm) / 1200, 0, 1))
		elseif kind == "diff" then
			local speed = state.body.AssemblyLinearVelocity.Magnitude
			sound.PlaybackSpeed = math.clamp(0.6 + speed / 250, 0.6, 1.6)
			sound.Volume = layer.volume * 0.12 * math.clamp(speed / 120, 0, 1)
		elseif kind == "hiss" then
			sound.Volume = layer.volume * 0.25 * state.boost
		elseif kind == "reverse" then
			local speed = state.body.AssemblyLinearVelocity.Magnitude
			local reversing = gearOf(car, isMine) == "R"
			sound.PlaybackSpeed = math.clamp(0.7 + speed / 60, 0.7, 1.5)
			sound.Volume = if reversing then layer.volume * 0.35 * math.clamp(speed / 15, 0, 1) else 0
		end
	end

	-- One-shots for every player car (ours from the gearbox, others from Server/EngineNet):
	-- limiter bounce, lift-off pops / backfire, shifts, downshift blip.
	if not state.ai then
		local now = os.clock()
		if atLimiter and now >= state.nextLimiter then
			state.nextLimiter = now + 0.45
			if hasId(bank.Limiter) and math.random() < 0.5 then
				playRegion(bank, bank.Limiter, 0.55 * volumeScale, state.body, 1)
			end
			-- Bouncing off the limiter: "Wild" flame kits shoot fire, people on the street react.
			NoiseEvents.Emit({ car = car, position = state.body.Position, kind = "limiter", loudness = 0.7 })
		end
		-- A lift = the pedal coming off (from over half to under 0.2). Any rpm counts: the old
		-- "above 45 % of redline" rule meant normal highway lifts never popped at all.
		local liftedNow = state.lastThrottle > 0.5 and throttle < 0.2
		local lifted = liftedNow and ratio > 0.25
		if lifted and math.random() < popChance then
			if hasId(bank.Backfire) and math.random() < 0.25 then
				playRegion(
					bank,
					bank.Backfire,
					(0.8 + 0.6 * popChance) * POP_GAIN * volumeScale,
					state.body,
					0.95 + math.random() * 0.1
				)
			elseif hasId(bank.Pops) then
				playRegion(
					bank,
					bank.Pops,
					(0.8 + 0.6 * popChance) * POP_GAIN * volumeScale,
					state.body,
					0.92 + math.random() * 0.16
				)
			end
			NoiseEvents.Emit({ car = car, position = state.body.Position, kind = "pop", loudness = 0.5 })
		end
		popTune(state, bank, ratio, throttle, liftedNow, volumeScale)
		-- Gearbox: each car shifts like its real stock box (EngineBanks.Shifts).
		local shared = EngineBanks.Shared
		local box = EngineBanks.Shifts[state.vehicleId :: string] or "Auto"
		local rawGear, rawLast = gearOf(car, isMine), state.lastGear
		local gear, lastGear = tonumber(rawGear), tonumber(rawLast)
		if gear and lastGear and gear > lastGear then
			local region = if box == "DCT"
				then shared.ShiftDct
				elseif box == "Manual" then shared.ShiftManual
				else shared.ShiftAuto
			if hasId(region) then
				playRegion(shared, region, (if box == "Auto" then 0.25 else 0.45) * volumeScale, state.body, 1)
			end
			if bank.Gears then -- its own gearbox: a hard clack and the driveline taking the load
				playRegion(bank, bank.Gears[math.random(#bank.Gears)], (0.3 + 0.35 * throttle) * volumeScale * (if state.cabin then 1 + 0.4 * state.cabin else 1), state.body, 0.92 + math.random() * 0.14)
			end
			-- One deep bang on a flat-out upshift (SndShiftBang = how likely, 0..1).
			local bang = tonumber(car:GetAttribute("SndShiftBang")) or 0
			if bang > 0 and throttle > 0.7 and ratio > 0.45 and hasId(bank.Backfire) and math.random() < bang then
				playRegion(bank, bank.Backfire, (0.55 + 0.35 * math.random()) * POP_GAIN * volumeScale, state.body, 0.78 + math.random() * 0.16)
				NoiseEvents.Emit({ car = car, position = state.body.Position, kind = "bang", loudness = 0.9 })
			end
			-- Ignition-cut pop on a flat-out DCT upshift (more often when the car crackles).
			if box == "DCT" and throttle > 0.8 and hasId(shared.CutPop) and (popChance > 0 and math.random() < 0.35 + popChance) then
				playRegion(shared, shared.CutPop, 0.5, state.body, 0.95 + math.random() * 0.1)
			end
		elseif gear and lastGear and gear < lastGear and gear >= 1 then
			-- DCT / manual rev-match blip; automatics just clunk down.
			if box == "Auto" then
				if hasId(shared.DownClunk) then
					playRegion(shared, shared.DownClunk, 0.25 * volumeScale, state.body, 1)
				end
			elseif hasId(bank.Blip) then
				playRegion(bank, bank.Blip, 0.35 * volumeScale, state.body, 1)
			end
		elseif rawLast ~= nil and rawGear ~= rawLast and (rawGear == "R" or (gear == 1 and lastGear == nil)) then
			-- Into reverse or out of neutral / reverse into first: gear engage clunk.
			if hasId(shared.GearEngage) and now >= state.nextEngage then
				state.nextEngage = now + 1.5
				playRegion(shared, shared.GearEngage, 0.4, state.body, 1)
			end
		end
		-- Throttle body snap when the pedal is stomped from closed.
		if state.lastThrottle < 0.1 and throttle > 0.9 and hasId(shared.ThrottleSnap) then
			playRegion(shared, shared.ThrottleSnap, 0.35, state.body, 1)
		end
		stockInduction(state, ratio, throttle, lifted, isMine, dt)
	else
		stockInduction(state, ratio, throttle, false, false, dt)
	end
	state.lastGear = gearOf(car, isMine) -- NA / supercharged cars too (the blip needs it)
	state.lastThrottle = throttle
end

local function updateEngine(state: EngineState, dt: number, camPos: Vector3, mine: Model?)
	local car = state.car
	-- Engine on / off (ignition key, Client/CarController; others' via Server/EngineNet):
	-- off = the car's own shutdown sound, then silence; on = its own start-up sound.
	if not state.ai then
		local off = car:GetAttribute("EngineOff") == true
		if off ~= state.engineOff then
			local seenBefore = state.engineOff ~= nil
			state.engineOff = off
			if off and state.running then
				local bank = state.bank
				if bank and hasId(bank.Shutdown) then
					playRegion(bank, bank.Shutdown, 1, state.body, 1)
				end
				stop(state)
			elseif not off and seenBefore then
				if not state.running and (car == mine or remoteAllowed[car]) then
					build(state)
				end
				local bank = state.bank
				if car ~= mine and bank and hasId(bank.Start) then
					playRegion(bank, bank.Start, 0.9, state.body, 1) -- build plays it for our own car
				end
			end
		end
		if off then
			if car == mine then
				sendEngineState(car, 0, 0)
			end
			return
		end
	end
	-- AI cars only run near the camera, and at most AI_BUILDS_PER_FRAME start per frame.
	if state.ai then
		local near = (state.body.Position - camPos).Magnitude < AI_RANGE
		if near and not state.running and buildsThisFrame < AI_BUILDS_PER_FRAME then
			buildsThisFrame += 1
			build(state)
		elseif not near and state.running then
			stop(state)
		end
		if not state.running then
			return
		end
	elseif car ~= mine and not remoteAllowed[car] then
		if state.running then
			stop(state)
		end
		return
	elseif not state.running then
		build(state)
	end

	local isMine = car == mine
	local ratio: number
	local throttle: number
	local rpmFraction = isMine and car:GetAttribute("RpmFraction")
	local netRpm = not isMine and not state.ai and car:GetAttribute("NetRpm")
	if typeof(rpmFraction) == "number" then
		ratio = rpmFraction
		throttle = math.clamp((tonumber(car:GetAttribute("Throttle")) or 0), 0, 1)
		sendEngineState(car, ratio, throttle)
	elseif typeof(netRpm) == "number" then
		-- Another player's car: their real revs and throttle (Server/EngineNet), so revving in
		-- neutral, pops, the limiter and every tune are heard by everyone.
		ratio = netRpm
		throttle = math.clamp(tonumber(car:GetAttribute("NetThrottle")) or 0, 0, 1)
	else
		local speed = (
			tonumber(car:GetAttribute(Contract.Attributes.Speed)) or state.body.AssemblyLinearVelocity.Magnitude
		)
		ratio = math.clamp(speed / state.maxSpeed, 0, 1)
		throttle = ratio
	end
	if car:GetAttribute(Contract.Attributes.Wrecked) then
		ratio, throttle = 0, 0
	end

	local profile = state.profile
	local pitch = profile.IdlePitch + (profile.TopPitch - profile.IdlePitch) * ratio
	-- Load: a little louder on throttle, softer off it.
	local load = 0.75 + 0.35 * throttle
	-- Tuning shop (Shared/Tuning.ApplyToCar): louder exhaust, rawer EQ, pops. Stock = 0.
	local sndLoud = math.clamp(tonumber(car:GetAttribute("SndLoud")) or 0, 0, 1)
	local sndRaw = math.clamp(tonumber(car:GetAttribute("SndRaw")) or 0, 0, 1)
	-- Exhaust mods in dB, on a square-root curve so even one part is clearly heard: a single
	-- muffler delete (~0.1) is about +5 dB, a full straight pipe (1.0) +16 dB = 6x louder
	-- (Nafis 2026-11-26: "the mods did NOTHING", "should be breaking decibels").
	load *= 10 ^ (LOUD_DB * math.sqrt(sndLoud) / 20)
	local raw = math.sqrt(sndRaw)
	-- A car's own voice in dB (SndBass / SndMid / SndTreble), and from the driver's seat the exhaust
	-- behind the glass: deeper, rounder, with the intake and the turbos in front of it.
	local cabin = car == mine and CABIN_VIEWS[player:GetAttribute("CarView")] == true and workspace.CurrentCamera ~= nil
		and (workspace.CurrentCamera.CFrame.Position - state.body.Position).Magnitude < 9
	state.cabin = (state.cabin or 0) + ((if cabin then 1 else 0) - (state.cabin or 0)) * math.min(dt * 8, 1)
	local inside = state.cabin :: number
	for _, eq in state.tuneEqs do
		eq.LowGain = math.min(7 * raw + (tonumber(car:GetAttribute("SndBass")) or 0) + 1.5 * inside, 10)
		eq.MidGain = -3 * raw + (tonumber(car:GetAttribute("SndMid")) or 0) - 1.5 * inside
		eq.HighGain = math.min(11 * raw + (tonumber(car:GetAttribute("SndTreble")) or 0) - 6 * inside, 10)
	end
	-- Screaming revs (high rpm on throttle, neutral revs included) are a "rev" noise for the
	-- people on the street; a loud exhaust carries further and scares more of them.
	local now = os.clock()
	if not state.ai and ratio > 0.72 and throttle > 0.6 and now >= (state.nextRev or 0) then
		state.nextRev = now + 0.7
		NoiseEvents.Emit({
			car = car,
			position = state.body.Position,
			kind = "rev",
			loudness = math.clamp(0.3 + 0.7 * math.sqrt(sndLoud), 0, 1) * math.clamp((ratio - 0.6) / 0.4, 0.3, 1),
		})
	end
	-- Pops on lift-off: from the factory only a V10 and bigger, everybody else tunes them in.
	local stockEntry = state.vehicleId and CarConfig.StockSounds[state.vehicleId]
	local popChance = math.max(
		if stockEntry and CarConfig.FactoryFire(state.vehicleId) then stockEntry.StockPops else 0,
		math.clamp(tonumber(car:GetAttribute("SndPops")) or 0, 0, 1),
		-- A pop tune makes the off-throttle burble layer come up with its aggression too.
		if typeof(car:GetAttribute("PopPattern")) == "string" and car:GetAttribute("PopPattern") ~= "Clean"
			then 0.5 * math.clamp(tonumber(car:GetAttribute("PopAggr")) or 0.6, 0, 1)
			else 0
	)
	local stock = state.stock
	if stock then
		-- Stock clips: rpm from the gearbox, smoothed ~80 ms; pitch = rpm / reference rpm.
		-- The gearbox's RpmFraction is a fraction of redline (about 0.12 when idling).
		local target = math.max(stock.IdleRpm, stock.RedlineRpm * ratio)
		state.rpm += (target - state.rpm) * math.min(dt / 0.08, 1)
		local rpm = state.rpm
		local idleLayer = if #state.layers > 1 then state.layers[1] else nil
		local cruise = state.layers[#state.layers]
		-- Equal-power crossfade Idle -> Cruise between idle rpm and ~1,900 rpm.
		local t = math.clamp((rpm - stock.IdleRpm) / math.max(1900 - stock.IdleRpm, 1), 0, 1)
		local idleW, cruiseW = math.cos(t * math.pi / 2), math.sin(t * math.pi / 2)
		if not idleLayer then
			cruiseW = 1
		end
		if idleLayer then
			idleLayer.sound.PlaybackSpeed = math.clamp(rpm / stock.IdleRpm, 0.8, 1.6)
			idleLayer.sound.Volume = idleLayer.volume * idleW * load
		end
		-- Below 3,000 rpm the loop slows in proportion; above it the pitch climbs more gently
		-- (1.0 at 3,000 -> 1.7 at redline) so a 3,000 rpm recording never squeals an octave up.
		local cruiseSpeed = if rpm <= CRUISE_RPM
			then rpm / CRUISE_RPM
			else 1 + 0.7 * math.clamp((rpm - CRUISE_RPM) / math.max(stock.RedlineRpm - CRUISE_RPM, 1), 0, 1)
		cruise.sound.PlaybackSpeed = math.clamp(cruiseSpeed, 0.5, 1.7)
		cruise.sound.Volume = cruise.volume * cruiseW * load
		-- Rev limiter: pinned at redline on full throttle, the note stutters ~14 times a second.
		if ratio > 0.97 and throttle > 0.8 then
			local cut = math.floor(os.clock() * 14) % 2 == 0
			cruise.sound.Volume *= if cut then 0.55 else 1
			cruise.sound.PlaybackSpeed *= if cut then 0.97 else 1
		end
		local liftedNow = state.lastThrottle > 0.5 and throttle < 0.2
		local lifted = liftedNow and ratio > 0.25
		local set = samplesFor(state)
		if not state.ai then
			applyRange(state)
			popTune(state, nil, ratio, throttle, liftedNow, load / (0.75 + 0.35 * throttle))
		end
		if not state.ai and lifted and math.random() < popChance then
			local pops = set and set.Pops
			local shared = EngineBanks.Shared
			if type(pops) == "table" and #pops > 0 then
				playOneShot(
					pops[math.random(1, #pops)],
					(0.6 + 0.4 * popChance) * POP_GAIN,
					state.body,
					0.95 + math.random() * 0.1,
					"Engine"
				)
			elseif hasId(shared.CutPop) then
				-- No recorded pops for this engine: the shared exhaust crack.
				playRegion(
					shared,
					shared.CutPop,
					(0.8 + 0.6 * popChance) * POP_GAIN * load / (0.75 + 0.35 * throttle),
					state.body,
					0.85 + math.random() * 0.2
				)
			end
			NoiseEvents.Emit({ car = state.car, position = state.body.Position, kind = "pop", loudness = 0.5 })
		end
		stockInduction(state, ratio, throttle, lifted, isMine, dt)
		state.lastThrottle = throttle
		return
	end
	local bank = state.bank
	if bank then
		updateBank(state, bank, ratio, throttle, load, sndRaw, popChance, isMine, dt)
		return
	end
	if state.sampled then
		-- Recorded loops: each band fades in around its centre and is pitched a little
		-- across its range so the revs keep climbing between recordings.
		for _, layer in state.layers do
			local weight = math.max(0, 1 - math.abs(ratio - layer.ratio) / BAND_WIDTH)
			layer.sound.Volume = layer.volume * weight * load
			layer.sound.PlaybackSpeed = 0.86 + 0.28 * math.clamp((ratio - layer.ratio) / BAND_WIDTH * 0.5 + 0.5, 0, 1)
		end
		local set = samplesFor(state)
		local lifted = state.lastThrottle > 0.6 and throttle < 0.15 and ratio > 0.45
		if set and not state.ai and lifted then
			local pops = set.Pops
			if type(pops) == "table" and #pops > 0 and math.random() < popChance then
				playOneShot(
					pops[math.random(1, #pops)],
					(0.6 + 0.4 * popChance) * POP_GAIN,
					state.body,
					0.95 + math.random() * 0.1,
					"Engine"
				)
			end
			if type(set.Turbo) == "string" and set.Turbo ~= "" then
				playOneShot(set.Turbo, 0.7, state.body, 0.95 + math.random() * 0.1, "Engine")
			end
		end
		if state.whine then
			state.whine.PlaybackSpeed = 0.8 + 0.6 * ratio
			state.whine.Volume = (0.05 + 0.35 * ratio * (0.4 + 0.6 * throttle)) * (if state.ai then AI_VOLUME else 1)
		end
		state.lastThrottle = throttle
		return
	end
	for _, layer in state.layers do
		layer.sound.PlaybackSpeed = pitch * layer.ratio
		-- Octave-up layers come through mostly near the top of the rev range.
		local revWeight = if layer.ratio >= 1.5 then 0.35 + 0.65 * ratio else 1
		layer.sound.Volume = layer.volume * load * revWeight
	end

	-- Induction.
	local whine = state.whine
	if whine then
		local induction = profile.Induction
		if induction == "Supercharged" then
			-- Whine locked to engine speed, no lag.
			whine.PlaybackSpeed = 2.6 + 2.6 * ratio
			whine.Volume = (0.04 + 0.22 * ratio * (0.4 + 0.6 * throttle)) * (if state.ai then AI_VOLUME else 1)
		else
			-- Turbo: boost spools up with throttle and RPM, and falls fast when you lift.
			local target = throttle * math.clamp((ratio - 0.15) / 0.5, 0, 1)
			local rate = if target > state.boost then 1.6 else 6
			state.boost += (target - state.boost) * math.min(rate * dt, 1)
			local twin = induction == "TwinTurbo"
			whine.PlaybackSpeed = 3.2 + 2.2 * state.boost
			whine.Volume = (0.2 * state.boost * (if twin then 1.25 else 1)) * (if state.ai then AI_VOLUME else 1)
			-- Blow-off: lifting off (or a gear change) with boost built up.
			local gear = car:GetAttribute("Gear")
			local lifted = state.lastThrottle > 0.5 and throttle < 0.2
			local shifted = isMine and state.lastGear ~= nil and gear ~= state.lastGear and throttle > 0.5
			if (lifted or shifted) and state.boost > 0.45 then
				blowOff(state, state.boost)
				state.boost *= 0.35
			end
			state.lastGear = gear
		end
	end
	state.lastThrottle = throttle
end

-- Tyre screech (sideways slip), wind (speed) and barrier scrape loops on the local car.
local driving: { screech: Sound?, wind: Sound?, scrape: Sound?, body: BasePart? } = {}
local lastScrape = 0

-- CarController calls this on every light barrier contact; the scrape loop plays while
-- these keep coming.
function CarSounds.Scrape()
	lastScrape = os.clock()
end

local function ramp(value: number, range: { number }): number
	return math.clamp((value - range[1]) / (range[2] - range[1]), 0, 1)
end

updateDriving = function(body: BasePart?, dt: number)
	if driving.body ~= body then
		for _, key in { "screech", "wind", "scrape" } do
			local s = (driving :: any)[key]
			if s then
				s:Destroy();
				(driving :: any)[key] = nil
			end
		end
		driving.body = body
		if body then
			if D.Screech ~= "" then
				driving.screech = makeSound(D.Screech, 0, body, true)
			end
			if D.Wind ~= "" then
				driving.wind = makeSound(D.Wind, 0, body, true)
			end
			if D.Scrape ~= "" then
				driving.scrape = makeSound(D.Scrape, 0, body, true)
			end
		end
	end
	if not body then
		return
	end
	local velocity = body.AssemblyLinearVelocity
	local flat = Vector3.new(velocity.X, 0, velocity.Z)
	local right = body.CFrame.RightVector
	local rightFlat = Vector3.new(right.X, 0, right.Z)
	local slipMph = if rightFlat.Magnitude > 0.2
		then Units.StudsPerSecondToMph(math.abs(flat:Dot(rightFlat.Unit)))
		else 0 -- on its side: no tyres on the road
	local mph = Units.StudsPerSecondToMph(flat.Magnitude)
	local k = math.clamp(dt * 8, 0, 1)
	local screech = driving.screech
	if screech then
		local wrecked = body.Parent and body.Parent:GetAttribute(Contract.Attributes.Wrecked)
		local target = if wrecked then 0 else D.ScreechVolume * ramp(slipMph, D.ScreechSlipMph)
		screech.Volume += (target - screech.Volume) * k
		screech.PlaybackSpeed = 0.9 + 0.2 * ramp(slipMph, D.ScreechSlipMph)
		if screech.Volume > 0.01 and not screech.IsPlaying then
			screech:Play()
		end
	end
	local wind = driving.wind
	if wind then
		wind.Volume += (D.WindVolume * ramp(mph, D.WindMph) - wind.Volume) * k
		wind.PlaybackSpeed = 0.85 + 0.3 * ramp(mph, D.WindMph)
		if wind.Volume > 0.01 and not wind.IsPlaying then
			wind:Play()
		end
	end
	local scrape = driving.scrape
	if scrape then
		local grinding = os.clock() - lastScrape < 0.4 and mph > 15
		local target = if grinding then D.ScrapeVolume else 0
		scrape.Volume += (target - scrape.Volume) * math.clamp(dt * 14, 0, 1)
		scrape.PlaybackSpeed = 0.85 + 0.3 * ramp(mph, { 15, 150 })
		if scrape.Volume > 0.01 and not scrape.IsPlaying then
			scrape:Play()
		elseif scrape.Volume <= 0.01 and scrape.IsPlaying then
			scrape:Stop()
		end
	end
end

local function update(dt: number)
	buildsThisFrame = 0
	local camera = workspace.CurrentCamera
	local camPos = if camera then camera.CFrame.Position else Vector3.zero
	local mine = localCar()
	if os.clock() >= remotePickAt then
		remotePickAt = os.clock() + 0.5
		local near: { { car: Model, d: number } } = {}
		for car, state in engines do
			if not state.ai and car ~= mine and state.body.Parent then
				local d = (state.body.Position - camPos).Magnitude
				if d < REMOTE_RANGE then
					table.insert(near, { car = car, d = d })
				end
			end
		end
		table.sort(near, function(a, b)
			return a.d < b.d
		end)
		table.clear(remoteAllowed)
		for i = 1, math.min(REMOTE_MAX, #near) do
			remoteAllowed[near[i].car] = true
		end
	end
	for car, state in engines do
		if not car.Parent or not state.body.Parent then
			stop(state)
			engines[car] = nil
			if car.Parent then
				-- Its parts streamed out (or the body was rebuilt): pick it up again when back.
				task.spawn(onCarAdded, car)
			end
			continue
		end
		updateEngine(state, dt, camPos, mine)
	end

	-- Whoosh when the local car passes close to a traffic car.
	local body = mine and mine.PrimaryPart
	updateDriving(body, dt)
	if not body then
		return
	end
	local along = Highway.GetDistanceAlong(body.Position)
	local lateral = Highway.GetLateralOffset(body.Position)
	local fast = body.AssemblyLinearVelocity.Magnitude > Units.MphToStudsPerSecond(50)
	for _, traffic in CollectionService:GetTagged(Contract.Tags.TrafficCar) do
		local trafficBody = traffic.PrimaryPart
		if not trafficBody then
			continue
		end
		local relative = Highway.GetDistanceAlong(trafficBody.Position) - along
		local previous = passState[traffic]
		if math.abs(relative) < 40 then
			passState[traffic] = relative
			local close = math.abs(Highway.GetLateralOffset(trafficBody.Position) - lateral) < S.WhooshDistance
			if previous and previous > 0 and relative <= 0 and close and fast then
				local whoosh = makeSound(S.Whoosh, S.WhooshVolume, trafficBody, false)
				whoosh.PlaybackSpeed = 0.9 + math.random() * 0.25
				whoosh.Ended:Once(function()
					whoosh:Destroy()
				end)
				whoosh:Play()
				-- A really tight cut: the driver you just passed leans on the horn.
				local gap = math.abs(Highway.GetLateralOffset(trafficBody.Position) - lateral)
				if #D.Horn > 0 and gap < D.HornDistance and math.random() < D.HornChance then
					local horn = D.Horn[math.random(1, #D.Horn)]
					task.delay(0.15 + math.random() * 0.2, function()
						if trafficBody.Parent then
							playOneShot(horn, 0.9, trafficBody, 0.94 + math.random() * 0.12)
						end
					end)
				end
			end
		else
			passState[traffic] = nil
		end
	end
end

-- A flame burst from the exhaust (Client/Backfire): the bang + whoosh, a random take.
function CarSounds.FlameShot(at: Instance)
	local takes = CarConfig.FlameShot
	if #takes > 0 then
		playOneShot(takes[math.random(1, #takes)], 1, at, 0.92 + math.random() * 0.16, "Engine")
	end
end

-- Plays the crash sound at the local car: a recorded heavy or light take by impact speed
-- (unknown = heavy), or the stock crash until those are uploaded.
function CarSounds.Crash(impactMph: number?)
	local car = localCar()
	local body = car and car.PrimaryPart
	local takes = if impactMph and impactMph < D.HeavyMph and #D.CrashLight > 0 then D.CrashLight else D.CrashHeavy
	if #takes > 0 then
		local volume = if takes == D.CrashLight then 0.8 else 1
		playOneShot(takes[math.random(1, #takes)], volume, body or SoundService, 0.94 + math.random() * 0.12)
		return
	end
	local sound = makeSound(S.Crash, S.CrashVolume, body or SoundService, false)
	sound.PlaybackSpeed = 0.95 + math.random() * 0.15
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	sound:Play()
end

function CarSounds.Start()
	if started then
		return
	end
	started = true
	for _, tag in { Contract.Tags.PlayerCar, Contract.Tags.TrafficCar, "PoliceCar" } do
		CollectionService:GetInstanceAddedSignal(tag):Connect(function(car)
			task.spawn(onCarAdded, car)
		end)
		CollectionService:GetInstanceRemovedSignal(tag):Connect(onCarRemoved)
		for _, car in CollectionService:GetTagged(tag) do
			task.spawn(onCarAdded, car)
		end
	end
	CollectionService:GetInstanceRemovedSignal(Contract.Tags.TrafficCar):Connect(function(traffic)
		passState[traffic :: Model] = nil
	end)
	-- City cars stuck behind a player honk (Server/CityTraffic sets "Honk" = a timestamp).
	local function watchHonk(traffic: Instance)
		traffic:GetAttributeChangedSignal("Honk"):Connect(function()
			local body = (traffic :: Model).PrimaryPart
			if body and #D.Horn > 0 then
				playOneShot(D.Horn[math.random(1, #D.Horn)], 0.8, body, 0.94 + math.random() * 0.12)
			end
		end)
	end
	-- Ambulances / fire trucks (Server/Traffic, attribute "Siren"): a looping siren heard
	-- from far off, gone with the car.
	local function watchSiren(traffic: Instance)
		if D.Siren == "" or not traffic:GetAttribute("Siren") then
			return
		end
		task.spawn(function()
			local body = (traffic :: Model).PrimaryPart or traffic:WaitForChild("Body", 5)
			if not body or not body:IsA("BasePart") then
				return
			end
			local siren = makeSound(D.Siren, D.SirenVolume, body, true)
			siren.RollOffMode = Enum.RollOffMode.InverseTapered
			siren.RollOffMinDistance = 40
			siren.RollOffMaxDistance = 600
			siren.PlaybackSpeed = 0.97 + math.random() * 0.06
			siren:Play()
		end)
	end
	CollectionService:GetInstanceAddedSignal(Contract.Tags.TrafficCar):Connect(function(traffic)
		watchHonk(traffic)
		watchSiren(traffic)
	end)
	for _, traffic in CollectionService:GetTagged(Contract.Tags.TrafficCar) do
		watchHonk(traffic)
		watchSiren(traffic)
	end
	RunService.Heartbeat:Connect(update)
end

return CarSounds
