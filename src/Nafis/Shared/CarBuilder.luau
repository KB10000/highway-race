-- Builds car models. Every car has one invisible-to-physics-logic box, "Body"
-- (the PrimaryPart), that slides on the road with zero friction; constraints
-- drive it.
--
-- With a Blender model ("skin") imported under ReplicatedStorage/Assets, the
-- skin's mesh parts are welded on as massless visual parts, plus one invisible
-- "Hitbox" box (CarSkin group) slightly inside the body shell: that is what hits
-- other cars and barriers and what crash detection listens to. The Body box
-- becomes an invisible CarChassis that only touches the road.
--
-- Without a skin (not imported yet), the car falls back to placeholder blocks
-- and the Body box (CarSolid) does both jobs.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CollisionGroups = require(ReplicatedStorage.Shared.CollisionGroups)

local CarBuilder = {}

local BODY_PHYSICS = PhysicalProperties.new(0.7, 0, 0, 100, 100)
local WHEEL_COLOR = Color3.fromRGB(20, 20, 22)
local GLASS_COLOR = Color3.fromRGB(25, 35, 45)
local PAINTED_PARTS = { Body = true, Roof = true, Mirrors = true }
local SEAT_HEIGHT = 0.9 -- studs from the road to the top of the driver's seat (skinned cars)
local DRIVER_OFFSET_X = 1.4 -- driver sits this far left of the centre line
local LIGHT_PARTS = { Headlights = true, Taillights = true }
-- Hitbox = the car you see, scaled by these. Abdur 2026-12-24: it was 0.8 wide, so whatever a car
-- touched (poles, other cars) stood 0.75 studs inside its door.
local HITBOX_WIDTH = 0.97 -- of the Body shell (no mirrors)
local HITBOX_LENGTH = 0.98 -- of the whole model: bumpers and a truck's back stick out of the Body
local HITBOX_HEIGHT = 0.85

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

local function weld(part: BasePart, body: BasePart)
	part.Anchored = false
	part.Massless = true
	local constraint = Instance.new("WeldConstraint")
	constraint.Part0 = body
	constraint.Part1 = part
	constraint.Parent = part
end

local function weldVisual(part: BasePart, body: BasePart)
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	weld(part, body)
end

-- The imported Blender model for a car, or nil if it hasn't been imported yet.
-- `path` is relative to ReplicatedStorage/Assets/Nafis, e.g. {"Vehicles", "Starter"}.
function CarBuilder.FindSkin(path: { string }): Model?
	local node: Instance? = ReplicatedStorage:FindFirstChild("Assets")
	node = node and node:FindFirstChild("Nafis")
	for _, name in path do
		node = node and node:FindFirstChild(name)
	end
	if node and node:IsA("Model") then
		return node
	end
	return nil
end

-- Clones `template` onto `body`: its bottom centre sits on the road point
-- `cframe`, every mesh part is welded on as a massless CarSkin part.
-- Returns the skin's width (studs).
local function attachSkin(model: Model, body: BasePart, cframe: CFrame, template: Model, color: Color3): number
	local skin = template:Clone()
	local boxCFrame, boxSize = skin:GetBoundingBox()
	local bottomCentre = boxCFrame * CFrame.new(0, -boxSize.Y / 2, 0)
	skin:PivotTo(cframe * bottomCentre:Inverse() * skin:GetPivot())

	-- The hitbox: one tight invisible box around the main body shell (not mirrors,
	-- wheels or spoilers), slightly inside it, so players can thread tiny gaps.
	local shell = skin:FindFirstChild("Body")
	-- Detailed cars (Shared/Rigs) come with finished glass.
	local detailed = shell ~= nil and shell:GetAttribute("CarRig") ~= nil
	local hitCFrame, hitSize
	if shell and shell:IsA("BasePart") then
		local middle = shell.CFrame:PointToObjectSpace(skin:GetBoundingBox().Position).Z
		hitCFrame = shell.CFrame * CFrame.new(0, 0, middle)
		hitSize = Vector3.new(shell.Size.X, shell.Size.Y, math.max(shell.Size.Z, boxSize.Z))
	else
		hitCFrame, hitSize = boxCFrame, boxSize
	end
	local hitbox = Instance.new("Part")
	hitbox.Name = "Hitbox"
	hitbox.Size = Vector3.new(hitSize.X * HITBOX_WIDTH, hitSize.Y * HITBOX_HEIGHT, hitSize.Z * HITBOX_LENGTH)
	hitbox.CFrame = hitCFrame
	hitbox.Transparency = 1
	hitbox.CanCollide = true
	hitbox.CanTouch = true
	hitbox.CanQuery = true
	hitbox.CollisionGroup = CollisionGroups.Skin
	weld(hitbox, body)
	hitbox.Parent = model

	for _, part in skin:GetDescendants() do
		if not part:IsA("BasePart") then
			continue
		end
		-- Visual only: the Hitbox does the colliding and crash detection.
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = true
		part.CollisionGroup = CollisionGroups.Skin
		if PAINTED_PARTS[part.Name] then
			part.Color = color
		elseif part.Name == "Glass" and not detailed then
			part.Transparency = 0.2
			part.Reflectance = 0.15
		elseif LIGHT_PARTS[part.Name] then
			part.Material = Enum.Material.Neon
		end
		weld(part, body)
		part.Parent = model
	end
	skin:Destroy()
	-- "Width" is the hitbox width: near misses measure gaps to what you can actually hit.
	return hitbox.Size.X
end

local function buildPlaceholder(model: Model, body: BasePart, size: Vector3)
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
end

-- `cframe` is a point on the road surface, facing the direction of travel.
local function buildShell(name: string, cframe: CFrame, size: Vector3, color: Color3, skin: Model?)
	CollisionGroups.Setup()

	local model = Instance.new("Model")
	model.Name = name

	local body = makePart("Body", size, cframe * CFrame.new(0, size.Y / 2 + 0.05, 0), color, model)
	body.CustomPhysicalProperties = BODY_PHYSICS
	model.PrimaryPart = body

	if skin then
		body.Name = "Chassis"
		body.Transparency = 1
		body.CanTouch = false
		body.CollisionGroup = CollisionGroups.Chassis
		model:SetAttribute("Width", attachSkin(model, body, cframe, skin, color))
	else
		body.CollisionGroup = CollisionGroups.Solid
		model:SetAttribute("Width", size.X)
		buildPlaceholder(model, body, size)
	end

	local center = Instance.new("Attachment")
	center.Name = "Center"
	center.Parent = body

	return model, body, center
end

-- Player car: a VehicleSeat for input, a body-relative LinearVelocity ("Drive")
-- for speed + grip, and an AngularVelocity ("Turn") for steering that also
-- keeps the car upright. The client controller sets both while driving.
-- `vehicleId` picks the skin at Assets/Nafis/Vehicles/<vehicleId>.
-- `passengers`: passenger Seats besides the driver (the real car's seating minus one), laid out
-- front passenger first, then the rear row. They start Disabled so nobody sits by bumping into
-- the car; Server/PlayerCars enables one and seats a rider who asked to get in.
function CarBuilder.BuildPlayerCar(
	cframe: CFrame,
	size: Vector3,
	color: Color3,
	vehicleId: string?,
	passengers: number?
): Model
	local skin = if vehicleId then CarBuilder.FindSkin({ "Vehicles", vehicleId }) else nil
	local model, body, center = buildShell("PlayerCar", cframe, size, color, skin)

	local seat = Instance.new("VehicleSeat")
	seat.Name = "DriverSeat"
	seat.Size = Vector3.new(2, 1, 2)
	local glass = skin and model:FindFirstChild("Glass")
	if glass and glass:IsA("BasePart") then
		-- Sit the driver low in the cabin, on the left behind the windshield, so the
		-- avatar is inside the car and shows through the glass instead of poking
		-- out of the roof. The seat top sits SEAT_HEIGHT above the road.
		local cabinZ = body.CFrame:PointToObjectSpace(glass.Position).Z
		local seatCentreAboveBody = (SEAT_HEIGHT - 0.5) - (size.Y / 2 + 0.05)
		seat.CFrame = body.CFrame * CFrame.new(-DRIVER_OFFSET_X, seatCentreAboveBody, cabinZ + 0.6)
	else
		seat.CFrame = body.CFrame * CFrame.new(0, size.Y / 2 + 0.5, size.Z * 0.12)
	end
	seat.Transparency = 1
	seat.HeadsUpDisplay = false
	seat.MaxSpeed = 0
	seat.Torque = 0
	seat.TurnSpeed = 0
	seat.Parent = model
	weldVisual(seat, body)

	-- Passenger seats, relative to the driver's seat: front passenger mirrored across the
	-- centre line, then a rear row (2 seats, or 3 for a 5-seater) behind it, more rows of two
	-- for bigger vehicles.
	local extra = math.clamp(passengers or 0, 0, 7)
	local layout: { Vector3 } = {}
	if extra >= 1 then
		table.insert(layout, Vector3.new(2 * DRIVER_OFFSET_X, 0, 0))
	end
	local left = extra - 1
	local row = 1
	-- Rows spaced from the car's length: a long SUV gets roomier rows than a short 2+2 coupe.
	local rowGap = math.clamp(size.Z * 0.15, 2.2, 3.2)
	while left > 0 do
		-- A 3-across bench only for 5-seaters (2+3); bigger vehicles (the armoured SUV: 2 front,
		-- 4 rear) get rows of two.
		local inRow = if row == 1 and extra == 4 then 3 else math.min(left, 2)
		local xs = if inRow == 3
			then { 0, DRIVER_OFFSET_X, 2 * DRIVER_OFFSET_X }
			elseif inRow == 2 then { 0.3, 2 * DRIVER_OFFSET_X - 0.3 }
			else { DRIVER_OFFSET_X }
		for i = 1, inRow do
			table.insert(layout, Vector3.new(xs[i], 0, rowGap * row))
		end
		left -= inRow
		row += 1
	end
	for i, offset in layout do
		local p = Instance.new("Seat")
		p.Name = "PassengerSeat"
		p:SetAttribute("SeatIndex", i)
		p.Size = Vector3.new(2, 1, 2)
		p.Transparency = 1
		p.CanCollide = false
		p.Massless = true
		p.Disabled = true
		p.CFrame = seat.CFrame * CFrame.new(offset)
		p.Parent = model
		weldVisual(p, body)
	end
	model:SetAttribute("PassengerSeats", #layout)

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
-- faces the spawn cframe's heading (either carriageway). The traffic script steers it back to its lane centre.
-- `skinName` picks Assets/Nafis/Traffic/<skinName>; nil (or not imported) = blocks.
function CarBuilder.BuildTrafficCar(cframe: CFrame, size: Vector3, color: Color3, skinName: string?): Model
	local skin = if skinName then CarBuilder.FindSkin({ "Traffic", skinName }) else nil
	local model, body, center = buildShell("TrafficCar", cframe, size, color, skin)

	local drive = Instance.new("LinearVelocity")
	drive.Name = "Drive"
	drive.Attachment0 = center
	drive.RelativeTo = Enum.ActuatorRelativeTo.World
	drive.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	-- Axes follow the spawn heading, so southbound (oncoming) cars drive and face south.
	drive.PrimaryTangentAxis = cframe.LookVector
	drive.SecondaryTangentAxis = cframe.RightVector
	drive.PlaneVelocity = Vector2.zero
	drive.MaxForce = 100000
	drive.Parent = body

	local align = Instance.new("AlignOrientation")
	align.Name = "Align"
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.Attachment0 = center
	align.CFrame = cframe.Rotation
	align.MaxTorque = 1000000
	align.Responsiveness = 30
	align.Parent = body

	return model
end

-- NYC yellow-cab roof sign: a small lit "TAXI" box welded on the roof, facing forward.
-- Call right after BuildTrafficCar (before anchoring/kinematic setup).
function CarBuilder.AddTaxiSign(model: Model)
	local body = model.PrimaryPart
	if not body then
		return
	end
	local box, size = model:GetBoundingBox()
	local sign = Instance.new("Part")
	sign.Name = "TaxiSign"
	sign.Size = Vector3.new(2.6, 0.9, 1)
	sign.Color = Color3.fromRGB(255, 244, 200)
	sign.Material = Enum.Material.Neon
	sign.CanCollide = false
	sign.CanQuery = false
	sign.CanTouch = false
	sign.Massless = true
	-- On the roof, a little behind the middle (above the cabin).
	local look = body.CFrame.LookVector
	sign.CFrame = CFrame.lookAt(box.Position, box.Position + look) * CFrame.new(0, size.Y / 2 + 0.4, size.Z * 0.08)
	weld(sign, body)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.LightInfluence = 0
		gui.Brightness = 2
		gui.PixelsPerStud = 60
		local text = Instance.new("TextLabel")
		text.Size = UDim2.fromScale(1, 1)
		text.BackgroundTransparency = 1
		text.Font = Enum.Font.GothamBlack
		text.Text = "TAXI"
		text.TextColor3 = Color3.fromRGB(30, 30, 30)
		text.TextScaled = true
		text.Parent = gui
		gui.Parent = sign
	end
	sign.Parent = model
	model:SetAttribute("Taxi", true)
end

return CarBuilder
