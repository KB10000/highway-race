-- Skid marks and tyre smoke for the local player's car. CarController sets the car's
-- "Skidding" attribute while the tyres slide (drift, sideways slip, spin-out, hard
-- braking); while it's set, each rear wheel lays a dark rubber strip on the road and
-- puffs smoke. Marks are local-only parts, pooled (oldest reused) and faded out.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Contract = require(ReplicatedStorage.Shared.Contract)

local player = Players.LocalPlayer

local MAX_MARKS = 500 -- strips kept before the oldest is reused
local STEP = 0.04 -- seconds between strips
local MIN_LENGTH = 0.6 -- studs of travel before a strip is laid
local FADE_AFTER = 18 -- seconds a mark stays fully dark
local FADE_TIME = 6 -- then fades out over this long
local MARK_COLOR = Color3.fromRGB(22, 22, 24)
local MARK_ALPHA = 0.3

local folder = Instance.new("Folder")
folder.Name = "LocalSkidMarks"
folder.Parent = workspace

type Mark = { part: Part, laidAt: number }
local marks: { Mark } = {}
local nextMark = 1

local function newMarkPart(): Part
	local p = Instance.new("Part")
	p.Name = "SkidMark"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.Color = MARK_COLOR
	p.Transparency = 1
	p.TopSurface = Enum.SurfaceType.Smooth
	p.Parent = folder
	return p
end

local function layStrip(from: Vector3, to: Vector3, normal: Vector3, width: number)
	local delta = to - from
	local length = delta.Magnitude
	if length < 0.05 then
		return
	end
	local mark = marks[nextMark]
	if not mark then
		mark = { part = newMarkPart(), laidAt = 0 }
		marks[nextMark] = mark
	end
	nextMark = nextMark % MAX_MARKS + 1
	local mid = (from + to) / 2 + normal * 0.04
	mark.part.Size = Vector3.new(width, 0.02, length + 0.15)
	mark.part.CFrame = CFrame.lookAt(mid, mid + delta, normal)
	mark.part.Transparency = MARK_ALPHA
	mark.laidAt = os.clock()
end

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude

type Wheel = { attachment: Attachment, smoke: ParticleEmitter, last: Vector3? }
local carState: { car: Model, wheels: { Wheel } }? = nil

local function myCar(): Model?
	for _, car in CollectionService:GetTagged(Contract.Tags.PlayerCar) do
		if
			car:IsA("Model")
			and car:GetAttribute(Contract.Attributes.OwnerUserId) == player.UserId
			and car.PrimaryPart
		then
			return car
		end
	end
	return nil
end

local function setUp(car: Model)
	local body = car.PrimaryPart :: BasePart
	local half = body.Size / 2
	local wheels = {}
	for _, side in { -1, 1 } do
		local attachment = Instance.new("Attachment")
		attachment.Name = "SkidWheel"
		-- Rear wheels: the car's back is +Z (front is the LookVector, -Z).
		attachment.Position = Vector3.new(side * half.X * 0.78, -half.Y, half.Z * 0.62)
		attachment.Parent = body
		local smoke = Instance.new("ParticleEmitter")
		smoke.Name = "TyreSmoke"
		smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
		smoke.Color = ColorSequence.new(Color3.fromRGB(215, 215, 215))
		smoke.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.55),
			NumberSequenceKeypoint.new(1, 1),
		})
		smoke.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1.2),
			NumberSequenceKeypoint.new(1, 6),
		})
		smoke.Lifetime = NumberRange.new(0.8, 1.6)
		smoke.Speed = NumberRange.new(1, 4)
		smoke.SpreadAngle = Vector2.new(40, 40)
		smoke.Acceleration = Vector3.new(0, 2.5, 0)
		smoke.Drag = 1.5
		smoke.LightInfluence = 1
		smoke.Rate = 0
		smoke.Parent = attachment
		table.insert(wheels, { attachment = attachment, smoke = smoke, last = nil })
	end
	carState = { car = car, wheels = wheels }
	params.FilterDescendantsInstances = { car, folder, player.Character :: Instance }
end

local elapsed = 0
RunService.Heartbeat:Connect(function(dt)
	elapsed += dt
	if elapsed < STEP then
		return
	end
	elapsed = 0

	local car = myCar()
	if not car then
		carState = nil
		return
	end
	if not carState or carState.car ~= car then
		setUp(car)
	end
	local state = carState :: { car: Model, wheels: { Wheel } }
	local skidding = car:GetAttribute("Skidding") == true and not car:GetAttribute(Contract.Attributes.Wrecked)
	local speed = (car.PrimaryPart :: BasePart).AssemblyLinearVelocity.Magnitude
	-- Thicker smoke the further the car is sideways (DriftAngle, degrees, from
	-- CarController); a standing burnout pours it out even with no speed.
	local angle = tonumber(car:GetAttribute("DriftAngle")) or 0
	local burnout = car:GetAttribute("Burnout") == true
	local rate = math.clamp(speed * 0.5, 10, 60) * (0.6 + math.clamp(angle / 35, 0, 1))
	if burnout then
		rate = math.max(rate, 70)
	end

	for _, wheel in state.wheels do
		wheel.smoke.Rate = if skidding then rate else 0
		wheel.smoke.Speed = if burnout then NumberRange.new(4, 9) else NumberRange.new(1, 4)
		if not skidding then
			wheel.last = nil
			continue
		end
		local position = wheel.attachment.WorldPosition
		local hit = workspace:Raycast(position + Vector3.new(0, 1.5, 0), Vector3.new(0, -4, 0), params)
		if not hit then
			wheel.last = nil
			continue
		end
		local point = hit.Position
		if wheel.last and (point - wheel.last).Magnitude >= MIN_LENGTH then
			if (point - wheel.last).Magnitude < 25 then -- not across a teleport
				layStrip(wheel.last, point, hit.Normal, 0.9)
			end
			wheel.last = point
		elseif not wheel.last then
			wheel.last = point
		end
	end

	-- Fade old marks.
	local now = os.clock()
	for _, mark in marks do
		local age = now - mark.laidAt
		if mark.part.Transparency < 1 and age > FADE_AFTER then
			local t = math.clamp((age - FADE_AFTER) / FADE_TIME, 0, 1)
			mark.part.Transparency = MARK_ALPHA + (1 - MARK_ALPHA) * t
		end
	end
end)
