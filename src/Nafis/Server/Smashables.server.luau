--!strict
-- Smashable roadside props: lamp posts, signs, traffic lights, crash cushions
-- (CarConfig.Smashable, by model name). When a player's car hits one,
-- Client/CarController passes through it and asks here (Nafis_Smash); the prop comes
-- loose, is thrown along with the car and tumbles. After RESTORE_AFTER seconds it's
-- put back exactly where it was (nothing in the place is changed for good).

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local CarConfig = require(ReplicatedStorage.Nafis.CarConfig)

local RESTORE_AFTER = 30
local MAX_DISTANCE = 45 -- studs from the car to the prop (plus speed lag)
local MIN_INTERVAL = 0.05

local remotes = ReplicatedStorage.Nafis:WaitForChild("Remotes")
local smashRemote = Instance.new("RemoteEvent")
smashRemote.Name = "Nafis_Smash" -- client -> server: (prop: Model)
smashRemote.Parent = remotes

local random = Random.new()
local lastSmash: { [Player]: number } = {}

type Saved = { part: BasePart, cframe: CFrame, anchored: boolean, canTouch: boolean }

local function restore(prop: Model, saved: { Saved }, welds: { Instance })
	if not prop.Parent then
		return
	end
	for _, weld in welds do
		weld:Destroy()
	end
	for _, entry in saved do
		local part = entry.part
		if part.Parent then
			part.Anchored = true
			part.AssemblyLinearVelocity = Vector3.zero
			part.AssemblyAngularVelocity = Vector3.zero
			part.CFrame = entry.cframe
			part.Anchored = entry.anchored
			part.CanTouch = entry.canTouch
		end
	end
	prop:SetAttribute("Smashed", nil)
end

-- Fuel pumps (Server/FuelStations) don't fly off: they explode, and the other pumps
-- at that station go up in a chain a moment later. Back after PUMP_RESTORE seconds.
local PUMP_RESTORE = 60
local PUMP_RADIUS, PUMP_POWER = 34, 95000

local function explodePump(pump: Model, source: Player?)
	if pump:GetAttribute("Smashed") then
		return
	end
	pump:SetAttribute("Smashed", true)
	local position = pump:GetPivot().Position
	local saved: { [BasePart]: { number } } = {}
	for _, part in pump:GetDescendants() do
		if part:IsA("BasePart") then
			saved[part] = { part.Transparency, if part.CanCollide then 1 else 0 }
			part.Transparency = 1
			part.CanCollide = false
		end
	end
	Contract.Explode(position, PUMP_RADIUS, PUMP_POWER, source)
	-- Chain: the rest of this station's pumps, nearest first.
	local station = pump.Parent
	if station then
		local others = {}
		for _, other in station:GetChildren() do
			if
				other ~= pump
				and other:IsA("Model")
				and other.Name == "FuelPump"
				and not other:GetAttribute("Smashed")
			then
				table.insert(others, other)
			end
		end
		table.sort(others, function(a, b)
			return (a:GetPivot().Position - position).Magnitude < (b:GetPivot().Position - position).Magnitude
		end)
		for i, other in others do
			task.delay(0.35 * i + random:NextNumber(0, 0.2), explodePump, other, source)
		end
	end
	task.delay(PUMP_RESTORE, function()
		for part, values in saved do
			if part.Parent then
				part.Transparency = values[1]
				part.CanCollide = values[2] == 1
			end
		end
		pump:SetAttribute("Smashed", nil)
	end)
end

local function smash(prop: Model, carVelocity: Vector3)
	local parts: { BasePart } = {}
	for _, part in prop:GetDescendants() do
		if part:IsA("BasePart") then
			table.insert(parts, part)
		end
	end
	local primary = parts[1]
	if not primary then
		return
	end
	prop:SetAttribute("Smashed", true)
	local saved: { Saved } = {}
	local welds: { Instance } = {}
	for _, part in parts do
		table.insert(saved, { part = part, cframe = part.CFrame, anchored = part.Anchored, canTouch = part.CanTouch })
		if part ~= primary then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = primary
			weld.Part1 = part
			weld.Parent = part
			table.insert(welds, weld)
		end
	end
	for _, part in parts do
		part.CanTouch = false -- no more crash reports from a flying lamp post
		part.Anchored = false
	end
	pcall(primary.SetNetworkOwner, primary, nil)
	local flat = Vector3.new(carVelocity.X, 0, carVelocity.Z)
	primary.AssemblyLinearVelocity = flat * random:NextNumber(0.55, 0.8) + Vector3.new(0, random:NextNumber(14, 26), 0)
	primary.AssemblyAngularVelocity =
		Vector3.new(random:NextNumber(-6, 6), random:NextNumber(-3, 3), random:NextNumber(-6, 6))
	-- A few sparks/bits where it snapped off.
	local snap = Instance.new("Part")
	snap.Anchored = true
	snap.CanCollide = false
	snap.CanQuery = false
	snap.CanTouch = false
	snap.Transparency = 1
	snap.Size = Vector3.one
	snap.Position = primary.Position
	local sparks = Instance.new("ParticleEmitter")
	sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparks.Color = ColorSequence.new(Color3.fromRGB(255, 210, 120), Color3.fromRGB(255, 130, 40))
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new(0.3, 0)
	sparks.Lifetime = NumberRange.new(0.2, 0.5)
	sparks.Speed = NumberRange.new(15, 35)
	sparks.SpreadAngle = Vector2.new(80, 80)
	sparks.Acceleration = Vector3.new(0, -50, 0)
	sparks.Rate = 0
	sparks.Parent = snap
	snap.Parent = workspace
	sparks:Emit(30)
	Debris:AddItem(snap, 1)
	task.delay(RESTORE_AFTER, restore, prop, saved, welds)
end

smashRemote.OnServerEvent:Connect(function(player: Player, prop: any)
	if typeof(prop) ~= "Instance" or not prop:IsA("Model") or not CarConfig.Smashable[prop.Name] then
		return
	end
	if prop:GetAttribute("Smashed") or not prop:IsDescendantOf(workspace) then
		return
	end
	local now = os.clock()
	if lastSmash[player] and now - lastSmash[player] < MIN_INTERVAL then
		return
	end
	local car = Contract.GetPlayerCar(player)
	local body = car and car.PrimaryPart
	if not body then
		return
	end
	local velocity = body.AssemblyLinearVelocity
	local reach = MAX_DISTANCE + velocity.Magnitude * 0.3
	if (prop:GetPivot().Position - body.Position).Magnitude > reach then
		return
	end
	lastSmash[player] = now
	if prop.Name == "FuelPump" then
		explodePump(prop, player)
	else
		smash(prop, velocity)
	end
	Contract.PropSmashed:Fire(player, prop)
end)

-- Jumps: the client reports a landing after air time (Client/CarController); checked
-- loosely here, then passed on as Contract.CarJumped for scoring.
local jumpRemote = Instance.new("RemoteEvent")
jumpRemote.Name = "Nafis_Jump" -- client -> server: (airTime: number, distance: number)
jumpRemote.Parent = remotes
local lastJump: { [Player]: number } = {}
local MIN_AIR, MAX_AIR = 0.6, 6

jumpRemote.OnServerEvent:Connect(function(player: Player, airTime: any, distance: any)
	if typeof(airTime) ~= "number" or typeof(distance) ~= "number" or airTime ~= airTime or distance ~= distance then
		return
	end
	if airTime < MIN_AIR or airTime > MAX_AIR or distance < 0 then
		return
	end
	local now = os.clock()
	-- Can't land twice faster than the air time claimed.
	if lastJump[player] and now - lastJump[player] < airTime then
		return
	end
	local car = Contract.GetPlayerCar(player)
	if not car or car:GetAttribute(Contract.Attributes.Wrecked) then
		return
	end
	lastJump[player] = now
	-- Distance can't beat the car's top-ish speed over that time.
	distance = math.min(distance, airTime * 400)
	Contract.CarJumped:Fire(player, airTime, distance)
end)

Players.PlayerRemoving:Connect(function(player)
	lastSmash[player] = nil
	lastJump[player] = nil
end)
