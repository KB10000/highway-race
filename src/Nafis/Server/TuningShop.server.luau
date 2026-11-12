--!strict
-- Tuning shop server (remote Nafis_Tuning). Rules and prices live in Shared/Tuning; this script
-- validates every request, charges cash, saves to PlayerData.Tune and re-applies the tune to the
-- car the player is driving. API at the top of Shared/Tuning.
--
-- Purchases must happen inside the tuning shop once it exists: the "TuningShop" player attribute
-- (set by the shop's drive-in zone) is required when REQUIRE_IN_SHOP is true.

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
local lastGet: { [Player]: number } = {} -- "Get" is free but still limited (state building isn't free)

local function carTune(data: any, carId: string): Tuning.CarTune
	return Tuning.Migrate(carId, data.Tune and data.Tune[carId])
end

local function buildState(player: Player, carId: string)
	local data = PlayerData.Get(player)
	if not data or not CarConfig.Vehicles[carId] then
		return nil
	end
	local t = carTune(data, carId)
	local slots = {}
	for _, slot in Tuning.SlotsFor(carId) do
		local stage = math.clamp(t.Stages[slot.Id] or 0, 0, Tuning.MaxStage)
		table.insert(slots, {
			Id = slot.Id,
			Name = slot.Name,
			Group = slot.Group,
			Explain = slot.Explain,
			Stage = stage,
			NextPrice = Tuning.StagePrice(carId, slot, stage + 1),
		})
	end
	local components = {}
	for _, entry in Tuning.ExhaustLayout(carId) do
		local fitted = t.Exhaust[entry.Component.Id] or "Stock"
		local options = {}
		for _, option in entry.Component.Options do
			table.insert(options, {
				Id = option.Id,
				Name = option.Name,
				Explain = option.Explain,
				Loud = option.Loud,
				Raw = option.Raw,
				Pops = option.Pops,
				Price = Tuning.ExhaustPrice(carId, option, entry.Count),
				Fitted = option.Id == fitted,
			})
		end
		table.insert(components, {
			Id = entry.Component.Id,
			Name = entry.Component.Name,
			Explain = entry.Component.Explain,
			Count = entry.Count,
			Fitted = fitted,
			Options = options,
		})
	end
	return {
		CarId = carId,
		Cash = data.Cash,
		Induction = Tuning.Induction(carId),
		Slots = slots,
		Exhaust = { Package = Tuning.UsesExhaustPackage(carId), Components = components },
		Sound = { Loudness = t.Loud, Pops = t.Pops, Max = Tuning.SoundMod(carId, t.Exhaust, t.Stages) },
		Dyno = { Stock = Tuning.DynoCurve(carId, {}), Tuned = Tuning.DynoCurve(carId, t.Stages) },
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

function handlers.BuyStage(player: Player, carId: string, slotId: any)
	local slot = typeof(slotId) == "string" and Tuning.GetSlot(carId, slotId)
	if not slot then
		return result(player, carId, false, "Unknown part")
	end
	local data = PlayerData.Get(player) :: any
	local stage = (carTune(data, carId).Stages[slot.Id] or 0) + 1
	local price = Tuning.StagePrice(carId, slot, stage)
	if not price then
		return result(player, carId, false, `{slot.Name} is maxed out`)
	end
	if data.Cash < price then
		return result(player, carId, false, "Not enough cash")
	end
	save(player, carId, function(t, d)
		if d.Cash >= price then -- re-checked inside the write: cash can never go negative
			d.Cash -= price
			t.Stages[slot.Id] = stage
		end
	end)
	return result(player, carId, true, `{slot.Name} stage {stage} fitted`)
end

function handlers.BuyExhaust(player: Player, carId: string, componentId: any, optionId: any)
	if typeof(componentId) ~= "string" or typeof(optionId) ~= "string" then
		return result(player, carId, false, "Unknown exhaust part")
	end
	local component, option, count = Tuning.GetExhaust(carId, componentId, optionId)
	if not component or not option then
		return result(player, carId, false, "Unknown exhaust part")
	end
	local data = PlayerData.Get(player) :: any
	local t = carTune(data, carId)
	if (t.Exhaust[component.Id] or "Stock") == option.Id then
		return result(player, carId, false, `Already fitted: {option.Name}`)
	end
	local price = Tuning.ExhaustPrice(carId, option, count)
	if data.Cash < price then
		return result(player, carId, false, "Not enough cash")
	end
	save(player, carId, function(tune, d)
		if d.Cash >= price then
			d.Cash -= price
			tune.Exhaust[component.Id] = if option.Id == "Stock" then nil else option.Id
		end
	end)
	return result(
		player,
		carId,
		true,
		if option.Id == "Stock" then `{component.Name} back to stock` else `{option.Name} fitted`
	)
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
	if action == "Get" then
		local now = os.clock()
		if lastGet[player] and now - lastGet[player] < 0.05 then
			return nil
		end
		lastGet[player] = now
	else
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
	lastGet[player] = nil
end)
