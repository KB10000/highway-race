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
local WRECK_PHYSICS = PhysicalProperties.new(0.8, 0.9, 0.15, 1, 1) -- a wreck skids and barely bounces
-- After a wreck the player keeps their car (Nafis 2026-11-10): once it settles it's set
-- back on its wheels where it lies and control returns, so they can drive off (or escape)
-- themselves. Only a car that fell off the map is respawned.
local WRECK_SETTLE_TIME = 0.9 -- seconds before a wreck that has stopped is recovered
local WRECK_MAX_TIME = 4 -- recover after this even if still sliding
local FELL_OFF_DEPTH = 40 -- this far below the road surface counts as fallen off
local random = Random.new()
-- Drift (hold Shift / L2 / DRIFT button): grip drops so the car slides sideways
-- while it turns harder. Steer in to grow the angle, centre the wheel to hold it,
-- counter-steer to catch it; letting go eases the slide out (CarConfig.Drift).
local DRIFT_ACTION = "NafisDrift"
local DRIFT = CarConfig.Drift
local DRIFT_MAX_SLIP = math.rad(DRIFT.MaxSlipDeg) -- slip angle at full steering lock
local GRIP_RECOVER = 9 -- per-second decay of sideways slide with normal grip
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
	spinUntil: number,
	spinRate: number,
	sparks: { ParticleEmitter },
	-- Glancing hits: steer the nose back along the obstacle for a moment.
	deflectUntil: number,
	deflectRate: number,
	driftEndedAt: number, -- os.clock() the last drift ended (softer grip just after)
	steerWheel: number, -- -1..1, where the steering rack is (follows the input at rack speed)
	yawSmooth: number, -- rad/s, the yaw rate after the tyre/chassis lag
}

local active: Active? = nil

local function bindShiftKeys(enabled: boolean)
	ContextActionService:UnbindAction(SHIFT_UP_ACTION)
	ContextActionService:UnbindAction(SHIFT_DOWN_ACTION)
	if not enabled then
		return
	end
	ContextActionService:BindAction(SHIFT_UP_ACTION, function(_, inputState)
		local current = active
		if inputState == Enum.UserInputState.Begin and current then
			Transmission.ShiftUp(current.gearbox, os.clock(), current.stats.maxSpeed, current.speed)
		end
		return Enum.ContextActionResult.Sink
	end, true, keyFor("ShiftUp", Enum.KeyCode.E), Enum.KeyCode.ButtonR1)
	ContextActionService:BindAction(SHIFT_DOWN_ACTION, function(_, inputState)
		local current = active
		if inputState == Enum.UserInputState.Begin and current then
			Transmission.ShiftDown(current.gearbox, current.stats.maxSpeed, current.speed, os.clock())
		end
		return Enum.ContextActionResult.Sink
	end, true, keyFor("ShiftDown", Enum.KeyCode.Q), Enum.KeyCode.ButtonL1)
	ContextActionService:SetTitle(SHIFT_UP_ACTION, "UP")
	ContextActionService:SetTitle(SHIFT_DOWN_ACTION, "DN")
	ContextActionService:SetPosition(SHIFT_UP_ACTION, UDim2.new(1, -95, 1, -220))
	ContextActionService:SetPosition(SHIFT_DOWN_ACTION, UDim2.new(1, -95, 1, -150))
end

local function onToggleMode(_, inputState: Enum.UserInputState)
	local current = active
	if inputState ~= Enum.UserInputState.Begin or not current then
		return Enum.ContextActionResult.Pass
	end
	preferredMode = if preferredMode == "Auto" then "Manual" else "Auto"
	current.gearbox.mode = preferredMode
	current.car:SetAttribute("Transmission", preferredMode)
	ContextActionService:SetTitle(TOGGLE_MODE_ACTION, if preferredMode == "Auto" then "AUTO" else "MAN")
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
	ContextActionService:SetTitle(ENGINE_ACTION, if off then "OFF" else "ON")
	return Enum.ContextActionResult.Sink
end

local function bindMovementActions()
	ContextActionService:BindAction(ENGINE_ACTION, onEngine, true, keyFor("Engine", Enum.KeyCode.I))
	ContextActionService:SetTitle(ENGINE_ACTION, "OFF")
	ContextActionService:SetPosition(ENGINE_ACTION, UDim2.new(1, -245, 1, -220))
	ContextActionService:BindAction(
		TOGGLE_MODE_ACTION,
		onToggleMode,
		true,
		keyFor("ToggleMode", Enum.KeyCode.V),
		Enum.KeyCode.ButtonX
	) -- M is the map
	ContextActionService:SetTitle(TOGGLE_MODE_ACTION, if preferredMode == "Auto" then "AUTO" else "MAN")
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
	ContextActionService:SetTitle(DRIFT_ACTION, "DRIFT")
	ContextActionService:BindAction(HANDBRAKE_ACTION, function(_, inputState)
		if inputState == Enum.UserInputState.Begin then
			handbrake = true
		elseif inputState == Enum.UserInputState.End or inputState == Enum.UserInputState.Cancel then
			handbrake = false
		end
		return Enum.ContextActionResult.Sink
	end, true, keyFor("Handbrake", Enum.KeyCode.Space), Enum.KeyCode.ButtonB)
	ContextActionService:SetTitle(HANDBRAKE_ACTION, "HAND")
	ContextActionService:BindAction(NITRO_ACTION, function(_, inputState)
		if inputState == Enum.UserInputState.Begin then
			nitroHeld = true
		elseif inputState == Enum.UserInputState.End or inputState == Enum.UserInputState.Cancel then
			nitroHeld = false
		end
		return Enum.ContextActionResult.Sink
	end, true, keyFor("Nitro", Enum.KeyCode.N), Enum.KeyCode.ButtonR1)
	ContextActionService:SetTitle(NITRO_ACTION, "NITRO")
	-- Touch grid (top-left corners, ~70 px cells): bottom row DRIFT, NITRO, gear DN; middle
	-- HAND, AUTO, gear UP; top row ability (Abdur) and camera. Fits iPhone SE landscape.
	-- (HAND used to sit on top of DRIFT.) Mirrored in Abdur's HudLayout spec.
	ContextActionService:SetPosition(DRIFT_ACTION, UDim2.new(1, -240, 1, -150))
	ContextActionService:SetPosition(HANDBRAKE_ACTION, UDim2.new(1, -240, 1, -220))
	ContextActionService:SetPosition(NITRO_ACTION, UDim2.new(1, -170, 1, -150))
end

local function stopDriving()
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
	if model and hit.Anchored then
		local speed = model:GetAttribute(Contract.Attributes.Speed)
		return model:GetPivot().LookVector * (if typeof(speed) == "number" then speed else 0)
	end
	return if hit.Anchored then Vector3.zero else hit.AssemblyLinearVelocity
end

-- Hand the car to the physics engine: it's thrown by the impact, spins, and at
-- very high speed lifts and rolls. Control comes back by resetting once it settles.
local function wreck(current: Active, otherVelocity: Vector3, impactMph: number)
	if current.wreckedAt then
		return
	end
	local body = current.body
	current.wreckedAt = os.clock()
	current.drive.MaxForce = 0
	current.turn.MaxTorque = 0
	body.CustomPhysicalProperties = WRECK_PHYSICS
	local velocity = body.AssemblyLinearVelocity
	local relative = velocity - otherVelocity
	local lift = 0 -- crashes never throw the car into the air (Nafis 2026-11-15)
	body.AssemblyLinearVelocity = otherVelocity + relative * 0.45 + Vector3.new(0, lift, 0)
	local spin = math.min(Units.MphToStudsPerSecond(impactMph) * 0.04, 6.5)
	local roll = if impactMph > 170 then math.min((impactMph - 170) * 0.05, 5) else random:NextNumber(-0.2, 0.2)
	body.AssemblyAngularVelocity = body.CFrame:VectorToWorldSpace(
		Vector3.new(
			random:NextNumber(-0.3, 0.3) * (if impactMph > 170 then 1.5 else 0.3),
			random:NextNumber(-1, 1) * spin,
			(if random:NextNumber() < 0.5 then -1 else 1) * roll
		)
	)
	current.car:SetAttribute("Wrecked", true)
	CarSounds.Crash(impactMph)
end

-- The wreck has come to rest: set it back on its wheels where it lies, facing the
-- nearest road direction, and give control back (standing still, in 1st).
local function recoverFromWreck(current: Active)
	local body = current.body
	local look = body.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 0.2 then
		local up = body.CFrame.UpVector -- nose straight up or down: use the roof direction
		flat = Vector3.new(up.X, 0, up.Z)
	end
	if flat.Magnitude < 1e-3 then
		flat = (Highway.DirectionAt(Highway.GetDistanceAlong(body.Position)))
	end
	flat = flat.Unit
	local roadDir, roadRight = roadAxes(body.Position)
	local heading, best = roadDir, -math.huge
	for _, axis in { roadDir, -roadDir, roadRight, -roadRight } do
		if flat:Dot(axis) > best then
			heading, best = axis, flat:Dot(axis)
		end
	end
	-- Find the ground under the car (ignoring the car itself) and sit it just above it.
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { current.car, player.Character }
	local position = body.Position
	local hit = workspace:Raycast(position + Vector3.new(0, 12, 0), Vector3.new(0, -40, 0), params)
	local groundY = if hit then hit.Position.Y else position.Y - body.Size.Y / 2
	local target = Vector3.new(position.X, groundY + body.Size.Y / 2 + 0.6, position.Z)
	local offset = body.CFrame:ToObjectSpace(current.car:GetPivot())
	current.car:PivotTo(CFrame.lookAt(target, target + heading) * offset)
	for _, part in current.car:GetDescendants() do
		if part:IsA("BasePart") then
			part.AssemblyLinearVelocity = Vector3.zero
			part.AssemblyAngularVelocity = Vector3.zero
		end
	end
	body.CustomPhysicalProperties = current.physics
	current.turn.MaxTorque = current.maxTorque
	current.speed = 0
	current.spinUntil = 0
	preferredMode = "Auto" -- every spawn (and respawn after a wreck) starts in automatic
	current.gearbox = Transmission.new(preferredMode)
	current.car:SetAttribute("Transmission", preferredMode)
	pcall(ContextActionService.SetTitle, ContextActionService, TOGGLE_MODE_ACTION, "AUTO")
	current.wreckedAt = nil
	current.wreckDoneSent = false
	current.lastCrash = os.clock()
	current.car:SetAttribute("Wrecked", nil)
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
	if rate ~= 0 then
		current.deflectRate = if current.speed >= 0 then rate else -rate
		current.deflectUntil = os.clock() + CRASH.DeflectTime
	end
end

local function crash(current: Active, hit: BasePart, _keep: number, impactMph: number?)
	current.lastCrash = os.clock()
	local otherVelocity = velocityOf(hit)
	local contact, normal = contactOf(current.body, hit)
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
	local rel = current.body.AssemblyLinearVelocity - otherVelocity
	local mph = impactMph or Units.StudsPerSecondToMph(math.max(0, -rel:Dot(normal)))
	local wrecked = mph >= CarConfig.Crash.WreckMph
	local police = carModelOf(hit)
	local policeMode = police and CollectionService:HasTag(police, "PoliceCar") and police:GetAttribute("Mode")
	if not wrecked and policeMode == "Bump" then
		-- A rear-bumper tap: knocks some speed off, no spin.
		current.speed *= 0.75
		CarSounds.Crash()
		crashRemote:FireServer(hit, false)
		return
	elseif not wrecked and policeMode == "Pit" and police then
		-- PIT manoeuvre: the push on the rear corner swings the tail out and spins the car.
		-- (Above ~110 mph a PIT can roll it.)
		local carMph = Units.StudsPerSecondToMph(math.abs(current.speed))
		if carMph > 110 and random:NextNumber() < 0.4 then
			wreck(current, otherVelocity, carMph * 0.7)
			crashRemote:FireServer(hit, true)
			return
		end
		local side = current.body.CFrame:PointToObjectSpace(police:GetPivot().Position).X
		current.spinUntil = os.clock() + math.clamp(carMph / 90, 0.8, 1.6)
		current.spinRate = (if side > 0 then -1 else 1) * math.clamp(carMph / 30, 2.5, 5)
		CarSounds.Crash()
		crashRemote:FireServer(hit, false)
		return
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
			-- the nose away, rear-corner hit swings the tail away).
			local p = current.body.CFrame:PointToObjectSpace(contact)
			local n = current.body.CFrame:VectorToObjectSpace(normal)
			local kick = CarPhysicsMath.yawKick(p.X, p.Z, n.X, n.Z)
			if kick == 0 then
				kick = if random:NextNumber() < 0.5 then -1 else 1
			end
			current.speed *= math.clamp(1 - closingMph / 110, 0.15, 0.75)
			current.spinUntil = os.clock() + math.clamp(closingMph / 90, 0.3, 1)
			current.spinRate = kick * math.clamp(closingMph / 25, 1, 3.5)
			CarSounds.Crash(closingMph)
		end
		crashRemote:FireServer(hit, false)
		return
	end
	wreck(current, otherVelocity, mph)
	crashRemote:FireServer(hit, true)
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
		current.spinUntil = now + math.clamp((mph - 85) / 40, 0.6, 1.6)
		current.spinRate = (if current.pull > 0 then -1 else 1) * math.clamp(mph / 40, 2.2, 4.5)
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
	task.delay(2.5, function()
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
	if closing > moving * SWEEP.HeadOn and not current.wreckedAt then
		if os.clock() - current.lastCrash >= CarConfig.Crash.Cooldown then
			local model = carModelOf(hit)
			if model or CollectionService:HasTag(hit, "Barrier") then
				onTouched(hit)
			elseif Units.StudsPerSecondToMph(closing) > CarConfig.Crash.BarrierLateralMph then
				-- Walls, the tank, the tunnel: as hard as a barrier.
				crash(current, hit, CarConfig.Crash.SpeedKeep, Units.StudsPerSecondToMph(closing) * 1.4)
			end
		end
		if current.wreckedAt then
			return current.speed, lateral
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
		gearbox = Transmission.new(preferredMode),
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
		spinUntil = 0,
		spinRate = 0,
		sparks = {},
		deflectUntil = 0,
		deflectRate = 0,
		driftEndedAt = -math.huge,
		steerWheel = 0,
		yawSmooth = 0,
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

	car:SetAttribute("Transmission", preferredMode)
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

	-- Wrecked: physics has the car. Once it settles (or after a while), put it back on
	-- its wheels right there and hand control back; respawn only if it fell off the map.
	if current.wreckedAt then
		local age = os.clock() - current.wreckedAt
		local settled = age > WRECK_SETTLE_TIME and body.AssemblyLinearVelocity.Magnitude < 8
		if not current.wreckDoneSent and (settled or age > WRECK_MAX_TIME) then
			current.wreckDoneSent = true
			local roadY = Highway.Origin.Y + Highway.GetElevation(Highway.GetDistanceAlong(body.Position))
			if body.Position.Y < math.min(roadY, Highway.Origin.Y) - FELL_OFF_DEPTH then
				wreckDoneRemote:FireServer("Reset")
			else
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
	local wantNitro = (if dev then dev.nitro else nitroHeld) and not current.wreckedAt
	if wantNitro ~= nitroSent then
		nitroSent = wantNitro
		nitroRemote:FireServer(wantNitro)
	end
	local tank = tonumber(current.car:GetAttribute("Nitro")) or 0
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
	local pull, gearTop = Transmission.Update(current.gearbox, stats.maxSpeed, speed, math.max(throttle, 0), now)
	if throttle > 0.05 then
		if speed < 0 then
			speed = math.min(speed + stats.brake * dt, 0)
		elseif speed < gearTop then
			speed = math.min(speed + stats.accel * pull * (1 - 0.35 * speed / stats.maxSpeed) * throttle * dt, gearTop)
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
				abs = 1 - ABS_DEPTH * (0.5 + 0.5 * math.sin(now * math.pi * 2 * ABS_HZ))
			end
			local force = stats.brake * bite * atSpeed * abs * current.brakeLevel * -throttle
			speed = math.max(speed - force * dt, 0)
			current.car:SetAttribute("BrakeLoad", current.brakeLevel * atSpeed)
		else
			speed -= stats.accel * 0.9 * -throttle * dt
		end
	elseif speed > 0 then
		-- Engine braking: lifting off high in the revs slows the car a little more.
		local revs = Transmission.RpmFraction(current.gearbox)
		speed = math.max(speed - stats.coast * (1 + ENGINE_BRAKE * revs) * dt, 0)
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
	speed = math.clamp(speed, -stats.maxReverse, stats.maxSpeed)
	-- Blown tyres: top speed falls from ~55% to ~30% over 8 s, bleeding off gradually.
	local blownAge = if current.blownAt then now - current.blownAt else nil
	if blownAge then
		local cap = stats.maxSpeed * (0.55 - 0.25 * math.min(blownAge / 8, 1))
		if speed > cap then
			speed = math.max(cap, speed - stats.brake * 0.35 * dt)
		end
	end
	if now < current.spinUntil then
		speed = math.max(speed - stats.brake * 0.6 * dt, 0) -- sliding sideways scrubs speed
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
	local onTouch = not dev and UserInputService:GetLastInputType() == Enum.UserInputType.Touch
	if onTouch then
		-- Phone thumbstick: dead zone + gentle centre, full lock still at the edge.
		steer = CarPhysicsMath.steerCurve(steer, TOUCH.SteerDeadZone, TOUCH.SteerExpo)
	end
	local pulling = if dev then dev.hand else handbrake
	local isDrifting = (drifting or pulling) and speed > DRIFT_MIN_SPEED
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
	local ground = workspace:Raycast(body.Position, Vector3.new(0, -8, 0), groundParams)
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
		if airTime > 0.6 and airFrom and not current.wreckedAt then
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
		lateral = actualLateral * math.exp(-recover * grip * grip * dt)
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
			or math.abs(lateral) > 14
			or now < current.spinUntil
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
	if ground and not current.wreckedAt then
		stepUp(current, throttle, dt) -- climb kerbs and road edges instead of stopping dead
	end
	-- Never drive into or through anything solid ahead (continuous collision, sweepAhead).
	speed, lateral = sweepAhead(current, speed, lateral, dt)
	if current.wreckedAt then
		return -- the sweep found a head-on wreck: physics has the car now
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
	elseif math.abs(steer) < 0.05 and speed > 0 and onGridRoad(body.Position) then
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
	if now < current.spinUntil then
		yawRate = current.spinRate -- spinning out (spikes or a PIT)
		current.drive.MaxForce = body.AssemblyMass * stats.gripAccel * 0.15 -- little grip
	end
	if now < current.deflectUntil and not (now < current.spinUntil) then
		yawRate += current.deflectRate -- glancing hit: nose back along the obstacle
	end
	local pitchRoll = Vector3.zero
	if flying then
		yawRate *= AIR.Steer
		-- Level out gently in the air so the car lands on its wheels (no flips).
		local tilt = body.CFrame.UpVector:Cross(Vector3.yAxis)
		local angle = math.asin(math.clamp(tilt.Magnitude, 0, 1))
		if angle > 1e-3 then
			local rate = math.min(angle * AIR.LevelRate, AIR.MaxLevelRate)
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
		current.car:SetAttribute("Transmission", mode)
		ContextActionService:SetTitle(TOGGLE_MODE_ACTION, if mode == "Auto" then "AUTO" else "MAN")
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
	if math.abs(spin) > 0.6 and now >= current.spinUntil then
		current.spinUntil = now + math.clamp(mph / 100, 0.3, 1.2)
		current.spinRate = spin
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
