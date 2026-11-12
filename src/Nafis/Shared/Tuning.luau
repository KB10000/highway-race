--!strict
-- Tuning shop rules (Nafis spec 2026-11-12, docs/tuning-spec-2026-11-12.md), shared by the
-- server (validation, applying) and the shop UI. Pure data + pure functions, no remotes.
--
-- Server remote ReplicatedStorage.Nafis.Remotes.Nafis_Tuning (RemoteFunction):
--   ("Get", carId)                                -> TuneState
--   ("BuyStage", carId, slotId)                   -> { Ok, Message, State }  next stage of a slot
--   ("BuyExhaust", carId, componentId, optionId)  -> { Ok, Message, State }  one exhaust component
--   ("SetSound", carId, loud, pops)               -> { Ok, Message, State }  0..1 sliders
--
-- Exhaust: every car has its real layout (how many downpipes or headers, cats, resonators,
-- mufflers). Each component type has options (Stock, Delete, aftermarket parts) with their own
-- loudness / rawness / pops; an option is fitted to every unit of that component on the car
-- (price x count). V10 / V12 cars only get one full aftermarket system (Nafis's earlier rule).
-- Performance: slots with stages 0..4 (engine, turbo / supercharger / cams, intercooler, fuel,
-- intake, transmission slots, chassis, nitrous); each only where it makes sense for the car.

local CarConfig = require(script.Parent.CarConfig)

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
	Cat = {
		Id = "Cat",
		Name = "Catalytic converter",
		Explain = "Cleans the exhaust and muffles it a little. Fewer restrictions, more noise and pops.",
		Options = {
			STOCK,
			{
				Id = "HighFlow",
				Name = "High-flow cat",
				Explain = "Breathes better, a bit louder.",
				Loud = 0.08,
				Raw = 0.08,
				Pops = 0.15,
				PriceFactor = 0.01,
			},
			{
				Id = "Delete",
				Name = "Cat delete",
				Explain = "No cat at all: louder, smellier, lots of pops.",
				Loud = 0.16,
				Raw = 0.12,
				Pops = 0.35,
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
local COMPONENT_ORDER = { "Downpipe", "Headers", "Cat", "Resonator", "Muffler" }

-- V10 / V12 cars: one full system instead of separate parts.
local PACKAGE: ExhaustComponent = {
	Id = "System",
	Name = "Full exhaust system",
	Explain = "Complete race exhaust for V10 / V12 engines, fitted as one package.",
	Options = {
		STOCK,
		{
			Id = "Race",
			Name = "Race exhaust system",
			Explain = "Louder, sharper and full of pops.",
			Loud = 0.8,
			Raw = 0.6,
			Pops = 0.8,
			PriceFactor = 0.06,
		},
	},
}

-- Real exhaust layouts (component -> count), from each real car's stock system. Turbo cars have
-- downpipes, NA / supercharged cars headers. Researched 2026-11-12; see docs/car-roster.md.
local LAYOUTS: { [string]: { [string]: number } } = {
	TLS = { Downpipe = 1, Cat = 1, Resonator = 1, Muffler = 1 },
	ElantisN = { Downpipe = 1, Cat = 1, Resonator = 1, Muffler = 1 },
	CivixR = { Downpipe = 1, Cat = 1, Resonator = 1, Muffler = 1 },
	MercC3 = { Downpipe = 1, Cat = 1, Resonator = 1, Muffler = 2 },
	AvdiS5 = { Headers = 2, Cat = 2, Resonator = 1, Muffler = 2 },
	BmvM44 = { Downpipe = 1, Cat = 1, Resonator = 1, Muffler = 2 },
	KamriTRS = { Headers = 2, Cat = 2, Resonator = 1, Muffler = 2 },
	NissonZed = { Downpipe = 2, Cat = 2, Resonator = 2, Muffler = 2 },
	Stallion = { Headers = 2, Cat = 2, Resonator = 1, Muffler = 2 },
	BmvM3 = { Downpipe = 2, Cat = 2, Resonator = 1, Muffler = 2 },
	Suprema = { Downpipe = 1, Cat = 1, Resonator = 1, Muffler = 1 },
	MercC63 = { Headers = 2, Cat = 2, Resonator = 2, Muffler = 2 },
	AvdiRS3 = { Downpipe = 1, Cat = 1, Resonator = 1, Muffler = 1 },
	Porshe991 = { Downpipe = 2, Cat = 2, Muffler = 2 },
	CorvettZR1 = { Headers = 2, Cat = 2, Muffler = 1 },
	NissonGTX = { Downpipe = 2, Cat = 2, Resonator = 1, Muffler = 2 },
	McLaronP1 = { Downpipe = 2, Cat = 2, Muffler = 1 },
	Chyron = { Downpipe = 4, Cat = 4, Muffler = 2 },
	Bastion = { Headers = 2, Cat = 2, Resonator = 1, Muffler = 2 },
}

-- V10 and V12 cars only get the one exhaust package.
function Tuning.UsesExhaustPackage(vehicleId: string): boolean
	local v = CarConfig.Vehicles[vehicleId]
	return v ~= nil and (v.Engine == "V10" or v.Engine == "V12")
end

export type LayoutEntry = { Component: ExhaustComponent, Count: number }

-- The car's exhaust components in order with their counts (the package alone for V10 / V12).
function Tuning.ExhaustLayout(vehicleId: string): { LayoutEntry }
	if Tuning.UsesExhaustPackage(vehicleId) then
		return { { Component = PACKAGE, Count = 1 } }
	end
	local counts = LAYOUTS[vehicleId] or { Cat = 1, Resonator = 1, Muffler = 1 }
	local out = {}
	for _, id in COMPONENT_ORDER do
		local n = counts[id]
		if n and n > 0 then
			table.insert(out, { Component = COMPONENTS[id], Count = n })
		end
	end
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
		Id = "Turbo",
		Name = "Turbo",
		Group = "Induction",
		Explain = "Bigger turbo(s): more boost, louder spool and blow-off.",
		Speed = 0.015,
		Accel = 0.03,
		Power = 0.07,
		Loud = 0.05,
		PriceFactor = 0.06,
		Only = "Turbo",
	},
	{
		Id = "Supercharger",
		Name = "Supercharger",
		Group = "Induction",
		Explain = "Smaller pulley: more boost and more whine.",
		Speed = 0.015,
		Accel = 0.03,
		Power = 0.07,
		Loud = 0.05,
		PriceFactor = 0.06,
		Only = "Supercharged",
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

-- Slots this car can take, in shop order.
function Tuning.SlotsFor(vehicleId: string): { Slot }
	local ind = induction(vehicleId)
	local out = {}
	for _, slot in SLOTS do
		local only = slot.Only
		if only == nil or only == ind or (only == "Forced" and ind ~= "NA") then
			table.insert(out, slot)
		end
	end
	return out
end

function Tuning.GetSlot(vehicleId: string, slotId: string): Slot?
	for _, slot in Tuning.SlotsFor(vehicleId) do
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

export type Stats = { Speed: number, Accel: number, Grip: number, Brake: number, Power: number }

-- Stat multipliers from staged slots: { [slotId] = stage }.
function Tuning.StatMultipliers(vehicleId: string, stages: { [string]: number }): Stats
	local m = { Speed = 1, Accel = 1, Grip = 1, Brake = 1, Power = 1 }
	for _, slot in Tuning.SlotsFor(vehicleId) do
		local s = math.clamp(stages[slot.Id] or 0, 0, Tuning.MaxStage)
		m.Speed += (slot.Speed or 0) * s
		m.Accel += (slot.Accel or 0) * s * ACCEL_SCALE
		m.Grip += (slot.Grip or 0) * s
		m.Brake += (slot.Brake or 0) * s
		m.Power += (slot.Power or 0) * s
	end
	return m
end

------------------------------------------------------------------------------------------------
-- Tune data, sound and applying

-- Saved per car. Exhaust maps component id -> option id (missing = Stock).
export type CarTune = { Stages: { [string]: number }, Exhaust: { [string]: string }, Loud: number, Pops: number }

function Tuning.Empty(): CarTune
	return { Stages = {}, Exhaust = {}, Loud = 1, Pops = 0.5 }
end

-- Old saves (first version): Exhaust = { Muffler = true, Resonator = true, Cat = true,
-- StraightPipe = true, FullSystem = true } and NA "Headers" stages. Map onto the new parts.
function Tuning.Migrate(vehicleId: string, saved: any): CarTune
	local t = Tuning.Empty()
	if type(saved) ~= "table" then
		return t
	end
	if type(saved.Stages) == "table" then
		for k, v in saved.Stages do
			if type(k) == "string" and type(v) == "number" then
				t.Stages[if k == "Headers" then "Cams" else k] = math.clamp(math.floor(v), 0, Tuning.MaxStage)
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
	-- Drop anything this car doesn't have.
	for componentId, optionId in t.Exhaust do
		local _, option = Tuning.GetExhaust(vehicleId, componentId, optionId)
		if not option then
			t.Exhaust[componentId] = nil
		end
	end
	t.Loud = math.clamp(tonumber(saved.Loud) or t.Loud, 0, 1)
	t.Pops = math.clamp(tonumber(saved.Pops) or t.Pops, 0, 1)
	return t
end

export type SoundMod = { Loud: number, Raw: number, PopsMax: number }

-- What the exhaust + staged parts unlock for the sound. The player's sliders (0..1) then pick
-- how much of Loud and PopsMax to use; a stock car has no headroom.
function Tuning.SoundMod(vehicleId: string, exhaust: { [string]: string }, stages: { [string]: number }): SoundMod
	local mod = { Loud = 0, Raw = 0, PopsMax = 0 }
	for _, entry in Tuning.ExhaustLayout(vehicleId) do
		local _, option = Tuning.GetExhaust(vehicleId, entry.Component.Id, exhaust[entry.Component.Id] or "Stock")
		if option then
			mod.Loud += option.Loud
			mod.Raw += option.Raw
			mod.PopsMax += option.Pops
		end
	end
	for _, slot in Tuning.SlotsFor(vehicleId) do
		mod.Loud += (slot.Loud or 0) * math.clamp(stages[slot.Id] or 0, 0, Tuning.MaxStage)
	end
	mod.Loud = math.min(mod.Loud, 1)
	mod.Raw = math.min(mod.Raw, 1)
	mod.PopsMax = math.min(mod.PopsMax, 1)
	return mod
end

-- Write a car's tune onto its model as attributes (server, at spawn and after a purchase):
-- TuneSpeed / TuneAccel / TuneGrip / TuneBrake / TunePower = multipliers,
-- TuneTurbo / TuneSupercharger = stage (sound layers), SndLoud / SndRaw / SndPops = 0..1.
function Tuning.ApplyToCar(car: Instance, vehicleId: string, tune: CarTune?)
	local t = tune or Tuning.Empty()
	local m = Tuning.StatMultipliers(vehicleId, t.Stages)
	car:SetAttribute("TuneSpeed", m.Speed)
	car:SetAttribute("TuneAccel", m.Accel)
	car:SetAttribute("TuneGrip", m.Grip)
	car:SetAttribute("TuneBrake", m.Brake)
	car:SetAttribute("TunePower", m.Power)
	car:SetAttribute("TuneTurbo", t.Stages.Turbo or 0)
	car:SetAttribute("TuneSupercharger", t.Stages.Supercharger or 0)
	car:SetAttribute("TuneNitrous", t.Stages.Nitrous or 0)
	local mod = Tuning.SoundMod(vehicleId, t.Exhaust, t.Stages)
	car:SetAttribute("SndLoud", mod.Loud * math.clamp(t.Loud, 0, 1))
	car:SetAttribute("SndRaw", mod.Raw)
	car:SetAttribute("SndPops", mod.PopsMax * math.clamp(t.Pops, 0, 1))
end

-- Dyno curve for the car's current tune: { rpm, hp, lbft } points from idle to redline, shaped
-- from the real stock peak hp / torque (turbo cars: flat torque plateau; NA: rising to the top).
function Tuning.DynoCurve(
	vehicleId: string,
	stages: { [string]: number }
): { { rpm: number, hp: number, lbft: number } }
	local v = CarConfig.Vehicles[vehicleId]
	local real = v and (v :: any).Real
	local stock = (CarConfig :: any).StockSounds[vehicleId]
	if not real or not stock then
		return {}
	end
	local power = Tuning.StatMultipliers(vehicleId, stages).Power
	local peakTq = real.Torque * power
	local redline, idle = stock.RedlineRpm, stock.IdleRpm
	local forced = induction(vehicleId) ~= "NA"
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
