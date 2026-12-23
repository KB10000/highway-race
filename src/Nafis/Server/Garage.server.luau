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

-- Short text for the garage card of a tuned car ("6 stages · 2 exhaust parts"), nil when stock.
local function tuneSummary(id: string, data: any): string?
	local tune = data.Tune and data.Tune[id]
	if type(tune) ~= "table" then
		return nil
	end
	local stages, parts = 0, 0
	for _, s in (if type(tune.Stages) == "table" then tune.Stages else {}) do
		stages += tonumber(s) or 0
	end
	for _, v in (if type(tune.Exhaust) == "table" then tune.Exhaust else {}) do
		if v ~= "Stock" and v ~= false then
			parts += 1
		end
	end
	if stages == 0 and parts == 0 then
		return nil
	end
	return `{stages} stage{if stages == 1 then "" else "s"} · {parts} exhaust part{if parts == 1 then "" else "s"}`
end

local function buildState(player: Player)
	local data = PlayerData.Get(player)
	if not data then
		return nil
	end
	local cars = {}
	local U = CarConfig.Upgrades
	for id, vehicle in CarConfig.Vehicles do
		if (vehicle :: any).NotForSale and not table.find(data.OwnedCars, id) then
			continue -- SINGULARITY cars (Abdur, Project EXOTIC): shown only once won
		end
		local levels = (data.Upgrades or {})[id] or {}
		local upgrades, prices = {}, {}
		for _, stat in U.Stats do
			local level = levels[stat] or 0
			upgrades[stat] = level
			prices[stat] = CarConfig.UpgradePrice(id, level + 1) -- nil at max level
		end
		table.insert(cars, {
			Id = id,
			DisplayName = vehicle.DisplayName,
			Blurb = vehicle.Blurb,
			Engine = CarConfig.Engines[vehicle.Engine or "I4"].DisplayName,
			Tier = vehicle.Tier or 1,
			Price = vehicle.Price,
			-- Stats include Engine / Grip upgrades.
			MaxSpeedMph = math.floor(
				CarConfig.GameTopMph(vehicle.MaxSpeedMph * (1 + upgrades.Engine * U.EngineSpeed)) + 0.5
			),
			AccelMph = math.floor(vehicle.AccelMph * (1 + upgrades.Engine * U.EngineAccel) + 0.5),
			BrakeMph = vehicle.BrakeMph,
			Handling = math.min(handlingScore(vehicle) + upgrades.Grip * 6, 100),
			Armor = math.floor((1 - CarConfig.DamageTaken(id, upgrades.Armor)) * 100 + 0.5), -- % damage blocked
			Owned = table.find(data.OwnedCars, id) ~= nil,
			Selected = data.SelectedCar == id,
			Upgrades = upgrades,
			UpgradePrices = prices,
			Paint = (data.Paint or {})[id] or 0,
			Stars = (vehicle :: any).Stars, -- 1..7
			Real = (vehicle :: any).Real, -- stock specs: Hp, Torque, ZeroTo60, TopMph, Drive, EngineName, Induction
			TuneSummary = tuneSummary(id, data), -- "2 stages · 1 exhaust part" or nil when stock
		})
	end
	table.sort(cars, function(a, b)
		if a.Price ~= b.Price then
			return a.Price < b.Price
		end
		return a.Id < b.Id
	end)
	return {
		Cash = data.Cash,
		Selected = data.SelectedCar,
		Cars = cars,
		Paints = CarConfig.Paints,
		PaintPrice = CarConfig.PaintPrice,
		MaxUpgradeLevel = U.MaxLevel,
	}
end

local function result(player: Player, ok: boolean, message: string, appliesNextSpawn: boolean?)
	return { Ok = ok, Message = message, AppliesNextSpawn = appliesNextSpawn, State = buildState(player) }
end

local function currentCarId(player: Player): string?
	local car = Contract.GetPlayerCar(player)
	local id = car and car:GetAttribute("VehicleId")
	return if typeof(id) == "string" then id else nil
end

-- Level lock by car tier (Config.Progress.CarLevelGates: Uncommon L5, Rare L10, Epic L15,
-- Legendary and up L20). Abdur's garage UI blocks it; this is the server check, so a
-- client calling the remote directly can't skip it. Same maths as Client/GarageShop.
-- Rarity from CarConfig, or Abdur's tier stand-in until then.
local AbdurConfig = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("Config"))
local ProgressMath = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("ProgressMath"))
local rarityRanks: { string } = {}
for _, rank in AbdurConfig.MysteryBox.Ranks do
	table.insert(rarityRanks, rank.Id)
end
local function levelNeeded(vehicle: any): number?
	local tiers = AbdurConfig.MysteryBox.TierRarity
	local rarity = if typeof(vehicle.Rarity) == "string"
		then vehicle.Rarity
		else tiers[math.clamp(vehicle.Tier or 1, 1, #tiers)]
	return ProgressMath.carLevelNeed(AbdurConfig.Progress.CarLevelGates, rarityRanks, rarity)
end
local function levelBlocked(player: Player, vehicle: any): string?
	local need = levelNeeded(vehicle)
	local level = tonumber(player:GetAttribute("AbdurLevel")) or 1
	if need and level < need then
		return `Reach level {need} to drive the {vehicle.DisplayName}`
	end
	return nil
end

local handlers: { [string]: (Player, any, any) -> any } = {}

function handlers.Get(player: Player)
	return buildState(player)
end

-- `from` = "Opening": bought off the floor of the opening's garage, in the colour it stands there in.
function handlers.Buy(player: Player, vehicleId: any, from: any)
	local vehicle = typeof(vehicleId) == "string" and CarConfig.Vehicles[vehicleId]
	if not vehicle then
		return result(player, false, "Unknown car")
	end
	if (vehicle :: any).NotForSale then
		return result(player, false, `The {vehicle.DisplayName} can only be won`)
	end
	local data = PlayerData.Get(player)
	if not data then
		return result(player, false, "Still loading your save")
	end
	if table.find(data.OwnedCars, vehicleId) then
		return result(player, false, `You already own the {vehicle.DisplayName}`)
	end
	local blocked = levelBlocked(player, vehicle)
	if blocked then
		return result(player, false, blocked)
	end
	if data.Cash < vehicle.Price then
		return result(player, false, "Not enough cash")
	end
	PlayerData.Update(player, function(d)
		d.Cash -= vehicle.Price
		if from == "Opening" and #d.OwnedCars == 0 and CarConfig.StarterPaint[vehicleId] then
			d.Paint = d.Paint or {}
			d.Paint[vehicleId] = d.Paint[vehicleId] or CarConfig.StarterPaint[vehicleId]
		end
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
	local blocked = levelBlocked(player, vehicle)
	if blocked then
		return result(player, false, blocked)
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
	-- In the main menu there is no car yet (it spawns on PLAY with the selection), and a
	-- respawn here threw the menu avatar to the spawn point and back while browsing.
	if player:GetAttribute("InMenu") then
		return result(player, true, `Driving the {vehicle.DisplayName}`)
	end
	Contract.ResetCar(player)
	return result(player, true, `Driving the {vehicle.DisplayName}`)
end

-- Upgrade one stat of an owned car by one level.
function handlers.Upgrade(player: Player, vehicleId: any, stat: any)
	local vehicle = typeof(vehicleId) == "string" and CarConfig.Vehicles[vehicleId]
	if not vehicle then
		return result(player, false, "Unknown car")
	end
	if typeof(stat) ~= "string" or not table.find(CarConfig.Upgrades.Stats, stat) then
		return result(player, false, "Unknown upgrade")
	end
	local data = PlayerData.Get(player)
	if not data then
		return result(player, false, "Still loading your save")
	end
	if not table.find(data.OwnedCars, vehicleId) then
		return result(player, false, `You don't own the {vehicle.DisplayName}`)
	end
	local levels = (data.Upgrades or {})[vehicleId] or {}
	local level = (levels[stat] or 0) + 1
	local price = CarConfig.UpgradePrice(vehicleId, level)
	if not price then
		return result(player, false, `{stat} is maxed out`)
	end
	if data.Cash < price then
		return result(player, false, "Not enough cash")
	end
	PlayerData.Update(player, function(d)
		d.Cash -= price
		d.Upgrades = d.Upgrades or {}
		d.Upgrades[vehicleId] = d.Upgrades[vehicleId] or {}
		d.Upgrades[vehicleId][stat] = level
	end)
	-- Driving it now? Apply straight away.
	local car = Contract.GetPlayerCar(player)
	if car and car:GetAttribute("VehicleId") == vehicleId then
		car:SetAttribute(`Upg{stat}`, level)
	end
	return result(player, true, `{stat} upgraded to level {level}`)
end

-- Repaint an owned car with palette colour `index` (0 = factory colour, free).
function handlers.Paint(player: Player, vehicleId: any, index: any)
	local vehicle = typeof(vehicleId) == "string" and CarConfig.Vehicles[vehicleId]
	if not vehicle then
		return result(player, false, "Unknown car")
	end
	if typeof(index) ~= "number" or index ~= math.floor(index) or index < 0 or index > #CarConfig.Paints then
		return result(player, false, "Unknown colour")
	end
	local data = PlayerData.Get(player)
	if not data then
		return result(player, false, "Still loading your save")
	end
	if not table.find(data.OwnedCars, vehicleId) then
		return result(player, false, `You don't own the {vehicle.DisplayName}`)
	end
	if ((data.Paint or {})[vehicleId] or 0) == index then
		return result(player, true, "Already that colour")
	end
	local price = if index == 0 then 0 else CarConfig.PaintPrice
	if data.Cash < price then
		return result(player, false, "Not enough cash")
	end
	PlayerData.Update(player, function(d)
		d.Cash -= price
		d.Paint = d.Paint or {}
		d.Paint[vehicleId] = if index == 0 then nil else index
	end)
	local car = Contract.GetPlayerCar(player)
	if car and car:GetAttribute("VehicleId") == vehicleId and index > 0 then
		for _, part in car:GetChildren() do
			if part:IsA("BasePart") and (part.Name == "Body" or part.Name == "Roof" or part.Name == "Mirrors") then
				part.Color = CarConfig.Paints[index]
			end
		end
	end
	return result(player, true, if index == 0 then "Factory colour (next spawn)" else "Painted")
end

garageRemote.OnServerInvoke = function(player: Player, action: any, vehicleId: any, extra: any)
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
	return handler(player, vehicleId, extra)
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
