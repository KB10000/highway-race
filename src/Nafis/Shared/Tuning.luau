--!strict
-- Tuning shop rules (Nafis spec 2026-11-12, docs/tuning-spec-2026-11-12.md), shared by the
-- server (validation, applying) and the shop UI. Pure data + pure functions, no remotes.
--
-- Server remote ReplicatedStorage.Nafis.Remotes.Nafis_Tuning (RemoteFunction):
--   ("Get", carId)                                -> TuneState
--   ("BuyStage", carId, slotId)                   -> { Ok, Message, State }  next stage of a slot
--   ("BuyExhaust", carId, componentId, optionId)  -> { Ok, Message, State }  one exhaust component
--   ("SetSound", carId, loud, pops)               -> { Ok, Message, State }  0..1 sliders
--   ("BuyKit", carId, kitId)                      -> next stage of an induction kit (swaps kits)
--   ("SetGearing", carId, gearingId)              -> Stock | Short | Long | CloseRatio
--   ("BuyCosmetic", carId, groupId, optionId)     -> Underglow / Headlights / BrakeLights / Rims / Tint / Interior
--
-- Exhaust: every car has its real layout (how many downpipes or headers, cats, resonators,
-- mufflers). Each component type has options (Stock, Delete, aftermarket parts) with their own
-- loudness / rawness / pops; an option is fitted to every unit of that component on the car
-- (price x count). V10 / V12 cars only get one full aftermarket system (Nafis's earlier rule).
-- Performance: slots with stages 0..4 (engine, turbo / supercharger / cams, intercooler, fuel,
-- intake, transmission slots, chassis, nitrous); each only where it makes sense for the car.

local CarConfig = require(script.Parent.CarConfig)
local EngineBanks = require(script.Parent.EngineBanks)
local Rigs = require(script.Parent.Rigs)

local Tuning = {}

Tuning.MaxStage = 4
-- All acceleration gains together: a fully maxed car gets about x1.45, so a tuned starter car
-- stays behind a stock car two tiers up.
local ACCEL_SCALE = 0.78

------------------------------------------------------------------------------------------------
-- Exhaust

export type ExhaustOption = {
	Id: string,
	Name: string,
	Explain: string,
	Loud: number, -- loudness added per component type (summed, capped at 1)
	Raw: number, -- rasp / less muffling
	Pops: number, -- crackle headroom
	PriceFactor: number, -- per unit: car price x factor
}

export type ExhaustComponent = {
	Id: string,
	Name: string,
	Explain: string,
	Options: { ExhaustOption },
}

local STOCK = { Id = "Stock", Name = "Stock", Explain = "Factory part.", Loud = 0, Raw = 0, Pops = 0, PriceFactor = 0 }

-- Component types, in order along the exhaust (front to back).
local COMPONENTS: { [string]: ExhaustComponent } = {
	Downpipe = {
		Id = "Downpipe",
		Name = "Downpipe",
		Explain = "Pipe straight after the turbo. A bigger one lets the turbo breathe: more spool and whoosh.",
		Options = {
			STOCK,
			{
				Id = "Catted",
				Name = "Catted downpipe",
				Explain = "Wider pipe, keeps a small cat.",
				Loud = 0.08,
				Raw = 0.1,
				Pops = 0.1,
				PriceFactor = 0.012,
			},
			{
				Id = "Catless",
				Name = "Catless downpipe",
				Explain = "Wide open pipe: loud, raw, crackly.",
				Loud = 0.16,
				Raw = 0.2,
				Pops = 0.25,
				PriceFactor = 0.015,
			},
		},
	},
	Headers = {
		Id = "Headers",
		Name = "Headers",
		Explain = "Pipes from each cylinder. Tuned headers sharpen the engine's voice.",
		Options = {
			STOCK,
			{
				Id = "Shorty",
				Name = "Shorty headers",
				Explain = "A bit more bark.",
				Loud = 0.06,
				Raw = 0.12,
				Pops = 0.05,
				PriceFactor = 0.012,
			},
			{
				Id = "LongTube",
				Name = "Long-tube headers",
				Explain = "Full race headers: a sharper, louder howl.",
				Loud = 0.12,
				Raw = 0.22,
				Pops = 0.1,
				PriceFactor = 0.02,
			},
		},
	},
	PrimaryCat = {
		Id = "PrimaryCat",
		Name = "Primary cat",
		Explain = "The first catalytic converter, right after the headers. Cleans the exhaust and muffles it a little.",
		Options = {
			STOCK,
			{
				Id = "HighFlow",
				Name = "High-flow primary cat",
				Explain = "Aftermarket 200-cell cat: breathes better, a bit louder.",
				Loud = 0.07,
				Raw = 0.08,
				Pops = 0.12,
				PriceFactor = 0.01,
			},
			{
				Id = "Delete",
				Name = "Primary cat delete",
				Explain = "Test pipe instead of the cat: louder, harsher, lots of pops.",
				Loud = 0.14,
				Raw = 0.14,
				Pops = 0.3,
				PriceFactor = 0.006,
			},
		},
	},
	SecondaryCat = {
		Id = "SecondaryCat",
		Name = "Secondary cat",
		Explain = "The second converter / particulate filter under the floor. Quiets and smooths the sound.",
		Options = {
			STOCK,
			{
				Id = "HighFlow",
				Name = "High-flow secondary cat",
				Explain = "Freer-flowing: a little louder and crisper.",
				Loud = 0.05,
				Raw = 0.05,
				Pops = 0.08,
				PriceFactor = 0.008,
			},
			{
				Id = "Delete",
				Name = "Secondary cat delete",
				Explain = "Straight pipe where the second cat was: louder, more crackle.",
				Loud = 0.1,
				Raw = 0.1,
				Pops = 0.2,
				PriceFactor = 0.005,
			},
		},
	},
	MidPipe = {
		Id = "MidPipe",
		Name = "Mid pipe",
		Explain = "Joins the two sides of the exhaust under the car. Its shape changes the tone.",
		Options = {
			STOCK,
			{
				Id = "XPipe",
				Name = "X-pipe",
				Explain = "Crossover that blends both banks: smoother, raspier, higher-pitched.",
				Loud = 0.05,
				Raw = 0.12,
				Pops = 0.05,
				PriceFactor = 0.008,
			},
			{
				Id = "HPipe",
				Name = "H-pipe",
				Explain = "Balance pipe: deeper, burblier muscle-car tone.",
				Loud = 0.06,
				Raw = 0.04,
				Pops = 0.1,
				PriceFactor = 0.008,
			},
		},
	},
	Resonator = {
		Id = "Resonator",
		Name = "Resonator",
		Explain = "Cancels drone at cruise. Removing it adds rasp.",
		Options = {
			STOCK,
			{
				Id = "Delete",
				Name = "Resonator delete",
				Explain = "Raspier, some highway drone.",
				Loud = 0.1,
				Raw = 0.3,
				Pops = 0.05,
				PriceFactor = 0.006,
			},
		},
	},
	Muffler = {
		Id = "Muffler",
		Name = "Muffler",
		Explain = "The big silencer at the back. Biggest effect on how loud the car is.",
		Options = {
			STOCK,
			{
				Id = "Sport",
				Name = "Sport muffler",
				Explain = "Deeper and louder, still civil.",
				Loud = 0.18,
				Raw = 0.08,
				Pops = 0.1,
				PriceFactor = 0.012,
			},
			{
				Id = "Valved",
				Name = "Valved titanium",
				Explain = "Quiet when cruising, screams when you floor it.",
				Loud = 0.26,
				Raw = 0.14,
				Pops = 0.2,
				PriceFactor = 0.025,
			},
			{
				Id = "Race",
				Name = "Race muffler",
				Explain = "Loud, hard-edged race tone.",
				Loud = 0.32,
				Raw = 0.18,
				Pops = 0.25,
				PriceFactor = 0.018,
			},
			{
				Id = "Delete",
				Name = "Muffler delete",
				Explain = "Straight pipe out the back: the loudest you can go.",
				Loud = 0.42,
				Raw = 0.25,
				Pops = 0.35,
				PriceFactor = 0.008,
			},
		},
	},
}
Tuning.ExhaustComponents = COMPONENTS
local COMPONENT_ORDER = { "Downpipe", "Headers", "PrimaryCat", "SecondaryCat", "MidPipe", "Resonator", "Muffler" }

-- Whole system, on every car: Stock = the separate parts above; a cat-back system replaces the
-- mid pipe, resonators and mufflers; a full straight pipe replaces everything after the engine.
local SYSTEM: ExhaustComponent = {
	Id = "System",
	Name = "Full exhaust",
	Explain = "Replace the whole exhaust at once instead of part by part.",
	Options = {
		STOCK,
		{
			Id = "CatBack",
			Name = "Cat-back race system",
			Explain = "Titanium pipes and race mufflers from the cats back: loud, sharp, full of pops.",
			Loud = 0.5,
			Raw = 0.4,
			Pops = 0.5,
			PriceFactor = 0.045,
		},
		{
			Id = "StraightPipe",
			Name = "Full straight pipe",
			Explain = "Every cat, resonator and muffler deleted: the loudest car on the map. Heard from blocks away.",
			Loud = 1,
			Raw = 0.85,
			Pops = 0.9,
			PriceFactor = 0.03,
		},
	},
}
-- Parts a cat-back system replaces (they stop counting for the sound while it is fitted).
local CATBACK_REPLACES = { MidPipe = true, Resonator = true, Muffler = true }

-- Real exhaust layouts (component -> count), from each real car's stock system. Turbo cars have
-- downpipes, NA / supercharged cars headers. Researched 2026-11-12; see docs/car-roster.md.
local LAYOUTS: { [string]: { [string]: number } } = {
	-- Turbo cars: the primary cat sits in the downpipe (a catless downpipe is the aftermarket part).
	TLS = { Downpipe = 1, SecondaryCat = 1, MidPipe = 1, Resonator = 1, Muffler = 1 },
	ElantisN = { Downpipe = 1, SecondaryCat = 1, MidPipe = 1, Resonator = 1, Muffler = 1 },
	CivixR = { Downpipe = 1, SecondaryCat = 1, MidPipe = 1, Resonator = 1, Muffler = 1 },
	MercC3 = { Downpipe = 1, SecondaryCat = 1, MidPipe = 1, Resonator = 1, Muffler = 2 },
	AvdiS5 = { Headers = 2, PrimaryCat = 2, MidPipe = 1, Resonator = 2, Muffler = 2 },
	BmvM44 = { Downpipe = 1, SecondaryCat = 1, MidPipe = 1, Resonator = 1, Muffler = 2 },
	KamriTRS = { Headers = 2, PrimaryCat = 2, SecondaryCat = 1, MidPipe = 1, Resonator = 1, Muffler = 2 },
	NissonZed = { Downpipe = 2, SecondaryCat = 2, MidPipe = 1, Resonator = 2, Muffler = 2 },
	Stallion = { Headers = 2, PrimaryCat = 2, MidPipe = 1, Muffler = 2 },
	BmvM3 = { Downpipe = 2, SecondaryCat = 2, MidPipe = 1, Resonator = 1, Muffler = 2 },
	Suprema = { Downpipe = 1, SecondaryCat = 1, MidPipe = 1, Resonator = 1, Muffler = 1 },
	MercK63Coupe = { Downpipe = 2, SecondaryCat = 2, MidPipe = 1, Resonator = 2, Muffler = 2 },

	AvdiRS3 = { Downpipe = 1, SecondaryCat = 1, MidPipe = 1, Resonator = 1, Muffler = 2 },
	Porshe991 = { Downpipe = 2, SecondaryCat = 2, Muffler = 2 },
	CorvettZR1 = { Headers = 2, PrimaryCat = 2, Muffler = 1 },
	NissonGTX = { Downpipe = 2, SecondaryCat = 2, MidPipe = 1, Resonator = 1, Muffler = 2 },
	AvdiR8 = { Headers = 2, PrimaryCat = 2, SecondaryCat = 2, Muffler = 1 },
	Hurricane = { Headers = 2, PrimaryCat = 2, Muffler = 1 },
	Ferrara812 = { Headers = 2, PrimaryCat = 2, SecondaryCat = 2, MidPipe = 1, Muffler = 2 },
	McLaronP1 = { Downpipe = 2, SecondaryCat = 2, Muffler = 1 },
	Chyron = { Downpipe = 4, SecondaryCat = 2, Muffler = 2 },
	Bastion = { Headers = 2, PrimaryCat = 2, MidPipe = 1, Resonator = 1, Muffler = 2 },
}

-- Every car now gets its real parts plus the whole-system choice (the old V10 / V12-only
-- package is gone); kept so older UI code still works.
function Tuning.UsesExhaustPackage(_vehicleId: string): boolean
	return false
end

export type LayoutEntry = { Component: ExhaustComponent, Count: number }

-- The car's exhaust components front to back with their counts, then the whole-system choice.
function Tuning.ExhaustLayout(vehicleId: string): { LayoutEntry }
	local counts = LAYOUTS[vehicleId] or { SecondaryCat = 1, Resonator = 1, Muffler = 1 }
	local out = {}
	for _, id in COMPONENT_ORDER do
		local n = counts[id]
		if n and n > 0 then
			table.insert(out, { Component = COMPONENTS[id], Count = n })
		end
	end
	table.insert(out, { Component = SYSTEM, Count = 1 })
	return out
end

function Tuning.GetExhaust(
	vehicleId: string,
	componentId: string,
	optionId: string
): (ExhaustComponent?, ExhaustOption?, number)
	for _, entry in Tuning.ExhaustLayout(vehicleId) do
		if entry.Component.Id == componentId then
			for _, option in entry.Component.Options do
				if option.Id == optionId then
					return entry.Component, option, entry.Count
				end
			end
			return entry.Component, nil, entry.Count
		end
	end
	return nil, nil, 0
end

local function roundPrice(n: number): number
	return math.max(250, math.floor(n / 50 + 0.5) * 50)
end

local function carPrice(vehicleId: string): number
	local v = CarConfig.Vehicles[vehicleId]
	return if v then v.Price else 0
end

-- Price of fitting an option to every unit of that component on this car (Stock is free).
function Tuning.ExhaustPrice(vehicleId: string, option: ExhaustOption, count: number): number
	if option.Id == "Stock" then
		return 0
	end
	return roundPrice(carPrice(vehicleId) * option.PriceFactor * count)
end

------------------------------------------------------------------------------------------------
-- Staged performance slots

export type Slot = {
	Id: string,
	Name: string,
	Group: string, -- "Engine" | "Induction" | "Transmission" | "Chassis" | "Extras"
	Explain: string,
	Speed: number?, -- +fraction of top speed per stage (negative allowed)
	Accel: number?, -- +fraction of acceleration per stage
	Grip: number?,
	Brake: number?,
	Power: number?, -- +fraction of hp per stage (dyno)
	Loud: number?, -- +engine loudness per stage
	PriceFactor: number, -- stage price = car price x factor x stage
	Only: string?, -- "Turbo" | "Supercharged" | "NA" | "Forced" (turbo or supercharged)
}

local SLOTS: { Slot } = {
	{
		Id = "ECU",
		Name = "Engine tune (ECU)",
		Group = "Engine",
		Explain = "Remaps fuel, timing and boost limits.",
		Speed = 0.012,
		Accel = 0.02,
		Power = 0.04,
		PriceFactor = 0.04,
	},
	{
		Id = "Cams",
		Name = "Cams + valvetrain",
		Group = "Induction",
		Explain = "Naturally aspirated path: more lift, more revs, more power up top.",
		Speed = 0.015,
		Accel = 0.025,
		Power = 0.05,
		Loud = 0.04,
		PriceFactor = 0.05,
		Only = "NA",
	},
	{
		Id = "Intercooler",
		Name = "Intercooler",
		Group = "Induction",
		Explain = "Colder intake air: power stays up in long pulls.",
		Accel = 0.01,
		Power = 0.02,
		PriceFactor = 0.02,
		Only = "Forced",
	},
	{
		Id = "Intake",
		Name = "Intake",
		Group = "Engine",
		Explain = "Freer-flowing intake: a little power and more induction noise.",
		Speed = 0.006,
		Accel = 0.01,
		Power = 0.015,
		Loud = 0.02,
		PriceFactor = 0.02,
	},
	{
		Id = "Fuel",
		Name = "Fuel system",
		Group = "Engine",
		Explain = "Bigger injectors and pump so the engine can make the power.",
		Accel = 0.01,
		Power = 0.02,
		PriceFactor = 0.025,
	},
	{
		Id = "Clutch",
		Name = "Clutch",
		Group = "Transmission",
		Explain = "Holds more torque: harder launches.",
		Accel = 0.012,
		PriceFactor = 0.02,
	},
	{
		Id = "Gearbox",
		Name = "Gearbox",
		Group = "Transmission",
		Explain = "Faster shifts, less time off the power.",
		Accel = 0.012,
		PriceFactor = 0.03,
	},
	{
		Id = "FinalDrive",
		Name = "Final drive",
		Group = "Transmission",
		Explain = "Shorter gearing: quicker acceleration, slightly lower top speed.",
		Speed = -0.006,
		Accel = 0.02,
		PriceFactor = 0.015,
	},
	{
		Id = "Differential",
		Name = "Limited-slip diff",
		Group = "Transmission",
		Explain = "Puts power down out of corners.",
		Accel = 0.006,
		Grip = 0.015,
		PriceFactor = 0.02,
	},
	{
		Id = "Tyres",
		Name = "Tyres",
		Group = "Chassis",
		Explain = "Stickier rubber: more grip in corners.",
		Grip = 0.035,
		PriceFactor = 0.025,
	},
	{
		Id = "Suspension",
		Name = "Suspension",
		Group = "Chassis",
		Explain = "Stiffer and lower: sharper steering.",
		Grip = 0.025,
		PriceFactor = 0.03,
	},
	{
		Id = "Brakes",
		Name = "Brakes",
		Group = "Chassis",
		Explain = "Bigger brakes: stop shorter.",
		Brake = 0.05,
		PriceFactor = 0.02,
	},
	{
		Id = "Weight",
		Name = "Weight reduction",
		Group = "Chassis",
		Explain = "Carbon parts, lighter car: quicker everywhere.",
		Accel = 0.012,
		Grip = 0.008,
		PriceFactor = 0.04,
	},
	{
		Id = "Nitrous",
		Name = "Nitrous",
		Group = "Extras",
		Explain = "Bigger nitrous shots for your boost button.",
		Accel = 0.006,
		PriceFactor = 0.03,
	},
}

local function induction(vehicleId: string): string
	local v = CarConfig.Vehicles[vehicleId]
	local ind = v and (v :: any).Real and (v :: any).Real.Induction or "NA"
	if ind == "Supercharged" then
		return "Supercharged"
	elseif ind == "NA" then
		return "NA"
	end
	return "Turbo" -- Turbo, TwinTurbo, QuadTurbo, hybrid twin-turbo
end
Tuning.Induction = induction

-- Slots this car can take, in shop order. `kit` = the fitted induction kit type (see below) so
-- an NA car with a turbo kit gets an intercooler slot and loses the cams slot.
function Tuning.SlotsFor(vehicleId: string, kit: string?): { Slot }
	local ind = induction(vehicleId)
	if kit then
		ind = if kit == "NA" then "NA" elseif kit == "Supercharger" then "Supercharged" else "Turbo"
	end
	local out = {}
	for _, slot in SLOTS do
		local only = slot.Only
		if only == nil or only == ind or (only == "Forced" and ind ~= "NA") then
			table.insert(out, slot)
		end
	end
	return out
end

function Tuning.GetSlot(vehicleId: string, slotId: string, kit: string?): Slot?
	for _, slot in Tuning.SlotsFor(vehicleId, kit) do
		if slot.Id == slotId then
			return slot
		end
	end
	return nil
end

-- Price of `stage` (1..4) of a slot, or nil past max.
function Tuning.StagePrice(vehicleId: string, slot: Slot, stage: number): number?
	if stage < 1 or stage > Tuning.MaxStage or not CarConfig.Vehicles[vehicleId] then
		return nil
	end
	return roundPrice(carPrice(vehicleId) * slot.PriceFactor * stage)
end

------------------------------------------------------------------------------------------------
-- Forced induction kits (Nafis 2026-11-15): supercharger, single turbo or twin turbo, stages 1-4
-- each. The car's factory type is already fitted at stage 0; switching type fits a conversion
-- kit (its first stage costs extra) and starts that kit's stages from 1. Stage stored in
-- Stages.Induction, type in CarTune.InductionType (nil = factory).

export type InductionKit = {
	Id: string,
	Name: string,
	Explain: string,
	Speed: number,
	Accel: number,
	Power: number,
	Loud: number,
	PriceFactor: number,
}

local KITS: { InductionKit } = {
	{
		Id = "Supercharger",
		Name = "Supercharger",
		Explain = "Belt-driven blower: instant boost with no lag and a rising whine. Each stage is a smaller pulley.",
		Speed = 0.012,
		Accel = 0.032,
		Power = 0.07,
		Loud = 0.05,
		PriceFactor = 0.06,
	},
	{
		Id = "SingleTurbo",
		Name = "Single turbo",
		Explain = "One big turbo: a little lag, then a big hit of power, spool whistle and blow-off.",
		Speed = 0.015,
		Accel = 0.03,
		Power = 0.08,
		Loud = 0.05,
		PriceFactor = 0.065,
	},
	{
		Id = "TwinTurbo",
		Name = "Twin turbo",
		Explain = "Two smaller turbos: quicker spool and the most power, with a fluttery twin whoosh.",
		Speed = 0.016,
		Accel = 0.034,
		Power = 0.09,
		Loud = 0.06,
		PriceFactor = 0.075,
	},
}
Tuning.InductionKits = KITS
local CONVERSION_FACTOR = 0.1 -- extra on stage 1 when switching to a kit the car didn't have

-- The car's factory induction as a kit id ("NA" when naturally aspirated).
function Tuning.FactoryKit(vehicleId: string): string
	local v = CarConfig.Vehicles[vehicleId]
	local ind = v and (v :: any).Real and (v :: any).Real.Induction or "NA"
	if ind == "Supercharged" then
		return "Supercharger"
	elseif ind == "Turbo" then
		return "SingleTurbo"
	elseif ind == "NA" then
		return "NA"
	end
	return "TwinTurbo" -- TwinTurbo, QuadTurbo
end

function Tuning.GetKit(kitId: string): InductionKit?
	for _, kit in KITS do
		if kit.Id == kitId then
			return kit
		end
	end
	return nil
end

-- Price of `stage` (1..4) of a kit on this car (stage 1 of a conversion includes the kit).
function Tuning.KitPrice(vehicleId: string, kitId: string, stage: number): number?
	local kit = Tuning.GetKit(kitId)
	if not kit or stage < 1 or stage > Tuning.MaxStage or not CarConfig.Vehicles[vehicleId] then
		return nil
	end
	local price = carPrice(vehicleId) * kit.PriceFactor * stage
	if stage == 1 and kitId ~= Tuning.FactoryKit(vehicleId) then
		price += carPrice(vehicleId) * CONVERSION_FACTOR
	end
	return roundPrice(price)
end

------------------------------------------------------------------------------------------------
-- Gearing (one choice, not staged), labelled by what it does.

export type Gearing = { Id: string, Name: string, Explain: string, Speed: number, Accel: number, PriceFactor: number }

local GEARINGS: { Gearing } = {
	{ Id = "Stock", Name = "Stock gearing", Explain = "Factory ratios.", Speed = 0, Accel = 0, PriceFactor = 0 },
	{
		Id = "Short",
		Name = "Short gears",
		Explain = "Quicker acceleration, lower top speed. Best for the city.",
		Speed = -0.04,
		Accel = 0.06,
		PriceFactor = 0.02,
	},
	{
		Id = "Long",
		Name = "Long gears",
		Explain = "Higher top speed, slower off the line. Best for the highway.",
		Speed = 0.05,
		Accel = -0.04,
		PriceFactor = 0.02,
	},
	{
		Id = "CloseRatio",
		Name = "Close-ratio race box",
		Explain = "Gears packed close together: stays in the power band, small top-speed cost.",
		Speed = -0.015,
		Accel = 0.045,
		PriceFactor = 0.035,
	},
}
Tuning.Gearings = GEARINGS

function Tuning.GetGearing(id: string): Gearing?
	for _, g in GEARINGS do
		if g.Id == id then
			return g
		end
	end
	return nil
end

function Tuning.GearingPrice(vehicleId: string, gearing: Gearing): number
	return if gearing.PriceFactor == 0 then 0 else roundPrice(carPrice(vehicleId) * gearing.PriceFactor)
end

------------------------------------------------------------------------------------------------
-- Cosmetics: LEDs, rims, window tint, interior. Paint colours and finishes (gloss, matte,
-- metallic...) stay in Abdur's paint shop.

export type CosmeticOption = { Id: string, Name: string, Color: Color3?, Price: number }
export type CosmeticGroup = { Id: string, Name: string, Explain: string, Options: { CosmeticOption } }

local function colors(list: { { any } }, price: number, stockName: string?): { CosmeticOption }
	local out: { CosmeticOption } = { { Id = "Stock", Name = stockName or "Stock", Price = 0 } }
	for _, entry in list do
		table.insert(out, { Id = entry[1], Name = entry[2], Color = entry[3], Price = price })
	end
	return out
end

local COSMETICS: { CosmeticGroup } = {
	{
		Id = "Underglow",
		Name = "Underglow LEDs",
		Explain = "Neon light under the car.",
		Options = colors({
			{ "Cyan", "Cyan", Color3.fromRGB(0, 230, 255) },
			{ "Purple", "Purple", Color3.fromRGB(170, 60, 255) },
			{ "Red", "Red", Color3.fromRGB(255, 30, 40) },
			{ "Green", "Green", Color3.fromRGB(40, 255, 90) },
			{ "Pink", "Pink", Color3.fromRGB(255, 70, 190) },
			{ "White", "White", Color3.fromRGB(240, 245, 255) },
			{ "Gold", "Gold", Color3.fromRGB(255, 190, 40) },
		}, 2500),
	},
	{
		Id = "Headlights",
		Name = "Headlight LEDs",
		Explain = "Colour of the headlights.",
		Options = colors({
			{ "IceWhite", "Ice white", Color3.fromRGB(215, 235, 255) },
			{ "Xenon", "Xenon blue", Color3.fromRGB(150, 190, 255) },
			{ "Yellow", "Rally yellow", Color3.fromRGB(255, 215, 90) },
			{ "Purple", "Purple", Color3.fromRGB(190, 120, 255) },
		}, 1500),
	},
	{
		-- Drawn by the clients (Abdur/Shared/BrakeColour): stock is the normal red.
		Id = "BrakeLights",
		Name = "Brake light colour",
		Explain = "Colour of the tail and brake lights.",
		Options = colors({
			{ "Blue", "Blue", Color3.fromRGB(15, 55, 255) },
			{ "Cyan", "Cyan", Color3.fromRGB(0, 215, 255) },
			{ "Purple", "Purple", Color3.fromRGB(150, 40, 255) },
			{ "Pink", "Pink", Color3.fromRGB(255, 50, 170) },
			{ "Green", "Green", Color3.fromRGB(30, 255, 80) },
			{ "Gold", "Gold", Color3.fromRGB(255, 170, 20) },
			{ "White", "White", Color3.fromRGB(235, 240, 255) },
		}, 1500, "Stock red"),
	},
	{
		Id = "Rims",
		Name = "Rim colour",
		Explain = "Wheel finish.",
		Options = colors({
			{ "Black", "Gloss black", Color3.fromRGB(20, 20, 22) },
			{ "Gunmetal", "Gunmetal", Color3.fromRGB(70, 72, 78) },
			{ "Gold", "Gold", Color3.fromRGB(200, 160, 60) },
			{ "Bronze", "Bronze", Color3.fromRGB(140, 95, 50) },
			{ "White", "White", Color3.fromRGB(235, 235, 235) },
			{ "Red", "Red", Color3.fromRGB(190, 25, 30) },
		}, 2000),
	},
	{
		Id = "Tint",
		Name = "Window tint",
		Explain = "How dark the glass is.",
		Options = colors({
			{ "Light", "Light", Color3.fromRGB(60, 70, 80) },
			{ "Dark", "Dark", Color3.fromRGB(20, 22, 26) },
			{ "Limo", "Limo black", Color3.fromRGB(6, 6, 8) },
		}, 1200),
	},
	{
		Id = "Interior",
		Name = "Interior colour",
		Explain = "Seats and dashboard trim.",
		Options = colors({
			{ "Black", "Black leather", Color3.fromRGB(25, 25, 28) },
			{ "Red", "Red leather", Color3.fromRGB(150, 20, 25) },
			{ "Tan", "Tan leather", Color3.fromRGB(170, 120, 75) },
			{ "White", "White leather", Color3.fromRGB(225, 222, 215) },
			{ "Blue", "Blue Alcantara", Color3.fromRGB(30, 60, 140) },
		}, 1800),
	},
}
Tuning.Cosmetics = COSMETICS

function Tuning.GetCosmetic(groupId: string, optionId: string): (CosmeticGroup?, CosmeticOption?)
	for _, group in COSMETICS do
		if group.Id == groupId then
			for _, option in group.Options do
				if option.Id == optionId then
					return group, option
				end
			end
			return group, nil
		end
	end
	return nil, nil
end

export type Stats = { Speed: number, Accel: number, Grip: number, Brake: number, Power: number }

------------------------------------------------------------------------------------------------
-- Tune data, sound and applying

-- Saved per car. Exhaust maps component id -> option id (missing = Stock). Stages.Induction is
-- the induction kit's stage; InductionType the kit (nil = the car's factory type). Gearing and
-- Cosmetic (group id -> option id) missing = Stock.
export type CarTune = {
	Stages: { [string]: number },
	Exhaust: { [string]: string },
	Loud: number,
	Pops: number,
	InductionType: string?,
	Gearing: string?,
	Cosmetic: { [string]: string },
	PopTune: PopTune?,
	FlameKit: FlameKit?,
}

-- Pops / bangs / burble tune (Nafis 2026-11-24): the overrun map a real tuner writes. The
-- patterns are universal; the settings are what tuners actually adjust. Every car can take one.
--   Pattern  "Burble" soft low gurgle | "Crackle" fast light crackles | "Bangs" fewer, louder
--            gunshot bangs | "AntiLag" rally-style bangs that keep going (turbo flutter on top)
--   Aggr     0..1 how hard (ignition retard): loudness and how often
--   Duration seconds of overrun after lifting (the burble timer)
--   MinRpm / MaxRpm  rev window, fractions of redline (0..1), where it is allowed to pop
export type PopTune = { Pattern: string, Aggr: number, Duration: number, MinRpm: number, MaxRpm: number }

Tuning.PopPatterns = {
	{
		Id = "Burble",
		Name = "Burble",
		Explain = "Soft, deep gurgle and a few pops when you lift. The daily-driver tune.",
	},
	{ Id = "Crackle", Name = "Crackle", Explain = "Fast, light crackles like popcorn on every lift." },
	{ Id = "Bangs", Name = "Bangs", Explain = "Fewer but loud gunshot bangs, with flames at night." },
	{
		Id = "AntiLag",
		Name = "Anti-lag",
		Explain = "Rally-style bangs that keep firing off throttle. Loudest and most aggressive.",
	},
}
Tuning.PopTunePrice = 4500

-- Flame kit (Nafis 2026-11-26): exhaust flames for any car, bought once in the shop and then
-- customised for free. Flames fire with the car's pops / bangs (stock pops or the pop tune).
--   Length   0..1 short spit -> long flame dragged out behind the car
--   Size     0..1 thin -> fat fireball
--   Color    one of Tuning.FlameColors
--   Trigger  the "flame tune": "Pops" every crack | "Bangs" only the big bangs |
--            "Wild" every crack plus shots off the rev limiter
export type FlameKit = { Length: number, Size: number, Color: string, Trigger: string }
Tuning.FlameColors = {
	{ Id = "Classic", Name = "Classic", Rgb = { 255, 150, 50 } },
	{ Id = "Red", Name = "Red", Rgb = { 255, 35, 25 } },
	{ Id = "Blue", Name = "Blue", Rgb = { 80, 150, 255 } },
	{ Id = "Green", Name = "Green", Rgb = { 70, 255, 120 } },
	{ Id = "Purple", Name = "Purple", Rgb = { 180, 90, 255 } },
	{ Id = "Pink", Name = "Pink", Rgb = { 255, 90, 190 } },
	{ Id = "White", Name = "White hot", Rgb = { 235, 240, 255 } },
}
Tuning.FlameTriggers = {
	{ Id = "Pops", Name = "Every pop", Explain = "A flame with every crack and bang." },
	{ Id = "Bangs", Name = "Bangs only", Explain = "Only the big bangs throw fire: rarer, bigger." },
	{ Id = "Wild", Name = "Wild", Explain = "Every crack, and fire off the rev limiter too." },
}
Tuning.FlameKitPrice = 6000

-- A safe copy of a saved / requested flame kit, or nil (no kit).
function Tuning.SanitizeFlameKit(x: any): FlameKit?
	if type(x) ~= "table" then
		return nil
	end
	local function known(list: { any }, id: any, default: string): string
		for _, item in list do
			if item.Id == id then
				return id
			end
		end
		return default
	end
	local function num(v: any, default: number): number
		return if type(v) == "number" and v == v then math.clamp(v, 0, 1) else default
	end
	return {
		Length = num(x.Length, 0.4),
		Size = num(x.Size, 0.5),
		Color = known(Tuning.FlameColors, x.Color, "Classic"),
		Trigger = known(Tuning.FlameTriggers, x.Trigger, "Pops"),
	}
end

-- Every car can take a pop tune (Nafis 2026-11-26: "every car technically has pops and bangs,
-- burbles and tunes of every kind, you unlock it and customise it through the tune").
function Tuning.PopTuneAllowed(vehicleId: string): boolean
	return CarConfig.Vehicles[vehicleId] ~= nil
end

-- A safe copy of a saved / requested pop tune, or nil (stock: no tune).
function Tuning.SanitizePopTune(x: any): PopTune?
	if type(x) ~= "table" or type(x.Pattern) ~= "string" then
		return nil
	end
	local known = false
	for _, p in Tuning.PopPatterns do
		known = known or p.Id == x.Pattern
	end
	if not known then
		return nil
	end
	local function num(v: any, lo: number, hi: number, default: number): number
		return if type(v) == "number" and v == v then math.clamp(v, lo, hi) else default
	end
	local minRpm = num(x.MinRpm, 0.1, 0.9, 0.3)
	return {
		Pattern = x.Pattern,
		Aggr = num(x.Aggr, 0, 1, 0.6),
		Duration = num(x.Duration, 0.3, 4, 1.5),
		MinRpm = minRpm,
		MaxRpm = num(x.MaxRpm, minRpm + 0.1, 1, 0.9),
	}
end

function Tuning.Empty(): CarTune
	return { Stages = {}, Exhaust = {}, Loud = 1, Pops = 0.5, Cosmetic = {} }
end

-- The kit actually on the car ("NA" when nothing is fitted on an NA car).
function Tuning.EffectiveKit(vehicleId: string, tune: CarTune): string
	return tune.InductionType or Tuning.FactoryKit(vehicleId)
end

-- Stat multipliers from staged slots ({ [slotId] = stage }), plus, given a full tune, the
-- induction kit and the gearing.
function Tuning.StatMultipliers(vehicleId: string, stages: { [string]: number }, tune: CarTune?): Stats
	local kitId = if tune then Tuning.EffectiveKit(vehicleId, tune) else Tuning.FactoryKit(vehicleId)
	local m = { Speed = 1, Accel = 1, Grip = 1, Brake = 1, Power = 1 }
	for _, slot in Tuning.SlotsFor(vehicleId, kitId) do
		local s = math.clamp(stages[slot.Id] or 0, 0, Tuning.MaxStage)
		m.Speed += (slot.Speed or 0) * s
		m.Accel += (slot.Accel or 0) * s * ACCEL_SCALE
		m.Grip += (slot.Grip or 0) * s
		m.Brake += (slot.Brake or 0) * s
		m.Power += (slot.Power or 0) * s
	end
	local kit = Tuning.GetKit(kitId)
	if kit then
		local s = math.clamp(stages.Induction or 0, 0, Tuning.MaxStage)
		m.Speed += kit.Speed * s
		m.Accel += kit.Accel * s * ACCEL_SCALE
		m.Power += kit.Power * s
	end
	local gearing = tune and tune.Gearing and Tuning.GetGearing(tune.Gearing)
	if gearing then
		m.Speed += gearing.Speed
		m.Accel += gearing.Accel * ACCEL_SCALE
	end
	return m
end

-- Old saves: first version Exhaust = { Muffler = true, Resonator = true, Cat = true,
-- StraightPipe = true, FullSystem = true } and NA "Headers" stages; second version one "Cat"
-- part, a V10 / V12 "System = Race" package and Turbo / Supercharger stages. Map onto the new parts.
function Tuning.Migrate(vehicleId: string, saved: any): CarTune
	local t = Tuning.Empty()
	if type(saved) ~= "table" then
		return t
	end
	if type(saved.Stages) == "table" then
		for k, v in saved.Stages do
			if type(k) == "string" and type(v) == "number" then
				local key = if k == "Headers"
					then "Cams"
					elseif k == "Turbo" or k == "Supercharger" then "Induction"
					else k
				t.Stages[key] = math.max(t.Stages[key] or 0, math.clamp(math.floor(v), 0, Tuning.MaxStage))
			end
		end
	end
	if type(saved.Exhaust) == "table" then
		for k, v in saved.Exhaust do
			if type(v) == "string" then
				t.Exhaust[k] = v
			elseif v == true then
				if k == "Muffler" or k == "StraightPipe" then
					t.Exhaust.Muffler = "Delete"
				elseif k == "Resonator" then
					t.Exhaust.Resonator = "Delete"
				elseif k == "Cat" then
					t.Exhaust.Cat = "Delete"
				elseif k == "FullSystem" then
					t.Exhaust.System = "Race"
				end
			end
		end
	end
	if t.Exhaust.Cat then
		local cat = t.Exhaust.Cat
		t.Exhaust.Cat = nil
		local layout = LAYOUTS[vehicleId] or {}
		t.Exhaust[if layout.PrimaryCat then "PrimaryCat" else "SecondaryCat"] = cat
	end
	if t.Exhaust.System == "Race" then
		t.Exhaust.System = "CatBack"
	end
	-- Drop anything this car doesn't have.
	for componentId, optionId in t.Exhaust do
		local _, option = Tuning.GetExhaust(vehicleId, componentId, optionId)
		if not option then
			t.Exhaust[componentId] = nil
		end
	end
	if type(saved.InductionType) == "string" and Tuning.GetKit(saved.InductionType) then
		t.InductionType = if saved.InductionType == Tuning.FactoryKit(vehicleId) then nil else saved.InductionType
	end
	if Tuning.EffectiveKit(vehicleId, t) == "NA" then
		t.Stages.Induction = nil
	end
	if Tuning.PopTuneAllowed(vehicleId) then
		t.PopTune = Tuning.SanitizePopTune(saved.PopTune)
	end
	t.FlameKit = Tuning.SanitizeFlameKit(saved.FlameKit)
	if type(saved.Gearing) == "string" and Tuning.GetGearing(saved.Gearing) and saved.Gearing ~= "Stock" then
		t.Gearing = saved.Gearing
	end
	if type(saved.Cosmetic) == "table" then
		for groupId, optionId in saved.Cosmetic do
			if type(groupId) == "string" and type(optionId) == "string" then
				local _, option = Tuning.GetCosmetic(groupId, optionId)
				if option and option.Id ~= "Stock" then
					t.Cosmetic[groupId] = optionId
				end
			end
		end
	end
	t.Loud = math.clamp(tonumber(saved.Loud) or t.Loud, 0, 1)
	t.Pops = math.clamp(tonumber(saved.Pops) or t.Pops, 0, 1)
	return t
end

export type SoundMod = { Loud: number, Raw: number, PopsMax: number }

-- What the exhaust + staged parts unlock for the sound. The player's sliders (0..1) then pick
-- how much of Loud and PopsMax to use; a stock car has no headroom. A cat-back system replaces
-- the mid pipe / resonators / mufflers; a full straight pipe replaces the whole exhaust.
function Tuning.SoundMod(
	vehicleId: string,
	exhaust: { [string]: string },
	stages: { [string]: number },
	kitId: string?
): SoundMod
	local mod = { Loud = 0, Raw = 0, PopsMax = 0 }
	local system = exhaust.System or "Stock"
	for _, entry in Tuning.ExhaustLayout(vehicleId) do
		local id = entry.Component.Id
		local skip = (system == "StraightPipe" and id ~= "System") or (system == "CatBack" and CATBACK_REPLACES[id])
		if not skip then
			local _, option = Tuning.GetExhaust(vehicleId, id, exhaust[id] or "Stock")
			if option then
				mod.Loud += option.Loud
				mod.Raw += option.Raw
				mod.PopsMax += option.Pops
			end
		end
	end
	local kit = kitId or Tuning.FactoryKit(vehicleId)
	for _, slot in Tuning.SlotsFor(vehicleId, kit) do
		mod.Loud += (slot.Loud or 0) * math.clamp(stages[slot.Id] or 0, 0, Tuning.MaxStage)
	end
	local kitDef = Tuning.GetKit(kit)
	if kitDef then
		mod.Loud += kitDef.Loud * math.clamp(stages.Induction or 0, 0, Tuning.MaxStage)
	end
	mod.Loud = math.min(mod.Loud, 1)
	mod.Raw = math.min(mod.Raw, 1)
	mod.PopsMax = math.min(mod.PopsMax, 1)
	return mod
end

-- Loudness in dB (at full throttle, a few metres behind the car): the engine family's stock
-- level plus up to +24 dB from the exhaust. Families from EngineBanks.Cars.
local FAMILY_DB = {
	I4T = 90,
	I5T = 93,
	I6T = 92,
	V6 = 91,
	V6TT = 93,
	V6SC = 94,
	V8 = 98,
	V8TT = 97,
	F6 = 97,
	V10 = 102,
	V12 = 103,
	W16 = 96,
}
function Tuning.Decibels(vehicleId: string, loud: number): number
	local family = EngineBanks.Cars[vehicleId]
	local base = family and FAMILY_DB[family] or 92
	return math.floor(base + 24 * math.clamp(loud, 0, 1) + 0.5)
end

-- How far (studs) the engine can be heard: ~250 studs for a stock 90 dB car, doubling every
-- +6 dB, capped at 3,000 (a straight-piped V12 is heard from the hoods).
function Tuning.AudibleRange(db: number): number
	return math.clamp(250 * 2 ^ ((db - 90) / 6), 200, 3000)
end

-- Cosmetics onto the car model (server): underglow light, headlight / rim / glass / interior colours.
local function partsNamed(car: Instance, name: string): { BasePart }
	local out = {}
	for _, d in car:GetDescendants() do
		if d.Name == name and d:IsA("BasePart") then
			table.insert(out, d)
		end
	end
	return out
end

local function cosmeticColor(tune: CarTune, groupId: string): Color3?
	local _, option = Tuning.GetCosmetic(groupId, tune.Cosmetic[groupId] or "Stock")
	return option and option.Color
end

function Tuning.ApplyCosmetics(car: Instance, tune: CarTune)
	-- Remember each part's stock colour once so "Stock" can put it back.
	local function paint(name: string, color: Color3?)
		for _, part in partsNamed(car, name) do
			local stock = part:GetAttribute("StockColor")
			if typeof(stock) ~= "Color3" then
				part:SetAttribute("StockColor", part.Color)
				stock = part.Color
			end
			part.Color = color or stock :: Color3
		end
	end
	for _, look in { "Headlights", "Rims", "Tint", "Interior" } do
		for _, name in Rigs.LookParts(car, look) do
			paint(name, cosmeticColor(tune, look))
		end
	end
	if Rigs.Get(car) then -- a rig lights its own lamps (Client/Rig/RigLights)
		car:SetAttribute("CosHeadlights", cosmeticColor(tune, "Headlights"))
	end
	car:SetAttribute("CosBrakeLights", cosmeticColor(tune, "BrakeLights"))
	local glowColor = cosmeticColor(tune, "Underglow")
	local root = (car :: any).PrimaryPart or car:FindFirstChild("Chassis", true)
	if root and root:IsA("BasePart") then
		local light = root:FindFirstChild("CosUnderglow") :: PointLight?
		if glowColor then
			if not light then
				local new = Instance.new("PointLight")
				new.Name = "CosUnderglow"
				new.Range = 16
				new.Brightness = 3
				new.Shadows = false
				new.Parent = root
				light = new
			end
			(light :: PointLight).Color = glowColor
		elseif light then
			light:Destroy()
		end
	end
end

-- Write a car's tune onto its model (server, at spawn and after a purchase):
-- TuneSpeed / TuneAccel / TuneGrip / TuneBrake / TunePower = multipliers,
-- TuneInduction = fitted kit ("NA" | "Supercharger" | "SingleTurbo" | "TwinTurbo"),
-- TuneTurbo / TuneSupercharger = kit stage (sound layers), SndLoud / SndRaw / SndPops = 0..1,
-- SndDb = loudness in dB, SndRange = audible distance in studs; cosmetics onto the parts.
function Tuning.ApplyToCar(car: Instance, vehicleId: string, tune: CarTune?)
	local t = tune or Tuning.Empty()
	local m = Tuning.StatMultipliers(vehicleId, t.Stages, t)
	car:SetAttribute("TuneSpeed", m.Speed)
	car:SetAttribute("TuneAccel", m.Accel)
	car:SetAttribute("TuneGrip", m.Grip)
	car:SetAttribute("TuneBrake", m.Brake)
	car:SetAttribute("TunePower", m.Power)
	local kit = Tuning.EffectiveKit(vehicleId, t)
	local stage = t.Stages.Induction or 0
	car:SetAttribute("TuneInduction", kit)
	car:SetAttribute("TuneTurbo", if kit == "SingleTurbo" or kit == "TwinTurbo" then stage else 0)
	car:SetAttribute("TuneSupercharger", if kit == "Supercharger" then stage else 0)
	car:SetAttribute("TuneNitrous", t.Stages.Nitrous or 0)
	local mod = Tuning.SoundMod(vehicleId, t.Exhaust, t.Stages, kit)
	local loud = mod.Loud * math.clamp(t.Loud, 0, 1)
	car:SetAttribute("SndLoud", loud)
	car:SetAttribute("SndRaw", mod.Raw)
	car:SetAttribute("SndPops", mod.PopsMax * math.clamp(t.Pops, 0, 1))
	local db = Tuning.Decibels(vehicleId, loud)
	car:SetAttribute("SndDb", db)
	car:SetAttribute("SndRange", Tuning.AudibleRange(db))
	-- Pop tune: replicated attributes every client's CarSounds reads (stock = no PopPattern).
	local pop = if Tuning.PopTuneAllowed(vehicleId) then t.PopTune else nil
	car:SetAttribute("PopPattern", if pop then pop.Pattern else nil)
	car:SetAttribute("PopAggr", if pop then pop.Aggr else nil)
	car:SetAttribute("PopDuration", if pop then pop.Duration else nil)
	car:SetAttribute("PopMinRpm", if pop then pop.MinRpm else nil)
	car:SetAttribute("PopMaxRpm", if pop then pop.MaxRpm else nil)
	-- Flame kit: every client's Client/Backfire reads these (no kit = no FlameColor).
	local flame = t.FlameKit
	car:SetAttribute("FlameColor", if flame then flame.Color else nil)
	car:SetAttribute("FlameLength", if flame then flame.Length else nil)
	car:SetAttribute("FlameSize", if flame then flame.Size else nil)
	car:SetAttribute("FlameTrigger", if flame then flame.Trigger else nil)
	Tuning.ApplyCosmetics(car, t)
end

-- Dyno curve for the car's current tune: { rpm, hp, lbft } points from idle to redline, shaped
-- from the real stock peak hp / torque (turbo cars: flat torque plateau; NA: rising to the top).
function Tuning.DynoCurve(vehicleId: string, tune: CarTune?): { { rpm: number, hp: number, lbft: number } }
	local t = tune or Tuning.Empty()
	local v = CarConfig.Vehicles[vehicleId]
	local real = v and (v :: any).Real
	local stock = (CarConfig :: any).StockSounds[vehicleId]
	if not real or not stock then
		return {}
	end
	local power = Tuning.StatMultipliers(vehicleId, t.Stages, t).Power
	local peakTq = real.Torque * power
	local redline, idle = stock.RedlineRpm, stock.IdleRpm
	local forced = Tuning.EffectiveKit(vehicleId, t) ~= "NA"
	local points = {}
	for i = 0, 24 do
		local rpm = idle + (redline - idle) * i / 24
		local x = (rpm - idle) / (redline - idle)
		local shape = if forced
			then math.min(1, 0.55 + x * 2.2) * (1 - math.max(0, x - 0.75) * 0.9)
			else 0.62 + 0.38 * math.sin(math.min(x / 0.8, 1) * math.pi / 2) - math.max(0, x - 0.85) * 0.6
		local tq = peakTq * shape
		table.insert(points, { rpm = rpm, hp = tq * rpm / 5252, lbft = tq })
	end
	-- Scale so the curve's peak hp matches the real stock peak x the tune.
	local peakHp = 0
	for _, p in points do
		peakHp = math.max(peakHp, p.hp)
	end
	local k = (real.Hp * power) / math.max(peakHp, 1)
	for _, p in points do
		p.hp *= k
		p.lbft *= k
	end
	return points
end

-- TuneState the server returns for one car (shape for the UI):
-- {
--   CarId, Cash, Induction,
--   Slots = { { Id, Name, Group, Explain, Stage, NextPrice? } },              -- NextPrice nil at max
--   Exhaust = { Package: boolean, Components = { { Id, Name, Explain, Count, Fitted,
--                Options = { { Id, Name, Explain, Loud, Raw, Pops, Price, Fitted } } } } },
--   Sound = { Loudness, Pops, Max = SoundMod },                                  -- sliders 0..1
--   Dyno = { Stock = {...points}, Tuned = {...points} },
-- }

return Tuning
