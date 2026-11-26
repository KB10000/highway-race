--!strict
-- Tuning shop server (remote Nafis_Tuning). Rules and prices live in Shared/Tuning; this script
-- validates every request, charges cash, saves to PlayerData.Tune and re-applies the tune to the
-- car the player is driving. API at the top of Shared/Tuning.
--
-- Purchases only happen inside a tuning garage of the car's tier or higher (garageBlocked below).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage.Shared.Contract)
local CarConfig = require(ReplicatedStorage.Nafis.CarConfig)
local Tuning = require(ReplicatedStorage.Nafis.Tuning)
local PlayerData = require(script.Parent.PlayerData)

local MIN_INTERVAL = 0.2 -- seconds between paid / changing requests per player

-- Tuning only inside a garage (Abdur 2026-11-24). Abdur's Server/TuneGarages sets the player
-- attribute "GarageTier" (1..5) while the car is in a garage's bay; a garage tunes cars of its
-- tier and below. The highway warehouse (TuningShopBuilding, attribute "TuningShop") takes any car.
-- Returns why the change is refused, or nil.
local function garageBlocked(player: Player, carId: string): string?
	if player:GetAttribute("TuningShop") then
		return nil
	end
	local garageTier = player:GetAttribute("GarageTier")
	if typeof(garageTier) ~= "number" then
		return "Drive into a tuning garage first"
	end
	local carTier = (CarConfig.Vehicles[carId] :: any).Tier or 1
	if carTier > garageTier then
		return `This garage tunes tier {garageTier} cars and below; yours is tier {carTier}`
	end
	return nil
end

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
	local kit = Tuning.EffectiveKit(carId, t)
	local slots = {}
	for _, slot in Tuning.SlotsFor(carId, kit) do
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
	-- Forced induction kits: the fitted one keeps its stages; any other starts from stage 1.
	local stage = t.Stages.Induction or 0
	local kits = {}
	for _, k in Tuning.InductionKits do
		local fitted = k.Id == kit
		table.insert(kits, {
			Id = k.Id,
			Name = k.Name,
			Explain = k.Explain,
			Factory = k.Id == Tuning.FactoryKit(carId),
			Fitted = fitted,
			Stage = if fitted then stage else 0,
			NextPrice = Tuning.KitPrice(carId, k.Id, if fitted then stage + 1 else 1),
		})
	end
	local gearings = {}
	for _, g in Tuning.Gearings do
		table.insert(gearings, {
			Id = g.Id,
			Name = g.Name,
			Explain = g.Explain,
			Price = Tuning.GearingPrice(carId, g),
			Fitted = g.Id == (t.Gearing or "Stock"),
		})
	end
	local cosmetics = {}
	for _, group in Tuning.Cosmetics do
		local options = {}
		for _, option in group.Options do
			table.insert(options, {
				Id = option.Id,
				Name = option.Name,
				Color = option.Color,
				Price = option.Price,
				Fitted = option.Id == (t.Cosmetic[group.Id] or "Stock"),
			})
		end
		table.insert(cosmetics, { Id = group.Id, Name = group.Name, Explain = group.Explain, Options = options })
	end
	local mod = Tuning.SoundMod(carId, t.Exhaust, t.Stages, kit)
	local db = Tuning.Decibels(carId, mod.Loud * t.Loud)
	return {
		CarId = carId,
		Cash = data.Cash,
		Induction = Tuning.Induction(carId),
		Kit = kit,
		Kits = kits,
		Gearings = gearings,
		Cosmetics = cosmetics,
		Slots = slots,
		Exhaust = { Package = false, Components = components },
		Sound = {
			Loudness = t.Loud,
			Pops = t.Pops,
			Max = mod,
			Db = db,
			StockDb = Tuning.Decibels(carId, 0),
			Range = Tuning.AudibleRange(db),
		},
		Dyno = { Stock = Tuning.DynoCurve(carId, nil), Tuned = Tuning.DynoCurve(carId, t) },
		PopTune = {
			Allowed = Tuning.PopTuneAllowed(carId),
			Current = t.PopTune, -- nil = stock
			Patterns = Tuning.PopPatterns,
			Price = Tuning.PopTunePrice,
		},
		FlameKit = {
			Current = t.FlameKit, -- nil = no kit
			Colors = Tuning.FlameColors,
			Triggers = Tuning.FlameTriggers,
			Price = Tuning.FlameKitPrice,
		},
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
	local tuneNow = carTune(PlayerData.Get(player) :: any, carId)
	local slot = typeof(slotId) == "string" and Tuning.GetSlot(carId, slotId, Tuning.EffectiveKit(carId, tuneNow))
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

-- Next stage of an induction kit. A kit the car doesn't have replaces the fitted one (its
-- stages are lost) and starts at stage 1.
function handlers.BuyKit(player: Player, carId: string, kitId: any)
	local kit = typeof(kitId) == "string" and Tuning.GetKit(kitId)
	if not kit then
		return result(player, carId, false, "Unknown kit")
	end
	local data = PlayerData.Get(player) :: any
	local t = carTune(data, carId)
	local fitted = Tuning.EffectiveKit(carId, t) == kit.Id
	local stage = if fitted then (t.Stages.Induction or 0) + 1 else 1
	local price = Tuning.KitPrice(carId, kit.Id, stage)
	if not price then
		return result(player, carId, false, `{kit.Name} is maxed out`)
	end
	if data.Cash < price then
		return result(player, carId, false, "Not enough cash")
	end
	save(player, carId, function(tune, d)
		if d.Cash >= price then
			d.Cash -= price
			tune.InductionType = if kit.Id == Tuning.FactoryKit(carId) then nil else kit.Id
			tune.Stages.Induction = stage
		end
	end)
	return result(player, carId, true, `{kit.Name} stage {stage} fitted`)
end

function handlers.SetGearing(player: Player, carId: string, gearingId: any)
	local gearing = typeof(gearingId) == "string" and Tuning.GetGearing(gearingId)
	if not gearing then
		return result(player, carId, false, "Unknown gearing")
	end
	local data = PlayerData.Get(player) :: any
	if (carTune(data, carId).Gearing or "Stock") == gearing.Id then
		return result(player, carId, false, `Already fitted: {gearing.Name}`)
	end
	local price = Tuning.GearingPrice(carId, gearing)
	if data.Cash < price then
		return result(player, carId, false, "Not enough cash")
	end
	save(player, carId, function(tune, d)
		if d.Cash >= price then
			d.Cash -= price
			tune.Gearing = if gearing.Id == "Stock" then nil else gearing.Id
		end
	end)
	return result(player, carId, true, `{gearing.Name} fitted`)
end

function handlers.BuyCosmetic(player: Player, carId: string, groupId: any, optionId: any)
	if typeof(groupId) ~= "string" or typeof(optionId) ~= "string" then
		return result(player, carId, false, "Unknown part")
	end
	local group, option = Tuning.GetCosmetic(groupId, optionId)
	if not group or not option then
		return result(player, carId, false, "Unknown part")
	end
	local data = PlayerData.Get(player) :: any
	if (carTune(data, carId).Cosmetic[group.Id] or "Stock") == option.Id then
		return result(player, carId, false, `Already fitted: {option.Name}`)
	end
	if data.Cash < option.Price then
		return result(player, carId, false, "Not enough cash")
	end
	save(player, carId, function(tune, d)
		if d.Cash >= option.Price then
			d.Cash -= option.Price
			tune.Cosmetic[group.Id] = if option.Id == "Stock" then nil else option.Id
		end
	end)
	return result(player, carId, true, `{group.Name}: {option.Name}`)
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

-- Pops / bangs / burble tune: the first one costs PopTunePrice, re-mapping it after that is free.
function handlers.SetPopTune(player: Player, carId: string, settings: any)
	if not Tuning.PopTuneAllowed(carId) then
		return result(player, carId, false, "V10 and bigger engines can't take a pop tune")
	end
	local pop = Tuning.SanitizePopTune(settings)
	if not pop then
		return result(player, carId, false, "Bad pop tune")
	end
	local data = PlayerData.Get(player) :: any
	local hadTune = carTune(data, carId).PopTune ~= nil
	local price = if hadTune then 0 else Tuning.PopTunePrice
	if data.Cash < price then
		return result(player, carId, false, "Not enough cash")
	end
	save(player, carId, function(t, d)
		if d.Cash >= price then
			d.Cash -= price
			t.PopTune = pop
		end
	end)
	return result(player, carId, true, `{pop.Pattern} tune flashed`)
end

-- Flame kit: the first fit costs Tuning.FlameKitPrice, re-tuning it after that is free.
function handlers.SetFlameKit(player: Player, carId: string, settings: any)
	local kit = Tuning.SanitizeFlameKit(settings)
	if not kit then
		return result(player, carId, false, "Bad flame kit")
	end
	local data = PlayerData.Get(player) :: any
	local hadKit = carTune(data, carId).FlameKit ~= nil
	local price = if hadKit then 0 else Tuning.FlameKitPrice
	if data.Cash < price then
		return result(player, carId, false, "Not enough cash")
	end
	save(player, carId, function(t, d)
		if d.Cash >= price then
			d.Cash -= price
			t.FlameKit = kit
		end
	end)
	return result(player, carId, true, if hadKit then "Flame kit re-tuned" else "Flame kit fitted")
end

function handlers.StockFlameKit(player: Player, carId: string)
	save(player, carId, function(t)
		t.FlameKit = nil
	end)
	return result(player, carId, true, "Flame kit removed")
end

-- Back to stock (free, no refund): the pop tune, a staged part, or the induction kit.
function handlers.StockPopTune(player: Player, carId: string)
	save(player, carId, function(t)
		t.PopTune = nil
	end)
	return result(player, carId, true, "Pop tune removed: stock map")
end

function handlers.StockStage(player: Player, carId: string, slotId: any)
	if typeof(slotId) ~= "string" then
		return result(player, carId, false, "Unknown part")
	end
	save(player, carId, function(t)
		t.Stages[slotId] = nil
	end)
	return result(player, carId, true, "Back to stock")
end

function handlers.StockKit(player: Player, carId: string)
	save(player, carId, function(t)
		t.InductionType = nil
		t.Stages.Induction = nil
	end)
	return result(player, carId, true, "Factory induction back on")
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
		local blocked = garageBlocked(player, carId)
		if blocked then
			return result(player, carId, false, blocked)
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
