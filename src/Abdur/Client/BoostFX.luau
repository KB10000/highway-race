--!strict
-- Nitro boost effects in your nitro variant (Config.BoostColors, Server/NitroShop).
--   On every boosting car (car attribute AbdurBoosting, set by the server so everyone sees
--   it; the variant is the car attribute AbdurBoostColor, also set by the server): the
--   variant's look (Client/NitroSpecials: exhausts, wheels, bodywork, streams off the tail),
--   a pool of light on the road and the pale air of Client/Jetstream.
--   Preview: the NITRO screen sets the LOCAL car attribute AbdurBoostPreview (this client
--   only) to show a variant on your own car while you look at it, boosting or not.
--   On your own screen while you boost: streaks of light rushing out from the centre in
--   your colour and a small camera hum (Nafis's controller does the FOV kick).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Config = require(AbdurShared:WaitForChild("Config"))
local Names = require(AbdurShared:WaitForChild("Names"))
local NitroSpecials = require(script.Parent:WaitForChild("NitroSpecials"))
local Jetstream = require(script.Parent:WaitForChild("Jetstream"))

local LINES = 34
local SHAKE = 0.06
local PREVIEW_ATTRIBUTE = "AbdurBoostPreview"

type CarFX = {
	car: Model,
	light: PointLight,
	on: boolean,
	variantId: string?,
	ctx: NitroSpecials.Context,
	special: NitroSpecials.Special?,
	stream: Jetstream.Jetstream,
	offAt: number, -- when the boost stopped (looks fade out for SETTLE seconds)
}

-- Looks (Client/NitroSpecials) are drawn only on cars this close to the camera.
local SPECIAL_RANGE = 235
local SETTLE = 1.6

local BoostFX = {}

local boostById: { [string]: any } = {}
for _, boost in Config.BoostColors do
	boostById[boost.Id] = boost
end

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

-- The variant shown on a car: this client's preview (own car only), else the equipped one.
local function variantOf(car: Model): any
	return boostById[car:GetAttribute(PREVIEW_ATTRIBUTE) :: any]
		or boostById[car:GetAttribute("AbdurBoostColor") :: any]
		or boostById.Stock
end

-- Core and edge colours at time t (some variants move them).
local function colorsFor(car: Model, t: number): (Color3, Color3)
	local boost = variantOf(car)
	local core, edge = rgb(boost.Core), rgb(boost.Edge)
	if boost.Id == "Rainbow" then
		local hue = t * 0.6 % 1
		return Color3.fromHSV(hue, 0.25, 1), Color3.fromHSV(hue, 0.95, 1)
	elseif boost.Color2 then
		return core, edge:Lerp(rgb(boost.Color2), 0.5 + 0.5 * math.sin(t * 2.4))
	end
	return core, edge
end

local function makeFX(car: Model): CarFX?
	local body = car.PrimaryPart
	if not body then
		return nil
	end
	local pivot, size = car:GetBoundingBox()
	local centre = body.CFrame:PointToObjectSpace(pivot.Position)
	local halfLength = math.max(size.X, size.Z) / 2
	local halfWidth = math.min(size.X, size.Z) / 2
	-- Rear centre at exhaust height (front = -Z in the car's space).
	local rear = Instance.new("Attachment")
	rear.Name = "AbdurBoostRear"
	rear.Position = Vector3.new(0, centre.Y - size.Y * 0.276, centre.Z + halfLength - 0.12)
	rear.Orientation = Vector3.new(0, 0, 0)
	rear.Parent = body
	local light = Instance.new("PointLight")
	light.Range = 14
	light.Brightness = 1
	light.Enabled = false
	local wash = Instance.new("Attachment")
	wash.Name = "NitroRoadLight"
	wash.Position = rear.Position + Vector3.new(0, 0.36, 2.7)
	wash.Parent = body
	light.Parent = wash
	local ctx = {
		car = car,
		body = body,
		rear = rear,
		halfLength = halfLength,
		halfWidth = halfWidth,
		height = size.Y,
	}
	return {
		car = car,
		ctx = ctx,
		stream = Jetstream.Build(ctx),
		special = nil,
		offAt = -math.huge,
		light = light,
		on = false,
		variantId = nil,
	}
end

local function setFX(fx: CarFX, on: boolean, t: number, dt: number)
	local variant = variantOf(fx.car)
	local core, edge = colorsFor(fx.car, t)
	if fx.variantId ~= variant.Id then
		fx.variantId = variant.Id
		if fx.special then
			fx.special.destroy()
			fx.special = nil
		end
	end
	-- The look, built the first time this car boosts near us with that variant.
	local camera = workspace.CurrentCamera
	local near = camera ~= nil and (fx.ctx.body.Position - camera.CFrame.Position).Magnitude < SPECIAL_RANGE
	if on and near and not fx.special then
		fx.special = NitroSpecials.Build(variant, fx.ctx)
	end
	if fx.special then
		fx.special.update(on and near, dt, t)
	end
	local mph = Contract.Units.StudsPerSecondToMph(fx.ctx.body.AssemblyLinearVelocity.Magnitude)
	fx.stream.update(on and near, mph, edge, dt)
	fx.light.Color = edge:Lerp(core, 0.15)
	fx.light.Brightness = 1 + 0.15 * math.sin(t * 8) -- 1.6 painted whole barriers one colour at night
	if fx.on ~= on then
		fx.on = on
		if not on then
			fx.offAt = t
		end
		fx.light.Enabled = on
	end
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
			local fx = effects[car]
			if fx and fx.special then
				fx.special.destroy() -- its parts live outside the car
			end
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
		local taper = Instance.new("UIGradient")
		taper.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.75, 0.18),
			NumberSequenceKeypoint.new(0.96, 0),
			NumberSequenceKeypoint.new(1, 1),
		})
		taper.Parent = frame
		frame.Parent = holder
		table.insert(streaks, {
			frame = frame,
			angle = random:NextNumber(0, math.pi * 2),
			progress = random:NextNumber(),
			speed = random:NextNumber(1.6, 2.6),
		})
	end
	-- Vignette: the screen edges glow in your nitro colour and darken towards the corners,
	-- so the middle of the screen feels like it rushes at you. Four edge bands, each a
	-- gradient fading towards the centre.
	local vignette: { { frame: Frame, gradient: UIGradient } } = {}
	for _, edge in
		{
			{ UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.32), 90 },
			{ UDim2.fromScale(0, 0.68), UDim2.fromScale(1, 0.32), -90 },
			{ UDim2.fromScale(0, 0), UDim2.fromScale(0.26, 1), 0 },
			{ UDim2.fromScale(0.74, 0), UDim2.fromScale(0.26, 1), 180 },
		}
	do
		local band = Instance.new("Frame")
		band.Position = edge[1]
		band.Size = edge[2]
		band.BorderSizePixel = 0
		band.BackgroundColor3 = Color3.new(1, 1, 1)
		band.BackgroundTransparency = 1
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = edge[3]
		gradient.Parent = band
		band.Parent = holder
		table.insert(vignette, { frame = band, gradient = gradient })
	end
	-- A quick flash in your colour the moment the boost kicks in.
	local flash = Instance.new("Frame")
	flash.Size = UDim2.fromScale(1, 1)
	flash.BorderSizePixel = 0
	flash.BackgroundTransparency = 1
	flash.Parent = gui
	local flashLeft = 0
	local wasOn = false
	gui.Parent = player:WaitForChild("PlayerGui")

	local strength = 0
	RunService.RenderStepped:Connect(function(dt)
		local t = os.clock()
		local own = Contract.GetPlayerCar(player)
		if own and own.PrimaryPart then
			NitroSpecials.Warm(own.PrimaryPart)
		end
		for _, car in CollectionService:GetTagged(Contract.Tags.PlayerCar) do
			if not car:IsA("Model") then
				continue
			end
			local boosting = car:GetAttribute("AbdurBoosting") == true or car:GetAttribute(PREVIEW_ATTRIBUTE) ~= nil
			local fx = effects[car]
			-- (Your own car's is made before the first boost: the jetstream has to warm up.)
			if (boosting or car == own) and not fx then
				fx = makeFX(car)
				if fx then
					effects[car] = fx
				end
			end
			-- Idle cars: nothing to recolour every frame (the jetstream and a showpiece get SETTLE s to fade out).
			if fx and (boosting or fx.on or t - fx.offAt < SETTLE) then
				setFX(fx, boosting, t, dt)
			end
		end

		local car = own
		local body = car and car.PrimaryPart
		local on = car ~= nil
			and (car:GetAttribute("NitroActive") == true or car:GetAttribute("AbdurBoosting") == true)
			and player:GetAttribute(Names.Attributes.ScreenLights) ~= false
		local mph = if body then Contract.Units.StudsPerSecondToMph(body.AssemblyLinearVelocity.Magnitude) else 0
		local target = if on then math.clamp(mph / 160, 0.35, 1) else 0
		strength += (target - strength) * math.clamp(dt * 6, 0, 1)
		if on and not wasOn and car then
			flashLeft = 0.22
			local _, flashEdge = colorsFor(car, t)
			flash.BackgroundColor3 = flashEdge:Lerp(Color3.new(1, 1, 1), 0.5)
		end
		wasOn = on
		flashLeft = math.max(flashLeft - dt, 0)
		flash.BackgroundTransparency = 1 - (flashLeft / 0.22) * 0.16
		holder.Visible = strength > 0.02
		if not holder.Visible or not car then
			return
		end
		local core, edge = colorsFor(car, t)
		for _, band in vignette do
			band.frame.BackgroundColor3 = edge:Lerp(Color3.new(0, 0, 0), 0.35)
			-- Solid-ish at the screen edge, clear by the inner side of the band.
			band.gradient.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1 - 0.44 * strength),
				NumberSequenceKeypoint.new(0.45, 1 - 0.125 * strength),
				NumberSequenceKeypoint.new(1, 1),
			})
		end
		local size = holder.AbsoluteSize

		for i, streak in streaks do
			streak.progress += dt * streak.speed * (0.6 + strength)
			if streak.progress > 1 then
				streak.progress -= 1
				streak.angle = random:NextNumber(0, math.pi * 2)
			end
			local radius = math.min(
				size.X / math.max(0.001, math.abs(math.cos(streak.angle))),
				size.Y / math.max(0.001, math.abs(math.sin(streak.angle)))
			) * 0.5
			local distance = radius * (0.59 + streak.progress * 0.62)
			local length = radius * (0.085 + streak.progress * 0.36 * strength)
			streak.frame.Position = UDim2.fromOffset(
				size.X / 2 + math.cos(streak.angle) * distance,
				size.Y / 2 + math.sin(streak.angle) * distance
			)
			streak.frame.Size = UDim2.fromOffset(length, if i % 4 == 1 then 3 else 1.6)
			streak.frame.Rotation = math.deg(streak.angle)
			streak.frame.BackgroundColor3 = if i % 3 == 0 then core else edge
			streak.frame.BackgroundTransparency = 1 - strength * 0.78 * math.sin(streak.progress * math.pi)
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
