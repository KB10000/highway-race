-- Arcade driving for the local player's car. The client owns the car's physics,
-- so it sets the Drive/Turn constraints directly from the VehicleSeat's
-- throttle/steer (keyboard, gamepad and touch all work through the seat).
-- Also reports crashes to the server and loops the car at the end of the highway.

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local CityLayout = require(ReplicatedStorage.Shared.CityLayout)
local Highway = Contract.Highway

-- Direction of travel and right vector of the beltway at a world position (they turn on
-- the curves; on the straights and in the city they are the old fixed axes).
local function roadAxes(position: Vector3): (Vector3, Vector3)
	local along = Highway.Locate(position)
	return Highway.DirectionAt(along), Highway.RightAt(along)
end

-- The straighten assist only belongs where roads follow those axes: the beltway itself and the
-- city grid. On ramps and connector freeways (curved, diagonal) it steered cars into the
-- barriers (play test 2026-11-15).
local function onGridRoad(position: Vector3): boolean
	local _, lateral = Highway.Locate(position)
	if lateral > Highway.GetSouthboundOffset() - 50 and lateral < 50 then
		return true
	end
	-- City grid in city-local coordinates (follows CityLayout's offset when the city moves).
	local x, a = CityLayout.ToLocal(position)
	return a > 2700 and a < 10600 and math.abs(x) < 1500
end
local Units = Contract.Units
local CarConfig = require(ReplicatedStorage.Nafis.CarConfig)
local CarSounds = require(script.Parent.CarSounds)
local Transmission = require(ReplicatedStorage.Nafis.Transmission)
local CarPhysicsMath = require(ReplicatedStorage.Nafis.CarPhysicsMath)
local Rigs = require(ReplicatedStorage.Nafis:WaitForChild("Rigs"))
local SimDrive = require(ReplicatedStorage.Nafis.Rigs:WaitForChild("SimDrive"))
local DriveHook = require(script.Parent:WaitForChild("DriveHook"))
local TouchTitle = require(script.Parent:WaitForChild("TouchTitle")) :: any
local Gearboxes = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("Gearboxes"))
local CrashMath = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("CrashMath"))
local Keybinds = require(ReplicatedStorage.Shared.Keybinds)

CarSounds.Start()

-- Gearbox mode: the default from Settings (PreferredTransmission attribute,
-- set by Abdur's menu), else the config default. M / gamepad X toggles it.
local function settingsMode(): Transmission.Mode?
	local value = Players.LocalPlayer:GetAttribute("PreferredTransmission")
	return if value == "Auto" or value == "Manual" then value else nil
end
local preferredMode: Transmission.Mode = settingsMode() or CarConfig.Transmission.DefaultMode

-- Rebound in Settings (Abdur's menu sets LocalPlayer attributes "Keybind<Action>");
-- falls back to the action's default key if unset or invalid.
local function keyFor(action: Keybinds.Action, default: Enum.KeyCode): Enum.KeyCode
	local value = Players.LocalPlayer:GetAttribute(`Keybind{action}`)
	if Keybinds.IsValidKeyName(value) then
		return (Enum.KeyCode :: any)[value]
	end
	return default
end
local SHIFT_UP_ACTION = "NafisShiftUp"
local SHIFT_DOWN_ACTION = "NafisShiftDown"
local TOGGLE_MODE_ACTION = "NafisToggleTransmission"

local player = Players.LocalPlayer
local crashRemote = ReplicatedStorage.Nafis:WaitForChild("Remotes"):WaitForChild("Nafis_Crash") :: RemoteEvent

local STEERING = CarConfig.Steering

-- A vehicle's handling, converted to studs/s once when the player gets in.
type Stats = {
	maxSpeed: number,
	topMph: number, -- before CarConfig.GameTopMph (nitro / slipstream multiply this)
	maxReverse: number,
	accel: number,
	brake: number,
	coast: number,
	steerFull: number,
	steerRateLow: number,
	steerRateHigh: number,
	straightenRate: number,
	gripAccel: number,
	-- Steering feel from the Grip level (CarConfig.Steering): rack speeds and yaw lag.
	steerInRate: number,
	steerOutRate: number,
	steerLag: number,
	latAccel: number, -- studs/s^2: cornering grip limit (yaw rate <= latAccel / speed)
}

-- Detailed cars (rig.Drive): engine, coasting and brakes from their own spec sheet and gearbox.
-- Everything else about them, steering included, is the same as every other car.
type Sim = { car: any, data: any, accel: number, top: number, idle: number }
local function makeSim(car: Model, stats: Stats): Sim?
	local rig = Rigs.Get(car)
	local data = rig and rig.Drive
	if not data then
		return nil
	end
	local id = car:GetAttribute("VehicleId")
	local real = CarConfig.GetVehicle(id).Real
	local box = Gearboxes.Get(id)
	local gears = {}
	for i = 1, #box.Ratios do
		gears[i] = Units.MphToStudsPerSecond(Gearboxes.TopMph(box, i))
	end
	local mph = Units.MphToStudsPerSecond(1)
	local shift = if box.Kind == "Manual" then 0.14 else 0.05
	-- Engine upgrades and tunes shorten the 0-60 they are fitted to.
	local tuned = stats.accel / Units.MphToStudsPerSecond(CarConfig.GetVehicle(id).AccelMph)
	local idle = box.Idle / box.Redline
	gears[#gears] = math.max(gears[#gears], stats.maxSpeed * 1.04) -- Transmission stretches the last gear too
	return {
		car = SimDrive.fit(gears, stats.maxSpeed, real.ZeroTo60 / tuned, 60 * mph, data.Turbo, idle, shift, data.Grip * tuned * mph, data.Punch),
		data = data,
		accel = stats.accel,
		top = stats.maxSpeed,
		idle = idle,
	}
end

-- The car's handling with its Engine / Grip upgrades (UpgEngine / UpgGrip attributes).
local function makeStats(car: Model): Stats
	local vehicle = CarConfig.GetVehicle(car:GetAttribute("VehicleId"))
	local levels = CarConfig.ReadUpgrades(car)
	local U = CarConfig.Upgrades
	local engineSpeed = 1 + levels.Engine * U.EngineSpeed
	local engineAccel = 1 + levels.Engine * U.EngineAccel
	local gripSteer = 1 + levels.Grip * U.GripSteer
	-- Tuning shop multipliers (Shared/Tuning.ApplyToCar), 1 when stock.
	local function tune(name: string): number
		local value = car:GetAttribute(name)
		return if typeof(value) == "number" then math.clamp(value, 1, 2) else 1
	end
	engineSpeed *= tune("TuneSpeed")
	engineAccel *= tune("TuneAccel")
	gripSteer *= tune("TuneGrip")
	gripSteer *= STEERING.RateScale
	-- Stock steering is slower and softer; each Grip level makes it quicker and crisper.
	local quality = CarPhysicsMath.steerQuality(levels.Grip, U.MaxLevel)
	local function feel(range: { Stock: number, Max: number }): number
		return range.Stock + (range.Max - range.Stock) * quality
	end
	return {
		maxSpeed = Units.MphToStudsPerSecond(CarConfig.GameTopMph(vehicle.MaxSpeedMph * engineSpeed)),
		topMph = vehicle.MaxSpeedMph * engineSpeed,
		maxReverse = Units.MphToStudsPerSecond(vehicle.ReverseMph),
		accel = Units.MphToStudsPerSecond(vehicle.AccelMph * engineAccel),
		brake = Units.MphToStudsPerSecond(vehicle.BrakeMph * tune("TuneBrake")),
		coast = Units.MphToStudsPerSecond(vehicle.CoastMph),
		steerFull = Units.MphToStudsPerSecond(vehicle.SteerFullMph),
		steerRateLow = vehicle.SteerRateLow * gripSteer,
		steerRateHigh = vehicle.SteerRateHigh * gripSteer,
		straightenRate = vehicle.StraightenRate,
		gripAccel = vehicle.GripAccel * (1 + levels.Grip * U.GripAccel),
		steerInRate = feel(STEERING.InRate),
		steerOutRate = feel(STEERING.OutRate),
		steerLag = feel(STEERING.Lag),
		latAccel = Units.MphToStudsPerSecond(
			feel(STEERING.LatAccel) * (1 + (tune("TuneGrip") - 1) * STEERING.TuneLatShare)
		),
	}
end

local BARRIER_CRASH_SPEED = Units.MphToStudsPerSecond(CarConfig.Crash.BarrierLateralMph)
local WRECK_PHYSICS = PhysicalProperties.new(0.8, 0.3, 0.15, 1, 1) -- a wreck skids a long way and barely bounces
-- After a wreck the player keeps their car (Nafis 2026-11-10): once it settles control returns
-- right where it lies, facing the way it stopped (Abdur 2026-12-22: "it doesn't need to go
-- stiff and fix itself"). A car on its roof rolls back over by itself first. Only a car that
-- fell off the map is respawned.
local WRECK_SETTLE_TIME = 0.9 -- seconds before a wreck that has stopped is recovered
local WRECK_MAX_TIME = 5 -- recover after this even if still sliding
local TUMBLE_MPH = 170 -- hits harder than this can roll the car
-- Sliding after a hit (see slideStep): the car's momentum carries it and the tyres only scrub.
local SLIDE_MIN_TIME = 0.35
local SLIDE_MAX_TIME = 3.5
local SLIDE_TORQUE = 700 -- x car mass: about 15 rad/s^2 of yaw
local SLIDE_NO_ASSIST = 2.5 -- seconds after a slide before the lane assist may straighten the car
local FELL_OFF_DEPTH = 40 -- this far below the road surface counts as fallen off
local random = Random.new()
-- Drift (hold Shift / L2 / DRIFT button): grip drops so the car slides sideways
-- while it turns harder. Steer in to grow the angle, centre the wheel to hold it,
-- counter-steer to catch it; letting go eases the slide out (CarConfig.Drift).
local DRIFT_ACTION = "NafisDrift"
local DRIFT = CarConfig.Drift
local DRIFT_MAX_SLIP = math.rad(DRIFT.MaxSlipDeg) -- slip angle at full steering lock
local GRIP_RECOVER = STEERING.SlideRecover -- per-second decay of sideways slide with normal grip
local DRIFT_MIN_SPEED = Units.MphToStudsPerSecond(DRIFT.MinMph)
local AIR = CarConfig.Air
local TOUCH = CarConfig.Touch
local CRASH = CarConfig.Crash
local BURNOUT_MPH = 18 -- flooring it below this lights up the rear tyres (smoke + marks)
local drifting = false
-- Handbrake (Space / B / HAND button): locks the rear, scrubs speed and swings the car
-- round much tighter than a drift. For hairpins and 180s.
local HANDBRAKE_ACTION = "NafisHandbrake"
local HANDBRAKE_DECEL = 0.3 -- share of the car's brake strength
-- Smooth braking (Abdur / Nafis 2026-11-16: "make braking smooth and like how real life car
-- physics work"): the pedal force ramps in instead of snapping on, bites harder at speed,
-- pulses like ABS on a long hard stop, and lifting off the throttle at high revs gives a short
-- engine-braking coast-down.
local BRAKE_RAMP = 0.25 -- seconds for the brakes to reach full force
local BRAKE_RELEASE = 0.12 -- seconds to let go
local ABS_AFTER = 0.6 -- seconds of hard braking before the ABS pulse
local ABS_HZ = 11
local ABS_DEPTH = 0.12 -- share of the brake force the pulse takes away at its low point
local ENGINE_BRAKE = 1.2 -- extra coast at the rev limiter (x CoastMph)
local handbrake = false
-- Nitro (N / R1 / NITRO button): while held and the car's server-owned 'Nitro' tank
-- (Server/Nitro) has some left, top speed and acceleration jump. Sets the local
-- attribute 'NitroActive' for the exhaust flames (Client/Backfire) and FOV kick.
local NITRO_ACTION = "NafisNitro"
local NITRO_SPEED = 0.22 -- +22% top speed
local NITRO_ACCEL = 1.1 -- +110% acceleration
-- Side-swipes (see crash): a car mostly beside us (|x| > |z| * RATIO in our space) is a
-- scrape unless the sideways closing speed reaches WRECK_MPH.
local SIDESWIPE_RATIO = 0.45
local SIDESWIPE_WRECK_MPH = 55
local SIDESWIPE_KEEP = 0.9
local scrapeSparks: (BasePart, BasePart) -> ()
local SLIPSTREAM_SPEED = 0.08 -- +8% top speed tucked in behind a car
local SLIPSTREAM_ACCEL = 0.15
local updateSlipstream: (any, number) -> boolean
local nitroHeld = false
local nitroSent = false
local nitroDry = false -- ran empty: let go of the key before it burns again (no stuttering on the last drops)
local nitroRemote = ReplicatedStorage.Nafis.Remotes:WaitForChild("Nafis_Nitro") :: RemoteEvent
-- Grip by surface and weather: lower grip = slides recover slower, steering bites less.
local WET_GRIP = 0.72 -- grip in full rain (Lighting attribute "Rain" = 1)
local LOOSE_GRIP = 0.6 -- grip on grass, dirt, sand, mud
local LOOSE_MATERIALS = {
	[Enum.Material.Grass] = true,
	[Enum.Material.LeafyGrass] = true,
	[Enum.Material.Ground] = true,
	[Enum.Material.Sand] = true,
	[Enum.Material.Mud] = true,
	[Enum.Material.Snow] = true,
}
local SMASHABLE = CarConfig.Smashable
local smashedLocally: { [Model]: boolean } = {}
local smashRemote = ReplicatedStorage.Nafis.Remotes:WaitForChild("Nafis_Smash") :: RemoteEvent
local jumpRemote = ReplicatedStorage.Nafis.Remotes:WaitForChild("Nafis_Jump") :: RemoteEvent
local airStart: number? = nil -- os.clock() when the car left the ground
local airFrom: Vector3? = nil
local lastLip = -math.huge
local airLanding = 0
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
local driftActive = false -- the drift model below is running this frame
local driftSlip = 0 -- current drift slip angle (radians, + = sliding to the right)
local driftSide = 0 -- side the drift is committed to (CarPhysicsMath.driftSlipStep)

-- Studio-only test driver: set the LocalPlayer attribute "DevDrive" to e.g.
-- "throttle=1,steer=-0.6,drift=1" (any subset; throttle/steer -1..1, drift 0/1) and
-- it replaces the player's inputs every frame. Clear it (nil or "") for normal control.
-- Lets scripts (Studio MCP) drive the car, since simulated keys don't reach the game.
type DevInput = { throttle: number, steer: number, drift: boolean, hand: boolean, nitro: boolean }
local devCache: { text: string?, input: DevInput? } = { text = nil, input = nil }
local devWasOn = false
local function devDrive(): DevInput?
	if not RunService:IsStudio() then
		return nil
	end
	local text = Players.LocalPlayer:GetAttribute("DevDrive")
	if typeof(text) ~= "string" or text == "" then
		if devWasOn then
			devWasOn = false
			drifting = false
		end
		return nil
	end
	devWasOn = true
	if text ~= devCache.text then
		local input: DevInput = { throttle = 0, steer = 0, drift = false, hand = false, nitro = false }
		for key, value in string.gmatch(text, "(%a+)%s*=%s*([%-%d%.]+)") do
			local number = tonumber(value) or 0
			if key == "throttle" then
				input.throttle = math.clamp(number, -1, 1)
			elseif key == "steer" then
				input.steer = math.clamp(number, -1, 1)
			elseif key == "drift" then
				input.drift = number ~= 0
			elseif key == "hand" then
				input.hand = number ~= 0
			elseif key == "nitro" then
				input.nitro = number ~= 0
			end
		end
		devCache.text, devCache.input = text, input
	end
	return devCache.input
end

local wreckDoneRemote = ReplicatedStorage.Nafis.Remotes:WaitForChild("Nafis_WreckDone") :: RemoteEvent
local SYNC_MARGIN = 20 -- studs/s the target speed may run ahead of the real speed
local ALIGN_MIN_DOT = math.cos(math.rad(50)) -- only auto-straighten within 50 degrees of the road

type Active = {
	car: Model,
	body: BasePart,
	seat: VehicleSeat,
	drive: LinearVelocity,
	turn: AngularVelocity,
	humanoid: Humanoid,
	stats: Stats,
	gearbox: Transmission.State,
	speed: number,
	lastCrash: number,
	lastScrape: number,
	sim: any, -- detailed cars only (makeSim)
	held: Vector3?, -- velocity kept while a scene has the car frozen (DriveHook)
	brakeLevel: number, -- 0..1, the brake force ramping in (smooth braking)
	brakeHeld: number, -- seconds the brake has been held (ABS pulse after a while)
	connections: { RBXScriptConnection },
	-- Crash physics: set while the car is a free-physics wreck (no control).
	wreckedAt: number?,
	wreckDoneSent: boolean,
	physics: PhysicalProperties?, -- the body's own physics, restored after a wreck
	maxTorque: number,
	-- Spike strips: tyres burst at this time; pull = constant steering pull.
	blownAt: number?,
	pull: number,
	sparks: { ParticleEmitter },
	-- Glancing hits: steer the nose back along the obstacle for a moment.
	deflectUntil: number,
	deflectRate: number,
	driftEndedAt: number, -- os.clock() the last drift ended (softer grip just after)
	steerWheel: number, -- -1..1, where the steering rack is (follows the input at rack speed)
	yawSmooth: number, -- rad/s, the yaw rate after the tyre/chassis lag
	-- Crash slide (Abdur 2026-12-22): set while the car is sliding / spinning after a hit.
	slideAt: number?,
	slideSpin: number, -- rad/s
	slideEndedAt: number,
	before: Vector3, -- velocity last frame, before any bounce
	tumbling: boolean, -- a huge wreck rolling on free physics
	rightingAt: number?, -- rolling back onto its wheels since
}

local active: Active? = nil

local function bindShiftKeys(enabled: boolean)
	ContextActionService:UnbindAction(SHIFT_UP_ACTION)
	ContextActionService:UnbindAction(SHIFT_DOWN_ACTION)
	if not enabled then
		return
	end
	-- Roblox shows seven touch buttons at most and drops the rest: with these two and the engine's there
	-- were eight, and NITRO was the one missing. On a phone they are there in Manual only (the keys always).
	local buttons = preferredMode == "Manual"
	ContextActionService:BindAction(SHIFT_UP_ACTION, function(_, inputState)
		local current = active
		if inputState == Enum.UserInputState.Begin and current then
			Transmission.ShiftUp(current.gearbox, os.clock(), current.stats.maxSpeed, current.speed)
		end
		return Enum.ContextActionResult.Sink
	end, buttons, keyFor("ShiftUp", Enum.KeyCode.E), Enum.KeyCode.ButtonR1)
	ContextActionService:BindAction(SHIFT_DOWN_ACTION, function(_, inputState)
		local current = active
		if inputState == Enum.UserInputState.Begin and current then
			Transmission.ShiftDown(current.gearbox, current.stats.maxSpeed, current.speed, os.clock())
		end
		return Enum.ContextActionResult.Sink
	end, buttons, keyFor("ShiftDown", Enum.KeyCode.Q), Enum.KeyCode.ButtonL1)
	TouchTitle(SHIFT_UP_ACTION, "UP")
	TouchTitle(SHIFT_DOWN_ACTION, "DN")
	ContextActionService:SetPosition(SHIFT_UP_ACTION, UDim2.new(1, -95, 1, -220))
	ContextActionService:SetPosition(SHIFT_DOWN_ACTION, UDim2.new(1, -95, 1, -150))
end

-- The toggle key goes round Auto > Sport > Manual (Abdur 2026-12-22).
local NEXT_MODE: { [Transmission.Mode]: Transmission.Mode } = { Auto = "Sport", Sport = "Manual", Manual = "Auto" }
local MODE_TITLE: { [Transmission.Mode]: string } = { Auto = "AUTO", Sport = "SPORT", Manual = "MAN" }

-- Speedometer, touch button and the driving key card (GearMode) follow the mode.
local function showMode(car: Model, mode: Transmission.Mode)
	car:SetAttribute("Transmission", mode)
	Players.LocalPlayer:SetAttribute("GearMode", mode)
	TouchTitle(TOGGLE_MODE_ACTION, MODE_TITLE[mode])
end

local function onToggleMode(_, inputState: Enum.UserInputState)
	local current = active
	if inputState ~= Enum.UserInputState.Begin or not current then
		return Enum.ContextActionResult.Pass
	end
	preferredMode = NEXT_MODE[preferredMode]
	current.gearbox.mode = preferredMode
	showMode(current.car, preferredMode)
	bindShiftKeys(true) -- Q / E in Auto too: Q = neutral, E = back into drive
	return Enum.ContextActionResult.Sink
end

-- (Re)binds the gearbox toggle, drift, handbrake and nitro to their current keys. Called once
-- when driving starts, then again whenever Settings changes a Keybind<Action> attribute, so a
-- rebind (nitro included) applies immediately without getting out of the car.
-- Ignition: turn the engine off and on (any car). CarSounds plays the car's own shutdown /
-- start-up sound and tells everyone else (Server/EngineNet).
local ENGINE_ACTION = "NafisEngine"
local function onEngine(_, inputState: Enum.UserInputState)
	local current = active
	if inputState ~= Enum.UserInputState.Begin or not current then
		return Enum.ContextActionResult.Pass
	end
	local off = current.car:GetAttribute("EngineOff") == true
	current.car:SetAttribute("EngineOff", if off then nil else true)
	return Enum.ContextActionResult.Sink
end

local function bindMovementActions()
	-- (no touch button: it lay hidden under HAND and took NITRO's place among Roblox's seven)
	ContextActionService:BindAction(ENGINE_ACTION, onEngine, false, keyFor("Engine", Enum.KeyCode.I))
	ContextActionService:BindAction(
		TOGGLE_MODE_ACTION,
		onToggleMode,
		true,
		keyFor("ToggleMode", Enum.KeyCode.V),
		Enum.KeyCode.ButtonX
	) -- M is the map
	TouchTitle(TOGGLE_MODE_ACTION, MODE_TITLE[preferredMode])
	ContextActionService:SetPosition(TOGGLE_MODE_ACTION, UDim2.new(1, -170, 1, -220))
	bindShiftKeys(true) -- Q / E in Auto too: Q = neutral, E = back into drive
	ContextActionService:BindAction(DRIFT_ACTION, function(_, inputState)
		if inputState == Enum.UserInputState.Begin then
			drifting = true
		elseif inputState == Enum.UserInputState.End or inputState == Enum.UserInputState.Cancel then
			drifting = false
		end
		return Enum.ContextActionResult.Sink
	end, true, keyFor("Drift", Enum.KeyCode.LeftShift), Enum.KeyCode.RightShift, Enum.KeyCode.ButtonL2)
	TouchTitle(DRIFT_ACTION, "DRIFT")
	ContextActionService:BindAction(HANDBRAKE_ACTION, function(_, inputState)
		if inputState == Enum.UserInputState.Begin then
			handbrake = true
		elseif inputState == Enum.UserInputState.End or inputState == Enum.UserInputState.Cancel then
			handbrake = false
		end
		return Enum.ContextActionResult.Sink
	end, true, keyFor("Handbrake", Enum.KeyCode.Space), Enum.KeyCode.ButtonB)
	TouchTitle(HANDBRAKE_ACTION, "HAND")
	ContextActionService:BindAction(NITRO_ACTION, function(_, inputState)
		if inputState == Enum.UserInputState.Begin then
			nitroHeld = true
		elseif inputState == Enum.UserInputState.End or inputState == Enum.UserInputState.Cancel then
			nitroHeld = false
		end
		Players.LocalPlayer:SetAttribute("NitroHeld", nitroHeld) -- a lesson that has stopped the car waits for this, by whatever button
		return Enum.ContextActionResult.Sink
	end, true, keyFor("Nitro", Enum.KeyCode.N), Enum.KeyCode.ButtonR1)
	TouchTitle(NITRO_ACTION, "NITRO")
	-- Touch grid (top-left corners, ~70 px cells): bottom row DRIFT, NITRO, gear DN; middle
	-- HAND, AUTO, gear UP; top row ability (Abdur) and camera. Fits iPhone SE landscape.
	-- (HAND used to sit on top of DRIFT.) Mirrored in Abdur's HudLayout spec.
	ContextActionService:SetPosition(DRIFT_ACTION, UDim2.new(1, -240, 1, -150))
	ContextActionService:SetPosition(HANDBRAKE_ACTION, UDim2.new(1, -240, 1, -220))
	ContextActionService:SetPosition(NITRO_ACTION, UDim2.new(1, -170, 1, -150))
end

local function stopDriving()
	airStart, airFrom, lastLip, airLanding = nil, nil, -math.huge, 0
	local current = active
	if not current then
		return
	end
	active = nil
	for _, connection in current.connections do
		connection:Disconnect()
	end
	bindShiftKeys(false)
	ContextActionService:UnbindAction(TOGGLE_MODE_ACTION)
	ContextActionService:UnbindAction(DRIFT_ACTION)
	ContextActionService:UnbindAction(ENGINE_ACTION)
	ContextActionService:UnbindAction(HANDBRAKE_ACTION)
	ContextActionService:UnbindAction(NITRO_ACTION)
	drifting = false
	handbrake = false
	nitroHeld = false
	Players.LocalPlayer:SetAttribute("NitroHeld", nil)
	if nitroSent then
		nitroSent = false
		nitroRemote:FireServer(false)
	end
	current.humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
	-- Let go of the car: the drive constraints keep their last values otherwise, so a
	-- car whose driver ended up outside kept cruising (and turning) on its own.
	if current.drive.Parent then
		current.drive.PlaneVelocity = Vector2.zero
	end
	if current.turn.Parent then
		current.turn.AngularVelocity = Vector3.zero
	end
end

-- The outermost tagged model a part belongs to (car, police car).
local function carModelOf(part: Instance): Model?
	local found: Model? = nil
	local node = part.Parent
	while node and node ~= workspace do
		if
			node:IsA("Model")
			and (
				CollectionService:HasTag(node, Contract.Tags.TrafficCar)
				or CollectionService:HasTag(node, Contract.Tags.PlayerCar)
				or CollectionService:HasTag(node, "PoliceCar")
			)
		then
			found = node
		end
		node = node.Parent
	end
	return found
end

-- Velocity of whatever was hit (server-moved city cars are anchored: use their Speed).
local function velocityOf(hit: BasePart): Vector3
	local model = carModelOf(hit)
	local root = hit.AssemblyRootPart or hit -- the part that is anchored is often not the one we touched
	if model and root.Anchored then
		local speed = model:GetAttribute(Contract.Attributes.Speed)
		return model:GetPivot().LookVector * (if typeof(speed) == "number" then speed else 0)
	end
	return if root.Anchored then Vector3.zero else hit.AssemblyLinearVelocity
end

-- Let go of the grip: from here the car's own momentum and spin carry it (slideStep).
local function loosen(current: Active, spin: number)
	if not current.slideAt then
		current.slideAt = os.clock()
	end
	current.slideSpin = math.clamp(spin, -CrashMath.MaxSpin, CrashMath.MaxSpin)
	current.deflectUntil = 0
	-- Turning only by its own weight: at full steering torque the spinning car would lever
	-- itself off a wall and lose all its speed to it.
	local body = current.body
	current.turn.MaxTorque = math.min(body.AssemblyMass * SLIDE_TORQUE, current.maxTorque)
	current.drive.MaxForce = 0
	local real = body.AssemblyAngularVelocity
	body.AssemblyAngularVelocity = Vector3.new(real.X, current.slideSpin, real.Z)
	driftActive, driftSlip = false, 0
end

-- A wreck: no control until the car has come to rest. It slides and spins off its momentum;
-- a huge hit goes to free physics and can roll. `velocity` is the car's velocity after the hit
-- (left out by callers that only know how hard it was).
local function wreck(current: Active, otherVelocity: Vector3, impactMph: number, velocity: Vector3?, spin: number?)
	if current.wreckedAt then
		return
	end
	local body = current.body
	current.wreckedAt = os.clock()
	current.rightingAt = nil
	-- Crashes never throw the car into the air (Nafis 2026-11-15).
	body.AssemblyLinearVelocity = velocity or otherVelocity + (body.AssemblyLinearVelocity - otherVelocity) * 0.45
	local twist = spin
		or (if random:NextNumber() < 0.5 then -1 else 1)
			* math.min(Units.MphToStudsPerSecond(impactMph) * 0.03, 5)
			* random:NextNumber(0.6, 1)
	loosen(current, twist)
	current.drive.MaxForce = 0
	-- With hardly any speed left there is nothing to roll with: it spins out where it is.
	current.tumbling = impactMph > TUMBLE_MPH and body.AssemblyLinearVelocity.Magnitude > 60
	if current.tumbling then
		current.turn.MaxTorque = 0
		body.CustomPhysicalProperties = WRECK_PHYSICS
		local roll = math.min((impactMph - TUMBLE_MPH) * 0.05, 5) * (if random:NextNumber() < 0.5 then -1 else 1)
		body.AssemblyAngularVelocity = body.CFrame:VectorToWorldSpace(Vector3.new(random:NextNumber(-0.4, 0.4), twist, roll))
	end
	current.car:SetAttribute("Wrecked", true)
	CarSounds.Crash(impactMph)
end

-- The wreck has come to rest on its wheels: control comes back where it is, as it is.
local function recoverFromWreck(current: Active)
	local body = current.body
	body.CustomPhysicalProperties = current.physics
	current.turn.MaxTorque = current.maxTorque
	local look = body.CFrame.LookVector
	current.speed = body.AssemblyLinearVelocity:Dot(look)
	current.slideAt = nil
	current.slideEndedAt = os.clock()
	current.tumbling = false
	current.rightingAt = nil
	current.wreckedAt = nil
	current.wreckDoneSent = false
	current.lastCrash = os.clock()
	current.car:SetAttribute("Wrecked", nil)
end

-- Rolls a car that stopped on its side or roof back onto its wheels, keeping its heading.
-- True once it stands.
local function standUp(current: Active): boolean
	local body = current.body
	local up = body.CFrame.UpVector
	if up.Y > 0.9995 then -- level: the turn control holds whatever lean is left
		return true
	end
	local now = os.clock()
	local since = current.rightingAt or now
	current.rightingAt = since
	if now - since > 2.5 then
		-- Wedged against something: set it down on its wheels here.
		local look = body.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		flat = if flat.Magnitude > 0.1 then flat.Unit else Vector3.new(up.X, 0, up.Z).Unit
		local at = body.Position + Vector3.new(0, body.Size.Y, 0)
		current.car:PivotTo(CFrame.lookAt(at, at + flat) * body.CFrame:ToObjectSpace(current.car:GetPivot()))
		body.AssemblyLinearVelocity = Vector3.zero
		body.AssemblyAngularVelocity = Vector3.zero
		return true
	end
	local axis = up:Cross(Vector3.yAxis)
	axis = if axis.Magnitude > 0.05 then axis.Unit else body.CFrame.LookVector
	local angle = math.acos(math.clamp(up.Y, -1, 1))
	body.CustomPhysicalProperties = current.physics
	current.turn.MaxTorque = current.maxTorque
	current.turn.AngularVelocity = axis * math.clamp(angle * 3.5, 0.6, 4)
	return false
end

-- Where the car touches `hit` and which way the hit pushes it (flat, world space). Uses
-- the closest point on the hit part's box, not its centre: a long barrier's centre can be
-- far down the road, which made scrapes along it count as head-on hits.
local function contactOf(body: BasePart, hit: BasePart): (Vector3, Vector3)
	local rel = hit.CFrame:PointToObjectSpace(body.Position)
	local half = hit.Size / 2
	local x, y, z = CarPhysicsMath.closestOnBox(rel.X, rel.Y, rel.Z, half.X, half.Y, half.Z)
	local point = hit.CFrame:PointToWorldSpace(Vector3.new(x, y, z))
	local away = body.Position - point
	away = Vector3.new(away.X, 0, away.Z)
	if away.Magnitude < 1e-3 then
		-- Car centre inside the box (thin part / deep overlap): fall back to centre-to-centre.
		away = body.Position - hit.Position
		away = Vector3.new(away.X, 0, away.Z)
	end
	local normal = if away.Magnitude > 1e-3 then away.Unit else -body.CFrame.LookVector
	return point, normal
end

-- Our own bodywork nearest to what was hit, in the car body's space. A wall is met corner first;
-- another car is met where its own box is closest.
local function struckAt(current: Active, hit: BasePart, normal: Vector3): Vector3
	local body = current.body
	local hitbox = current.car:FindFirstChild("Hitbox")
	local size = if hitbox and hitbox:IsA("BasePart") then hitbox.Size else body.Size
	local centre = if hitbox and hitbox:IsA("BasePart")
		then body.CFrame:PointToObjectSpace(hitbox.Position)
		else Vector3.zero
	local half = size / 2
	local n = body.CFrame:VectorToObjectSpace(normal)
	local y = centre.Y - size.Y * 0.25 -- bumper height
	if carModelOf(hit) then
		-- The middle of the stretch where the two boxes meet, along and across our car.
		local there = body.CFrame:ToObjectSpace(hit.CFrame)
		local far = hit.Size / 2
		local wide = math.abs(there.RightVector.X) * far.X + math.abs(there.LookVector.X) * far.Z
		local long = math.abs(there.RightVector.Z) * far.X + math.abs(there.LookVector.Z) * far.Z
		local function middle(at: number, reach: number, own: number): number
			local low, high = math.max(at - reach, -own), math.min(at + reach, own)
			return math.clamp((low + high) / 2, -own, own)
		end
		local x = middle(there.X - centre.X, wide, half.X)
		local z = middle(there.Z - centre.Z, long, half.Z)
		-- Onto the side that was hit (the boxes overlap a little by the time it is noticed).
		if math.abs(n.X) * half.Z > math.abs(n.Z) * half.X then
			x = -math.sign(n.X) * half.X
		else
			z = -math.sign(n.Z) * half.Z
		end
		return Vector3.new(centre.X + x, y, centre.Z + z)
	end
	return Vector3.new(
		centre.X - half.X * math.clamp(n.X * 5, -1, 1),
		y,
		centre.Z - half.Z * math.clamp(n.Z * 5, -1, 1)
	)
end

-- How hard a car has to be hit before the server knocks it away (Server/CrashPhysics). Below
-- that it stays put, like a wall.
local function movesAt(model: Model): number
	return if model:GetAttribute("Armored") then 110 elseif model:GetAttribute("Tough") then 70 else 30
end

-- The server needs a moment to send the other car flying. Until then it stands in our way like a
-- wall, so our own car ignores it: both carry on from the hit at once.
local PASS_TIME = 2.5
-- If it has not been thrown by then (pinned at a corner, too far away, refused) it is solid again
-- and physics pushes us back out, so nobody is left standing inside it.
local THROW_WAIT = 0.5
local function passThrough(current: Active, model: Model)
	local parts = {}
	local reach = model:GetExtentsSize().Z / 2 + 10 -- clear of each other
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.CanCollide then
			part.CanCollide = false
			table.insert(parts, part)
		end
	end
	task.spawn(function()
		local since = os.clock()
		repeat
			task.wait(0.1)
			local apart = not model.Parent
				or not current.body.Parent
				or (model:GetPivot().Position - current.body.Position).Magnitude > reach
			local root = model.PrimaryPart
			local standing = root == nil or root.AssemblyLinearVelocity.Magnitude < 6
			local waited = os.clock() - since
		until apart and waited > 0.3 or standing and waited > THROW_WAIT or waited > PASS_TIME
		for _, part in parts do
			part.CanCollide = true
		end
	end)
end

-- The hit itself: what it does to the car's velocity and spin (Shared/CrashMath.Impulse), from
-- the speed the car had before the bounce, the weight of what it met and where it was struck.
local function bounce(current: Active, hit: BasePart, otherVelocity: Vector3, normal: Vector3, at: Vector3, mph: number): (Vector3, number)
	local body = current.body
	local other = carModelOf(hit)
	local share = 0 -- walls, barriers and cars hit too softly don't move
	if other and mph >= movesAt(other) + 3 then
		share = if other:GetExtentsSize().Z > 20 then 0.35 else 1 -- trucks weigh about three cars
		if not CollectionService:HasTag(other, Contract.Tags.PlayerCar) then
			passThrough(current, other)
		end
	end
	local arm = body.CFrame:VectorToWorldSpace(at)
	local v = current.before
	local hitbox = current.car:FindFirstChild("Hitbox")
	local size = if hitbox and hitbox:IsA("BasePart") then hitbox.Size else body.Size
	local inertia = (size.X * size.X + size.Z * size.Z) / 12
	local dvx, dvz, dSpin = CrashMath.Impulse(
		v.X, v.Z, otherVelocity.X, otherVelocity.Z, normal.X, normal.Z, arm.X, arm.Z, share, inertia
	)
	local after = Vector3.new(v.X + dvx, math.min(body.AssemblyLinearVelocity.Y, 4), v.Z + dvz)
	-- Nothing is ever hit perfectly square.
	local spin = body.AssemblyAngularVelocity.Y * 0.5 + dSpin + random:NextNumber(-0.35, 0.35)
	return after, spin
end

-- Glancing contact: keep most of the speed and turn the nose back along the obstacle for
-- a moment, so the car slides off it instead of sticking, bouncing or spinning into it.
local function deflect(current: Active, normal: Vector3, closingMph: number)
	local look = current.body.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 1e-3 then
		return
	end
	flat = flat.Unit
	current.speed *= CarPhysicsMath.glanceKeep(closingMph, CRASH.GlanceLossPerMph, CRASH.GlanceMinKeep)
	local rate = CarPhysicsMath.deflectYaw(flat.X, flat.Z, normal.X, normal.Z, CRASH.DeflectGain, CRASH.DeflectMaxRate)
		* math.clamp((math.abs(current.speed) - 8) / 30, 0, 1) -- a car that has all but stopped doesn't turn by itself
	if rate ~= 0 then
		current.deflectRate = if current.speed >= 0 then rate else -rate
		current.deflectUntil = os.clock() + CRASH.DeflectTime
	end
end

-- Burning nitro, whatever stands in front is blown out of the way (Server/NitroDemolition; the opening:
-- Opening/Ram) and this car does not feel it at all (Nafis 2026-12-24). The server needs a moment, so
-- the contact is taken away here at once.
-- The burnt-out cars, police and ambulance of an accident scene (Server/Accidents) count as well.
local function sceneCarOf(part: BasePart): Model?
	local node: Instance? = part
	while node and node ~= workspace do
		local above: Instance? = node.Parent
		if node:IsA("Model") and above and CollectionService:HasTag(above, "AccidentScene") then
			return node
		end
		node = above
	end
	return nil
end
local BLAST_SPEED = -1 -- active nitro also clears NPCs when starting against a blockade
local function blasting(current: Active, model: Model?): boolean
	if not model or current.wreckedAt or current.car:GetAttribute("NitroActive") ~= true then
		return false
	end
	if CollectionService:HasTag(model, Contract.Tags.PlayerCar) then
		return false -- other players' cars are never scenery
	end
	local body = current.body
	return (model:HasTag(Contract.Tags.TrafficCar) or model:HasTag("PoliceCar")) and body.AssemblyLinearVelocity:Dot(body.CFrame.LookVector) >= BLAST_SPEED
end

local function crash(current: Active, hit: BasePart, _keep: number, impactMph: number?)
	current.lastCrash = os.clock()
	local otherVelocity = velocityOf(hit)
	local contact, normal = contactOf(current.body, hit)
	-- The police running into us: a bang and a few sparks, now and then a scratch. It never costs any
	-- speed (Nafis 2026-12-24). Driving into THEM is our own crash, as with anybody else.
	local cop = carModelOf(hit)
	cop = if cop and CollectionService:HasTag(cop, "PoliceCar") then cop else nil
	if cop then
		local theirs, ours = otherVelocity:Dot(normal), -current.before:Dot(normal)
		local spot = current.body.CFrame:PointToObjectSpace(contact)
		local alongside = math.abs(spot.X) > math.abs(spot.Z) * SIDESWIPE_RATIO
		if theirs > math.max(ours, 0) or alongside then
			CarSounds.Crash(math.min(Units.StudsPerSecondToMph(math.abs(theirs + ours)), 60))
			scrapeSparks(current.body, hit)
			if random:NextNumber() < 0.2 then
				crashRemote:FireServer(hit, "scrape")
			end
			return
		end
	end
	-- Side-swipe: slipping between cars and touching one that is mostly BESIDE us (not
	-- ahead / behind) is a scrape, not a crash. Passing a 60 mph car at 200 mph makes the
	-- total speed difference huge even for a graze, so only the sideways part counts, and
	-- below SIDESWIPE_WRECK_MPH it just costs a little speed and damage (Nafis 2026-11-12).
	if not impactMph then
		local local_ = current.body.CFrame:PointToObjectSpace(contact)
		local beside = math.abs(local_.X) > math.abs(local_.Z) * SIDESWIPE_RATIO
		if beside then
			local right = current.body.CFrame.RightVector
			local lateralMph =
				Units.StudsPerSecondToMph(math.abs((current.body.AssemblyLinearVelocity - otherVelocity):Dot(right)))
			if lateralMph < SIDESWIPE_WRECK_MPH then
				current.speed *= SIDESWIPE_KEEP
				deflect(current, normal, 0) -- ease away from it, no extra speed loss
				CarSounds.Crash(lateralMph)
				CarSounds.Scrape()
				scrapeSparks(current.body, hit)
				crashRemote:FireServer(hit, "scrape")
				return
			end
		end
	end
	-- Task 4b (Nafis 2026-11-15): only the part of the impact straight into the obstacle
	-- counts (closing speed along the contact normal). Glancing hits cost a little speed and
	-- nudge the car off; hard hits cost speed in proportion and twitch the car; only a big
	-- head-on hit (WreckMph, ~110) is a full physics wreck.
	local rel = current.before - otherVelocity
	local mph = impactMph or Units.StudsPerSecondToMph(math.max(0, -rel:Dot(normal)))
	local at = struckAt(current, hit, normal)
	local into = current.body.CFrame:VectorToObjectSpace(normal)
	local wrecked = mph >= CarConfig.Crash.WreckMph
	local answer = DriveHook.onHit and DriveHook.onHit(mph)
	if answer == "ignore" then
		return
	elseif answer == "wreck" then
		wrecked = true
	end
	if not wrecked then
		local closingMph = mph
		if closingMph < CRASH.GlanceMph then
			-- Glance: slide off it (the old spin turned the nose INTO the obstacle, which
			-- made cars stick, jitter and bump along it).
			deflect(current, normal, closingMph)
			CarSounds.Crash(closingMph)
			CarSounds.Scrape()
			scrapeSparks(current.body, hit)
		else
			-- Hard hit: the push at the contact point twists the car (front-corner hit swings
			-- the nose away, rear-corner hit swings the tail away), and its momentum carries it on.
			local after, spin = bounce(current, hit, otherVelocity, normal, at, mph)
			current.body.AssemblyLinearVelocity = after
			current.speed = after:Dot(current.body.CFrame.LookVector)
			loosen(current, spin)
			CarSounds.Crash(closingMph)
		end
		crashRemote:FireServer(hit, false, closingMph, at, into)
		return
	end
	local after, spin = bounce(current, hit, otherVelocity, normal, at, mph)
	wreck(current, otherVelocity, mph, after, spin)
	crashRemote:FireServer(hit, true, mph, at, into)
end

-- Wheel repair (the TyresBlown attribute is cleared on the server): undo the blow-out.
local function repairTyres(current: Active)
	if not current.blownAt then
		return
	end
	current.blownAt = nil
	current.pull = 0
	for _, sparks in current.sparks do
		sparks:Destroy()
	end
	table.clear(current.sparks)
	for _, child in current.body:GetChildren() do
		if child.Name == "RimSparks" then
			child:Destroy()
		end
	end
end

-- Spike strips (Contract.BlowTyres): the tyres burst. Rims scrape and throw sparks,
-- the car pulls to one side and wobbles, top speed falls away; above ~85 mph it
-- spins out, and above ~140 mph it may flip.
local function blowTyres(current: Active)
	if current.blownAt or current.wreckedAt then
		return
	end
	local now = os.clock()
	current.blownAt = now
	current.pull = (if random:NextNumber() < 0.5 then -1 else 1) * random:NextNumber(0.12, 0.28)
	CarSounds.Crash()

	-- Sparks from all four wheels (rims on tarmac).
	local body = current.body
	local half = body.Size / 2
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			local attachment = Instance.new("Attachment")
			attachment.Name = "RimSparks"
			attachment.Position = Vector3.new(x * half.X * 0.85, -half.Y, z * half.Z * 0.62)
			attachment.Parent = body
			local sparks = Instance.new("ParticleEmitter")
			sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			sparks.Color = ColorSequence.new(Color3.fromRGB(255, 210, 110), Color3.fromRGB(255, 110, 20))
			sparks.LightEmission = 1
			sparks.Size = NumberSequence.new(0.25, 0)
			sparks.Lifetime = NumberRange.new(0.15, 0.4)
			sparks.Speed = NumberRange.new(8, 22)
			sparks.SpreadAngle = Vector2.new(35, 35)
			sparks.EmissionDirection = Enum.NormalId.Back
			sparks.Acceleration = Vector3.new(0, -40, 0)
			sparks.Rate = 0
			sparks.Parent = attachment
			table.insert(current.sparks, sparks)
		end
	end

	local mph = Units.StudsPerSecondToMph(math.abs(current.speed))
	if mph > 140 and random:NextNumber() < 0.35 then
		wreck(current, Vector3.zero, mph * 0.9) -- flips at this speed
		crashRemote:FireServer(body, true)
	elseif mph > 85 then
		loosen(current, (if current.pull > 0 then -1 else 1) * math.clamp(mph / 36, 2.2, 4.5))
	end
end

-- Smash through a roadside prop: pass through it locally at once, and ask the server
-- to throw the real one (Server/Smashables). Small speed loss, never a crash.
local function trySmash(current: Active, prop: Model)
	if prop:GetAttribute("Smashed") or smashedLocally[prop] then
		return
	end
	smashedLocally[prop] = true
	local parts = {}
	for _, part in prop:GetDescendants() do
		if part:IsA("BasePart") and part.CanCollide then
			part.CanCollide = false
			table.insert(parts, part)
		end
	end
	smashRemote:FireServer(prop)
	current.speed *= 0.92
	task.spawn(function()
		task.wait(0.8)
		if prop:GetAttribute("Smashed") then
			task.wait(1.7) -- it flew off; otherwise the server left it standing and it is solid again now
		end
		smashedLocally[prop] = nil
		for _, part in parts do
			part.CanCollide = true
		end
	end)
end

-- The physics chassis can't report touches, so look just ahead of the car each frame
-- for smashable props before it runs into them.
local smashParams = OverlapParams.new()
smashParams.FilterType = Enum.RaycastFilterType.Exclude
local function checkSmash(current: Active)
	local body = current.body
	local speed = math.abs(current.speed)
	if speed < 15 then
		return
	end
	local reach = 2 + speed * 0.06
	local size = current.car:GetExtentsSize()
	smashParams.FilterDescendantsInstances = { current.car, player.Character :: Instance }
	local box = body.CFrame * CFrame.new(0, 0, -(size.Z / 2 + reach / 2) * (if current.speed >= 0 then 1 else -1))
	for _, part in workspace:GetPartBoundsInBox(box, Vector3.new(size.X + 1, size.Y + 2, reach), smashParams) do
		local prop = part:FindFirstAncestorOfClass("Model")
		if prop and SMASHABLE[prop.Name] then
			trySmash(current, prop)
		end
	end
end

-- Sparks off the side of the car that's grinding a barrier (one emitter per side, reused).
local sparkEmitters: { [BasePart]: { [number]: ParticleEmitter } } = {}
scrapeSparks = function(body: BasePart, barrier: BasePart)
	-- Barriers run along the highway, so compare offsets across it (a long barrier part's
	-- centre can be far ahead of the car), then map onto the car's own right side.
	local across = Highway.GetLateralOffset(barrier.Position) - Highway.GetLateralOffset(body.Position)
	local _, roadRight = roadAxes(body.Position)
	local facing = body.CFrame.RightVector:Dot(roadRight)
	local side = if across * facing > 0 then 1 else -1
	local set = sparkEmitters[body]
	if not set then
		set = {}
		sparkEmitters[body] = set
		body.Destroying:Once(function()
			sparkEmitters[body] = nil
		end)
	end
	local emitter = set[side]
	if not emitter then
		local attachment = Instance.new("Attachment")
		attachment.Name = "ScrapeSparks"
		attachment.Position = Vector3.new(side * body.Size.X / 2, -body.Size.Y * 0.3, 0)
		attachment.Parent = body
		local e = Instance.new("ParticleEmitter")
		e.Enabled = false
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.Color = ColorSequence.new(Color3.fromRGB(255, 220, 120), Color3.fromRGB(255, 120, 30))
		e.LightEmission = 1
		e.Size = NumberSequence.new(0.35, 0)
		e.Lifetime = NumberRange.new(0.15, 0.4)
		e.Speed = NumberRange.new(12, 28)
		e.SpreadAngle = Vector2.new(35, 25)
		e.Acceleration = Vector3.new(0, -60, 0)
		e.EmissionDirection = Enum.NormalId.Back
		e.Parent = attachment
		set[side] = e
		emitter = e
	end
	emitter:Emit(14)
end

local function onTouched(hit: BasePart)
	local current = active
	-- The body touches the road constantly; skip it first.
	if not current or current.wreckedAt or CollectionService:HasTag(hit, "Road") or hit:IsDescendantOf(current.car) then
		return
	end
	local character = player.Character
	if character and hit:IsDescendantOf(character) then
		return
	end
	-- Lamp posts, signs, traffic lights, crash cushions: smash straight through them
	-- (Server/Smashables throws them); only a small speed loss, no crash.
	local prop = hit:FindFirstAncestorOfClass("Model")
	if prop and SMASHABLE[prop.Name] then
		trySmash(current, prop)
		return
	end
	local struck = carModelOf(hit) or sceneCarOf(hit)
	if not struck and not hit.Anchored and hit.Name == "Debris" then
		return -- bits of somebody else's crash
	end
	if blasting(current, struck) then
		passThrough(current, struck :: Model)
		return
	end
	if os.clock() - current.lastCrash < CarConfig.Crash.Cooldown then
		return
	end

	local model = hit:FindFirstAncestorOfClass("Model")
	if
		model
		and (
			CollectionService:HasTag(model, Contract.Tags.TrafficCar)
			or CollectionService:HasTag(model, Contract.Tags.PlayerCar)
			or CollectionService:HasTag(model, "PoliceCar")
		)
	then
		crash(current, hit, CarConfig.Crash.SpeedKeep)
	elseif CollectionService:HasTag(hit, "Barrier") then
		-- Speed straight into the barrier's face (its real surface normal: the road's axes
		-- were wrong on cross streets and bends, so plain scrapes counted as crashes).
		local _, normal = contactOf(current.body, hit)
		local sideways = math.max(0, -current.body.AssemblyLinearVelocity:Dot(normal))
		if sideways > BARRIER_CRASH_SPEED then
			-- A barrier stops you sideways: the impact is the sideways speed (scaled up,
			-- a concrete wall is far harder than another car).
			crash(current, hit, CarConfig.Crash.SpeedKeep, Units.StudsPerSecondToMph(sideways) * 1.4)
		elseif os.clock() - current.lastScrape > 0.1 then
			-- Touched fires for every barrier piece and every frame of contact; without this
			-- limit a long grind multiplied the speed down to a dead stop with no crash
			-- (play-test bug 2026-11-15). At most 10 scrapes a second: about 14% a second.
			current.lastScrape = os.clock()
			current.speed *= CarConfig.Crash.BarrierScrapeKeep
			deflect(current, normal, 0) -- steer off the wall instead of grinding along it
			CarSounds.Scrape()
			scrapeSparks(current.body, hit)
		end
	end
end

-- Continuous collision (Abdur 2026-12-02: fast, max-tuned cars slid under the tank, under
-- other cars and through walls). The visible hitbox (CarSkin) never touches Default parts and
-- the chassis box is low, so walls, the tank's hull or a truck's body could be driven into or
-- under, and at top speed a car moves several studs a frame. Every frame a box the car's width
-- and length, from just above kerb height (stepUp climbs lower lips) to bonnet height, is swept
-- along where the car is about to go. Anything solid in the way (CarSolid's view: Default,
-- other cars, barriers) caps the speed into it so the car reaches it but never passes it, and
-- a hard head-on hit is reported through the normal crash rules.
local SWEEP = {
	MinSpeed = 25, -- studs/s; slower than this the physics contact is enough
	Clear = CarConfig.StepUp.MaxStep + 0.3, -- studs above the chassis bottom (stepUp handles lower lips)
	Height = 3.2, -- studs above the chassis bottom: bonnet height, under signs and leaves
	Frames = 2, -- look this many frames ahead
	Gap = 0.35, -- studs kept to the obstacle
	MaxUpNormal = 0.55, -- steeper faces than this are slopes to drive up, not walls
	HeadOn = 0.35, -- share of the speed going into the face to count as a hit, not a graze
}
local sweepParams = RaycastParams.new()
sweepParams.FilterType = Enum.RaycastFilterType.Exclude
sweepParams.RespectCanCollide = true
sweepParams.CollisionGroup = "CarSolid" -- Shared/CollisionGroups.Solid: hits Default, cars and barriers

local function ignoreInSweep(hit: BasePart): boolean
	if CollectionService:HasTag(hit, "Road") then
		return true
	end
	local model = hit:FindFirstAncestorOfClass("Model")
	-- People are knocked down by their own code, never a wall.
	return model ~= nil and model:FindFirstChildOfClass("Humanoid") ~= nil
end

-- Returns the forward and sideways drive speeds, capped so the car stops at whatever is ahead.
local function sweepAhead(current: Active, speed: number, lateral: number, dt: number): (number, number)
	local body = current.body
	local cf = body.CFrame
	local forward, right = cf.LookVector, cf.RightVector
	local want = forward * speed + right * lateral
	local flat = Vector3.new(want.X, 0, want.Z)
	local moving = flat.Magnitude
	if moving < SWEEP.MinSpeed then
		return speed, lateral
	end
	local hitbox = current.car:FindFirstChild("Hitbox")
	local footprint = if hitbox and hitbox:IsA("BasePart") then hitbox.Size else body.Size
	local bottom = body.Position.Y - body.Size.Y / 2
	local height = SWEEP.Height - SWEEP.Clear
	local yaw = CFrame.lookAt(Vector3.zero, Vector3.new(forward.X, 0, forward.Z))
	local origin = CFrame.new(body.Position.X, bottom + SWEEP.Clear + height / 2, body.Position.Z) * yaw
	-- Slightly narrower than the body so a car can still slip through a gap it fits.
	local size = Vector3.new(footprint.X * 0.92, height, math.max(footprint.Z, body.Size.Z) * 0.96)
	local direction = flat.Unit
	local reach = moving * dt * SWEEP.Frames + 1
	sweepParams.FilterDescendantsInstances = { current.car, player.Character :: Instance }
	local result = workspace:Blockcast(origin, size, direction * reach, sweepParams)
	if not result or math.abs(result.Normal.Y) > SWEEP.MaxUpNormal or ignoreInSweep(result.Instance) then
		return speed, lateral
	end
	local hit = result.Instance
	local prop = hit:FindFirstAncestorOfClass("Model")
	local ahead = carModelOf(hit) or sceneCarOf(hit)
	if blasting(current, ahead) then
		passThrough(current, ahead :: Model)
		return speed, lateral
	end
	if prop and SMASHABLE[prop.Name] then
		onTouched(hit) -- lamp posts and signs are smashed through, not stopped at
		return speed, lateral
	end
	local normal = Vector3.new(result.Normal.X, 0, result.Normal.Z)
	if normal.Magnitude < 1e-3 then
		return speed, lateral
	end
	normal = normal.Unit
	local otherVelocity = velocityOf(hit)
	local closing = -(flat - Vector3.new(otherVelocity.X, 0, otherVelocity.Z)):Dot(normal)
	if closing <= 0 then
		return speed, lateral -- it is pulling away as fast as we close
	end
	-- Most it may close this frame and still stop SWEEP.Gap short of the face.
	local gap = math.max(result.Distance * direction:Dot(-normal) - SWEEP.Gap, 0)
	local allowed = gap / (dt * SWEEP.Frames)
	if closing <= allowed then
		return speed, lateral
	end
	-- A real hit (not a graze) gets the usual crash / barrier handling first.
	if
		closing > moving * SWEEP.HeadOn
		and not current.wreckedAt
		and (not current.slideAt or os.clock() - current.lastCrash >= CarConfig.Crash.Cooldown)
	then
		if os.clock() - current.lastCrash >= CarConfig.Crash.Cooldown then
			local model = carModelOf(hit)
			if model or CollectionService:HasTag(hit, "Barrier") then
				onTouched(hit)
			elseif Units.StudsPerSecondToMph(closing) > CarConfig.Crash.BarrierLateralMph then
				-- Walls, the tank, the tunnel: as hard as a barrier.
				crash(current, hit, CarConfig.Crash.SpeedKeep, Units.StudsPerSecondToMph(closing) * 1.4)
			end
		end
		if current.wreckedAt or current.slideAt then
			return current.speed, lateral -- the hit has already set where the car goes from here
		end
		speed = math.clamp(speed, -math.abs(current.speed), math.abs(current.speed))
		want = forward * speed + right * lateral
	end
	-- Take away the part of the motion that would carry the car into the face.
	local into = -want:Dot(normal)
	if into > allowed then
		want += normal * (into - allowed)
	end
	-- Physics can still be carrying the car in faster than the drive wants (a shove, a wreck).
	local velocity = body.AssemblyLinearVelocity
	local bodyInto = -velocity:Dot(normal)
	if bodyInto > allowed then
		body.AssemblyLinearVelocity = velocity + normal * (bodyInto - allowed)
	end
	return want:Dot(forward), want:Dot(right)
end

local function startDriving(humanoid: Humanoid, seat: VehicleSeat)
	stopDriving()
	local car = seat.Parent
	if not car or not car:IsA("Model") then
		return
	end
	if
		not CollectionService:HasTag(car, Contract.Tags.PlayerCar)
		or car:GetAttribute(Contract.Attributes.OwnerUserId) ~= player.UserId
	then
		return
	end
	local body = car.PrimaryPart
	local drive = body and body:FindFirstChild("Drive")
	local turn = body and body:FindFirstChild("Turn")
	if not body or not drive or not drive:IsA("LinearVelocity") or not turn or not turn:IsA("AngularVelocity") then
		return
	end

	-- No jumping out of the car onto a busy highway.
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)

	-- Every car spawn starts in the automatic gearbox (Nafis 2026-12-13), whatever the saved
	-- default; the toggle key or Settings can still switch to Manual during the drive.
	preferredMode = "Auto"

	local current: Active = {
		car = car,
		body = body,
		seat = seat,
		drive = drive,
		turn = turn,
		humanoid = humanoid,
		stats = makeStats(car),
		sim = makeSim(car, makeStats(car)),
		gearbox = Transmission.new(preferredMode, car:GetAttribute("VehicleId")),
		speed = 0,
		lastCrash = 0,
		lastScrape = 0,
		brakeLevel = 0,
		brakeHeld = 0,
		connections = {},
		wreckedAt = nil,
		wreckDoneSent = false,
		physics = body.CustomPhysicalProperties,
		maxTorque = turn.MaxTorque,
		blownAt = nil,
		pull = 0,
		sparks = {},
		deflectUntil = 0,
		deflectRate = 0,
		driftEndedAt = -math.huge,
		steerWheel = 0,
		yawSmooth = 0,
		slideAt = nil,
		slideSpin = 0,
		slideEndedAt = -math.huge,
		before = body.AssemblyLinearVelocity,
		tumbling = false,
		rightingAt = nil,
	}
	table.insert(
		current.connections,
		car:GetAttributeChangedSignal(Contract.Attributes.TyresBlown):Connect(function()
			if car:GetAttribute(Contract.Attributes.TyresBlown) then
				blowTyres(current)
			else
				repairTyres(current)
			end
		end)
	)
	-- Crashes come from the car's collision surface: the Blender skin parts when
	-- the car has a model, or the Body box for placeholder cars (CanTouch on both).
	for _, part in car:GetDescendants() do
		if part:IsA("BasePart") and part.CanTouch and not part:IsA("Seat") and not part:IsA("VehicleSeat") then
			table.insert(current.connections, part.Touched:Connect(onTouched))
		end
	end
	-- Garage upgrades bought while driving apply straight away.
	for _, attr in { "UpgEngine", "UpgGrip", "TuneSpeed", "TuneAccel", "TuneGrip", "TuneBrake" } do
		table.insert(
			current.connections,
			car:GetAttributeChangedSignal(attr):Connect(function()
				current.stats = makeStats(car)
				current.sim = makeSim(car, current.stats)
			end)
		)
	end
	table.insert(
		current.connections,
		car.AncestryChanged:Connect(function()
			if not car:IsDescendantOf(workspace) then
				stopDriving()
			end
		end)
	)
	active = current

	showMode(car, preferredMode)
	bindMovementActions()
end

-- Slipstream slingshot: running up close behind a traffic / police car (8-50 studs
-- straight ahead, within ~3.5 studs of our line) above 70 mph charges a short boost
-- that carries you past as you swing out (SLIPSTREAM_HOLD seconds after the last
-- moment in its wake). Sets the car attribute "Slipstream" (local) for the HUD.
local SLIPSTREAM_MIN = Units.MphToStudsPerSecond(70)
local SLIPSTREAM_HOLD = 1.5
local lastDraft = -math.huge
updateSlipstream = function(current: Active, dt: number): boolean
	local body = current.body
	local look = body.CFrame.LookVector
	local found = false
	if current.speed > SLIPSTREAM_MIN and not current.wreckedAt then
		for _, tag in { Contract.Tags.TrafficCar, "PoliceCar" } do
			for _, other in CollectionService:GetTagged(tag) do
				local otherBody = other:IsA("Model") and other.PrimaryPart
				if otherBody then
					local offset = otherBody.Position - body.Position
					local ahead = offset:Dot(look)
					if ahead > 8 and ahead < 50 and (offset - look * ahead).Magnitude < 3.5 then
						found = true
						break
					end
				end
			end
			if found then
				break
			end
		end
	end
	if found then
		lastDraft = os.clock()
	end
	local drafting = os.clock() - lastDraft < SLIPSTREAM_HOLD and not current.wreckedAt
	local _ = dt
	if (current.car:GetAttribute("Slipstream") == true) ~= drafting then
		current.car:SetAttribute("Slipstream", drafting or nil)
	end
	return drafting
end

-- Step-up assist (CarConfig.StepUp): the collision body is a flat box held level, so any
-- vertical lip stopped it dead (stuck on the grass, play test 2026-11-21). Probe just ahead
-- of the bumper in the direction of travel (or of the pedal, when pushing against a lip
-- from a standstill) with the body's own collision group, so only what the body really
-- collides with counts (ground, roads, kerbs; not barriers, props or cars). A flat-topped
-- step up to MaxStep gets a small hop onto it.
local STEP = CarConfig.StepUp
local stepParams = RaycastParams.new()
stepParams.FilterType = Enum.RaycastFilterType.Exclude
stepParams.RespectCanCollide = true
local function stepUp(current: Active, throttle: number, dt: number)
	local body = current.body
	local cframe = body.CFrame
	local velocity = body.AssemblyLinearVelocity
	local forward = velocity:Dot(cframe.LookVector)
	local direction = if math.abs(forward) > 1
		then math.sign(forward)
		elseif math.abs(throttle) > 0.05 then math.sign(throttle) -- any pedal pushing against a kerb
		else 0
	if direction == 0 or cframe.UpVector.Y < 0.9 then
		return
	end
	stepParams.CollisionGroup = body.CollisionGroup
	stepParams.FilterDescendantsInstances = { current.car, player.Character :: Instance }
	local half = body.Size / 2
	local bottomY = (cframe * CFrame.new(0, -half.Y, 0)).Position.Y
	-- Look a frame and a half further at low frame rates, or the hop starts too late.
	local reach = 0.4 + math.abs(forward) * (STEP.Lead + 1.5 * dt)
	local ahead = cframe.LookVector * direction
	ahead = Vector3.new(ahead.X, 0, ahead.Z).Unit
	local top = STEP.MaxStep + 0.25
	local highest = 0
	for _, x in { -0.42, 0, 0.42 } do
		-- A low ray forward finds a near-vertical face (a slope's surface is not one, so
		-- hills never hop); a ray down just past that face finds the step's flat top.
		-- (From 1 stud inside the bumper: a nose already pushed into a kerb would start the ray
		-- inside it, and a ray never hits the part it starts in.)
		local start = cframe * Vector3.new(x * half.X * 2, -half.Y + STEP.MinStep, -direction * (half.Z - 1))
		local wall = workspace:Raycast(start, ahead * (reach + 1), stepParams)
		if wall and math.abs(wall.Normal.Y) < 0.5 then
			local over = wall.Position + ahead * 0.1
			local landing =
				workspace:Raycast(Vector3.new(over.X, bottomY + top, over.Z), Vector3.new(0, -top, 0), stepParams)
			if landing and landing.Normal.Y >= STEP.MinFlatNormal then
				highest = math.max(highest, landing.Position.Y - bottomY)
			end
		end
	end
	if highest > STEP.MinStep and highest <= STEP.MaxStep then
		local hop = CarPhysicsMath.stepHopSpeed(highest, STEP.Clearance, workspace.Gravity)
		if velocity.Y < hop then
			body.AssemblyLinearVelocity = Vector3.new(velocity.X, hop, velocity.Z)
		end
	end
end

-- One frame of sliding. The drive lets go completely: the car keeps the momentum the hit left it
-- with while it spins, its tyres roll freely forwards and scrub sideways, and brakes and
-- steering only help a little. Returns true while it lasts.
local slideParams = RaycastParams.new()
slideParams.FilterType = Enum.RaycastFilterType.Exclude
local function slideStep(current: Active, dt: number): boolean
	local started = current.slideAt
	if not started then
		return false
	end
	local now = os.clock()
	local body = current.body
	local look, right = body.CFrame.LookVector, body.CFrame.RightVector
	local forward = Vector3.new(look.X, 0, look.Z)
	local side = Vector3.new(right.X, 0, right.Z)
	if forward.Magnitude < 0.1 or side.Magnitude < 0.1 then
		return true
	end
	forward, side = forward.Unit, side.Unit
	slideParams.FilterDescendantsInstances = { current.car, player.Character :: Instance }
	local ground = workspace:Raycast(body.Position, Vector3.new(0, -(body.Size.Y / 2 + 3), 0), slideParams)
	local grip = tonumber(current.car:GetAttribute("Grip")) or 1
	if not ground then
		grip = 0 -- in the air nothing scrubs
	elseif LOOSE_MATERIALS[ground.Material] then
		grip *= 0.8
	end
	local dev = devDrive()
	local wrecked = current.wreckedAt ~= nil
	local throttle = if dev then dev.throttle else current.seat.ThrottleFloat
	local steer = if dev then dev.steer else current.seat.SteerFloat
	local velocity = body.AssemblyLinearVelocity
	-- Contacts turn the car too: follow the real spin, not only our own.
	local spin = current.slideSpin
	local real = body.AssemblyAngularVelocity.Y
	if math.abs(real - spin) > 1 then
		spin += (real - spin) * 0.5
	end
	local f, s, w = CrashMath.SlideStep(velocity:Dot(forward), velocity:Dot(side), spin, dt, {
		grip = grip,
		brake = if wrecked then 0.35 elseif handbrake or throttle < -0.1 then 1 else 0,
		steer = if wrecked then 0 else steer,
	})
	f, s = sweepAhead(current, f, s, dt)
	if not current.slideAt or (current.wreckedAt ~= nil) ~= wrecked or current.lastCrash > now then
		return current.slideAt ~= nil -- hit something else: that hit set the new speed and spin
	end
	current.slideSpin = w
	current.speed = f
	current.drive.MaxForce = 0
	local flat = forward * f + side * s
	body.AssemblyLinearVelocity = Vector3.new(flat.X, body.AssemblyLinearVelocity.Y, flat.Z)
	current.turn.AngularVelocity = Vector3.new(0, w, 0)
	current.yawSmooth = w

	local car = current.car
	local pace = flat.Magnitude
	local skidding = ground ~= nil and pace > 10 and (math.abs(s) > 6 or math.abs(w) > 0.8 or wrecked)
	if car:GetAttribute("Skidding") ~= skidding then
		car:SetAttribute("Skidding", skidding)
	end
	local angle = if pace > 3 then math.floor(math.deg(math.atan2(math.abs(s), math.abs(f)))) else 0
	if car:GetAttribute("DriftAngle") ~= angle then
		car:SetAttribute("DriftAngle", angle)
	end
	if wrecked then
		return true -- the wreck branch of step decides when it is over
	end
	-- The tyres bite again once the car runs nearly straight, or it has all but stopped.
	local settled = math.abs(w) < 0.7 and math.abs(s) < math.max(8, math.abs(f) * 0.12)
	if now - started > SLIDE_MIN_TIME and (settled or pace < 5) and f > -current.stats.maxReverse
		or now - started > SLIDE_MAX_TIME
	then
		current.slideAt = nil
		current.slideEndedAt = now
		current.turn.MaxTorque = current.maxTorque
		current.driftEndedAt = now -- grip comes back softly, as after a drift
		return false
	end
	return true
end

local function step(dt: number)
	local current = active
	if not current or not current.body.Parent then
		return
	end
	local body = current.body

	-- Project EXOTIC (Abdur): while the server flies / phases / rewinds this car it owns the
	-- physics; hands off until ExoticServerDrive clears.
	if current.car:GetAttribute("ExoticServerDrive") then
		return
	end

	-- A scripted scene has the car (Client/DriveHook).
	local place = DriveHook.place
	if place then
		DriveHook.place = nil
		current.wreckedAt, current.slideAt, current.rightingAt, current.wreckDoneSent = nil, nil, nil, false
		current.turn.MaxTorque = current.maxTorque
		body.Anchored = false
		body.CFrame = place.cf
		body.AssemblyAngularVelocity = Vector3.zero
		body.AssemblyLinearVelocity = place.cf.LookVector * place.speed
		current.before = body.AssemblyLinearVelocity
		current.speed, current.held = place.speed, nil
	end
	if DriveHook.frozen then
		if not current.held then
			current.held = body.AssemblyLinearVelocity
			body.Anchored = true
		end
		return
	elseif current.held then
		body.Anchored = false
		body.AssemblyLinearVelocity = current.held
		current.before, current.held = current.held, nil
	end
	local scripted = DriveHook.drive
	if scripted then
		local pose = scripted(dt)
		body.CFrame = pose.cf
		body.AssemblyLinearVelocity, body.AssemblyAngularVelocity = pose.velocity, Vector3.zero
		current.before, current.speed = pose.velocity, pose.velocity.Magnitude
		current.gearbox.gear, current.gearbox.rpm = pose.gear, pose.rpm * current.gearbox.box.Redline
		if current.car:GetAttribute("Gear") ~= tostring(pose.gear) then
			current.car:SetAttribute("Gear", tostring(pose.gear))
			current.car:SetAttribute("ShiftedAt", os.clock())
		end
		current.car:SetAttribute("RpmFraction", pose.rpm)
		current.car:SetAttribute("Throttle", pose.throttle)
		-- The wheel goes back to the middle: it stayed where the player had left it.
		local held = tonumber(current.car:GetAttribute("SteerInput")) or 0
		if held ~= 0 then
			held *= math.exp(-dt * 6)
			current.car:SetAttribute("SteerInput", if math.abs(held) < 0.02 then 0 else held)
		end
		return
	end

	local knock = DriveHook.knock
	if knock then
		DriveHook.knock = nil
		if not current.wreckedAt then
			current.speed *= knock.keep
			body.AssemblyLinearVelocity = body.AssemblyLinearVelocity * knock.keep + knock.push
			if knock.spin then
				loosen(current, knock.spin)
			end
		end
	end

	-- Wrecked: physics has the car. Once it settles (or after a while), put it back on
	-- its wheels right there and hand control back; respawn only if it fell off the map.
	if current.wreckedAt then
		local age = os.clock() - current.wreckedAt
		local settled = age > WRECK_SETTLE_TIME and body.AssemblyLinearVelocity.Magnitude < 8
		if not current.tumbling then
			slideStep(current, dt)
		end
		current.before = body.AssemblyLinearVelocity
		if current.rightingAt or (not current.wreckDoneSent and (settled or age > WRECK_MAX_TIME)) then
			local roadY = Highway.Origin.Y + Highway.GetElevation(Highway.GetDistanceAlong(body.Position))
			if body.Position.Y < math.min(roadY, Highway.Origin.Y) - FELL_OFF_DEPTH then
				current.wreckDoneSent = true
				current.rightingAt = nil
				wreckDoneRemote:FireServer("Reset")
			elseif standUp(current) then
				recoverFromWreck(current)
				wreckDoneRemote:FireServer("Recovered")
			end
		end
		current.car:SetAttribute("Gear", "N")
		current.car:SetAttribute("RpmFraction", 0)
		return
	end

	local look = body.CFrame.LookVector
	local flatForward = Vector3.new(look.X, 0, look.Z)
	if flatForward.Magnitude < 1e-3 then
		return
	end
	flatForward = flatForward.Unit

	-- Knocked loose by a hit: momentum has the car until the tyres bite again.
	if slideStep(current, dt) then
		current.before = body.AssemblyLinearVelocity
		current.car:SetAttribute("Gear", "N")
		return
	end
	current.before = body.AssemblyLinearVelocity

	-- Collisions slow the real car; never let the target speed run far ahead of it.
	local actual = body.AssemblyLinearVelocity:Dot(flatForward)
	local speed = current.speed
	if speed > 0 then
		speed = math.min(speed, math.max(actual, 0) + SYNC_MARGIN)
	elseif speed < 0 then
		speed = math.max(speed, math.min(actual, 0) - SYNC_MARGIN)
	end

	local stats = current.stats
	local dev = devDrive()
	-- Nitro: ask the server to burn the tank; boost while it has some left.
	-- CockpitNitro: the N2O button on a detailed car's steering wheel (Client/CarRig).
	local wantNitro = (if dev then dev.nitro else nitroHeld or Players.LocalPlayer:GetAttribute("CockpitNitro") == true)
		and not current.wreckedAt
	local tank = tonumber(current.car:GetAttribute("Nitro")) or 0
	if not wantNitro then
		nitroDry = false
	elseif tank <= 0.01 then
		nitroDry = true
		Players.LocalPlayer:SetAttribute("CockpitNitro", nil) -- the button on the wheel pops out
	end
	wantNitro = wantNitro and not nitroDry
	if wantNitro ~= nitroSent then
		nitroSent = wantNitro
		nitroRemote:FireServer(wantNitro)
	end
	local boosting = wantNitro and tank > 0.01
	if current.car:GetAttribute("NitroActive") ~= boosting then
		current.car:SetAttribute("NitroActive", boosting)
	end
	if boosting then
		local boosted = table.clone(stats)
		boosted.topMph *= 1 + NITRO_SPEED
		boosted.maxSpeed = Units.MphToStudsPerSecond(CarConfig.GameTopMph(boosted.topMph))
		boosted.accel *= 1 + NITRO_ACCEL
		stats = boosted
	end
	-- Slipstream: tucked in close behind a car at speed, the air is easier to push.
	local drafting = updateSlipstream(current, dt)
	if drafting then
		local boosted = table.clone(stats)
		boosted.topMph *= 1 + SLIPSTREAM_SPEED
		boosted.maxSpeed = Units.MphToStudsPerSecond(CarConfig.GameTopMph(boosted.topMph))
		boosted.accel *= 1 + SLIPSTREAM_ACCEL
		stats = boosted
	end
	local throttle = current.seat.ThrottleFloat
	if dev then
		throttle = dev.throttle
		drifting = dev.drift
	elseif math.abs(throttle) < 0.05 then
		-- A key held down while the car respawned never reaches the new seat (it only
		-- sees key changes), which left the car sitting in N until W was pressed again.
		-- Read the keys directly as a fallback.
		local forward = UserInputService:IsKeyDown(Enum.KeyCode.W) or UserInputService:IsKeyDown(Enum.KeyCode.Up)
		local back = UserInputService:IsKeyDown(Enum.KeyCode.S) or UserInputService:IsKeyDown(Enum.KeyCode.Down)
		if not UserInputService:GetFocusedTextBox() then
			throttle = (if forward then 1 else 0) - (if back then 1 else 0)
		end
	end
	if DriveHook.minSpeed and math.abs(throttle) < 0.05 and speed < DriveHook.minSpeed then
		throttle = 1
	end
	-- Tuning shop screen open (Client/TuningShop): the car holds still.
	if Players.LocalPlayer:GetAttribute("InTuning") then
		throttle = if speed > 0.5 then -1 else 0
		drifting = false
	end
	-- Engine off (ignition key): no drive; the brakes still work.
	if current.car:GetAttribute("EngineOff") then
		throttle = if speed > 0.5 then math.min(throttle, 0) else 0
	end
	local now = os.clock()
	local absWorking = false
	local pull, gearTop = Transmission.Update(current.gearbox, stats.maxSpeed, speed, math.max(throttle, 0), now)
	if throttle > 0.05 then
		if speed < 0 then
			speed = math.min(speed + stats.brake * dt, 0)
		elseif speed < gearTop then
			local gain = stats.accel * pull * (1 - 0.35 * speed / stats.maxSpeed) * throttle
			local sim = current.sim
			if sim and gearTop > 0 then
				-- Nitro and slipstream: a stronger engine and thinner air (stats carry their boost).
				local boost = stats.accel / sim.accel
				local box = current.gearbox
				local cut = 1
				if now < box.shiftUntil then
					cut = 1 - 0.9 * math.sin(math.pi * math.clamp((now - box.shiftedAt) / math.max(box.shiftUntil - box.shiftedAt, 0.01), 0, 1))
				end
				local force = math.min(SimDrive.pull(sim.car, speed, gearTop, sim.idle, throttle) * boost, sim.car.grip * math.min(boost, 1.4))
				gain = force * cut - SimDrive.resist(sim.car, speed * sim.top / stats.maxSpeed)
			end
			speed = math.clamp(speed + gain * dt, 0, gearTop)
		else
			-- On the rev limiter in this gear: hold speed (shift up to go faster).
			speed = math.max(speed - stats.coast * 0.5 * dt, gearTop * 0.99)
		end
	elseif throttle < -0.05 then
		if speed > 0 then
			current.brakeHeld += dt
			current.brakeLevel = math.min(current.brakeLevel + dt / BRAKE_RAMP, 1)
			-- Stronger at speed (downforce, weight thrown onto the front tyres).
			local atSpeed = 0.85 + 0.35 * math.min(speed / stats.maxSpeed, 1)
			-- Brakes bite harder in the last few mph so a held brake flips into reverse quickly.
			local bite = if speed < 15 then 1.8 else 1
			local abs = 1
			if current.brakeHeld > ABS_AFTER and speed > 30 and -throttle > 0.8 then
				absWorking = true
				abs = 1 - ABS_DEPTH * (0.5 + 0.5 * math.sin(now * math.pi * 2 * ABS_HZ))
			end
			local strength = stats.brake
			if current.sim then
				strength = Units.MphToStudsPerSecond(current.sim.data.Brake) * stats.brake / Units.MphToStudsPerSecond(CarConfig.GetVehicle(current.car:GetAttribute("VehicleId")).BrakeMph)
			end
			local force = strength * bite * atSpeed * abs * current.brakeLevel * -throttle
			speed = math.max(speed - force * dt, 0)
			current.car:SetAttribute("BrakeLoad", current.brakeLevel * atSpeed)
		else
			speed -= stats.accel * 0.9 * -throttle * dt
		end
	elseif speed > 0 then
		-- Engine braking: lifting off high in the revs slows the car a little more.
		local revs = Transmission.RpmFraction(current.gearbox)
		if current.sim then
			local top = if gearTop > 0 then gearTop else stats.maxSpeed
			local engine = if gearTop > 0 then Units.MphToStudsPerSecond(current.sim.data.EngineBrake) else 0
			speed = math.max(speed - SimDrive.coast(current.sim.car, speed, top, engine) * dt, 0)
		else
			speed = math.max(speed - stats.coast * (1 + ENGINE_BRAKE * revs) * dt, 0)
		end
	else
		speed = math.min(speed + stats.coast * dt, 0)
	end
	if not (throttle < -0.05 and speed > 0) then
		current.brakeHeld = 0
		current.brakeLevel = math.max(current.brakeLevel - dt / BRAKE_RELEASE, 0)
		if current.car:GetAttribute("BrakeLoad") then
			current.car:SetAttribute("BrakeLoad", if current.brakeLevel > 0 then current.brakeLevel else nil)
		end
	end
	if (current.car:GetAttribute("AbsActive") == true) ~= absWorking then
		current.car:SetAttribute("AbsActive", absWorking or nil) -- the ABS light on the speedometer
	end
	speed = math.clamp(speed, -stats.maxReverse, stats.maxSpeed)
	if DriveHook.limit and speed > DriveHook.limit then
		speed = math.max(DriveHook.limit, speed - stats.brake * (DriveHook.limitRate or 0.25) * dt)
	end
	-- Blown tyres: top speed falls from ~55% to ~30% over 8 s, bleeding off gradually.
	local blownAge = if current.blownAt then now - current.blownAt else nil
	if blownAge then
		local cap = stats.maxSpeed * (0.55 - 0.25 * math.min(blownAge / 8, 1))
		if speed > cap then
			speed = math.max(cap, speed - stats.brake * 0.35 * dt)
		end
	end
	current.speed = speed

	-- For the dashboard gauges, the first-person arms and the HUD (local only).
	local gearbox = current.gearbox
	current.car:SetAttribute("Gear", Transmission.GearLabel(gearbox, speed))
	current.car:SetAttribute("RPM", math.floor(gearbox.rpm))
	current.car:SetAttribute(
		"RpmFraction",
		if current.car:GetAttribute("EngineOff") then 0 else Transmission.RpmFraction(gearbox)
	)
	-- Tuning shop rev preview / dyno run: the shop drives the revs (player attribute PreviewRpm).
	local previewRpm = Players.LocalPlayer:GetAttribute("PreviewRpm")
	if typeof(previewRpm) == "number" then
		current.car:SetAttribute("RpmFraction", math.clamp(previewRpm, 0, 1))
	end
	current.car:SetAttribute("ShiftedAt", gearbox.shiftedAt)

	-- Sideways slide. Normal grip kills any slide fast. Drifting: the car's path turns at
	-- about the normal steering rate while the nose swings out to a slip angle set by the
	-- steering (full lock = DRIFT_MAX_SLIP, counter-steer brings it back), easing at
	-- DRIFT_SLIP_RATE. Heading = path + slip, so the slide is steady and controllable.
	local steer = if dev then dev.steer else current.seat.SteerFloat
	-- As with throttle, the seat can miss a held key when it is first attached.
	-- Never override real seat input, a text field, the menu, or a Studio test.
	if not dev and steer == 0 and (current.car:GetAttribute("VehicleId") == "MercK63Coupe" or current.car:GetAttribute("VehicleId") == "AvdiRS3")
		and UserInputService:GetLastInputType() == Enum.UserInputType.Keyboard
		and not UserInputService:GetFocusedTextBox() and not game:GetService("GuiService").MenuIsOpen
		and not Players.LocalPlayer:GetAttribute("InTuning") and not Players.LocalPlayer:GetAttribute("InMenu") then
		local right = UserInputService:IsKeyDown(Enum.KeyCode.D) or UserInputService:IsKeyDown(Enum.KeyCode.Right)
		local left = UserInputService:IsKeyDown(Enum.KeyCode.A) or UserInputService:IsKeyDown(Enum.KeyCode.Left)
		steer = (if right then 1 else 0) - (if left then 1 else 0)
	end
	local onTouch = not dev and UserInputService:GetLastInputType() == Enum.UserInputType.Touch
	if onTouch then
		-- Phone thumbstick: dead zone + gentle centre, full lock still at the edge.
		steer = CarPhysicsMath.steerCurve(steer, TOUCH.SteerDeadZone, TOUCH.SteerExpo)
	end
	local pulling = if dev then dev.hand else handbrake
	local isDrifting = (drifting or pulling) and speed > DRIFT_MIN_SPEED
	if DriveHook.steer and not current.wreckedAt then
		steer = DriveHook.steer(steer)
	end
	-- Steering rack (CarConfig.Steering): the wheel follows the input at rack speed instead
	-- of jumping to full lock, slower at speed, quicker while drifting so counter-steer bites.
	do
		local rack = 1 - (1 - STEERING.HighSpeedRack) * math.clamp(math.abs(speed) / stats.maxSpeed, 0, 1)
		if isDrifting or driftActive then
			rack *= STEERING.DriftRack
		end
		current.steerWheel =
			CarPhysicsMath.steerRack(current.steerWheel, steer, dt, stats.steerInRate * rack, stats.steerOutRate * rack)
		steer = if onTouch
			then current.steerWheel -- the touch curve already shaped the input
			else CarPhysicsMath.steerCurve(current.steerWheel, 0, STEERING.Expo)
		local shown = math.floor(steer * 100 + 0.5) / 100
		if current.car:GetAttribute("SteerInput") ~= shown then
			current.car:SetAttribute("SteerInput", shown) -- front wheels + steering wheel follow this
		end
	end
	local actualLateral = body.CFrame:VectorToObjectSpace(body.AssemblyLinearVelocity).X
	-- Surface grip: rain makes everything slippery; grass/dirt more so.
	local rain = Lighting:GetAttribute("Rain")
	local grip = 1 - (1 - WET_GRIP) * (if typeof(rain) == "number" then math.clamp(rain, 0, 1) else 0)
	groundParams.FilterDescendantsInstances = { current.car, player.Character :: Instance }
	-- Match the server's underbody threshold. A long floor ray hid most short jumps.
	local clearance = body.Size.Y / 2 + 3
	local ground = workspace:Raycast(body.Position, Vector3.new(0, -clearance, 0), groundParams)
	if ground and ground.Instance.Name == "JumpRamp" and ground.Instance:IsA("WedgePart")
		and not current.wreckedAt and now - lastLip > 1.15 then
		local ramp = ground.Instance
		local here = ramp.CFrame:PointToObjectSpace(body.Position)
		local v = body.AssemblyLinearVelocity
		local along = v:Dot(-ramp.CFrame.LookVector)
		-- Guide the last axle off the lip at speed. Preserve the horizontal arc,
		-- and never stack a second impulse on a stronger natural launch.
		if along > 52 and here.Z > ramp.Size.Z / 2 - math.max(6.5, along * dt + 2.5)
			and math.abs(here.X) < ramp.Size.X * 0.5 then
			lastLip = now
			local launch = math.clamp(24 + along * 0.31, 0, 99)
			if v.Y < launch then
				body:ApplyImpulse(Vector3.yAxis * ((launch-v.Y)*body.AssemblyMass))
			end
		end
	end
	if ground and LOOSE_MATERIALS[ground.Material] then
		grip *= LOOSE_GRIP
	end
	-- Air time (ramps, crests): report a landing after 0.6 s airborne for BIG AIR scoring.
	-- AirTime (car attribute, seconds, 0 on the ground) is live for the HUD / camera / sound.
	local flying = false
	if not ground and not current.wreckedAt then
		if not airStart then
			airStart, airFrom = now, body.Position
		end
		flying = now - airStart > AIR.Grace
		local shown = math.floor((now - airStart) * 10) / 10
		if current.car:GetAttribute("AirTime") ~= shown then
			current.car:SetAttribute("AirTime", shown)
		end
	elseif airStart then
		current.car:SetAttribute("AirTime", 0)
		local airTime = now - airStart
		if airTime >= 0.6 then airLanding = now end
		if airTime >= 0.6 and airFrom and not current.wreckedAt then
			local flat = body.Position - airFrom
			jumpRemote:FireServer(airTime, Vector3.new(flat.X, 0, flat.Z).Magnitude)
		end
		airStart, airFrom = nil, nil
	end
	if current.car:GetAttribute("Grip") ~= math.floor(grip * 100) / 100 then
		current.car:SetAttribute("Grip", math.floor(grip * 100) / 100) -- for the HUD / effects
	end
	local lateral
	local slipRate = 0
	if pulling then
		speed = math.max(speed - stats.brake * HANDBRAKE_DECEL * dt, 0)
		current.speed = speed
	end
	if isDrifting then
		-- A drift scrubs speed: a little always, more the further the car is sideways (Studio
		-- test 2026-11-21: at 80% throttle a 25-degree drift went 69 -> 104 mph and ran wide).
		local scrub = stats.coast * 0.4 + speed * math.abs(math.sin(driftSlip)) * DRIFT.Drag
		speed = math.max(speed - scrub * dt, 0)
		current.speed = speed
		if not driftActive then
			driftActive = true
			driftSlip = math.clamp(math.atan2(actualLateral, math.max(speed, 1)), -DRIFT_MAX_SLIP, DRIFT_MAX_SLIP)
			driftSide = if driftSlip > math.rad(2) then 1 elseif driftSlip < -math.rad(2) then -1 else 0
		end
		-- Steering left (steer < 0) swings the nose left of the path: the car slides right (+).
		-- The handbrake (or low grip) lets the tail swing out further. Centred wheel holds
		-- the angle, counter-steer catches it (Shared/CarPhysicsMath.driftSlipStep).
		local maxSlip = DRIFT_MAX_SLIP * (if pulling then 1.5 else 1) / math.max(grip, 0.7)
		local before = driftSlip
		driftSlip, driftSide = CarPhysicsMath.driftSlipStep(driftSlip, steer, throttle, maxSlip, dt, DRIFT, driftSide)
		slipRate = if dt > 0 then (driftSlip - before) / dt else 0
		lateral = speed * math.tan(driftSlip)
		current.driftEndedAt = now
	elseif driftActive and math.abs(driftSlip) > 0.03 and speed > 1 then
		-- Drift key released: ease the slide out instead of snapping straight.
		local before = driftSlip
		driftSlip = CarPhysicsMath.easeToZero(driftSlip, DRIFT.ExitRate, dt)
		slipRate = if dt > 0 then (driftSlip - before) / dt else 0
		lateral = speed * math.tan(driftSlip)
		current.driftEndedAt = now
	else
		driftActive = false
		driftSlip = 0
		-- Just after a drift the tyres bite back in gently (no snap).
		local after = math.clamp((now - current.driftEndedAt) / DRIFT.AfterTime, 0, 1)
		local recover = GRIP_RECOVER * (DRIFT.AfterGrip + (1 - DRIFT.AfterGrip) * after)
		-- The nose turns first and the body's momentum follows (left turn = slides right, +).
		local carried = if ground then speed * current.yawSmooth * STEERING.Weight * dt else 0
		lateral = (actualLateral + carried) * math.exp(-recover * grip * grip * dt)
	end
	local easingOut = driftActive and not isDrifting
	-- Tyres sliding (drift, sideways slip, spin-out, hard braking at speed): Client/SkidMarks
	-- lays rubber and smoke while this is set.
	-- Burnout: flooring it from (nearly) a standstill spins the rear tyres for a moment.
	local burnout = ground ~= nil
		and throttle > 0.9
		and speed >= 0
		and speed < Units.MphToStudsPerSecond(BURNOUT_MPH)
		and not current.wreckedAt
	local skidding = ground ~= nil
		and (
			(isDrifting and math.abs(lateral) > 4)
			or math.abs(lateral) > STEERING.SkidFrom
			or (throttle < -0.5 and speed > Units.MphToStudsPerSecond(40))
			or burnout
		)
	if current.car:GetAttribute("Skidding") ~= skidding then
		current.car:SetAttribute("Skidding", skidding)
	end
	if (current.car:GetAttribute("Burnout") == true) ~= burnout then
		current.car:SetAttribute("Burnout", burnout or nil)
	end
	-- Slide angle (degrees, whole numbers) for SkidMarks smoke and anything else that wants it.
	local slideDeg = if math.abs(speed) > 3
		then math.floor(math.deg(math.abs(math.atan2(lateral, math.abs(speed)))))
		else 0
	if (current.car:GetAttribute("DriftAngle") or 0) ~= slideDeg then
		current.car:SetAttribute("DriftAngle", slideDeg)
	end
	-- For CarSounds (turbo spool, blow-off): throttle in 0.1 steps so it only changes
	-- when the pedal really moves.
	local pedal = math.floor(math.clamp(throttle, 0, 1) * 10 + 0.5) / 10
	if typeof(Players.LocalPlayer:GetAttribute("PreviewRpm")) == "number" then
		pedal = tonumber(Players.LocalPlayer:GetAttribute("PreviewThrottle")) or 1
	end
	if current.car:GetAttribute("Throttle") ~= pedal then
		current.car:SetAttribute("Throttle", pedal)
	end
	-- Client/CarLights brightens the taillights while the brake pedal is down.
	local braking = throttle < -0.1 or pulling
	if current.car:GetAttribute("Braking") ~= braking then
		current.car:SetAttribute("Braking", braking)
	end
	if ground and not current.wreckedAt and now-airLanding>.18 and ground.Instance.Name~="JumpRamp" and ground.Instance.Name~="Approach" then
		stepUp(current, throttle, dt) -- climb kerbs and road edges instead of stopping dead
	end
	-- Never drive into or through anything solid ahead (continuous collision, sweepAhead).
	if DriveHook.slide and not current.wreckedAt then
		lateral = DriveHook.slide(lateral, dt)
	end
	speed, lateral = sweepAhead(current, speed, lateral, dt)
	if current.wreckedAt or current.slideAt then
		return -- the sweep found a real hit: the car's momentum has it now
	end
	current.speed = speed
	-- Flying: the car keeps its arc (barely any drive force), so it can't accelerate or
	-- swerve in mid-air, and lands where the ramp threw it.
	current.drive.MaxForce = body.AssemblyMass * stats.gripAccel * (if flying then AIR.Grip else 1)
	current.drive.PlaneVelocity = Vector2.new(speed, lateral)

	local absSpeed = math.abs(speed)
	local steerFade = math.clamp(absSpeed / stats.steerFull, 0, 1)
	local speedRatio = math.clamp(absSpeed / stats.maxSpeed, 0, 1)
	local steerRate = (stats.steerRateLow + (stats.steerRateHigh - stats.steerRateLow) * speedRatio)
		* steerFade
		* (0.75 + 0.25 * grip) -- less bite on slippery surfaces
	if onTouch then
		steerRate *= 1 - (1 - TOUCH.HighSpeedSteer) * speedRatio -- calmer flat out on a phone
	end
	local direction = if speed >= 0 then 1 else -1
	-- Grip-limited rate for normal driving (drifts below use the full steerRate).
	local gripRate = if absSpeed > 1 then math.min(steerRate, stats.latAccel * grip / absSpeed) else steerRate
	local yawRate = -steer * gripRate * direction
	if isDrifting or easingOut then
		-- The path carves round with the slide (a held drift keeps turning; counter-steer
		-- opens the line), a little tighter than normal (much tighter on the handbrake);
		-- the nose turns extra while the slip changes.
		local share = CarPhysicsMath.driftPathShare(driftSlip, DRIFT_MAX_SLIP, steer, DRIFT)
		local pathRate = if pulling then DRIFT.HandbrakePathRate else DRIFT.PathRate
		yawRate = share * steerRate * pathRate + slipRate
	elseif
		math.abs(steer) < 0.05
		and speed > 0
		and now - current.slideEndedAt > SLIDE_NO_ASSIST
		and onGridRoad(body.Position)
	then
		-- Arcade assist: with no steering input, straighten up along the nearest road axis
		-- (either way along the highway, or across it on city cross streets) so a lane
		-- change ends driving straight instead of drifting into a barrier.
		local roadDir, roadRight = roadAxes(body.Position)
		local axis, best = roadDir, -math.huge
		for _, candidate in { roadDir, -roadDir, roadRight, -roadRight } do
			local dot = flatForward:Dot(candidate)
			if dot > best then
				axis, best = candidate, dot
			end
		end
		local cross = flatForward:Cross(axis).Y -- sin of the heading error, signed
		if best > ALIGN_MIN_DOT then
			-- On the beltway's curves the road itself turns: feed its turn rate forward so a
			-- car with no steering input follows the bend instead of sliding wide.
			local roadYaw = 0
			if axis == roadDir or axis == -roadDir then
				local along = Highway.Locate(body.Position)
				local bend = roadDir:Cross(Highway.DirectionAt(along + 1)).Y -- radians per stud
				roadYaw = bend * body.AssemblyLinearVelocity:Dot(roadDir)
			end
			yawRate = math.clamp(cross * stats.straightenRate + roadYaw, -gripRate, gripRate)
		end
	end
	-- The car's yaw builds and settles with a short lag (tyres taking a set) instead of
	-- snapping to the steering's rate. Drifts keep their own direct response.
	if isDrifting or easingOut then
		current.yawSmooth = yawRate
	else
		current.yawSmooth = CarPhysicsMath.lag(current.yawSmooth, yawRate, dt, stats.steerLag)
		yawRate = current.yawSmooth
	end
	if blownAge then
		-- Flat tyres: constant pull plus a wobble, worse the faster you go.
		yawRate += (current.pull + math.sin(now * 11) * 0.12) * (0.4 + speedRatio * 1.6)
		for _, sparks in current.sparks do
			sparks.Rate = math.clamp(absSpeed * 1.6, 0, 140)
		end
	end
	if now < current.deflectUntil then
		yawRate += current.deflectRate -- glancing hit: nose back along the obstacle
	end
	local pitchRoll = Vector3.zero
	if flying then
		yawRate *= AIR.Steer
		-- Level out gently in the air so the car lands on its wheels (no flips).
		-- Pitch tracks the arc. W/S trims the nose, A/D banks modestly and
		-- all inputs fade down on descent to allow a stable touchdown.
		local rise = body.AssemblyLinearVelocity.Y
		local authority = math.clamp((rise + 48) / 55, 0, 1)
		local pitch = (math.clamp(rise / 450, -0.055, 0.14) + throttle * 0.065) * authority
		local bank = steer * 0.13 * authority
		local heading = body.CFrame.LookVector * Vector3.new(1,0,1)
		local target = Vector3.yAxis
		if heading.Magnitude > 0.01 then
			target = (target - heading.Unit*pitch + heading.Unit:Cross(Vector3.yAxis)*bank).Unit
		end
		local tilt = body.CFrame.UpVector:Cross(target)
		local angle = math.asin(math.clamp(tilt.Magnitude, 0, 1))
		if angle > 1e-3 then
			local rate = math.min(angle * (AIR.LevelRate + 2), AIR.MaxLevelRate)
			pitchRoll = tilt.Unit * rate
			pitchRoll = Vector3.new(pitchRoll.X, 0, pitchRoll.Z)
		end
	end
	current.turn.AngularVelocity = Vector3.new(pitchRoll.X, yawRate, pitchRoll.Z)
	checkSmash(current)

	-- (The beltway is a closed loop: no wrap teleport any more.)
end

local function onCharacterAdded(character: Model)
	stopDriving()
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid.Seated:Connect(function(isSeated, seatPart)
		if isSeated and seatPart and seatPart:IsA("VehicleSeat") then
			local current = active
			if current and current.seat == seatPart then
				return -- re-seated in the same car while the server fits the driver
			end
			startDriving(humanoid, seatPart)
		elseif not character:GetAttribute("Fitting") then
			stopDriving()
		end
	end)
	-- If fitting ends with the driver out of the seat, stop driving then.
	character:GetAttributeChangedSignal("Fitting"):Connect(function()
		local current = active
		if not character:GetAttribute("Fitting") and current and humanoid.SeatPart ~= current.seat then
			stopDriving()
		end
	end)
	local seatPart = humanoid.SeatPart
	if seatPart and seatPart:IsA("VehicleSeat") then
		startDriving(humanoid, seatPart)
	end
end

-- Changing the default gearbox in Settings applies right away.
player:GetAttributeChangedSignal("PreferredTransmission"):Connect(function()
	local mode = settingsMode()
	local current = active
	if not mode or mode == preferredMode then
		return
	end
	preferredMode = mode
	if current then
		current.gearbox.mode = mode
		showMode(current.car, mode)
		bindShiftKeys(true)
	end
end)

-- Rebinding a key in Settings (nitro, drift, handbrake, shift, toggle) applies right away.
for _, action in Keybinds.Actions do
	player:GetAttributeChangedSignal(`Keybind{action}`):Connect(function()
		if active then
			bindMovementActions()
		end
	end)
end

-- Contract.SlowCar from the server (spike strips etc.).
local slowRemote = ReplicatedStorage.Nafis.Remotes:WaitForChild("Nafis_SlowCar") :: RemoteEvent
slowRemote.OnClientEvent:Connect(function(speedKeep: number)
	local current = active
	if current and typeof(speedKeep) == "number" then
		current.speed *= math.clamp(speedKeep, 0, 1)
	end
end)

-- Contract.Explode near our car (Server/CrashPhysics): `shove` is the blast's push
-- (studs/s). A big one throws and wrecks the car; a small one knocks it about.
local blastRemote = ReplicatedStorage.Nafis.Remotes:WaitForChild("Nafis_Blast") :: RemoteEvent
blastRemote.OnClientEvent:Connect(function(shove: Vector3)
	local current = active
	if not current or current.wreckedAt or typeof(shove) ~= "Vector3" then
		return
	end
	local mph = Units.StudsPerSecondToMph(shove.Magnitude)
	if mph >= 30 then
		-- wreck() keeps ~55% of the push; the server already counted the crash.
		wreck(current, current.body.AssemblyLinearVelocity + shove * 1.8, mph * 1.6)
	else
		current.body.AssemblyLinearVelocity += shove
		current.speed *= 0.8
		loosen(current, random:NextNumber(-1.2, 1.2))
		current.lastCrash = os.clock()
	end
end)

-- Another player's car hit ours (Server/CrashPhysics measured it, Abdur 2026-11-26): `shove`
-- knocks us away from them (studs/s), `spin` twists us by where we were struck (rad/s), `mph`
-- is how fast we closed. If this client already reacted to the touch itself, only part of
-- the shove is added so the two don't stack; a huge hit wrecks the car.
local PVP_WRECK_MPH = 105
local function onPvpCrash(shove: Vector3, spin: number, mph: number)
	local current = active
	if
		not current
		or current.wreckedAt
		or typeof(shove) ~= "Vector3"
		or typeof(spin) ~= "number"
		or typeof(mph) ~= "number"
	then
		return
	end
	local now = os.clock()
	if mph >= PVP_WRECK_MPH then
		wreck(current, current.body.AssemblyLinearVelocity + shove * 1.6, mph)
		return
	end
	local reacted = now - current.lastCrash < 0.35
	current.body.AssemblyLinearVelocity += shove * (if reacted then 0.4 else 1)
	if not reacted then
		current.speed *= math.clamp(1 - mph / 140, 0.3, 0.9)
	end
	if math.abs(spin) > 0.6 and not current.slideAt then
		loosen(current, spin)
	end
	current.lastCrash = now
end
task.spawn(function()
	local pvpRemote = ReplicatedStorage.Nafis.Remotes:WaitForChild("Nafis_PvpCrash", 60)
	if pvpRemote and pvpRemote:IsA("RemoteEvent") then
		pvpRemote.OnClientEvent:Connect(onPvpCrash)
	end
end)

player.CharacterAdded:Connect(onCharacterAdded)
if player.Character then
	task.spawn(onCharacterAdded, player.Character)
end

RunService.Heartbeat:Connect(step)

-- Safety net: if the driver is sitting in their own car but the controller isn't
-- driving it (a seat event got lost during a reset), pick it up again. And the other
-- way round: if the controller still drives a car the driver is no longer sitting in
-- (the "Seated" event came while the server was fitting the driver, so it was
-- ignored), stop, so the car never drives on with its driver standing outside.
task.spawn(function()
	while true do
		task.wait(0.5)
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local seat = humanoid and humanoid.SeatPart
		local fitting = character ~= nil and character:GetAttribute("Fitting") == true
		local current = active
		if seat and seat:IsA("VehicleSeat") and not fitting and (current == nil or current.seat ~= seat) then
			startDriving(humanoid :: Humanoid, seat)
		elseif current and not fitting and seat ~= current.seat then
			stopDriving()
		end
	end
end)


