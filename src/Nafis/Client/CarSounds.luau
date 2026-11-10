-- Car sounds (client). Every player car gets a looping engine sound whose pitch
-- follows its speed (heard positionally, so other players' cars are audible too).
-- The local car also gets a whoosh when it passes close to traffic, and a crash
-- sound (CarController calls CarSounds.Crash).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local Highway = Contract.Highway
local Units = Contract.Units
local CarConfig = require(ReplicatedStorage.Nafis.CarConfig)

local S = CarConfig.Sounds
local player = Players.LocalPlayer

local CarSounds = {}

local engines: { [Model]: { sound: Sound, maxSpeed: number } } = {}
local passState: { [Model]: number } = {}
local started = false

-- Car sounds play through the shared volume groups that Abdur's settings menu
-- controls: SoundService.HighwayAudio (master) > Engine / Effects. Created here
-- if the menu hasn't made them yet; both sides reuse groups with these names.
local function soundGroup(name: string): SoundGroup
	local master = SoundService:FindFirstChild("HighwayAudio")
	if not master then
		master = Instance.new("SoundGroup")
		master.Name = "HighwayAudio"
		master.Parent = SoundService
	end
	local group = master:FindFirstChild(name)
	if not group then
		group = Instance.new("SoundGroup")
		group.Name = name
		group.Parent = master
	end
	return group :: SoundGroup
end

local function makeSound(id: string, volume: number, parent: Instance, looped: boolean): Sound
	local sound = Instance.new("Sound")
	sound.SoundGroup = soundGroup(if looped then "Engine" else "Effects")
	sound.SoundId = id
	sound.Volume = volume
	sound.Looped = looped
	sound.RollOffMinDistance = 15
	sound.RollOffMaxDistance = 300
	sound.Parent = parent
	return sound
end

local function onCarAdded(car: Instance)
	if not car:IsA("Model") or engines[car] then
		return
	end
	local body = car.PrimaryPart or car:WaitForChild("Body", 5) or car:WaitForChild("Chassis", 5)
	if not body or not body:IsA("BasePart") then
		return
	end
	local sound = makeSound(S.Engine, S.EngineVolume, body, true)
	sound:Play()
	local vehicle = CarConfig.GetVehicle(car:GetAttribute("VehicleId"))
	engines[car] = { sound = sound, maxSpeed = Units.MphToStudsPerSecond(vehicle.MaxSpeedMph) }
end

local function onCarRemoved(car: Instance)
	if car:IsA("Model") then
		engines[car] = nil
	end
end

local function localCar(): Model?
	return Contract.GetPlayerCar(player)
end

local function update()
	-- Engine pitch from each car's speed (local car: real velocity; others: Speed attribute).
	for car, engine in engines do
		if not car.Parent then
			engines[car] = nil
			continue
		end
		-- Local car: follow the gearbox RPM, so shifts are audible. Others: their speed.
		local rpmFraction = car == localCar() and car:GetAttribute("RpmFraction")
		local ratio: number
		if typeof(rpmFraction) == "number" then
			ratio = rpmFraction
		else
			local speed = (car:GetAttribute(Contract.Attributes.Speed) or 0) :: number
			ratio = math.clamp(speed / engine.maxSpeed, 0, 1)
		end
		engine.sound.PlaybackSpeed = S.EnginePitchIdle + (S.EnginePitchTop - S.EnginePitchIdle) * ratio
	end

	-- Whoosh when the local car passes close to a traffic car.
	local car = localCar()
	local body = car and car.PrimaryPart
	if not body then
		return
	end
	local along = Highway.GetDistanceAlong(body.Position)
	local lateral = Highway.GetLateralOffset(body.Position)
	local fast = body.AssemblyLinearVelocity.Magnitude > Units.MphToStudsPerSecond(50)
	for _, traffic in CollectionService:GetTagged(Contract.Tags.TrafficCar) do
		local trafficBody = traffic.PrimaryPart
		if not trafficBody then
			continue
		end
		local relative = Highway.GetDistanceAlong(trafficBody.Position) - along
		local previous = passState[traffic]
		if math.abs(relative) < 40 then
			passState[traffic] = relative
			local close = math.abs(Highway.GetLateralOffset(trafficBody.Position) - lateral) < S.WhooshDistance
			if previous and previous > 0 and relative <= 0 and close and fast then
				local whoosh = makeSound(S.Whoosh, S.WhooshVolume, trafficBody, false)
				whoosh.PlaybackSpeed = 0.9 + math.random() * 0.25
				whoosh.Ended:Once(function()
					whoosh:Destroy()
				end)
				whoosh:Play()
			end
		else
			passState[traffic] = nil
		end
	end
end

-- Plays the crash sound at the local car.
function CarSounds.Crash()
	local car = localCar()
	local body = car and car.PrimaryPart
	local sound = makeSound(S.Crash, S.CrashVolume, body or SoundService, false)
	sound.PlaybackSpeed = 0.95 + math.random() * 0.15
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	sound:Play()
end

function CarSounds.Start()
	if started then
		return
	end
	started = true
	CollectionService:GetInstanceAddedSignal(Contract.Tags.PlayerCar):Connect(function(car)
		task.spawn(onCarAdded, car)
	end)
	CollectionService:GetInstanceRemovedSignal(Contract.Tags.PlayerCar):Connect(onCarRemoved)
	for _, car in CollectionService:GetTagged(Contract.Tags.PlayerCar) do
		task.spawn(onCarAdded, car)
	end
	CollectionService:GetInstanceRemovedSignal(Contract.Tags.TrafficCar):Connect(function(traffic)
		passState[traffic :: Model] = nil
	end)
	RunService.Heartbeat:Connect(update)
end

return CarSounds
