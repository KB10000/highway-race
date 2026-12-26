--!strict
-- Login streak rules (pure, no services; Lune-tested). Seven UTC days in a row earn one chest key,
-- picked by the chances below, and then the next seven begin. Missing a day starts over at day 1.
-- What the key opens changes every calendar week (Monday, UTC), the same for everyone.

local LoginMath = {}

LoginMath.DAYS = 7

-- Box = the chest it opens (Config), Name = short for the odds line, Chance in percent.
export type Key = { Box: string, Name: string, Opens: string, Chance: number }
export type Week = { Kind: string, Keys: { Key } }

local CHANCES = { 80, 15, 5 }

local function week(kind: string, list: { { string } }): Week
	local keys = {}
	for i, chance in CHANCES do
		table.insert(keys, { Box = list[i][1], Name = list[i][2], Opens = list[i][3], Chance = chance })
	end
	return { Kind = kind, Keys = keys }
end

LoginMath.Weeks = {
	week("nitro key", {
		{ "NitroTier1", "Tier 1", "Tier 1 Chest" },
		{ "NitroTier2", "Tier 2", "Tier 2 Chest" },
		{ "NitroTier3", "Tier 3", "Tier 3 Chest" },
	}),
	week("car box key", {
		{ "Standard", "Street", "Street Box" },
		{ "Premium", "Midnight", "Midnight Box" },
		{ "ApexBox", "Apex", "Apex Box" },
	}),
	week("paint crate key", {
		{ "NeonCrate", "Neon", "Neon Crate" },
		{ "VoidCrate", "Void", "Void Crate" },
		{ "PrismCrate", "Prism", "Prism Crate" },
	}),
	week("canister key", {
		{ "NitroCan", "Nitro", "Nitro Canister" },
		{ "OverdriveCan", "Overdrive", "Overdrive Canister" },
		{ "PulseCan", "Pulse", "Pulse Canister" },
	}),
} :: { Week }

-- The kinds in a shuffled order for one round of four weeks.
local function shuffled(round: number): { number }
	local order = {}
	for i = 1, #LoginMath.Weeks do
		order[i] = i
	end
	local seed = (round * 7919 + 104729) % 2147483647
	for i = #order, 2, -1 do
		seed = seed * 48271 % 2147483647
		local j = seed % i + 1
		order[i], order[j] = order[j], order[i]
	end
	return order
end

-- What a key earned on this UTC day opens. Every kind comes once per round, never two weeks running.
function LoginMath.weekOf(day: number): Week
	local index = (day + 3) // 7 -- UTC day 0 was a Thursday
	local count = #LoginMath.Weeks
	local round = index // count
	local order = shuffled(round)
	-- Swapping the first two leaves the last alone, so the round before needs only its own shuffle.
	if order[1] == shuffled(round - 1)[count] then
		order[1], order[2] = order[2], order[1]
	end
	local kind = order[index % count + 1]
	return LoginMath.Weeks[kind]
end

-- Days in a row including today. `lastDay` / `lastRun` are the saved values, nil the first time;
-- `known` is the streak the daily cash already counted, used that first time so nobody loses theirs.
function LoginMath.run(today: number, lastDay: number?, lastRun: number?, known: number): number
	if not lastDay or not lastRun then
		return math.max(1, math.floor(known))
	elseif lastDay == today then
		return lastRun
	elseif lastDay == today - 1 then
		return lastRun + 1
	end
	return 1
end

-- 1..7: which day of the current week a run is on.
function LoginMath.dayOf(run: number): number
	return (math.max(1, run) - 1) % LoginMath.DAYS + 1
end

-- The UTC day a run reaches its next day 7, today included.
function LoginMath.keyDay(today: number, run: number): number
	return today + LoginMath.DAYS - LoginMath.dayOf(run)
end

function LoginMath.earnsKey(run: number): boolean
	return LoginMath.dayOf(run) == LoginMath.DAYS
end

-- The key out of `keys` for a random number `r` in [0, 1).
function LoginMath.pick(keys: { Key }, r: number): Key
	local target = r * 100
	for _, key in keys do
		target -= key.Chance
		if target < 0 then
			return key
		end
	end
	return keys[1]
end

function LoginMath.find(box: string): Key?
	for _, kind in LoginMath.Weeks do
		for _, key in kind.Keys do
			if key.Box == box then
				return key
			end
		end
	end
	return nil
end

return LoginMath
