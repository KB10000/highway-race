--!strict
-- Chase economy maths (pure, Lune-tested in Dev/tests/ChaseRewards.spec.luau). Numbers in
-- Config.ChaseRewards. Used by Server/Police (escape cash, crate roll, bust fine),
-- Server/Progression (escape XP) and Dev/EconomySim.

export type CrateDrop = { Chance: number, Crate: string }

export type Config = {
	EscapeCash: { number },
	EscapeXp: { number },
	EscapeCrates: { [number]: CrateDrop },
	BustShareBase: number,
	BustSharePerStar: number,
	BustMaxShare: number,
	BustCap: { number },
	BustMinWallet: number,
	CashPerMinute: { [string]: number },
}

local ChaseRewards = {}

-- Value from a by-star list; stars above the list use its last entry, 0 or less gives 0.
local function byStars(list: { number }, stars: number): number
	local index = math.floor(stars)
	if index < 1 or #list == 0 then
		return 0
	end
	return list[math.min(index, #list)]
end

-- Cash on top of the banked run score for escaping at `stars`.
function ChaseRewards.escapeCash(cfg: Config, stars: number): number
	return byStars(cfg.EscapeCash, stars)
end

-- XP for escaping at `stars`.
function ChaseRewards.escapeXp(cfg: Config, stars: number): number
	return byStars(cfg.EscapeXp, stars)
end

-- The crate entry for `stars`: the highest EscapeCrates level at or below it, or nil.
function ChaseRewards.crateDrop(cfg: Config, stars: number): CrateDrop?
	local best, drop = -math.huge, nil
	for level, entry in cfg.EscapeCrates do
		if level <= math.floor(stars) and level > best then
			best, drop = level, entry
		end
	end
	return drop
end

-- The crate an escape at `stars` drops for a uniform `roll` in [0, 1), or nil.
function ChaseRewards.escapeCrate(cfg: Config, stars: number, roll: number): string?
	local drop = ChaseRewards.crateDrop(cfg, stars)
	return if drop and roll < drop.Chance then drop.Crate else nil
end

-- Share of the wallet (0..BustMaxShare) the cops take at `stars`, before the cap.
function ChaseRewards.bustShare(cfg: Config, stars: number): number
	if stars < 1 then
		return 0
	end
	return math.min(cfg.BustShareBase + cfg.BustSharePerStar * math.floor(stars), cfg.BustMaxShare)
end

-- Cash the cops take on a bust at `stars` from a wallet of `wallet`. Never negative, never
-- more than BustCap[stars] or BustMaxShare of the wallet, nothing under BustMinWallet.
function ChaseRewards.bustCash(cfg: Config, stars: number, wallet: number): number
	if wallet ~= wallet or wallet < cfg.BustMinWallet or stars < 1 then
		return 0
	end
	local owed = math.floor(wallet * ChaseRewards.bustShare(cfg, stars))
	return math.max(0, math.min(owed, byStars(cfg.BustCap, stars)))
end

-- Minutes of normal driving at `perMinute` cash to earn `amount` back.
function ChaseRewards.minutesToEarnBack(amount: number, perMinute: number): number
	if perMinute <= 0 then
		return math.huge
	end
	return amount / perMinute
end

return ChaseRewards
