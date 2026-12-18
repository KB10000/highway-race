--!strict
-- Daily prize wheel maths (pure, no services): which 12 prizes are on today's wheel and
-- where, and which slice a spin lands on. The layout comes from the UTC day number, so every
-- server and every player sees the same wheel, and it changes at 00:00 UTC.
-- Most of the wheel is cash (about 62 % of spins), then a box key, a paint, a nitro and an
-- extra spin. Server/DailyWheel grants the prize; Client/DailyWheel draws the wheel.

local WheelMath = {}

export type Slice = {
	kind: string, -- "Cash" | "Spin" | "Paint" | "Nitro" | "Key"
	amount: number, -- cash amount; 1 for the others
	box: string?, -- Key: the mystery box id ("Standard" = Street Box, "Premium" = Midnight Box)
	label: string, -- short text on the wheel
	weight: number, -- chance weight (all slices add up to 100)
	color: { number }, -- RGB
}

WheelMath.SLICES = 12
WheelMath.DAY = 86400

-- Cash prizes the day draws from: small ones are likelier, a jackpot slice every day.
local CASH = { 5000, 7500, 10000, 12500, 15000, 20000, 25000, 35000, 50000 }
local JACKPOT = { 75000, 100000, 150000 }
local CASH_WEIGHT = 10 -- each of the 6 cash slices
local JACKPOT_WEIGHT = 2

local GOLD = { 255, 214, 10 }
local PINK = { 255, 61, 139 }
local CYAN = { 46, 230, 255 }
local LIME = { 124, 255, 79 }
local PURPLE = { 120, 70, 255 }
local NIGHT = { 40, 34, 84 }

function WheelMath.day(now: number): number
	return math.floor(now / WheelMath.DAY)
end

-- Seconds until the next wheel (00:00 UTC).
function WheelMath.secondsLeft(now: number): number
	return (WheelMath.day(now) + 1) * WheelMath.DAY - now
end

local function money(n: number): string
	if n >= 1000 then
		local k = n / 1000
		return if k == math.floor(k) then `${k}K` else string.format("$%.1fK", k)
	end
	return `${n}`
end

-- Seeded integers in [lo, hi] (xorshift32, warmed up so neighbouring days differ): the same
-- on every server, and plain Luau so the layout can be tested outside Roblox.
local function seeded(seed: number): (number, number) -> number
	local x = bit32.band(seed, 0xFFFFFFFF)
	if x == 0 then
		x = 0x9E3779B9
	end
	local function step()
		x = bit32.bxor(x, bit32.lshift(x, 13))
		x = bit32.bxor(x, bit32.rshift(x, 17))
		x = bit32.bxor(x, bit32.lshift(x, 5))
	end
	for _ = 1, 12 do
		step()
	end
	return function(lo: number, hi: number): number
		step()
		return lo + x % (hi - lo + 1)
	end
end

-- Today's 12 slices, in wheel order (slice 1 starts at 12 o'clock, going clockwise).
function WheelMath.layout(day: number): { Slice }
	local nextInt = seeded(day * 7919 + 13)
	local slices: { Slice } = {}
	-- Six cash slices drawn from the pool (no repeats), plus the jackpot.
	local pool = table.clone(CASH)
	for _ = 1, 6 do
		local amount = table.remove(pool, nextInt(1, #pool)) :: number
		table.insert(slices, {
			kind = "Cash",
			amount = amount,
			label = money(amount),
			weight = CASH_WEIGHT,
			color = GOLD,
		})
	end
	local jackpot = JACKPOT[nextInt(1, #JACKPOT)]
	table.insert(slices, {
		kind = "Cash",
		amount = jackpot,
		label = money(jackpot),
		weight = JACKPOT_WEIGHT,
		color = PINK,
	})
	table.insert(slices, { kind = "Spin", amount = 1, label = "+1 SPIN", weight = 10, color = LIME })
	table.insert(slices, { kind = "Paint", amount = 1, label = "PAINT", weight = 8, color = CYAN })
	table.insert(slices, { kind = "Nitro", amount = 1, label = "NITRO", weight = 8, color = CYAN })
	table.insert(slices, {
		kind = "Key",
		amount = 1,
		box = "Standard",
		label = "STREET BOX",
		weight = 9,
		color = PURPLE,
	})
	table.insert(slices, {
		kind = "Key",
		amount = 1,
		box = "Premium",
		label = "MIDNIGHT BOX",
		weight = 3,
		color = NIGHT,
	})
	-- Shuffle (Fisher-Yates). The client shades every other slice darker, so two cash
	-- slices side by side still read as two.
	for i = #slices, 2, -1 do
		local j = nextInt(1, i)
		slices[i], slices[j] = slices[j], slices[i]
	end
	return slices
end

-- The slice a spin lands on: `r` is a random number in [0, 1).
function WheelMath.pick(slices: { Slice }, r: number): number
	local total = 0
	for _, slice in slices do
		total += slice.weight
	end
	local target = r * total
	for index, slice in slices do
		target -= slice.weight
		if target < 0 then
			return index
		end
	end
	return #slices
end

-- Paint / nitro pick: a rank by these weights, then any not-owned item of that rank;
-- if that rank is all owned, any not-owned item. nil when the player owns them all.
local RANK_WEIGHTS = { Common = 40, Uncommon = 30, Rare = 20, Epic = 10 }

function WheelMath.pickItem(
	items: { { Id: string, Rarity: string } },
	owned: { [string]: boolean },
	r1: number,
	r2: number
): string?
	local free: { [string]: { string } } = {}
	local any: { string } = {}
	for _, item in items do
		if not owned[item.Id] and RANK_WEIGHTS[item.Rarity] then
			free[item.Rarity] = free[item.Rarity] or {}
			table.insert(free[item.Rarity], item.Id)
			table.insert(any, item.Id)
		end
	end
	if #any == 0 then
		return nil
	end
	local total = 0
	for rank, weight in RANK_WEIGHTS do
		if free[rank] then
			total += weight
		end
	end
	local target = r1 * total
	for _, rank in { "Common", "Uncommon", "Rare", "Epic" } do
		local list = free[rank]
		if list then
			target -= RANK_WEIGHTS[rank]
			if target < 0 then
				return list[math.clamp(math.floor(r2 * #list) + 1, 1, #list)]
			end
		end
	end
	return any[math.clamp(math.floor(r2 * #any) + 1, 1, #any)]
end

return WheelMath
