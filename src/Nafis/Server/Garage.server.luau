--!strict
-- Garage (car shop) server. Players buy cars with saved cash and pick which one
-- to drive. Everything is checked here; the client only asks (see Shared/Garage).
--
-- Selecting a car while not wanted swaps it right away (the player respawns at
-- the start of the highway in the new car). While police are chasing, the
-- choice is saved and used at the next spawn (bust, death or rejoin), so a
-- garage swap can't be used to escape a chase.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local CarConfig = require(ReplicatedStorage.Nafis.CarConfig)
local PlayerData = require(script.Parent.PlayerData)

local MIN_INTERVAL = 0.25 -- seconds between requests per player

local remotes = ReplicatedStorage.Nafis:WaitForChild("Remotes")

local garageRemote = Instance.new("RemoteFunction")
garageRemote.Name = "Nafis_Garage"
garageRemote.Parent = remotes

local changedRemote = Instance.new("RemoteEvent")
changedRemote.Name = "Nafis_GarageChanged"
changedRemote.Parent = remotes

local lastRequest: { [Player]: number } = {}

-- 0..100 handling score for the shop, from steering at top speed.
local function handlingScore(vehicle: CarConfig.Vehicle): number
	return math.clamp(math.floor((vehicle.SteerRateHigh - 0.5) / 0.6 * 100 + 0.5), 0, 100)
end

local function buildState(player: Player)
	local data = PlayerData.Get(player)
	if not data then
		return nil
	end
	local cars = {}
	for id, vehicle in CarConfig.Vehicles do
		table.insert(cars, {
			Id = id,
			DisplayName = vehicle.DisplayName,
			Price = vehicle.Price,
			MaxSpeedMph = vehicle.MaxSpeedMph,
			AccelMph = vehicle.AccelMph,
			BrakeMph = vehicle.BrakeMph,
			Handling = handlingScore(vehicle),
			Owned = table.find(data.OwnedCars, id) ~= nil,
			Selected = data.SelectedCar == id,
		})
	end
	table.sort(cars, function(a, b)
		if a.Price ~= b.Price then
			return a.Price < b.Price
		end
		return a.Id < b.Id
	end)
	return { Cash = data.Cash, Selected = data.SelectedCar, Cars = cars }
end

local function result(player: Player, ok: boolean, message: string, appliesNextSpawn: boolean?)
	return { Ok = ok, Message = message, AppliesNextSpawn = appliesNextSpawn, State = buildState(player) }
end

local function currentCarId(player: Player): string?
	local car = Contract.GetPlayerCar(player)
	local id = car and car:GetAttribute("VehicleId")
	return if typeof(id) == "string" then id else nil
end

local handlers: { [string]: (Player, any) -> any } = {}

function handlers.Get(player: Player)
	return buildState(player)
end

function handlers.Buy(player: Player, vehicleId: any)
	local vehicle = typeof(vehicleId) == "string" and CarConfig.Vehicles[vehicleId]
	if not vehicle then
		return result(player, false, "Unknown car")
	end
	local data = PlayerData.Get(player)
	if not data then
		return result(player, false, "Still loading your save")
	end
	if table.find(data.OwnedCars, vehicleId) then
		return result(player, false, `You already own the {vehicle.DisplayName}`)
	end
	if data.Cash < vehicle.Price then
		return result(player, false, "Not enough cash")
	end
	PlayerData.Update(player, function(d)
		d.Cash -= vehicle.Price
		table.insert(d.OwnedCars, vehicleId)
	end)
	return result(player, true, `Bought the {vehicle.DisplayName}`)
end

function handlers.Select(player: Player, vehicleId: any)
	local vehicle = typeof(vehicleId) == "string" and CarConfig.Vehicles[vehicleId]
	if not vehicle then
		return result(player, false, "Unknown car")
	end
	local data = PlayerData.Get(player)
	if not data then
		return result(player, false, "Still loading your save")
	end
	if not table.find(data.OwnedCars, vehicleId) then
		return result(player, false, `You don't own the {vehicle.DisplayName}`)
	end
	PlayerData.Update(player, function(d)
		d.SelectedCar = vehicleId
	end)
	if currentCarId(player) == vehicleId then
		return result(player, true, `Driving the {vehicle.DisplayName}`)
	end
	if Contract.IsWanted(player) then
		return result(player, true, `The {vehicle.DisplayName} is ready after this chase`, true)
	end
	Contract.ResetCar(player)
	return result(player, true, `Driving the {vehicle.DisplayName}`)
end

garageRemote.OnServerInvoke = function(player: Player, action: any, vehicleId: any)
	local handler = typeof(action) == "string" and handlers[action]
	if not handler then
		return result(player, false, "Unknown request")
	end
	if action ~= "Get" then -- reading the shop is free; only changes are rate-limited
		local now = os.clock()
		if lastRequest[player] and now - lastRequest[player] < MIN_INTERVAL then
			return result(player, false, "Slow down")
		end
		lastRequest[player] = now
	end
	return handler(player, vehicleId)
end

-- Keep open shop screens up to date (cash from escapes, purchases...).
PlayerData.Changed:Connect(function(player)
	local state = buildState(player)
	if state then
		changedRemote:FireClient(player, state)
	end
end)
PlayerData.Loaded:Connect(function(player)
	local state = buildState(player)
	if state then
		changedRemote:FireClient(player, state)
	end
end)

Players.PlayerRemoving:Connect(function(player)
	lastRequest[player] = nil
end)
