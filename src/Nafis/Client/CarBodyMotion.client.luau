-- Body motion for your own car (local only, purely visual): the body squats when you
-- accelerate, dives under braking, rolls in corners and bounces on landings, on springs
-- over wheels that stay planted. Cars built with separate wheels (placeholder blocks)
-- also spin their wheels and steer the front pair. Skins have all four tyres in one mesh
-- ("Wheels" / "Rims"), so those just stay put under the moving body.
--
-- How: the visual parts are welded to the body with WeldConstraints (Shared/CarBuilder).
-- For the local car each one gets a local Weld with the same offset and its
-- WeldConstraint is disabled here (only here: the server and other players keep theirs);
-- the Weld's C0 is then moved each frame. The Hitbox and the body itself never move, so
-- physics and crash detection are untouched. Tuning: CarConfig.BodyMotion.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local CarConfig = require(ReplicatedStorage.Nafis.CarConfig)
local CarPhysicsMath = require(ReplicatedStorage.Nafis.CarPhysicsMath)
local Rigs = require(ReplicatedStorage.Nafis:WaitForChild("Rigs"))

local B = CarConfig.BodyMotion
local player = Players.LocalPlayer

local WHEEL_MESHES =
	{ Wheels = true, Rims = true, Tyres = true, Tyre = true, Rim = true, Brakes = true, Calipers = true }

type Joint = { weld: Weld, constraint: WeldConstraint, base: CFrame, wheel: boolean }
type State = {
	car: Model,
	body: BasePart,
	joints: { Joint },
	connections: { RBXScriptConnection },
	lastForward: number,
	accel: number,
	lateral: number,
	pitch: number,
	pitchV: number,
	roll: number,
	rollV: number,
	heave: number,
	heaveV: number,
	spin: number,
	fallSpeed: number,
	airborne: boolean,
	amount: number, -- 0..1: eased off inside the car and in a wreck
}

local state: State? = nil

local function myCar(): Model?
	for _, car in CollectionService:GetTagged(Contract.Tags.PlayerCar) do
		if
			car:IsA("Model")
			and car:GetAttribute(Contract.Attributes.OwnerUserId) == player.UserId
			and car.PrimaryPart
		then
			-- Detailed cars move their own body and wheels (Client/CarRig).
			return if Rigs.Get(car) then nil else car
		end
	end
	return nil
end

local function adopt(current: State, part: Instance)
	if not part:IsA("BasePart") or part == current.body or part.Name == "Hitbox" or part:IsA("Seat") then
		return
	end
	if part:IsA("VehicleSeat") or part.CanCollide or not part.Massless then
		return
	end
	for _, joint in current.joints do
		if joint.weld.Part1 == part then
			return
		end
	end
	local constraint: WeldConstraint? = nil
	for _, child in part:GetChildren() do
		if child:IsA("WeldConstraint") and child.Enabled and child.Part0 == current.body and child.Part1 == part then
			constraint = child
			break
		end
	end
	if not constraint or WHEEL_MESHES[part.Name] then
		return -- not one of ours, or merged skin wheels (they stay planted)
	end
	local base = current.body.CFrame:ToObjectSpace(part.CFrame)
	local weld = Instance.new("Weld")
	weld.Name = "BodyMotion"
	weld.Part0 = current.body
	weld.Part1 = part
	weld.C0 = base
	weld.Parent = part
	constraint.Enabled = false
	table.insert(current.joints, { weld = weld, constraint = constraint, base = base, wheel = part.Name == "Wheel" })
end

local function release(current: State)
	for _, connection in current.connections do
		connection:Disconnect()
	end
	for _, joint in current.joints do
		if joint.constraint.Parent then
			joint.constraint.Enabled = true
		end
		joint.weld:Destroy()
	end
	table.clear(current.joints)
end

local function setUp(car: Model)
	local body = car.PrimaryPart :: BasePart
	local current: State = {
		car = car,
		body = body,
		joints = {},
		connections = {},
		lastForward = 0,
		accel = 0,
		lateral = 0,
		pitch = 0,
		pitchV = 0,
		roll = 0,
		rollV = 0,
		heave = 0,
		heaveV = 0,
		spin = 0,
		fallSpeed = 0,
		airborne = false,
		amount = 1,
	}
	for _, part in car:GetDescendants() do
		adopt(current, part)
	end
	-- Tuning kits / cosmetics added later: their weld is made after they're parented.
	table.insert(
		current.connections,
		car.DescendantAdded:Connect(function(part)
			task.defer(function()
				if state == current and part.Parent then
					adopt(current, part)
				end
			end)
		end)
	)
	state = current
end

RunService:BindToRenderStep("NafisCarBodyMotion", Enum.RenderPriority.Camera.Value - 1, function(dt)
	local car = myCar()
	local current = state
	if current and (current.car ~= car or not current.body.Parent) then
		release(current)
		state = nil
		current = nil
	end
	if not car then
		return
	end
	if not current then
		setUp(car)
		current = state
	end
	if not current or dt <= 0 then
		return
	end
	local body = current.body
	local velocity = body.CFrame:VectorToObjectSpace(body.AssemblyLinearVelocity)
	local forward = -velocity.Z
	local yawRate = body.AssemblyAngularVelocity.Y

	-- Accelerations, smoothed (crash / loop spikes clamped).
	local rawAccel = math.clamp((forward - current.lastForward) / dt, -250, 250)
	current.lastForward = forward
	current.accel += (rawAccel - current.accel) * math.min(dt * 8, 1)
	local rawLateral = math.clamp(yawRate * forward, -250, 250) -- centripetal, + = to the left
	current.lateral += (rawLateral - current.lateral) * math.min(dt * 8, 1)

	-- Off inside the car (dashboard / first person) and in a wreck.
	local camera = workspace.CurrentCamera
	local inside = camera ~= nil and (camera.CFrame.Position - body.Position).Magnitude < body.Size.Z * 0.6
	local wrecked = car:GetAttribute(Contract.Attributes.Wrecked) == true
	local wanted = if inside or wrecked then 0 else 1
	current.amount += (wanted - current.amount) * math.min(dt * 6, 1)

	-- Landing: falling speed just before touchdown kicks the springs.
	local airTime = tonumber(car:GetAttribute("AirTime")) or 0
	if airTime > 0 then
		current.airborne = true
		current.fallSpeed = math.max(-body.AssemblyLinearVelocity.Y, 0)
	elseif current.airborne then
		current.airborne = false
		local fall = math.min(current.fallSpeed, B.MaxLandingSpeed)
		current.heaveV -= fall * B.LandingKick * 4
		current.pitchV -= fall * B.LandingKick * 0.6 -- nose dips as the front lands
		car:SetAttribute("LandingImpact", math.floor(fall)) -- for CameraShake
	end

	local pitchTarget = if current.airborne
		then 0
		else math.clamp(current.accel * B.PitchPerAccel, -B.MaxPitchDeg, B.MaxPitchDeg)
	local rollTarget = if current.airborne
		then 0
		else math.clamp(-current.lateral * B.RollPerAccel, -B.MaxRollDeg, B.MaxRollDeg)
	current.pitch, current.pitchV =
		CarPhysicsMath.springStep(current.pitch, current.pitchV, pitchTarget, B.Stiffness, B.Damping, dt)
	current.roll, current.rollV =
		CarPhysicsMath.springStep(current.roll, current.rollV, rollTarget, B.Stiffness, B.Damping, dt)
	current.heave, current.heaveV =
		CarPhysicsMath.springStep(current.heave, current.heaveV, 0, B.Stiffness, B.Damping, dt)
	current.heave = math.clamp(current.heave, -B.MaxHeave, B.MaxHeave)

	-- Fine road buzz, growing with speed.
	local speedRatio = math.clamp(math.abs(forward) / 200, 0, 1)
	local buzz = if current.airborne then 0 else math.noise(os.clock() * 23, 3.7) * B.RoadBuzz * speedRatio

	-- Rotate about the bottom centre of the body (roughly the roll centre).
	local amount = current.amount
	local pivot = CFrame.new(0, -body.Size.Y / 2, 0)
	local tilt = pivot
		* CFrame.new(0, (current.heave + buzz) * amount, 0)
		* CFrame.Angles(math.rad(current.pitch * amount), 0, math.rad(current.roll * amount))
		* pivot:Inverse()

	-- Separate wheels: roll with the road, front pair steers.
	local seat = car:FindFirstChildWhichIsA("VehicleSeat", true)
	-- CarController's smoothed steering (SteerInput) when this is our car; else the raw seat.
	local steerInput = car:GetAttribute("SteerInput")
	local steer = if typeof(steerInput) == "number" then steerInput elseif seat then seat.SteerFloat else 0
	current.spin = (current.spin + forward / 1.2 * dt) % (math.pi * 2)
	for _, joint in current.joints do
		if joint.wheel then
			local base = joint.base
			local steerAngle = if base.Position.Z < 0 then -steer * math.rad(B.SteerDeg) else 0
			joint.weld.C0 = CFrame.new(base.Position)
				* CFrame.Angles(0, steerAngle, 0)
				* base.Rotation
				* CFrame.Angles(-current.spin, 0, 0)
		else
			joint.weld.C0 = tilt * joint.base
		end
	end
end)
