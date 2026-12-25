-- First-person car interior (client only, local player's car). Clones the
-- Blender interior (ReplicatedStorage/Assets/Nafis/Interior/CarInterior) into the
-- car around the driver's seat, scaled to the driver, and every frame:
--   * turns the steering wheel with the steering input,
--   * moves the speedometer and rev-counter needles, shows the gear,
--   * keeps the driver's left hand on the wheel rim and right hand on the gear
--     knob with IKControls, the knob kicking back / forward on each shift.
-- Nothing here replicates: other players see the normal seated driver.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local Units = Contract.Units
local Rigs = require(ReplicatedStorage.Nafis:WaitForChild("Rigs"))
local DriverEyes = require(ReplicatedStorage.Nafis:WaitForChild("DriverEyes"))

local player = Players.LocalPlayer

local MAX_WHEEL_TURN = math.rad(110) -- wheel rotation at full steering
local NEEDLE_START = math.rad(135) -- needle angle at zero (pointing lower-left)
local NEEDLE_SWEEP = math.rad(270)
local SPEEDO_MAX_MPH = 240
local SHIFT_KICK = 0.18 -- studs (full-size) the knob moves on a shift
local SHIFT_KICK_TIME = 0.25
local RIM_RADIUS = 0.78 -- matches tools/blender/interior.py (full-size)

type Rig = {
	car: Model,
	body: BasePart,
	interior: Model,
	welds: { [string]: Weld },
	rest: { [string]: CFrame }, -- each moving part's rest CFrame relative to the body
	wheelPivot: CFrame, -- wheel centre, Z axis = wheel axis, relative to the body
	dialPivots: { [string]: CFrame }, -- needle pivots (dial centres), relative to the body
	gearLabel: TextLabel?,
	scale: number,
	iks: { IKControl },
	attachments: { Attachment },
	lastShiftedAt: number,
	connections: { RBXScriptConnection },
}

local rig: Rig? = nil

local function findTemplate(): Model?
	local node: Instance? = ReplicatedStorage:FindFirstChild("Assets")
	for _, name in { "Nafis", "Interior", "CarInterior" } do
		node = node and node:FindFirstChild(name)
	end
	return if node and node:IsA("Model") then node else nil
end

local function teardown()
	local current = rig
	if not current then
		return
	end
	rig = nil
	for _, connection in current.connections do
		connection:Disconnect()
	end
	for _, ik in current.iks do
		ik:Destroy()
	end
	for _, attachment in current.attachments do
		attachment:Destroy()
	end
	current.interior:Destroy()
end

-- A Weld (not a WeldConstraint) so the moving parts can be posed every frame.
local function weldTo(body: BasePart, part: BasePart): Weld
	local weld = Instance.new("Weld")
	weld.Part0 = body
	weld.Part1 = part
	weld.C0 = body.CFrame:ToObjectSpace(part.CFrame)
	weld.Parent = part
	return weld
end

local function setup(car: Model, seat: VehicleSeat, humanoid: Humanoid)
	teardown()
	-- Detailed cars (Shared/Rigs) bring their own cockpit.
	if Rigs.Get(car) then
		return
	end
	-- The K63 and RS3 already include a fitted dashboard, console, seats and steering wheel.
	local id = car:GetAttribute("VehicleId")
	if id == "MercK63Coupe" or id == "AvdiRS3" or (DriverEyes.Eyes[id] and not DriverEyes.Bare[id] and not DriverEyes.Plain[id]) then
		return
	end
	local template = findTemplate()
	local body = car.PrimaryPart
	local character = humanoid.Parent :: Model
	if not template or not body or not car:FindFirstChild("Glass") then
		return -- not imported yet, or a placeholder block car
	end

	-- A car with a plain dash of its own gets only the wheel and the gauges, fitted to that dash.
	local onDash = DriverEyes.WheelAt(car)
	local scale = if onDash then DriverEyes.BareScale else character:GetScale()
	local interior = template:Clone()
	interior:ScaleTo(scale)
	if onDash and DriverEyes.Bare[id] then
		for _, name in { "Dashboard", "Console", "ShifterBase", "ShifterStick", "ShifterKnob" } do
			local part = interior:FindFirstChild(name)
			if part then
				part:Destroy()
			end
		end
	end
	-- The interior's origin is the top centre of the seat (see interior.py).
	interior:PivotTo(onDash or seat.CFrame * CFrame.new(0, seat.Size.Y / 2, 0))

	local foot, dash = DriverEyes.Foot(car), DriverEyes.Bare[id]
	local boxes: { [string]: { size: Vector3, at: Vector3 } } = {}
	if DriverEyes.Plain[id] then
		boxes = {
			CabinFloor = { size = Vector3.new(6, 0.06, 9.6), at = Vector3.new(0, 4, 1.7) }, -- over the closed shell
			CabinRoof = { size = Vector3.new(5, 0.06, 7.6), at = Vector3.new(0, 5.46, 3.2) },
		}
	elseif dash then
		boxes = {
			CabinFloor = { size = Vector3.new(6.2, 0.1, 6), at = Vector3.new(0, 0.95, dash + 1.6) },
			CabinFront = { size = Vector3.new(6.2, 2.1, 0.1), at = Vector3.new(0, 1.95, dash - 0.4) }, -- under the dash
			CabinRoof = { size = Vector3.new(5, 0.08, 3.4), at = Vector3.new(0, 4.42, dash + 2.4) },
		}
	end
	if onDash and foot then
		for name, box in boxes do
			local part = Instance.new("Part")
			part.Name, part.Size, part.CFrame = name, box.size, foot * CFrame.new(box.at)
			part.Color, part.Material = Color3.fromRGB(24, 24, 27), Enum.Material.Fabric
			part.LocalTransparencyModifier = 1 -- seen from the driver's eyes only (Client/CarCamera)
			part.Parent = interior
		end
	end

	local welds, rest = {}, {}
	for _, part in interior:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = false
			part.Massless = true
			part.CanCollide = false
			part.CanTouch = false
			part.CanQuery = false
			part.CastShadow = false
			welds[part.Name] = weldTo(body, part)
			rest[part.Name] = welds[part.Name].C0
		end
	end
	interior.Parent = car

	-- Wheel frame: Z axis along the wheel's axis, pointing away from the driver.
	local wheel = interior:FindFirstChild("SteeringWheel") :: BasePart
	local towardDash = (interior:FindFirstChild("GaugeCluster") :: BasePart).Position - wheel.Position
	local up = body.CFrame.UpVector
	-- The wheel leans back 62 degrees: its axis is mostly forward, a little up.
	local axis = (body.CFrame.LookVector * math.cos(math.rad(28)) + up * math.sin(math.rad(28))).Unit
	if axis:Dot(towardDash) < 0 then
		axis = -axis
	end
	local wheelWorld = CFrame.lookAt(wheel.Position, wheel.Position - axis, up) -- -Z = axis
	local wheelPivot = body.CFrame:ToObjectSpace(wheelWorld)

	local dialPivots = {}
	for needle, face in { SpeedNeedle = "SpeedFace", RpmNeedle = "RpmFace" } do
		local facePart = interior:FindFirstChild(face) :: BasePart
		dialPivots[needle] =
			body.CFrame:ToObjectSpace(CFrame.lookAt(facePart.Position, facePart.Position + body.CFrame.LookVector, up))
	end

	local gearLabel: TextLabel? = nil
	local display = interior:FindFirstChild("GearDisplay")
	if display and display:IsA("BasePart") then
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Back -- faces the driver (+Z of the car)
		gui.LightInfluence = 0
		gui.Brightness = 2
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 200
		gui.Parent = display
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.TextScaled = true
		label.Font = Enum.Font.GothamBlack
		label.TextColor3 = Color3.fromRGB(120, 230, 255)
		label.Text = "N"
		label.Parent = gui
		gearLabel = label
	end

	-- Hands: left on the wheel rim at 10 o'clock, right on the gear knob.
	local iks, attachments = {}, {}
	local function addIK(chainRoot: string, endEffector: string, target: Attachment)
		local root = character:FindFirstChild(chainRoot)
		local effector = character:FindFirstChild(endEffector)
		if not root or not effector then
			return -- R6 or unusual rig: skip the arms
		end
		local ik = Instance.new("IKControl")
		ik.Type = Enum.IKControlType.Position
		ik.ChainRoot = root
		ik.EndEffector = effector
		ik.Target = target
		ik.SmoothTime = 0.05
		ik.Parent = humanoid
		table.insert(iks, ik)
	end

	local rimPoint = Instance.new("Attachment")
	rimPoint.Name = "LeftHandGrip"
	local rimUp = up - axis * up:Dot(axis)
	local rimRight = axis:Cross(rimUp.Unit) -- in the wheel plane, toward the driver's right
	local grip = wheel.Position
		+ (rimUp.Unit * math.cos(math.rad(60)) - rimRight.Unit * math.sin(math.rad(60))) * RIM_RADIUS * scale
	rimPoint.Parent = wheel -- parent first: WorldPosition only works once it has a part
	rimPoint.WorldPosition = grip
	table.insert(attachments, rimPoint)
	if not onDash then
		addIK("LeftUpperArm", "LeftHand", rimPoint)
	end

	local knob = interior:FindFirstChild("ShifterKnob")
	if knob and knob:IsA("BasePart") then
		local knobPoint = Instance.new("Attachment")
		knobPoint.Name = "RightHandGrip"
		knobPoint.Position = Vector3.new(0, knob.Size.Y * 0.3, 0)
		knobPoint.Parent = knob
		table.insert(attachments, knobPoint)
		addIK("RightUpperArm", "RightHand", knobPoint)
	end

	local connections = {}
	table.insert(
		connections,
		car.AncestryChanged:Connect(function()
			if not car:IsDescendantOf(workspace) then
				teardown()
			end
		end)
	)

	rig = {
		car = car,
		body = body,
		interior = interior,
		welds = welds,
		rest = rest,
		wheelPivot = wheelPivot,
		dialPivots = dialPivots,
		gearLabel = gearLabel,
		scale = scale,
		iks = iks,
		attachments = attachments,
		lastShiftedAt = 0,
		connections = connections,
	}
end

-- Rotates a part about a pivot (both relative to the body) by `angle` around the pivot's Z.
local function spin(current: Rig, partName: string, pivot: CFrame, angle: number)
	local weld = current.welds[partName]
	local restCFrame = current.rest[partName]
	if weld and restCFrame then
		weld.C0 = pivot * CFrame.Angles(0, 0, angle) * pivot:Inverse() * restCFrame
	end
end

local function update()
	local current = rig
	if not current then
		return
	end
	local car = current.car
	local seat = car:FindFirstChildOfClass("VehicleSeat")

	-- Steering wheel: right steer = clockwise for the driver.
	local steerInput = car:GetAttribute("SteerInput") -- CarController's smoothed steering
	local steer = if typeof(steerInput) == "number" then steerInput elseif seat then seat.SteerFloat else 0
	spin(current, "SteeringWheel", current.wheelPivot, steer * MAX_WHEEL_TURN)

	-- Needles sweep clockwise (as the driver sees them) from lower-left.
	local mph = Units.StudsPerSecondToMph(current.body.AssemblyLinearVelocity.Magnitude)
	local speedFraction = math.clamp(mph / SPEEDO_MAX_MPH, 0, 1)
	local rpmFraction = (car:GetAttribute("RpmFraction") or 0) :: number
	spin(current, "SpeedNeedle", current.dialPivots.SpeedNeedle, NEEDLE_START - NEEDLE_SWEEP * speedFraction)
	spin(current, "RpmNeedle", current.dialPivots.RpmNeedle, NEEDLE_START - NEEDLE_SWEEP * rpmFraction)

	if current.gearLabel then
		current.gearLabel.Text = tostring(car:GetAttribute("Gear") or "N")
	end

	-- Gear knob: kick back toward the driver on a shift, then settle.
	local shiftedAt = (car:GetAttribute("ShiftedAt") or 0) :: number
	local knobWeld = current.welds.ShifterKnob
	local stickWeld = current.welds.ShifterStick
	if knobWeld and stickWeld then
		local since = os.clock() - shiftedAt
		local kick = if since < SHIFT_KICK_TIME then math.sin(since / SHIFT_KICK_TIME * math.pi) else 0
		local offset = CFrame.new(0, 0, kick * SHIFT_KICK * current.scale)
		knobWeld.C0 = offset * current.rest.ShifterKnob
		stickWeld.C0 = offset * current.rest.ShifterStick
	end
end

local function onCharacterAdded(character: Model)
	teardown()
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	local function check(seatPart: Instance?)
		if
			seatPart
			and seatPart:IsA("VehicleSeat")
			and seatPart.Parent
			and CollectionService:HasTag(seatPart.Parent, Contract.Tags.PlayerCar)
			and seatPart.Parent:GetAttribute(Contract.Attributes.OwnerUserId) == player.UserId
		then
			if rig and rig.car == seatPart.Parent then
				return -- re-seated in the same car while the server fits the driver
			end
			-- Wait for the server to finish fitting the driver's size to this car.
			task.spawn(function()
				task.wait(0.3)
				local waited = 0
				while character:GetAttribute("Fitting") and waited < 10 do
					waited += task.wait(0.1)
				end
				if humanoid.SeatPart == seatPart then
					setup(seatPart.Parent :: Model, seatPart, humanoid)
				end
			end)
		elseif not character:GetAttribute("Fitting") then
			teardown()
		end
	end
	humanoid.Seated:Connect(function(_, seatPart)
		check(seatPart)
	end)
	check(humanoid.SeatPart)
end

player.CharacterAdded:Connect(onCharacterAdded)
if player.Character then
	task.spawn(onCharacterAdded, player.Character)
end

RunService.RenderStepped:Connect(update)

