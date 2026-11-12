--!strict
-- Tuning shop server (remote Nafis_Tuning). Rules and prices live in Shared/Tuning; this script
-- validates every request, charges cash, saves to PlayerData.Tune and re-applies the tune to the
-- car the player is driving. The shop UI is Abdur's (it only asks; see the API at the top of
-- Shared/Tuning).
--
-- Purchases must happen inside the tuning shop once it exists: a "TuningShop" attribute on the
-- player (set by the shop's drive-in zone) is required when REQUIRE_IN_SHOP is true.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local CarConfig = require(ReplicatedStorage.Nafis.CarConfig)
local Tuning = require(ReplicatedStorage.Nafis.Tuning)
local PlayerData = require(script.Parent.PlayerData)

local MIN_INTERVAL = 0.2 -- seconds between paid / changing requests per player
local REQUIRE_IN_SHOP = false -- flip on when the warehouse drive-in zone is live

local remote = Instance.new("RemoteFunction")
remote.Name = "Nafis_Tuning"
remote.Parent = ReplicatedStorage.Nafis:WaitForChild("Remotes")

local lastRequest: { [Player]: number } = {}

local function carTune(data: any, carId: string): Tuning.CarTune
	local saved = data.Tune and data.Tune[carId]
	local t = Tuning.Empty()
	if type(saved) == "table" then
		t.Stages = if type(saved.Stages) == "table" then saved.Stages else {}
		t.Exhaust = if type(saved.Exhaust) == "table" then saved.Exhaust else {}
		t.Loud = tonumber(saved.Loud) or t.Loud
		t.Pops = tonumber(saved.Pops) or t.Pops
	end
	return t
end

local function buildState(player: Player, carId: string)
	local data = PlayerData.Get(player)
	if not data or not CarConfig.Vehicles[carId] then
		return nil
	end
	local t = carTune(data, carId)
	local parts = {}
	for _, part in Tuning.PartsFor(carId) do
		local stage = math.clamp(t.Stages[part.Id] or 0, 0, Tuning.MaxStage)
		table.insert(parts, {
			Id = part.Id,
			Name = part.Name,
			Explain = part.Explain,
			Stage = stage,
			NextPrice = Tuning.StagePrice(carId, part, stage + 1),
		})
	end
	local options = {}
	for _, option in Tuning.ExhaustFor(carId) do
		local allowed, why = Tuning.ExhaustAllowed(carId, t.Exhaust, option.Id)
		table.insert(options, {
			Id = option.Id,
			Name = option.Name,
			Explain = option.Explain,
			Owned = t.Exhaust[option.Id] == true,
			Price = Tuning.ExhaustPrice(carId, option),
			Allowed = allowed,
			Why = why,
		})
	end
	return {
		CarId = carId,
		Cash = data.Cash,
		Parts = parts,
		Exhaust = { Package = Tuning.UsesExhaustPackage(carId), Options = options },
		Sound = { Loudness = t.Loud, Pops = t.Pops, Max = Tuning.SoundMod(carId, t.Exhaust, t.Stages) },
	}
end

local function result(player: Player, carId: string, ok: boolean, message: string)
	return { Ok = ok, Message = message, State = buildState(player, carId) }
end

-- Save the tune and push it onto the car being driven (if it's this car).
local function save(player: Player, carId: string, mutate: (Tuning.CarTune, any) -> ())
	PlayerData.Update(player, function(d: any)
		local t = carTune(d, carId)
		mutate(t, d)
		d.Tune = d.Tune or {}
		d.Tune[carId] = t
	end)
	local car = Contract.GetPlayerCar(player)
	local data = PlayerData.Get(player)
	if car and data and car:GetAttribute("VehicleId") == carId then
		Tuning.ApplyToCar(car, carId, carTune(data, carId))
	end
end

local handlers: { [string]: (Player, string, any, any) -> any } = {}

function handlers.Get(player: Player, carId: string)
	return buildState(player, carId)
end

function handlers.BuyStage(player: Player, carId: string, partId: any)
	local part = typeof(partId) == "string" and Tuning.GetPart(carId, partId)
	if not part then
		return result(player, carId, false, "Unknown part")
	end
	local data = PlayerData.Get(player) :: any
	local stage = (carTune(data, carId).Stages[part.Id] or 0) + 1
	local price = Tuning.StagePrice(carId, part, stage)
	if not price then
		return result(player, carId, false, `{part.Name} is maxed out`)
	end
	if data.Cash < price then
		return result(player, carId, false, "Not enough cash")
	end
	save(player, carId, function(t, d)
		d.Cash -= price
		t.Stages[part.Id] = stage
	end)
	return result(player, carId, true, `{part.Name} stage {stage} fitted`)
end

function handlers.BuyExhaust(player: Player, carId: string, optionId: any)
	local option = typeof(optionId) == "string" and Tuning.GetExhaust(carId, optionId)
	if not option then
		return result(player, carId, false, "Unknown exhaust option")
	end
	local data = PlayerData.Get(player) :: any
	local t = carTune(data, carId)
	if t.Exhaust[option.Id] then
		return result(player, carId, false, `Already fitted: {option.Name}`)
	end
	local allowed, why = Tuning.ExhaustAllowed(carId, t.Exhaust, option.Id)
	if not allowed then
		return result(player, carId, false, why or "Not allowed")
	end
	local price = Tuning.ExhaustPrice(carId, option)
	if data.Cash < price then
		return result(player, carId, false, "Not enough cash")
	end
	save(player, carId, function(tune, d)
		d.Cash -= price
		tune.Exhaust[option.Id] = true
	end)
	return result(player, carId, true, `{option.Name} fitted`)
end

function handlers.SetSound(player: Player, carId: string, loud: any, pops: any)
	if typeof(loud) ~= "number" or typeof(pops) ~= "number" or loud ~= loud or pops ~= pops then
		return result(player, carId, false, "Bad values")
	end
	save(player, carId, function(t)
		t.Loud = math.clamp(loud, 0, 1)
		t.Pops = math.clamp(pops, 0, 1)
	end)
	return result(player, carId, true, "Sound set")
end

remote.OnServerInvoke = function(player: Player, action: any, carId: any, a: any, b: any)
	local handler = typeof(action) == "string" and handlers[action]
	if not handler or typeof(carId) ~= "string" or not CarConfig.Vehicles[carId] then
		return { Ok = false, Message = "Unknown request" }
	end
	local data = PlayerData.Get(player)
	if not data then
		return { Ok = false, Message = "Still loading your save" }
	end
	if not table.find(data.OwnedCars, carId) then
		return { Ok = false, Message = "You don't own that car" }
	end
	if action ~= "Get" then
		if REQUIRE_IN_SHOP and not player:GetAttribute("TuningShop") then
			return result(player, carId, false, "Drive into the tuning shop first")
		end
		local now = os.clock()
		if lastRequest[player] and now - lastRequest[player] < MIN_INTERVAL then
			return result(player, carId, false, "Slow down")
		end
		lastRequest[player] = now
	end
	return handler(player, carId, a, b)
end

Players.PlayerRemoving:Connect(function(player)
	lastRequest[player] = nil
end)
