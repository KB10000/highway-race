--!strict
-- Nafis 2026-11-10 (override, logged in docs/conflicts.md): police helicopter.
-- From HelicopterFromStars (4) stars, at NIGHT only, a helicopter flies above and a
-- little behind the player and lights their car with a searchlight (SpotLight + beam).
-- Uses the Blender model ReplicatedStorage/Assets/Abdur/Vehicles/PoliceHelicopter when
-- imported (parts Body, Rotor, TailRotor, Searchlight), otherwise a block stand-in.
-- Rotors are spun on the client (Client/Megaphone, tag "PoliceHelicopter").

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local Config = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("Config"))
local FadeOut = require(script.Parent.FadeOut)

local Highway = Contract.Highway
local PoliceConfig = Config.Police

local Helicopter = {}

type Heli = { model: Model, light: BasePart, position: Vector3 }
local helis: { [Player]: Heli } = {}
local downUntil: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any -- shot down: none until then

local FOLLOW = 0.12 -- fraction of the way to the target per update (10 Hz)

function Helicopter.IsNight(): boolean
	local t = Lighting.ClockTime
	return t < 6.3 or t > 18.4
end

local function part(parent: Instance, name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Parent = parent
	return p
end

local function build(at: Vector3): Heli
	local template = nil
	local node: Instance? = ReplicatedStorage:FindFirstChild("Assets")
	for _, name in { "Abdur", "Vehicles", "PoliceHelicopter" } do
		node = node and node:FindFirstChild(name)
	end
	if node and node:IsA("Model") then
		template = node
	end

	local model: Model
	if template then
		model = template:Clone()
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") then
				p.Anchored = true
				p.CanCollide = false
				p.CanTouch = false
			end
		end
		model:PivotTo(CFrame.new(at))
	else
		model = Instance.new("Model")
		local cf = CFrame.new(at)
		local dark = Color3.fromRGB(25, 28, 35)
		part(model, "Body", Vector3.new(5, 4.5, 11), cf, dark, Enum.Material.Metal)
		part(model, "TailBoom", Vector3.new(1.2, 1.2, 11), cf * CFrame.new(0, 0.8, 10), dark, Enum.Material.Metal)
		part(
			model,
			"Rotor",
			Vector3.new(26, 0.2, 1.2),
			cf * CFrame.new(0, 3, 0),
			Color3.fromRGB(15, 15, 15),
			Enum.Material.Metal
		)
		part(
			model,
			"TailRotor",
			Vector3.new(0.2, 5, 0.8),
			cf * CFrame.new(0.8, 1.2, 15.5),
			Color3.fromRGB(15, 15, 15),
			Enum.Material.Metal
		)
		part(
			model,
			"Searchlight",
			Vector3.new(1.2, 1.2, 1.2),
			cf * CFrame.new(0, -2.6, -4),
			Color3.fromRGB(255, 250, 220),
			Enum.Material.Neon
		)
	end
	model.Name = "PoliceHelicopter"
	model:SetAttribute("Owner", "Abdur")
	CollectionService:AddTag(model, "PoliceHelicopter")

	local light = model:FindFirstChild("Searchlight", true) :: BasePart?
	if not light then
		light = part(
			model,
			"Searchlight",
			Vector3.new(1.2, 1.2, 1.2),
			model:GetPivot() * CFrame.new(0, -2.6, -4),
			Color3.fromRGB(255, 250, 220),
			Enum.Material.Neon
		)
	end
	local beam = Instance.new("SpotLight")
	beam.Name = "Beam"
	beam.Face = Enum.NormalId.Front
	beam.Angle = 22
	beam.Range = 60
	beam.Brightness = 12
	beam.Shadows = true
	beam.Color = Color3.fromRGB(255, 248, 225)
	beam.Parent = light
	-- A visible light shaft from the helicopter down to the road.
	local a0 = Instance.new("Attachment")
	a0.Parent = light
	local a1 = Instance.new("Attachment")
	a1.Name = "BeamEnd"
	a1.Position = Vector3.new(0, 0, -PoliceConfig.HelicopterHeight * 1.2)
	a1.Parent = light
	local shaft = Instance.new("Beam")
	shaft.Attachment0 = a0
	shaft.Attachment1 = a1
	shaft.Width0 = 1.5
	shaft.Width1 = 26
	shaft.LightEmission = 1
	shaft.LightInfluence = 0
	shaft.Color = ColorSequence.new(Color3.fromRGB(255, 248, 225))
	shaft.Transparency = NumberSequence.new(0.82, 0.96)
	shaft.FaceCamera = true
	shaft.Parent = light

	local root = workspace:FindFirstChild("Abdur") or workspace
	model.Parent = root
	return { model = model, light = light :: BasePart, position = at }
end

-- `searching`: the police have lost sight of the player, so the searchlight sweeps wide
-- around them; otherwise it holds on the car with a small wobble.
function Helicopter.Update(player: Player, stars: number, body: BasePart, searching: boolean?)
	local dayOk = stars >= PoliceConfig.HelicopterDayFromStars -- the army flies by day too
	if stars < PoliceConfig.HelicopterFromStars or not (Helicopter.IsNight() or dayOk) then
		Helicopter.Clear(player)
		return
	end
	-- Hang back and to the right of the way the player is actually driving (two-way
	-- highway and city streets), not along a fixed highway direction.
	local velocity = body.AssemblyLinearVelocity
	local flatVelocity = Vector3.new(velocity.X, 0, velocity.Z)
	local heading = if flatVelocity.Magnitude > 5 then flatVelocity.Unit else body.CFrame.LookVector
	heading = Vector3.new(heading.X, 0, heading.Z)
	if heading.Magnitude < 0.1 then
		heading = Highway.Direction
	end
	heading = heading.Unit
	local right = heading:Cross(Vector3.yAxis)
	local target = body.Position - heading * 45 + right * 25 + Vector3.new(0, PoliceConfig.HelicopterHeight, 0)
	local heli = helis[player]
	if not heli and os.clock() < (downUntil[player] or 0) then
		return
	end
	if not heli or not heli.model.Parent then
		heli = build(target - heading * 300)
		helis[player] = heli
		heli.model:SetAttribute("Hunting", player.UserId) -- the map draws its range for this player
	end
	-- Eases after the player, but no faster than its top speed: a fast car on the open
	-- highway can leave the helicopter behind (that's how you lose it).
	local step = heli.position:Lerp(target, FOLLOW) - heli.position
	local maxStep = PoliceConfig.HelicopterMaxSpeed * 0.1 -- Update runs at the police tick (10 Hz)
	if step.Magnitude > maxStep then
		step = step.Unit * maxStep
	end
	heli.position += step
	local flat = heading
	-- Nose down a little when moving fast, like a real helicopter.
	local pitch = -math.clamp(velocity.Magnitude / 300, 0, 0.25)
	local cf = CFrame.lookAt(heli.position, heli.position + flat.Unit) * CFrame.Angles(pitch, 0, 0)
	heli.model:PivotTo(cf)
	local t = os.clock()
	local reach = if searching then PoliceConfig.SearchlightSweep else PoliceConfig.SearchlightWobble
	local aim = body.Position + Vector3.new(math.sin(t * 0.9) * reach, 0, math.sin(t * 1.7) * reach * 0.6)
	heli.light.CFrame = CFrame.lookAt(heli.light.Position, aim)
end

-- True when this player's helicopter is up and within `range` of `position`.
-- In range and with a clear line down to the car: buildings in between hide you (duck into
-- the city to shake the helicopter). Cars, police and our own props don't block.
local sightParams = RaycastParams.new()
sightParams.FilterType = Enum.RaycastFilterType.Exclude
function Helicopter.Sees(player: Player, position: Vector3, range: number): boolean
	local heli = helis[player]
	if heli == nil or heli.model.Parent == nil or (heli.position - position).Magnitude > range then
		return false
	end
	local ignore: { Instance } = { heli.model }
	for _, tag in { "PlayerCar", "TrafficCar", "PoliceCar" } do
		for _, other in CollectionService:GetTagged(tag) do
			table.insert(ignore, other)
		end
	end
	-- Our props and roads don't hide you, but district buildings and hideout roofs do.
	local abdur = workspace:FindFirstChild("Abdur")
	if abdur then
		for _, child in abdur:GetChildren() do
			if child.Name ~= "Districts" then
				table.insert(ignore, child)
			end
		end
	end
	sightParams.FilterDescendantsInstances = ignore
	local from = heli.position
	local hit = workspace:Raycast(from, position + Vector3.new(0, 2, 0) - from, sightParams)
	return hit == nil or hit.Instance.Size.Magnitude < 14
end

-- Where weapons can hit each helicopter (Server/Combat): a flat round body, like the UFO.
function Helicopter.List(): { { model: Model, at: Vector3, radius: number, height: number } }
	local list = {}
	for _, heli in helis do
		table.insert(list, { model = heli.model, at = heli.position + Vector3.new(0, 3.6, 0), radius = 11, height = 5 })
	end
	return list
end

-- Shot down (Abdur 2026-12-31): it burns, spins down beside the road and blows up; the next one comes
-- after HelicopterRespawn. True when `model` was flying.
function Helicopter.Destroy(model: Model, shooter: Player): boolean
	local owner: Player? = nil
	for player, heli in helis do
		if heli.model == model then
			owner = player
		end
	end
	if not owner then
		return false
	end
	local heli = helis[owner]
	helis[owner] = nil
	downUntil[owner] = os.clock() + PoliceConfig.HelicopterRespawn
	model:SetAttribute("Hunting", nil)
	heli.light:ClearAllChildren()
	local from = model:GetPivot()
	local body = model:FindFirstChild("Body", true) or heli.light
	local fire = Instance.new("Fire")
	fire.Size, fire.Heat = 22, 14
	fire.Parent = body
	local smoke = Instance.new("Smoke")
	smoke.Color, smoke.Opacity = Color3.fromRGB(28, 26, 26), 0.5
	smoke.Size, smoke.RiseVelocity = 9, 8
	smoke.Parent = body

	local over = from.Position + from.LookVector * 50
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { model }
	local ground = workspace:Raycast(over, Vector3.new(0, -400, 0), params)
	local to = if ground then ground.Position else over - Vector3.new(0, PoliceConfig.HelicopterHeight, 0)
	local value = Instance.new("NumberValue")
	value.Changed:Connect(function(t)
		if model.Parent then
			model:PivotTo(
				CFrame.new(from.Position:Lerp(to, t)) * from.Rotation * CFrame.Angles(-t * 0.5, t * 11, t * 0.4)
			)
		end
	end)
	TweenService:Create(value, TweenInfo.new(2.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Value = 1 }):Play()
	task.delay(2.25, function()
		value:Destroy()
		local near = false
		for _, car in CollectionService:GetTagged("PlayerCar") do
			near = near or (car:GetPivot().Position - to).Magnitude < PoliceConfig.WreckBlastRadius + 6
		end
		if near then -- looks only: it must not kill whoever it was chasing
			local blast = Instance.new("Explosion")
			blast.BlastPressure = 0
			blast.DestroyJointRadiusPercent = 0
			blast.ExplosionType = Enum.ExplosionType.NoCraters
			blast.BlastRadius = 18
			blast.Position = to
			blast.Parent = workspace
		else
			Contract.Explode(to, PoliceConfig.WreckBlastRadius, PoliceConfig.WreckBlastPower, shooter)
		end
		task.wait(0.15)
		model:Destroy()
	end)
	return true
end

function Helicopter.Clear(player: Player)
	local heli = helis[player]
	if heli then
		FadeOut.Model(heli.model, 2)
		helis[player] = nil
	end
end

return Helicopter
