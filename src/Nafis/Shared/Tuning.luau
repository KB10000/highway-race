--!strict
-- Tuning shop rules, shared by the server (validation, applying) and the shop UI (Abdur).
-- Pure data + pure functions: no remotes here. The server remote is
-- ReplicatedStorage.Nafis.Remotes.Nafis_Tuning (RemoteFunction):
--   ("Get", carId)                    -> TuneState
--   ("BuyStage", carId, partId)       -> { Ok, Message, State }   next stage of a performance part
--   ("BuyExhaust", carId, optionId)   -> { Ok, Message, State }   one exhaust option (or the package)
--   ("SetSound", carId, loud, pops)   -> { Ok, Message, State }   0..1 sliders, free, needs an exhaust mod
--
-- Performance parts are staged 0 (stock) .. 4. Forced-induction cars get Turbo or Supercharger
-- stages, NA cars get the NA path (Headers instead). Only the exhaust is "advanced": deletes and
-- straight pipe change sound, and the player sets loudness + pops. V10 / V12 cars only get one
-- full aftermarket exhaust package.

local CarConfig = require(script.Parent.CarConfig)

local Tuning = {}

Tuning.MaxStage = 4

export type Part = {
	Id: string,
	Name: string,
	Explain: string, -- one line for the shop UI
	-- Per stage multipliers on the car's stats (index = stage 1..4).
	Speed: number?, -- +fraction of MaxSpeedMph per stage
	Accel: number?, -- +fraction of AccelMph per stage
	Grip: number?, -- +fraction of grip per stage
	Brake: number?, -- +fraction of BrakeMph per stage
	Loud: number?, -- +engine loudness per stage (sound)
	PriceFactor: number, -- stage price = car price * PriceFactor * stage
}

-- Every part, in shop order. `Only` filters by induction.
local PARTS: { Part & { Only: string? } } = {
	{
		Id = "ECU",
		Name = "ECU tune",
		Explain = "Remaps fuel and timing for more power.",
		Speed = 0.015,
		Accel = 0.025,
		PriceFactor = 0.04,
	},
	{
		Id = "Turbo",
		Name = "Turbo",
		Explain = "Bigger turbo: more boost, louder spool and blow-off.",
		Speed = 0.02,
		Accel = 0.035,
		Loud = 0.05,
		PriceFactor = 0.06,
		Only = "Turbo",
	},
	{
		Id = "Supercharger",
		Name = "Supercharger",
		Explain = "Smaller pulley, more boost and more whine.",
		Speed = 0.02,
		Accel = 0.035,
		Loud = 0.05,
		PriceFactor = 0.06,
		Only = "Supercharged",
	},
	{
		Id = "Headers",
		Name = "Headers + cams",
		Explain = "Naturally aspirated path: freer breathing up top.",
		Speed = 0.02,
		Accel = 0.035,
		Loud = 0.04,
		PriceFactor = 0.05,
		Only = "NA",
	},
	{
		Id = "Intake",
		Name = "Intake",
		Explain = "Cold air intake: a bit more power and induction noise.",
		Speed = 0.008,
		Accel = 0.012,
		Loud = 0.02,
		PriceFactor = 0.02,
	},
	{
		Id = "Transmission",
		Name = "Transmission",
		Explain = "Faster shifts and shorter gears.",
		Accel = 0.025,
		PriceFactor = 0.035,
	},
	{
		Id = "Tyres",
		Name = "Tyres",
		Explain = "Stickier rubber: more grip in corners.",
		Grip = 0.04,
		PriceFactor = 0.025,
	},
	{
		Id = "Suspension",
		Name = "Suspension",
		Explain = "Stiffer and lower: sharper steering.",
		Grip = 0.03,
		PriceFactor = 0.03,
	},
	{ Id = "Brakes", Name = "Brakes", Explain = "Bigger brakes: stop shorter.", Brake = 0.05, PriceFactor = 0.02 },
	{
		Id = "Weight",
		Name = "Weight reduction",
		Explain = "Carbon parts, lighter car: quicker everywhere.",
		Accel = 0.015,
		Grip = 0.01,
		PriceFactor = 0.04,
	},
}

export type ExhaustOption = {
	Id: string,
	Name: string,
	Explain: string,
	Loud: number, -- loudness added (0..1 scale of the sound mod)
	Raw: number, -- rawness / rasp added (EQ: more highs, less muffling)
	Pops: number, -- extra pop / crackle chance unlocked
	PriceFactor: number,
}

local EXHAUST_PARTS: { ExhaustOption } = {
	{
		Id = "Muffler",
		Name = "Muffler delete",
		Explain = "Removes the muffler: much louder, deeper.",
		Loud = 0.35,
		Raw = 0.2,
		Pops = 0.3,
		PriceFactor = 0.015,
	},
	{
		Id = "Resonator",
		Name = "Resonator delete",
		Explain = "Removes the resonator: raspier, a bit of drone.",
		Loud = 0.15,
		Raw = 0.35,
		Pops = 0.1,
		PriceFactor = 0.01,
	},
	{
		Id = "Cat",
		Name = "Cat delete",
		Explain = "Removes the catalytic converter: louder and more pops.",
		Loud = 0.2,
		Raw = 0.2,
		Pops = 0.4,
		PriceFactor = 0.02,
	},
	{
		Id = "StraightPipe",
		Name = "Straight pipe",
		Explain = "Nothing but pipe: loudest, rawest, most pops. Needs all three deletes.",
		Loud = 0.3,
		Raw = 0.25,
		Pops = 0.2,
		PriceFactor = 0.03,
	},
}

local EXHAUST_PACKAGE: ExhaustOption = {
	Id = "FullSystem",
	Name = "Full aftermarket exhaust",
	Explain = "Complete race exhaust system for V10 / V12: louder, sharper, with pops.",
	Loud = 0.8,
	Raw = 0.6,
	Pops = 0.8,
	PriceFactor = 0.06,
}

local function induction(vehicleId: string): string
	local v = CarConfig.Vehicles[vehicleId]
	local ind = v and (v :: any).Real and (v :: any).Real.Induction or "NA"
	if ind == "Supercharged" then
		return "Supercharged"
	elseif ind == "NA" then
		return "NA"
	end
	return "Turbo" -- Turbo, TwinTurbo, QuadTurbo, hybrid turbo
end

-- V10 and V12 cars only get the one exhaust package.
function Tuning.UsesExhaustPackage(vehicleId: string): boolean
	local v = CarConfig.Vehicles[vehicleId]
	return v ~= nil and (v.Engine == "V10" or v.Engine == "V12")
end

-- Performance parts this car can take, in shop order.
function Tuning.PartsFor(vehicleId: string): { Part }
	local ind = induction(vehicleId)
	local out = {}
	for _, part in PARTS do
		if part.Only == nil or part.Only == ind then
			table.insert(out, part)
		end
	end
	return out
end

function Tuning.GetPart(vehicleId: string, partId: string): Part?
	for _, part in Tuning.PartsFor(vehicleId) do
		if part.Id == partId then
			return part
		end
	end
	return nil
end

-- Exhaust options for this car: the four parts, or the single package for V10 / V12.
function Tuning.ExhaustFor(vehicleId: string): { ExhaustOption }
	if Tuning.UsesExhaustPackage(vehicleId) then
		return { EXHAUST_PACKAGE }
	end
	return EXHAUST_PARTS
end

function Tuning.GetExhaust(vehicleId: string, optionId: string): ExhaustOption?
	for _, option in Tuning.ExhaustFor(vehicleId) do
		if option.Id == optionId then
			return option
		end
	end
	return nil
end

local function roundPrice(n: number): number
	return math.max(250, math.floor(n / 50 + 0.5) * 50)
end

-- Price of `stage` (1..4) of a part, or nil past max.
function Tuning.StagePrice(vehicleId: string, part: Part, stage: number): number?
	local v = CarConfig.Vehicles[vehicleId]
	if not v or stage < 1 or stage > Tuning.MaxStage then
		return nil
	end
	return roundPrice(v.Price * part.PriceFactor * stage)
end

function Tuning.ExhaustPrice(vehicleId: string, option: ExhaustOption): number
	local v = CarConfig.Vehicles[vehicleId]
	return roundPrice((if v then v.Price else 0) * option.PriceFactor)
end

-- Straight pipe needs the three deletes first.
function Tuning.ExhaustAllowed(vehicleId: string, owned: { [string]: boolean }, optionId: string): (boolean, string?)
	if optionId == "StraightPipe" and not (owned.Muffler and owned.Resonator and owned.Cat) then
		return false, "Straight pipe needs the muffler, resonator and cat deletes first"
	end
	return Tuning.GetExhaust(vehicleId, optionId) ~= nil, nil
end

export type Stats = { Speed: number, Accel: number, Grip: number, Brake: number }

-- Stat multipliers from staged parts: { [partId] = stage }.
function Tuning.StatMultipliers(vehicleId: string, stages: { [string]: number }): Stats
	local m = { Speed = 1, Accel = 1, Grip = 1, Brake = 1 }
	for _, part in Tuning.PartsFor(vehicleId) do
		local s = math.clamp(stages[part.Id] or 0, 0, Tuning.MaxStage)
		m.Speed += (part.Speed or 0) * s
		m.Accel += (part.Accel or 0) * s
		m.Grip += (part.Grip or 0) * s
		m.Brake += (part.Brake or 0) * s
	end
	return m
end

export type SoundMod = {
	Loud: number, -- 0..1 extra loudness available from the exhaust + stages
	Raw: number, -- 0..1 rasp / less muffling
	PopsMax: number, -- 0..1 most pops the player can dial in
}

-- What the exhaust + staged parts unlock for the sound. The player's sliders (0..1) then pick
-- how much of Loud and PopsMax to use; stock cars have no headroom (sliders do nothing).
function Tuning.SoundMod(vehicleId: string, owned: { [string]: boolean }, stages: { [string]: number }): SoundMod
	local mod = { Loud = 0, Raw = 0, PopsMax = 0 }
	for _, option in Tuning.ExhaustFor(vehicleId) do
		if owned[option.Id] then
			mod.Loud += option.Loud
			mod.Raw += option.Raw
			mod.PopsMax += option.Pops
		end
	end
	for _, part in Tuning.PartsFor(vehicleId) do
		mod.Loud += (part.Loud or 0) * math.clamp(stages[part.Id] or 0, 0, Tuning.MaxStage)
	end
	mod.Loud = math.min(mod.Loud, 1)
	mod.Raw = math.min(mod.Raw, 1)
	mod.PopsMax = math.min(mod.PopsMax, 1)
	return mod
end

export type CarTune = { Stages: { [string]: number }, Exhaust: { [string]: boolean }, Loud: number, Pops: number }

function Tuning.Empty(): CarTune
	return { Stages = {}, Exhaust = {}, Loud = 1, Pops = 0.5 }
end

-- Write a car's tune onto its model as attributes (server, at spawn and after a purchase):
-- TuneSpeed / TuneAccel / TuneGrip / TuneBrake = stat multipliers (CarController),
-- SndLoud / SndRaw / SndPops = 0..1 sound amounts (CarSounds; 0 = stock sound).
function Tuning.ApplyToCar(car: Instance, vehicleId: string, tune: CarTune?)
	local t = tune or Tuning.Empty()
	local m = Tuning.StatMultipliers(vehicleId, t.Stages)
	car:SetAttribute("TuneSpeed", m.Speed)
	car:SetAttribute("TuneAccel", m.Accel)
	car:SetAttribute("TuneGrip", m.Grip)
	car:SetAttribute("TuneBrake", m.Brake)
	local mod = Tuning.SoundMod(vehicleId, t.Exhaust, t.Stages)
	car:SetAttribute("SndLoud", mod.Loud * math.clamp(t.Loud, 0, 1))
	car:SetAttribute("SndRaw", mod.Raw)
	car:SetAttribute("SndPops", mod.PopsMax * math.clamp(t.Pops, 0, 1))
end

-- TuneState the server returns for one car (shape for the UI):
-- {
--   CarId, Cash,
--   Parts = { { Id, Name, Explain, Stage, NextPrice? } },          -- NextPrice nil at max
--   Exhaust = { Package: boolean, Options = { { Id, Name, Explain, Owned, Price, Allowed, Why? } } },
--   Sound = { Loudness, Pops, Max = SoundMod },                      -- sliders 0..1
-- }

return Tuning
