--!strict
-- Animated rare paints, on every car that wears one (car attribute AbdurPaint, set by
-- Server/PaintShop): seen by everybody, run on each client.
--   Chameleon  the colour flows between two shades as the car moves and turns
--   Rainbow    full colour cycle (Prismatic, Calamity)
--   Galaxy     slow sparkles drifting off the body
--   Glow       a soft light in the paint colour around the car
--   Void       black body with a pulsing red edge and a dark aura (Calamity)

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local Config = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("Config"))

local PAINTED_PARTS = { Body = true, Roof = true, Mirrors = true }
local TICK = 1 / 30

type Look = {
	car: Model,
	paint: any,
	parts: { BasePart },
	extras: { Instance },
	highlight: Highlight?,
}

local PaintFX = {}

local paintsById: { [string]: any } = {}
for _, paint in Config.Paints do
	paintsById[paint.Id] = paint
end

local looks: { [Model]: Look } = {}

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

local function clear(look: Look)
	for _, extra in look.extras do
		extra:Destroy()
	end
	looks[look.car] = nil
end

local function setup(car: Model)
	local old = looks[car]
	if old then
		clear(old)
	end
	local paint = paintsById[car:GetAttribute("AbdurPaint") :: any]
	if not paint or not paint.Effect then
		return
	end
	local look: Look = { car = car, paint = paint, parts = {}, extras = {} }
	local body: BasePart? = nil
	for _, part in car:GetDescendants() do
		if part:IsA("BasePart") and PAINTED_PARTS[part.Name] then
			table.insert(look.parts, part)
			if part.Name == "Body" then
				body = part
			end
		end
	end
	local anchor = body or car.PrimaryPart
	if paint.Effect == "Galaxy" and anchor then
		local stars = Instance.new("ParticleEmitter")
		stars.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		stars.Color = ColorSequence.new(Color3.fromRGB(200, 180, 255), Color3.fromRGB(120, 200, 255))
		stars.LightEmission = 1
		stars.Size = NumberSequence.new(0.25, 0)
		stars.Lifetime = NumberRange.new(0.6, 1.2)
		stars.Rate = 18
		stars.Speed = NumberRange.new(0.5, 2)
		stars.SpreadAngle = Vector2.new(180, 180)
		stars.Parent = anchor
		table.insert(look.extras, stars)
	end
	if (paint.Effect == "Glow" or paint.Effect == "Rainbow") and anchor then
		local light = Instance.new("PointLight")
		light.Color = rgb(paint.Color)
		light.Range = 14
		light.Brightness = 1.4
		light.Parent = anchor
		table.insert(look.extras, light)
	end
	if paint.Effect == "Void" or paint.Effect == "Rainbow" then
		local highlight = Instance.new("Highlight")
		highlight.DepthMode = Enum.HighlightDepthMode.Occluded
		highlight.FillTransparency = 1
		highlight.OutlineColor = if paint.Effect == "Void" then Color3.fromRGB(255, 20, 40) else Color3.new(1, 1, 1)
		highlight.Adornee = car
		highlight.Parent = car
		look.highlight = highlight
		table.insert(look.extras, highlight)
		if paint.Effect == "Void" and anchor then
			local aura = Instance.new("ParticleEmitter")
			aura.Texture = "rbxasset://textures/particles/smoke_main.dds"
			aura.Color = ColorSequence.new(Color3.fromRGB(20, 0, 10), Color3.fromRGB(120, 0, 20))
			aura.Transparency = NumberSequence.new(0.55, 1)
			aura.Size = NumberSequence.new(2, 5)
			aura.Lifetime = NumberRange.new(0.5, 0.9)
			aura.Rate = 14
			aura.Speed = NumberRange.new(1, 3)
			aura.Parent = anchor
			table.insert(look.extras, aura)
		end
	end
	looks[car] = look
	car.Destroying:Once(function()
		looks[car] = nil
	end)
end

local function watch(car: Instance)
	if not car:IsA("Model") then
		return
	end
	setup(car)
	car:GetAttributeChangedSignal("AbdurPaint"):Connect(function()
		setup(car)
	end)
end

function PaintFX.Start()
	for _, car in CollectionService:GetTagged(Contract.Tags.PlayerCar) do
		watch(car)
	end
	CollectionService:GetInstanceAddedSignal(Contract.Tags.PlayerCar):Connect(watch)
	local elapsed = 0
	RunService.RenderStepped:Connect(function(dt)
		elapsed += dt
		if elapsed < TICK then
			return
		end
		elapsed = 0
		local t = os.clock()
		for car, look in looks do
			if not car.Parent then
				looks[car] = nil
				continue
			end
			local effect = look.paint.Effect
			if effect == "Chameleon" then
				-- Shifts with time and with the car's heading (turning flips the shade).
				local heading = car:GetPivot().LookVector
				local mix = (math.sin(t * 1.3 + math.atan2(heading.X, heading.Z) * 2) + 1) / 2
				local color = rgb(look.paint.Color):Lerp(rgb(look.paint.Color2 or look.paint.Color), mix)
				for _, part in look.parts do
					part.Color = color
				end
			elseif effect == "Rainbow" then
				local color = Color3.fromHSV(t * 0.15 % 1, 0.75, 1)
				for _, part in look.parts do
					part.Color = color
				end
				if look.highlight then
					look.highlight.OutlineColor = color
				end
			elseif effect == "Void" and look.highlight then
				look.highlight.OutlineTransparency = 0.25 + (math.sin(t * 4) + 1) * 0.3
			end
		end
	end)
end

return PaintFX
