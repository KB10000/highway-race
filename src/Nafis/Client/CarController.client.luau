-- Arcade driving for the local player's car. The client owns the car's physics,
-- so it sets the Drive/Turn constraints directly from the VehicleSeat's
-- throttle/steer (keyboard, gamepad and touch all work through the seat).
-- Also reports crashes to the server and loops the car at the end of the highway.

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local Highway = Contract.Highway
local Units = Contract.Units
local CarConfig = require(ReplicatedStorage.Nafis.CarConfig)
local CarSounds = require(script.Parent.CarSounds)
local Transmission = require(ReplicatedStorage.Nafis.Transmission)

CarSounds.Start()

-- Gearbox mode: the default from Settings (PreferredTransmission attribute,
-- set by Abdur's menu), else the config default. M / gamepad X toggles it.
local function settingsMode(): Transmission.Mode?
	local value = Players.LocalPlayer:GetAttribute("PreferredTransmission")
	return if value == "Auto" or value == "Manual" then value else nil
end
local preferredMode: Transmission.Mode = settingsMode() or CarConfig.Transmission.DefaultMode
local SHIFT_UP_ACTION = "NafisShiftUp"
local SHIFT_DOWN_ACTION = "NafisShiftDown"
local TOGGLE_MODE_ACTION = "NafisToggleTransmission"

local player = Players.LocalPlayer
local crashRemote = ReplicatedStorage.Nafis:WaitForChild("Remotes"):WaitForChild("Nafis_Crash") :: RemoteEvent

-- A vehicle's handling, converted to studs/s once when the player gets in.
type Stats = {
	maxSpeed: number,
	maxReverse: number,
	accel: number,
	brake: number,
	coast: number,
	steerFull: number,
	steerRateLow: number,
	steerRateHigh: number,
	straightenRate: number,
	gripAccel: number,
}

local function makeStats(vehicleId: any): Stats
	local vehicle = CarConfig.GetVehicle(vehicleId)
	return {
		maxSpeed = Units.MphToStudsPerSecond(vehicle.MaxSpeedMph),
		maxReverse = Units.MphToStudsPerSecond(vehicle.ReverseMph),
		accel = Units.MphToStudsPerSecond(vehicle.AccelMph),
		brake = Units.MphToStudsPerSecond(vehicle.BrakeMph),
		coast = Units.MphToStudsPerSecond(vehicle.CoastMph),
		steerFull = Units.MphToStudsPerSecond(vehicle.SteerFullMph),
		steerRateLow = vehicle.SteerRateLow,
		steerRateHigh = vehicle.SteerRateHigh,
		straightenRate = vehicle.StraightenRate,
		gripAccel = vehicle.GripAccel,
	}
end

local BARRIER_CRASH_SPEED = Units.MphToStudsPerSecond(CarConfig.Crash.BarrierLateralMph)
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
	connections: { RBXScriptConnection },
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
			Transmission.ShiftUp(current.gearbox, os.clock())
		end
		return Enum.ContextActionResult.Sink
	end, true, Enum.KeyCode.E, Enum.KeyCode.ButtonR1)
	ContextActionService:BindAction(SHIFT_DOWN_ACTION, function(_, inputState)
		local current = active
		if inputState == Enum.UserInputState.Begin and current then
			Transmission.ShiftDown(current.gearbox, current.stats.maxSpeed, current.speed, os.clock())
		end
		return Enum.ContextActionResult.Sink
	end, true, Enum.KeyCode.Q, Enum.KeyCode.ButtonL1)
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
	bindShiftKeys(preferredMode == "Manual")
	return Enum.ContextActionResult.Sink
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
	current.humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
end

local function crash(current: Active, hit: BasePart, keep: number)
	current.lastCrash = os.clock()
	current.speed *= keep
	crashRemote:FireServer(hit)
	CarSounds.Crash()
end

local function onTouched(hit: BasePart)
	local current = active
	-- The body touches the road constantly; skip it first.
	if not current or CollectionService:HasTag(hit, "Road") or hit:IsDescendantOf(current.car) then
		return
	end
	local character = player.Character
	if character and hit:IsDescendantOf(character) then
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
		local sideways = math.abs(current.body.AssemblyLinearVelocity:Dot(Highway.GetRight()))
		if sideways > BARRIER_CRASH_SPEED then
			crash(current, hit, CarConfig.Crash.SpeedKeep)
		else
			current.speed *= CarConfig.Crash.BarrierScrapeKeep
		end
	end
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

	local current: Active = {
		car = car,
		body = body,
		seat = seat,
		drive = drive,
		turn = turn,
		humanoid = humanoid,
		stats = makeStats(car:GetAttribute("VehicleId")),
		gearbox = Transmission.new(preferredMode),
		speed = 0,
		lastCrash = 0,
		connections = {},
	}
	-- Crashes come from the car's collision surface: the Blender skin parts when
	-- the car has a model, or the Body box for placeholder cars (CanTouch on both).
	for _, part in car:GetDescendants() do
		if part:IsA("BasePart") and part.CanTouch and not part:IsA("Seat") and not part:IsA("VehicleSeat") then
			table.insert(current.connections, part.Touched:Connect(onTouched))
		end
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
	ContextActionService:BindAction(TOGGLE_MODE_ACTION, onToggleMode, true, Enum.KeyCode.M, Enum.KeyCode.ButtonX)
	ContextActionService:SetTitle(TOGGLE_MODE_ACTION, if preferredMode == "Auto" then "AUTO" else "MAN")
	ContextActionService:SetPosition(TOGGLE_MODE_ACTION, UDim2.new(1, -170, 1, -220))
	bindShiftKeys(preferredMode == "Manual")
end

local function step(dt: number)
	local current = active
	if not current or not current.body.Parent then
		return
	end
	local body = current.body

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
	local throttle = current.seat.ThrottleFloat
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
			speed = math.max(speed - stats.brake * -throttle * dt, 0)
		else
			speed -= stats.accel * 0.6 * -throttle * dt
		end
	elseif speed > 0 then
		speed = math.max(speed - stats.coast * dt, 0)
	else
		speed = math.min(speed + stats.coast * dt, 0)
	end
	speed = math.clamp(speed, -stats.maxReverse, stats.maxSpeed)
	current.speed = speed

	-- For the dashboard gauges, the first-person arms and the HUD (local only).
	local gearbox = current.gearbox
	current.car:SetAttribute("Gear", Transmission.GearLabel(gearbox, speed))
	current.car:SetAttribute("RPM", math.floor(gearbox.rpm))
	current.car:SetAttribute("RpmFraction", Transmission.RpmFraction(gearbox))
	current.car:SetAttribute("ShiftedAt", gearbox.shiftedAt)

	current.drive.MaxForce = body.AssemblyMass * stats.gripAccel
	current.drive.PlaneVelocity = Vector2.new(speed, 0)

	local absSpeed = math.abs(speed)
	local steerFade = math.clamp(absSpeed / stats.steerFull, 0, 1)
	local speedRatio = math.clamp(absSpeed / stats.maxSpeed, 0, 1)
	local steerRate = (stats.steerRateLow + (stats.steerRateHigh - stats.steerRateLow) * speedRatio) * steerFade
	local direction = if speed >= 0 then 1 else -1
	local steer = current.seat.SteerFloat
	local yawRate = -steer * steerRate * direction
	if math.abs(steer) < 0.05 and speed > 0 then
		-- Arcade assist: with no steering input, straighten up along the nearest road axis
		-- (either way along the highway, or across it on city cross streets) so a lane
		-- change ends driving straight instead of drifting into a barrier.
		local axis, best = Highway.Direction, -math.huge
		for _, candidate in { Highway.Direction, -Highway.Direction, Highway.GetRight(), -Highway.GetRight() } do
			local dot = flatForward:Dot(candidate)
			if dot > best then
				axis, best = candidate, dot
			end
		end
		local cross = flatForward:Cross(axis).Y -- sin of the heading error, signed
		if best > ALIGN_MIN_DOT then
			yawRate = math.clamp(cross * stats.straightenRate, -steerRate, steerRate)
		end
	end
	current.turn.AngularVelocity = Vector3.new(0, yawRate, 0)

	-- Loop the highway both ways: jump back (northbound past WrapAt) or forward
	-- (southbound near the start), keeping lane, heading and speed.
	-- Only in the direction of travel, so a car spawning near the start isn't thrown forward.
	local along = Highway.GetDistanceAlong(body.Position)
	local northward = body.AssemblyLinearVelocity:Dot(Highway.Direction)
	if along > Highway.WrapAt and northward > 0 then
		current.car:PivotTo(current.car:GetPivot() - Highway.Direction * Highway.WrapDistance)
	elseif
		along < Highway.Length - Highway.WrapAt
		and northward < -5
		and Highway.GetLateralOffset(body.Position) < -Highway.GetRoadWidth() / 2 - Highway.ShoulderWidth
	then
		-- (southbound carriageway only: reversing at the spawn doesn't loop)
		current.car:PivotTo(current.car:GetPivot() + Highway.Direction * Highway.WrapDistance)
	end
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
		if not character:GetAttribute("Fitting") and not humanoid.SeatPart then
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
		bindShiftKeys(mode == "Manual")
	end
end)

-- Contract.SlowCar from the server (spike strips etc.).
local slowRemote = ReplicatedStorage.Nafis.Remotes:WaitForChild("Nafis_SlowCar") :: RemoteEvent
slowRemote.OnClientEvent:Connect(function(speedKeep: number)
	local current = active
	if current and typeof(speedKeep) == "number" then
		current.speed *= math.clamp(speedKeep, 0, 1)
	end
end)

player.CharacterAdded:Connect(onCharacterAdded)
if player.Character then
	task.spawn(onCharacterAdded, player.Character)
end

RunService.Heartbeat:Connect(step)
