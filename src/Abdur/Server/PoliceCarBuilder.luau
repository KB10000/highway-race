--!strict
-- Builds police car models, following Nafis's car setup and the shared collision groups.
--
-- With the Blender model imported (ReplicatedStorage/Assets/Abdur/Vehicles/<skin>):
--   PrimaryPart "Chassis": invisible box in CarChassis, only touches the road.
--   Every mesh part: CarSkin, CanCollide/CanTouch on, massless, welded to the chassis.
--   These hit players, traffic and barriers, so crashes happen at the visible surface.
-- Without it (not imported yet): one CarSolid box plus non-colliding placeholder visuals.
--
-- Every police model is tagged PoliceCar, has Owner = "Abdur" and a "Width" attribute,
-- and keeps parts named LightLeft / LightRight for the client light flash.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CollisionGroups = require(ReplicatedStorage.Shared.CollisionGroups)
local Highway = require(ReplicatedStorage.Shared.Highway)
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Config = require(AbdurShared.Config)
local Names = require(AbdurShared.Names)
local NpcRigs = require(script.Parent.NpcRigs)

local PoliceConfig = Config.Police

local PoliceCarBuilder = {}

PoliceCarBuilder.Size = Vector3.new(PoliceConfig.CarWidth, PoliceConfig.CarHeight, PoliceConfig.CarLength)

-- Same zero-friction box as Nafis's cars, so police slide on the road the same way.
local CHASSIS_PHYSICS = PhysicalProperties.new(0.7, 0, 0, 100, 100)
local LIGHT_RED = Color3.fromRGB(255, 30, 30)
local LIGHT_BLUE = Color3.fromRGB(30, 80, 255)
local LIGHT_PARTS = { LightLeft = true, LightRight = true, Headlights = true, Taillights = true }

export type Options = {
	skin: string, -- e.g. "PoliceCruiser"; falls back to FallbackSkin, then to blocks
	fallbackSkin: string?,
	color: Color3, -- placeholder body colour (and skin Body tint when set)
	tintSkin: boolean?, -- recolour the skin's Body part with `color`
	driven: boolean, -- add Drive (LinearVelocity) + Align, for chasing cruisers
	anchored: boolean, -- roadblocks
	outfit: string?, -- driver's uniform (Config.NpcOutfits id, e.g. the agency)
}

export type PoliceCar = {
	model: Model,
	chassis: BasePart,
	drive: LinearVelocity?,
	skinned: boolean,
}

-- The imported Blender model, or nil if it hasn't been imported yet.
function PoliceCarBuilder.FindSkin(name: string): Model?
	local node: Instance? = ReplicatedStorage:FindFirstChild("Assets")
	for _, step in { "Abdur", "Vehicles", name } do
		node = node and node:FindFirstChild(step)
	end
	if node and node:IsA("Model") then
		return node
	end
	return nil
end

local function weld(part: BasePart, chassis: BasePart)
	part.Anchored = false
	part.Massless = true
	local constraint = Instance.new("WeldConstraint")
	constraint.Part0 = chassis
	constraint.Part1 = part
	constraint.Parent = part
end

local function visualPart(
	model: Model,
	chassis: BasePart,
	name: string,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material
)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = chassis.CFrame * offset
	part.Color = color
	part.Material = material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	weld(part, chassis)
	part.Parent = model
end

-- Clones the skin so its bottom centre sits on the road point `cframe`, and welds every
-- mesh part on as a massless CarSkin part. Returns the skin's width.
local function attachSkin(model: Model, chassis: BasePart, cframe: CFrame, template: Model, options: Options): number
	local skin = template:Clone()
	local boxCFrame, boxSize = skin:GetBoundingBox()
	local bottomCentre = boxCFrame * CFrame.new(0, -boxSize.Y / 2, 0)
	skin:PivotTo(cframe * bottomCentre:Inverse() * skin:GetPivot())

	-- One invisible box does the colliding, the Blender parts are visual only. It is as wide as the
	-- Body shell and as long as the whole model, like CarBuilder's (Abdur 2026-12-24: cars sank
	-- into each other before their slimmer boxes met).
	local shell = skin:FindFirstChild("Body")
	local hitCFrame, hitSize = boxCFrame, boxSize
	if shell and shell:IsA("BasePart") then
		local middle = shell.CFrame:PointToObjectSpace(skin:GetBoundingBox().Position).Z
		hitCFrame = shell.CFrame * CFrame.new(0, 0, middle)
		hitSize = Vector3.new(shell.Size.X, shell.Size.Y, math.max(shell.Size.Z, boxSize.Z))
	end
	local hitbox = Instance.new("Part")
	hitbox.Name = "Hitbox"
	hitbox.Size = Vector3.new(hitSize.X * 0.97, hitSize.Y * 0.85, hitSize.Z * 0.98)
	hitbox.CFrame = hitCFrame
	hitbox.Transparency = 1
	hitbox.CanCollide = true
	hitbox.CanTouch = true
	hitbox.CanQuery = true
	hitbox.CollisionGroup = CollisionGroups.Skin
	weld(hitbox, chassis)
	hitbox.Parent = model

	for _, part in skin:GetDescendants() do
		if not part:IsA("BasePart") then
			continue
		end
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = true
		part.CollisionGroup = CollisionGroups.Skin
		if part.Name == "Body" and options.tintSkin then
			part.Color = options.color
		elseif part.Name == "Glass" then
			part.Material = Enum.Material.Glass
			part.Transparency = 0.2
		elseif LIGHT_PARTS[part.Name] then
			part.Material = Enum.Material.Neon
		end
		weld(part, chassis)
		part.Parent = model
	end
	skin:Destroy()
	return hitbox.Size.X
end

local function buildPlaceholder(model: Model, chassis: BasePart, size: Vector3)
	local cabin = Vector3.new(size.X - 1.2, 1.9, size.Z * 0.45)
	visualPart(
		model,
		chassis,
		"Glass",
		cabin,
		CFrame.new(0, size.Y / 2 + cabin.Y / 2, size.Z * 0.08),
		Color3.fromRGB(25, 35, 45),
		Enum.Material.Glass
	)
	local roofY = size.Y / 2 + cabin.Y + 0.25
	local lightSize = Vector3.new(size.X * 0.35, 0.5, 1)
	visualPart(
		model,
		chassis,
		"LightLeft",
		lightSize,
		CFrame.new(-size.X * 0.2, roofY, size.Z * 0.08),
		LIGHT_RED,
		Enum.Material.Neon
	)
	visualPart(
		model,
		chassis,
		"LightRight",
		lightSize,
		CFrame.new(size.X * 0.2, roofY, size.Z * 0.08),
		LIGHT_BLUE,
		Enum.Material.Neon
	)
	for _, side in { -1, 1 } do
		visualPart(
			model,
			chassis,
			"Doors",
			Vector3.new(0.1, size.Y * 0.5, size.Z * 0.4),
			CFrame.new(side * size.X / 2, 0, 0),
			Color3.fromRGB(240, 240, 240),
			Enum.Material.SmoothPlastic
		)
		for _, axle in { -1, 1 } do
			visualPart(
				model,
				chassis,
				"Wheels",
				Vector3.new(1.1, 2.4, 2.4),
				CFrame.new(side * size.X / 2, -size.Y / 2 + 1.0, axle * size.Z * 0.32),
				Color3.fromRGB(20, 20, 22),
				Enum.Material.SmoothPlastic
			)
		end
	end
end

-- Interiors and officer drivers (Blender: art/blender/Abdur/PoliceInterior.py and
-- PoliceOfficer.py). One shared interior is fitted into each skin's cabin, using the
-- car's own Glass part as the cabin box, so it works for the cruiser, SUV and
-- interceptor alike. The officer is scaled so the cap clears the roof (like Nafis's
-- fitDriver). All of it is visual only: massless, welded, no collision/touch/query.
local INTERIOR_SIZE = Vector3.new(5.6, 2.3, 4.6) -- width, height, depth of the Blender model
local OFFICER_HEIGHT = 3.07 -- seated, cap included
local DRIVER_OFFSET = Vector3.new(-1.35, 0.1, -0.15) -- driver seat from the interior's box centre
local CABIN_DROP = 1.3 -- the floor sits this far below the bottom of the windows
local ROOF_CLEARANCE = 0.15
local GLOWING_PARTS = { Screen = true, Buttons = true }

-- Axis-aligned bounds of `part` in the space of `space`: (min corner, max corner).
local function boundsIn(space: CFrame, part: BasePart): (Vector3, Vector3)
	local relative = space:ToObjectSpace(part.CFrame)
	local half = part.Size / 2
	local x, y, z = relative.XVector, relative.YVector, relative.ZVector
	local extent = Vector3.new(
		math.abs(x.X) * half.X + math.abs(y.X) * half.Y + math.abs(z.X) * half.Z,
		math.abs(x.Y) * half.X + math.abs(y.Y) * half.Y + math.abs(z.Y) * half.Z,
		math.abs(x.Z) * half.X + math.abs(y.Z) * half.Y + math.abs(z.Z) * half.Z
	)
	return relative.Position - extent, relative.Position + extent
end

-- Clones `template`, scales it, puts its bottom centre at `target` and welds every part
-- on as a visual-only part of `model`.
local function attachVisual(
	model: Model,
	chassis: BasePart,
	template: Model,
	scale: number,
	target: CFrame,
	driver: boolean?
)
	local clone = template:Clone()
	if math.abs(scale - 1) > 0.001 then
		clone:ScaleTo(clone:GetScale() * scale)
	end
	local boxCFrame, boxSize = clone:GetBoundingBox()
	local bottomCentre = boxCFrame * CFrame.new(0, -boxSize.Y / 2, 0)
	clone:PivotTo(target * bottomCentre:Inverse() * clone:GetPivot())
	for _, part in clone:GetDescendants() do
		if not part:IsA("BasePart") then
			continue
		end
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		if GLOWING_PARTS[part.Name] then
			part.Material = Enum.Material.Neon
		end
		weld(part, chassis)
		if driver then
			part:SetAttribute("Driver", true) -- PoliceNpcs.BurnCar takes these out
		end
		part.Parent = model
	end
	clone:Destroy()
end

-- Fits the interior (and, for driven cars, an officer) into the cabin of a skinned car.
-- `road` is the car's road point (facing its front). Does nothing until the models are
-- imported (Assets/Abdur/Vehicles/PoliceInterior and PoliceOfficer).
local function fitInterior(
	model: Model,
	chassis: BasePart,
	road: CFrame,
	withOfficer: boolean,
	outfit: string?,
	template: Model
)
	-- The 2026-12-20 skins model their own cabin (attribute OwnCabin): only seat the driver,
	-- feet at DriverSeat (studs from the skin's bottom centre). No DriverSeat = closed cab.
	if template:GetAttribute("OwnCabin") then
		local seat = template:GetAttribute("DriverSeat")
		if typeof(seat) ~= "Vector3" then
			return
		end
		local window = model:FindFirstChild("Glass")
		if window and window:IsA("BasePart") then
			window.Transparency = 0.45
		end
		local driver = if withOfficer then NpcRigs.Driver(outfit or "County") else nil
		if driver then
			attachVisual(model, chassis, driver, 1, road * CFrame.new(seat), true)
			driver:Destroy()
		end
		return
	end
	local interior = PoliceCarBuilder.FindSkin("PoliceInterior")
	local glass = model:FindFirstChild("Glass")
	if not interior or not glass or not glass:IsA("BasePart") then
		return
	end
	local low, high = boundsIn(road, glass)
	local floorY = math.max(low.Y - CABIN_DROP, 0.5)
	local headroom = high.Y - ROOF_CLEARANCE - floorY
	local scale = math.min(1, (high.X - low.X - 0.3) / INTERIOR_SIZE.X, headroom / INTERIOR_SIZE.Y)
	if scale <= 0.3 then
		return -- no room (odd skin); skip rather than poke through
	end
	local centreX = (low.X + high.X) / 2
	local centreZ = low.Z + INTERIOR_SIZE.Z * scale / 2 -- dash at the windscreen (front = -Z)
	attachVisual(model, chassis, interior, scale, road * CFrame.new(centreX, floorY, centreZ))
	glass.Transparency = 0.45 -- let the interior show

	-- The driver: a normal Roblox character in the agency's uniform (Server/NpcRigs).
	local officer = if withOfficer then NpcRigs.Driver(outfit or "County") else nil
	if officer then
		local _, officerSize = officer:GetBoundingBox()
		local officerScale = math.min(1, headroom / math.max(officerSize.Y, OFFICER_HEIGHT))
		local seat = DRIVER_OFFSET * scale
		attachVisual(
			model,
			chassis,
			officer,
			officerScale,
			road * CFrame.new(centreX + seat.X, floorY + seat.Y, centreZ + seat.Z),
			true
		)
		officer:Destroy()
	end
end

-- Agency livery: painted lettering on both door panels ("POLICE", the agency name and a
-- unit number), as SurfaceGuis on the skin's "Doors" part (its Left and Right faces are
-- the outer door skins). Half-lit like paint (LightInfluence 0.5): darker at night, but
-- still readable on a sunlit white door.
local LIVERY_INK = Color3.fromRGB(14, 24, 52)

function PoliceCarBuilder.ApplyLivery(model: Model, agencyName: string, unit: number)
	local doors = model:FindFirstChild("Doors")
	if not doors or not doors:IsA("BasePart") then
		return -- unmarked (interceptor) or not imported yet
	end
	if model:FindFirstChild("Livery") then
		return -- the skin has its own POLICE / SWAT lettering on the doors
	end
	for _, face in { Enum.NormalId.Left, Enum.NormalId.Right } do
		local gui = Instance.new("SurfaceGui")
		gui.Name = "Livery" .. face.Name
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 40
		gui.LightInfluence = 0.5 -- half-lit: reads in direct sun on the white panel (play-test)
		gui.CanvasSize = Vector2.zero
		gui.Parent = doors

		local function line(text: string, y: number, height: number, font: Enum.Font)
			local label = Instance.new("TextLabel")
			label.BackgroundTransparency = 1
			label.Position = UDim2.fromScale(0.06, y)
			label.Size = UDim2.fromScale(0.88, height)
			label.Font = font
			label.Text = text
			label.TextColor3 = LIVERY_INK
			label.TextScaled = true
			label.Parent = gui
		end
		line("POLICE", 0.08, 0.4, Enum.Font.GothamBlack)
		line(string.upper(agencyName), 0.5, 0.26, Enum.Font.GothamBlack)
		line(`UNIT {unit}`, 0.78, 0.16, Enum.Font.GothamBold)
	end
end

local function addDrive(chassis: BasePart, center: Attachment): LinearVelocity
	local drive = Instance.new("LinearVelocity")
	drive.Name = "Drive"
	drive.Attachment0 = center
	drive.RelativeTo = Enum.ActuatorRelativeTo.World
	drive.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	drive.PrimaryTangentAxis = Highway.Direction
	drive.SecondaryTangentAxis = Highway.GetRight()
	drive.PlaneVelocity = Vector2.zero
	drive.MaxForce = 100000
	drive.Parent = chassis

	local align = Instance.new("AlignOrientation")
	align.Name = "Align"
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.Attachment0 = center
	align.CFrame = CFrame.lookAt(Vector3.zero, Highway.Direction)
	align.MaxTorque = 1000000
	align.Responsiveness = 30
	align.Parent = chassis

	return drive
end

-- `cframe` is a point on the road surface, facing the way the car should point.
-- The model is returned unparented.
function PoliceCarBuilder.Build(cframe: CFrame, options: Options): PoliceCar
	CollisionGroups.Setup()
	local size = PoliceCarBuilder.Size

	local model = Instance.new("Model")
	model.Name = "PoliceCar"
	model:SetAttribute("Owner", Names.Owner)
	model:SetAttribute("DriverOutfit", options.outfit)

	local chassis = Instance.new("Part")
	chassis.Name = "Chassis"
	chassis.Size = size
	chassis.CFrame = cframe * CFrame.new(0, size.Y / 2 + 0.05, 0)
	chassis.Color = options.color
	chassis.Material = Enum.Material.SmoothPlastic
	chassis.TopSurface = Enum.SurfaceType.Smooth
	chassis.BottomSurface = Enum.SurfaceType.Smooth
	chassis.CustomPhysicalProperties = CHASSIS_PHYSICS
	chassis.Anchored = options.anchored
	chassis.Parent = model
	model.PrimaryPart = chassis

	local template = PoliceCarBuilder.FindSkin(options.skin)
	if not template and options.fallbackSkin then
		template = PoliceCarBuilder.FindSkin(options.fallbackSkin)
	end
	if template then
		chassis.Transparency = 1
		chassis.CanTouch = false
		chassis.CollisionGroup = CollisionGroups.Chassis
		model:SetAttribute("Width", attachSkin(model, chassis, cframe, template, options))
		-- Cabin interior for every skinned car; an officer at the wheel of chasing cars
		-- (parked roadblock cars stand empty).
		if PoliceConfig.Interiors then
			fitInterior(model, chassis, cframe, options.driven, options.outfit, template)
		end
	else
		chassis.CollisionGroup = CollisionGroups.Solid
		model:SetAttribute("Width", size.X)
		buildPlaceholder(model, chassis, size)
	end

	-- Glow from the light bar (the client flashes the colours with the bars).
	for _, name in { "LightLeft", "LightRight" } do
		local bar = model:FindFirstChild(name)
		if bar and bar:IsA("BasePart") then
			local glow = Instance.new("PointLight")
			glow.Name = "Glow"
			glow.Color = if name == "LightLeft" then LIGHT_RED else LIGHT_BLUE
			glow.Brightness = 0.9 -- Nafis: the old 3 / 14 painted the whole cruiser neon pink
			glow.Range = 8
			glow.Shadows = false
			glow.Parent = bar
		end
	end

	local drive: LinearVelocity? = nil
	if options.driven then
		local center = Instance.new("Attachment")
		center.Name = "Center"
		center.Parent = chassis
		drive = addDrive(chassis, center)
	end

	CollectionService:AddTag(model, Names.Tags.PoliceCar)
	return { model = model, chassis = chassis, drive = drive, skinned = template ~= nil }
end

return PoliceCarBuilder
