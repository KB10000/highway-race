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

	-- Nafis 2026-11-10 (override, logged in docs/conflicts.md): tight hitbox like Nafis's
	-- cars. One invisible box slightly inside the Body shell does the colliding; the
	-- Blender parts are visual only.
	local shell = skin:FindFirstChild("Body")
	local hitCFrame, hitSize = boxCFrame, boxSize
	if shell and shell:IsA("BasePart") then
		hitCFrame, hitSize = shell.CFrame, shell.Size
	end
	local hitbox = Instance.new("Part")
	hitbox.Name = "Hitbox"
	hitbox.Size = Vector3.new(hitSize.X * 0.88, hitSize.Y * 0.85, hitSize.Z * 0.95)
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
			glow.Brightness = 3
			glow.Range = 14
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
