--!strict
-- Nitro boost effects in your boost colour (Config.BoostColors, bought in the BOX screen).
--   On every boosting car (car attribute AbdurBoosting, set by the server so everyone sees
--   it): a two-tone flame cone out of the back, light trails off the rear corners and a
--   coloured glow. Rainbow cycles colours; Void burns black with a red edge.
--   On your own screen while you boost: streaks of light rushing out from the centre in
--   your colour and a small camera hum (Nafis's controller does the FOV kick).
-- The screen part respects the "Screen flashes + police lights" setting.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Config = require(AbdurShared:WaitForChild("Config"))
local Names = require(AbdurShared:WaitForChild("Names"))

local LINES = 26
local SHAKE = 0.06

type CarFX = {
	car: Model,
	flameCore: ParticleEmitter,
	flameEdge: ParticleEmitter,
	trails: { Trail },
	light: PointLight,
	on: boolean,
	style: string?,
}

local BoostFX = {}

local boostById: { [string]: any } = {}
for _, boost in Config.BoostColors do
	boostById[boost.Id] = boost
end

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

local function colorsFor(car: Model, t: number): (Color3, Color3, string?)
	local boost = boostById[car:GetAttribute("AbdurBoostColor") :: any] or boostById.Stock
	if boost.Style == "Rainbow" then
		local hue = t * 0.6 % 1
		return Color3.fromHSV(hue, 0.25, 1), Color3.fromHSV(hue, 0.95, 1), boost.Style
	end
	return rgb(boost.Core), rgb(boost.Edge), boost.Style
end

local function makeFX(car: Model): CarFX?
	local body = car.PrimaryPart
	if not body then
		return nil
	end
	local _, size = car:GetBoundingBox()
	local halfLength = math.max(size.X, size.Z) / 2
	local halfWidth = math.min(size.X, size.Z) / 2
	-- Rear centre (front = -Z in the car's space) and both rear corners.
	local rear = Instance.new("Attachment")
	rear.Name = "AbdurBoostRear"
	rear.Position = Vector3.new(0, -size.Y * 0.15, halfLength)
	rear.Orientation = Vector3.new(0, 0, 0)
	rear.Parent = body
	local function emitter(sizeStart: number, speed: number, life: number, light: number): ParticleEmitter
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/fire_main.dds"
		e.EmissionDirection = Enum.NormalId.Back
		e.LightEmission = light
		e.LightInfluence = 0
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, sizeStart), NumberSequenceKeypoint.new(1, 0) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = NumberRange.new(life * 0.7, life)
		e.Speed = NumberRange.new(speed * 0.8, speed)
		e.SpreadAngle = Vector2.new(8, 8)
		e.Rate = 90
		e.LockedToPart = true
		e.Enabled = false
		e.Parent = rear
		return e
	end
	local trails = {}
	for _, side in { -1, 1 } do
		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(side * halfWidth * 0.8, 0.1, halfLength - 0.3)
		a0.Parent = body
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(side * halfWidth * 0.8, -0.5, halfLength - 0.3)
		a1.Parent = body
		local trail = Instance.new("Trail")
		trail.Attachment0 = a0
		trail.Attachment1 = a1
		trail.Lifetime = 0.45
		trail.LightEmission = 1
		trail.FaceCamera = true
		trail.Transparency = NumberSequence.new(0.2, 1)
		trail.Enabled = false
		trail.Parent = body
		table.insert(trails, trail)
	end
	local light = Instance.new("PointLight")
	light.Range = 16
	light.Brightness = 3
	light.Enabled = false
	light.Parent = rear
	return {
		car = car,
		flameCore = emitter(1.1, 18, 0.18, 1),
		flameEdge = emitter(2.2, 14, 0.28, 0.8),
		trails = trails,
		light = light,
		on = false,
		style = nil,
	}
end

local function setFX(fx: CarFX, on: boolean, t: number)
	local core, edge, style = colorsFor(fx.car, t)
	if style == "Void" then
		fx.flameCore.LightEmission = 0 -- black core reads dark
	end
	fx.flameCore.Color = ColorSequence.new(core)
	fx.flameEdge.Color = ColorSequence.new(edge)
	for _, trail in fx.trails do
		trail.Color = ColorSequence.new(edge, core)
		trail.Enabled = on
	end
	fx.light.Color = edge
	if fx.on ~= on then
		fx.on = on
		fx.flameCore.Enabled = on
		fx.flameEdge.Enabled = on
		fx.light.Enabled = on
	end
	fx.style = style
end

function BoostFX.Start()
	local player = Players.LocalPlayer

	-- World effects on every car.
	local effects: { [Model]: CarFX } = {}
	local function watch(car: Instance)
		if not car:IsA("Model") then
			return
		end
		car.Destroying:Once(function()
			effects[car] = nil
		end)
	end
	for _, car in CollectionService:GetTagged(Contract.Tags.PlayerCar) do
		watch(car)
	end
	CollectionService:GetInstanceAddedSignal(Contract.Tags.PlayerCar):Connect(watch)

	-- Screen streaks for your own boost.
	local gui = Instance.new("ScreenGui")
	gui.Name = "AbdurBoostFX"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 2 -- under the HUD
	gui:SetAttribute("Owner", Names.Owner)
	local holder = Instance.new("Frame")
	holder.Size = UDim2.fromScale(1, 1)
	holder.BackgroundTransparency = 1
	holder.Parent = gui

	type Streak = { frame: Frame, angle: number, progress: number, speed: number }
	local streaks: { Streak } = {}
	local random = Random.new()
	for _ = 1, LINES do
		local frame = Instance.new("Frame")
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.BorderSizePixel = 0
		frame.BackgroundTransparency = 1
		frame.Parent = holder
		table.insert(streaks, {
			frame = frame,
			angle = random:NextNumber(0, math.pi * 2),
			progress = random:NextNumber(),
			speed = random:NextNumber(1.6, 2.6),
		})
	end
	gui.Parent = player:WaitForChild("PlayerGui")

	local strength = 0
	RunService.RenderStepped:Connect(function(dt)
		local t = os.clock()
		for _, car in CollectionService:GetTagged(Contract.Tags.PlayerCar) do
			if not car:IsA("Model") then
				continue
			end
			local boosting = car:GetAttribute("AbdurBoosting") == true
			local fx = effects[car]
			if boosting and not fx then
				fx = makeFX(car)
				if fx then
					effects[car] = fx
				end
			end
			if fx and (boosting or fx.on) then -- idle cars: nothing to recolour every frame
				setFX(fx, boosting, t)
			end
		end

		local car = Contract.GetPlayerCar(player)
		local body = car and car.PrimaryPart
		local on = car ~= nil
			and (car:GetAttribute("NitroActive") == true or car:GetAttribute("AbdurBoosting") == true)
			and player:GetAttribute(Names.Attributes.ScreenLights) ~= false
		local mph = if body then Contract.Units.StudsPerSecondToMph(body.AssemblyLinearVelocity.Magnitude) else 0
		local target = if on then math.clamp(mph / 160, 0.35, 1) else 0
		strength += (target - strength) * math.clamp(dt * 6, 0, 1)
		holder.Visible = strength > 0.02
		if not holder.Visible or not car then
			return
		end
		local core, edge = colorsFor(car, t)
		local size = holder.AbsoluteSize
		local radius = math.max(size.X, size.Y) * 0.75
		for i, streak in streaks do
			streak.progress += dt * streak.speed * (0.6 + strength)
			if streak.progress > 1 then
				streak.progress -= 1
				streak.angle = random:NextNumber(0, math.pi * 2)
			end
			local distance = radius * (0.25 + streak.progress * 0.75)
			local length = 30 + streak.progress * 140 * strength
			streak.frame.Position = UDim2.fromOffset(
				size.X / 2 + math.cos(streak.angle) * distance,
				size.Y / 2 + math.sin(streak.angle) * distance
			)
			streak.frame.Size = UDim2.fromOffset(length, 2)
			streak.frame.Rotation = math.deg(streak.angle)
			streak.frame.BackgroundColor3 = if i % 3 == 0 then core else edge
			streak.frame.BackgroundTransparency = 1 - strength * 0.55 * math.sin(streak.progress * math.pi)
		end
		local camera = workspace.CurrentCamera
		if camera then
			camera.CFrame = camera.CFrame
				* CFrame.Angles(
					math.sin(t * 37) * SHAKE * strength * 0.02,
					math.sin(t * 29) * SHAKE * strength * 0.02,
					0
				)
		end
	end)
end

return BoostFX
