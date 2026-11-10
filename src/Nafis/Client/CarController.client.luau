-- Arcade driving for the local player's car. The client owns the car's physics,
-- so it sets the Drive/Turn constraints directly from the VehicleSeat's
-- throttle/steer (keyboard, gamepad and touch all work through the seat).
-- Also reports crashes to the server and loops the car at the end of the highway.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local Highway = Contract.Highway
local Units = Contract.Units
local CarConfig = require(ReplicatedStorage.Nafis.CarConfig)

local player = Players.LocalPlayer
local crashRemote = ReplicatedStorage.Nafis:WaitForChild("Remotes"):WaitForChild("Nafis_Crash") :: RemoteEvent

local P = CarConfig.Player
local MAX_SPEED = Units.MphToStudsPerSecond(P.MaxSpeedMph)
local MAX_REVERSE = Units.MphToStudsPerSecond(P.ReverseMph)
local ACCEL = Units.MphToStudsPerSecond(P.AccelMph)
local BRAKE = Units.MphToStudsPerSecond(P.BrakeMph)
local COAST = Units.MphToStudsPerSecond(P.CoastMph)
local STEER_FULL = Units.MphToStudsPerSecond(P.SteerFullMph)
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
	speed: number,
	lastCrash: number,
	connections: { RBXScriptConnection },
}

local active: Active? = nil

local function stopDriving()
	local current = active
	if not current then
		return
	end
	active = nil
	for _, connection in current.connections do
		connection:Disconnect()
	end
	current.humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
end

local function crash(current: Active, hit: BasePart, keep: number)
	current.lastCrash = os.clock()
	current.speed *= keep
	crashRemote:FireServer(hit)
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
		speed = 0,
		lastCrash = 0,
		connections = {},
	}
	table.insert(current.connections, body.Touched:Connect(onTouched))
	table.insert(
		current.connections,
		car.AncestryChanged:Connect(function()
			if not car:IsDescendantOf(workspace) then
				stopDriving()
			end
		end)
	)
	active = current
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

	local throttle = current.seat.ThrottleFloat
	if throttle > 0.05 then
		if speed < 0 then
			speed = math.min(speed + BRAKE * dt, 0)
		else
			speed += ACCEL * (1 - 0.65 * speed / MAX_SPEED) * throttle * dt
		end
	elseif throttle < -0.05 then
		if speed > 0 then
			speed = math.max(speed - BRAKE * -throttle * dt, 0)
		else
			speed -= ACCEL * 0.6 * -throttle * dt
		end
	elseif speed > 0 then
		speed = math.max(speed - COAST * dt, 0)
	else
		speed = math.min(speed + COAST * dt, 0)
	end
	speed = math.clamp(speed, -MAX_REVERSE, MAX_SPEED)
	current.speed = speed

	current.drive.MaxForce = body.AssemblyMass * P.GripAccel
	current.drive.PlaneVelocity = Vector2.new(speed, 0)

	local absSpeed = math.abs(speed)
	local steerFade = math.clamp(absSpeed / STEER_FULL, 0, 1)
	local speedRatio = math.clamp(absSpeed / MAX_SPEED, 0, 1)
	local steerRate = (P.SteerRateLow + (P.SteerRateHigh - P.SteerRateLow) * speedRatio) * steerFade
	local direction = if speed >= 0 then 1 else -1
	local steer = current.seat.SteerFloat
	local yawRate = -steer * steerRate * direction
	if math.abs(steer) < 0.05 and speed > 0 then
		-- Arcade assist: with no steering input, straighten up along the highway
		-- so a lane change ends driving straight instead of drifting into a barrier.
		local cross = flatForward:Cross(Highway.Direction).Y -- sin of the heading error, signed
		if flatForward:Dot(Highway.Direction) > ALIGN_MIN_DOT then
			yawRate = math.clamp(cross * P.StraightenRate, -steerRate, steerRate)
		end
	end
	current.turn.AngularVelocity = Vector3.new(0, yawRate, 0)

	-- Loop the highway: jump back, keeping lane, heading and speed.
	if Highway.GetDistanceAlong(body.Position) > Highway.WrapAt then
		current.car:PivotTo(current.car:GetPivot() - Highway.Direction * Highway.WrapDistance)
	end
end

local function onCharacterAdded(character: Model)
	stopDriving()
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid.Seated:Connect(function(isSeated, seatPart)
		if isSeated and seatPart and seatPart:IsA("VehicleSeat") then
			startDriving(humanoid, seatPart)
		else
			stopDriving()
		end
	end)
	local seatPart = humanoid.SeatPart
	if seatPart and seatPart:IsA("VehicleSeat") then
		startDriving(humanoid, seatPart)
	end
end

player.CharacterAdded:Connect(onCharacterAdded)
if player.Character then
	task.spawn(onCharacterAdded, player.Character)
end

RunService.Heartbeat:Connect(step)
