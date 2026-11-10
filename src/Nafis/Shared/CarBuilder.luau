-- Builds car models from simple parts. One collision box ("Body", the
-- PrimaryPart) slides on the road with zero friction; constraints drive it.
-- Everything else is visual: massless, welded, no collision.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Highway = require(ReplicatedStorage.Shared.Highway)

local CarBuilder = {}

local BODY_PHYSICS = PhysicalProperties.new(0.7, 0, 0, 100, 100)
local WHEEL_COLOR = Color3.fromRGB(20, 20, 22)
local GLASS_COLOR = Color3.fromRGB(25, 35, 45)

local function makePart(name: string, size: Vector3, cframe: CFrame, color: Color3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

local function weldVisual(part: BasePart, body: BasePart)
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = body
	weld.Part1 = part
	weld.Parent = part
end

-- `cframe` is a point on the road surface, facing the direction of travel.
local function buildShell(name: string, cframe: CFrame, size: Vector3, color: Color3)
	local model = Instance.new("Model")
	model.Name = name

	local body = makePart("Body", size, cframe * CFrame.new(0, size.Y / 2 + 0.05, 0), color, model)
	body.CustomPhysicalProperties = BODY_PHYSICS
	model.PrimaryPart = body

	local cabinSize = Vector3.new(size.X - 1.2, 1.9, size.Z * 0.45)
	local cabin = makePart(
		"Cabin",
		cabinSize,
		body.CFrame * CFrame.new(0, size.Y / 2 + cabinSize.Y / 2, size.Z * 0.08),
		GLASS_COLOR,
		model
	)
	cabin.Material = Enum.Material.Glass
	cabin.Transparency = 0.25
	weldVisual(cabin, body)

	local wheelSize = Vector3.new(1.1, 2.4, 2.4)
	for _, side in { -1, 1 } do
		for _, axle in { -1, 1 } do
			local wheel = makePart(
				"Wheel",
				wheelSize,
				body.CFrame * CFrame.new(side * size.X / 2, -size.Y / 2 + 1.0, axle * size.Z * 0.32),
				WHEEL_COLOR,
				model
			)
			wheel.Shape = Enum.PartType.Cylinder
			weldVisual(wheel, body)
		end
	end

	local center = Instance.new("Attachment")
	center.Name = "Center"
	center.Parent = body

	return model, body, center
end

-- Player car: a VehicleSeat for input, a body-relative LinearVelocity ("Drive")
-- for speed + grip, and an AngularVelocity ("Turn") for steering that also
-- keeps the car upright. The client controller sets both while driving.
function CarBuilder.BuildPlayerCar(cframe: CFrame, size: Vector3, color: Color3): Model
	local model, body, center = buildShell("PlayerCar", cframe, size, color)

	local seat = Instance.new("VehicleSeat")
	seat.Name = "DriverSeat"
	seat.Size = Vector3.new(2, 1, 2)
	seat.CFrame = body.CFrame * CFrame.new(0, size.Y / 2 + 0.5, size.Z * 0.12)
	seat.Transparency = 1
	seat.HeadsUpDisplay = false
	seat.MaxSpeed = 0
	seat.Torque = 0
	seat.TurnSpeed = 0
	seat.Parent = model
	weldVisual(seat, body)

	-- With RelativeTo = Attachment0, Plane mode uses the attachment's Axis and
	-- SecondaryAxis (not Primary/SecondaryTangentAxis), so this attachment's
	-- axes are turned to point forward and right.
	local driveFrame = Instance.new("Attachment")
	driveFrame.Name = "DriveFrame"
	driveFrame.Axis = Vector3.new(0, 0, -1) -- forward: PlaneVelocity.X
	driveFrame.SecondaryAxis = Vector3.new(1, 0, 0) -- right: PlaneVelocity.Y (held at 0 = full grip)
	driveFrame.Parent = body

	local drive = Instance.new("LinearVelocity")
	drive.Name = "Drive"
	drive.Attachment0 = driveFrame
	drive.RelativeTo = Enum.ActuatorRelativeTo.Attachment0
	drive.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	drive.PlaneVelocity = Vector2.zero
	drive.MaxForce = 100000
	drive.Parent = body

	local turn = Instance.new("AngularVelocity")
	turn.Name = "Turn"
	turn.Attachment0 = center
	turn.RelativeTo = Enum.ActuatorRelativeTo.World
	turn.AngularVelocity = Vector3.zero
	turn.MaxTorque = 10000000
	turn.Parent = body

	return model
end

-- Traffic car: server-owned, holds its lane's speed along the highway and
-- faces Highway.Direction. The traffic script steers it back to its lane centre.
function CarBuilder.BuildTrafficCar(cframe: CFrame, size: Vector3, color: Color3): Model
	local model, body, center = buildShell("TrafficCar", cframe, size, color)

	local drive = Instance.new("LinearVelocity")
	drive.Name = "Drive"
	drive.Attachment0 = center
	drive.RelativeTo = Enum.ActuatorRelativeTo.World
	drive.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	drive.PrimaryTangentAxis = Highway.Direction
	drive.SecondaryTangentAxis = Highway.GetRight()
	drive.PlaneVelocity = Vector2.zero
	drive.MaxForce = 100000
	drive.Parent = body

	local align = Instance.new("AlignOrientation")
	align.Name = "Align"
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.Attachment0 = center
	align.CFrame = CFrame.lookAt(Vector3.zero, Highway.Direction)
	align.MaxTorque = 1000000
	align.Responsiveness = 30
	align.Parent = body

	return model
end

return CarBuilder
