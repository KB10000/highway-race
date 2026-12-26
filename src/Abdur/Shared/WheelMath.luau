--!strict
-- Daily prize wheel maths (pure, no services): which 8 prizes are on today's wheel and
-- where, which slice a spin lands on and how much cash a cash slice pays. The layout comes
-- from the UTC day number, so every server and every player sees the same wheel, and it
-- changes at 00:00 UTC.
-- Cash slices (CASH, BONUS, BIG CASH, JACKPOT) don't show an amount: Server/DailyWheel rolls a
-- random one in the slice's range when the wheel lands on it (2026-12-22). 72 % of spins are
-- cash and the average payout per spin is $16K. BONUS took the place of "+1 SPIN" when the wheel
-- became one spin a day (2026-12-25); a day's average is the same as with the extra spins.

local WheelMath = {}

export type Slice = {
	kind: string, -- "Cash" | "Paint" | "Nitro" | "Key"
	icon: string, -- the picture Client/DailyWheel draws on it
	min: number?, -- Cash: smallest, largest and step of the random amount
	max: number?,
	step: number?,
	box: string?, -- Key: the mystery box id ("Standard" = Street Box, "Premium" = Midnight Box)
	label: string, -- one word on the wheel
	weight: number, -- chance weight (all slices add up to 100)
	color: { number }, -- RGB
}

local SLICES: { Slice } = {
	{
		kind = "Cash",
		icon = "Cash",
		min = 5000,
		max = 20000,
		step = 500,
		label = "CASH",
		weight = 40,
		color = { 46, 200, 96 },
	},
	{
		kind = "Cash",
		icon = "CashBig",
		min = 20000,
		max = 50000,
		step = 1000,
		label = "BIG CASH",
		weight = 20,
		color = { 255, 176, 20 },
	},
	{
		kind = "Cash",
		icon = "Jackpot",
		min = 75000,
		max = 150000,
		step = 5000,
		label = "JACKPOT",
		weight = 2,
		color = { 255, 45, 125 },
	},
	{
		kind = "Cash",
		icon = "Cash",
		min = 10000,
		max = 25000,
		step = 500,
		label = "BONUS",
		weight = 10,
		color = { 255, 104, 40 },
	},
	{ kind = "Paint", icon = "Paint", label = "PAINT", weight = 8, color = { 24, 190, 235 } },
	{ kind = "Nitro", icon = "Nitro", label = "NITRO", weight = 8, color = { 40, 110, 255 } },
	{ kind = "Key", icon = "Key", box = "Standard", label = "STREET", weight = 9, color = { 140, 70, 255 } },
	{ kind = "Key", icon = "Key", box = "Premium", label = "MIDNIGHT", weight = 3, color = { 52, 40, 120 } },
}

WheelMath.SLICES = #SLICES
WheelMath.DAY = 86400

function WheelMath.day(now: number): number
	return math.floor(now / WheelMath.DAY)
end

-- Seconds until the next wheel (00:00 UTC).
function WheelMath.secondsLeft(now: number): number
	return (WheelMath.day(now) + 1) * WheelMath.DAY - now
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

-- Today's 8 slices, in wheel order (slice 1 starts at 12 o'clock, going clockwise): the same
-- prizes every day, dealt to new places (Fisher-Yates).
function WheelMath.layout(day: number): { Slice }
	local nextInt = seeded(day * 7919 + 13)
	local slices = table.clone(SLICES)
	for i = #slices, 2, -1 do
		local j = nextInt(1, i)
		slices[i], slices[j] = slices[j], slices[i]
	end
	return slices
end

-- The cash a cash slice pays: `r` is a random number in [0, 1).
function WheelMath.rollCash(slice: Slice, r: number): number
	local low, high, step = slice.min or 0, slice.max or 0, slice.step or 1
	local steps = math.floor((high - low) / step)
	return low + math.min(math.floor(r * (steps + 1)), steps) * step
end

-- The most cash today's wheel can pay (shown as the top prize).
function WheelMath.topCash(slices: { Slice }): number
	local top = 0
	for _, slice in slices do
		top = math.max(top, slice.max or 0)
	end
	return top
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
