--!strict
-- The two moments a player works for:
--   Moments.LevelUp()        gold flecks lift off the car and a small arrow of light climbs out of it
--   Moments.NewCar(preview)  light sweeps over the car you just bought and its paint twinkles
-- Local only. The car rig is made once per car and only told to emit, so a level-up costs one
-- drawing, a few dozen specks and one light. Low graphics: no light, half the specks.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Contract = require(ReplicatedStorage:WaitForChild("Shared").Contract)
local Quality = require(ReplicatedStorage:WaitForChild("Abdur").Quality)
local Flipbook = require(script.Parent.Flipbook)
local UiKit = require(script.Parent.UiKit)

local GOLD = Color3.fromRGB(255, 206, 92)
local WHITE = Color3.new(1, 1, 1)

local Moments = {}

type Rig = { body: BasePart, play: (Color3?) -> (), flecks: ParticleEmitter, light: PointLight }
local rig: Rig? = nil

local function myCar(): Model?
	for _, car in CollectionService:GetTagged(Contract.Tags.PlayerCar) do
		if
			car:IsA("Model")
			and car:IsDescendantOf(workspace)
			and car.PrimaryPart
			and car:GetAttribute(Contract.Attributes.OwnerUserId) == Players.LocalPlayer.UserId
		then
			return car
		end
	end
	return nil
end

local function rigFor(car: Model): Rig
	local body = car.PrimaryPart :: BasePart
	local old = rig
	if old and old.body == body and old.flecks.Parent then
		return old
	end
	local shell = car:FindFirstChild("Hitbox")
	local size = if shell and shell:IsA("BasePart") then shell.Size else body.Size
	-- Kept low and soft: it plays while driving, so it must not hide the road or the popup.
	local width = size.X * 1.15
	local foot = Instance.new("Attachment")
	foot.Name = "LevelUpArrow"
	foot.Position = Vector3.new(0, size.Y / 2 + 0.3, 0) + Flipbook.Rise("Upgrade", width)
	foot.Parent = body

	local mist = Instance.new("Attachment")
	mist.Name = "LevelUpGlow"
	mist.Parent = body
	local flecks = Instance.new("ParticleEmitter")
	flecks.Name = "LevelUpFlecks"
	flecks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	flecks.Color = ColorSequence.new(WHITE, GOLD)
	flecks.LightEmission = 1
	flecks.LightInfluence = 0
	flecks.Brightness = 2.5
	flecks.Rate = 0
	flecks.LockedToPart = true -- travels with a car at full speed
	flecks.Shape = Enum.ParticleEmitterShape.Box
	flecks.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	flecks.EmissionDirection = Enum.NormalId.Top
	flecks.Lifetime = NumberRange.new(0.7, 1.3)
	flecks.Speed = NumberRange.new(4, 10)
	flecks.SpreadAngle = Vector2.new(35, 35)
	flecks.Drag = 1
	flecks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.2, 0.5),
		NumberSequenceKeypoint.new(1, 0),
	})
	flecks.Parent = body -- the whole body sheds them, not one point
	local light = Instance.new("PointLight")
	light.Color = GOLD
	light.Range = 22
	light.Brightness = 0
	light.Parent = mist
	local made: Rig = {
		body = body,
		play = Flipbook.Rig("Upgrade", foot, { size = width, bright = 0.7 }),
		flecks = flecks,
		light = light,
	}
	rig = made
	return made
end

function Moments.LevelUp()
	local car = myCar()
	if not car or car:GetAttribute(Contract.Attributes.Wrecked) then
		return
	end
	local low = Quality.Get().low
	local r = rigFor(car)
	r.play()
	r.flecks:Emit(if low then 18 else 40)
	if not low then
		r.light.Brightness = 3
		TweenService:Create(r.light, TweenInfo.new(1.1, Enum.EasingStyle.Quad), { Brightness = 0 }):Play()
	end
end

-- A four-pointed glint: two thin bars that fade out towards their tips.
local function glint(parent: GuiObject, at: UDim2, size: number, delay: number)
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = at
	holder.Size = UDim2.fromOffset(size, size)
	holder.Rotation = -20
	holder.ZIndex = 3
	holder.Parent = parent
	for _, upright in { true, false } do
		local bar = Instance.new("Frame")
		bar.AnchorPoint = Vector2.new(0.5, 0.5)
		bar.Position = UDim2.fromScale(0.5, 0.5)
		bar.Size = if upright then UDim2.new(0, 3, 1, 0) else UDim2.new(1, 0, 0, 3)
		bar.BackgroundColor3 = WHITE
		bar.BorderSizePixel = 0
		bar.ZIndex = 3
		bar.Parent = holder
		local fade = Instance.new("UIGradient")
		fade.Rotation = if upright then 90 else 0
		fade.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0),
			NumberSequenceKeypoint.new(1, 1),
		})
		fade.Parent = bar
	end
	local scale = Instance.new("UIScale")
	scale.Scale = 0
	scale.Parent = holder
	task.delay(delay, function()
		local grow = TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		TweenService:Create(scale, grow, { Scale = 1 }):Play()
		TweenService:Create(holder, TweenInfo.new(0.6, Enum.EasingStyle.Quad), { Rotation = 25 }):Play()
		task.wait(0.24)
		TweenService:Create(scale, TweenInfo.new(0.32, Enum.EasingStyle.Quad), { Scale = 0 }):Play()
	end)
end

-- Where a point in the preview's little world shows up on the frame (0-1 each way).
local function onFrame(preview: ViewportFrame, camera: Camera, point: Vector3): UDim2
	local seen = camera.CFrame:PointToObjectSpace(point)
	local reach = math.max(-seen.Z, 0.1) * math.tan(math.rad(camera.FieldOfView / 2)) * 2
	local aspect = preview.AbsoluteSize.X / math.max(preview.AbsoluteSize.Y, 1)
	return UDim2.fromScale(0.5 + seen.X / (reach * aspect), 0.5 - seen.Y / reach)
end

function Moments.NewCar(preview: ViewportFrame)
	local layer = Instance.new("Frame")
	layer.Name = "NewCarMoment"
	layer.BackgroundTransparency = 1
	layer.Size = UDim2.fromScale(1, 1)
	layer.ClipsDescendants = true
	layer.ZIndex = 2
	layer.Parent = preview

	-- A slanted band of light crosses the showroom...
	local band = Instance.new("Frame")
	band.AnchorPoint = Vector2.new(0.5, 0.5)
	band.Position = UDim2.fromScale(-0.3, 0.5)
	band.Size = UDim2.fromScale(0.28, 2.2)
	band.Rotation = 18
	band.BackgroundColor3 = WHITE
	band.BorderSizePixel = 0
	band.Parent = layer
	local soft = Instance.new("UIGradient")
	soft.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	soft.Parent = band
	local sweep = TweenInfo.new(0.75, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 0, false, 0.1)
	TweenService:Create(band, sweep, { Position = UDim2.fromScale(1.3, 0.5) }):Play()

	-- ...and the paint answers with glints: roof, bonnet, both shoulders.
	local car = preview:FindFirstChildOfClass("Model")
	local camera = preview.CurrentCamera
	if car and camera then
		local frame, size = car:GetBoundingBox()
		for i, spot in
			{ { -0.42, 0.12, 0.2, 34 }, { 0, 0.42, 0.05, 48 }, { 0.38, 0.1, -0.05, 30 }, { -0.1, 0.1, -0.36, 42 } }
		do
			local at = frame * (size * Vector3.new(spot[1], spot[2], spot[3]))
			glint(layer, onFrame(preview, camera, at), spot[4], 0.2 + i * 0.12)
		end
	end
	UiKit.PlaySound("Win")
	task.delay(1.6, layer.Destroy, layer)
end

Flipbook.Preload({ "Upgrade" })

-- Rig the car as soon as it is there: a sheet told to play in the frame it is made shows nothing.
task.spawn(function()
	while true do
		local car = myCar()
		if car then
			rigFor(car)
		end
		task.wait(3)
	end
end)

return Moments
