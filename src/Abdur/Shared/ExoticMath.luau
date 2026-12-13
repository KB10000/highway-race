--!strict
-- Project EXOTIC pure rules (Abdur 2026-12-13): drops, playtime, flight energy, combat heat,
-- phase caps and sweeps, rewind history. No Roblox services and no requires, so Lune tests load it
-- (Vector3 / CFrame values are passed in by the caller where needed). The server is the authority;
-- nothing here trusts a client value it did not validate first (see sanitize*).

local ExoticMath = {}

-- ---------------------------------------------------------------- validation
function ExoticMath.finite(n: any): boolean
	return typeof(n) == "number" and n == n and math.abs(n) < math.huge
end

-- A bounded number from the client: finite and clamped, else the default.
function ExoticMath.num(n: any, lo: number, hi: number, default: number): number
	if not ExoticMath.finite(n) then
		return default
	end
	return math.clamp(n, lo, hi)
end

-- Monotonic sequence check: accepts only integers strictly above the last one (and not absurdly far).
function ExoticMath.acceptSeq(last: number, seq: any): boolean
	return typeof(seq) == "number" and seq == math.floor(seq) and seq > last and seq - last < 1e6
end

-- Token bucket rate limit: returns (allowed, newTokens). rate per second, burst max.
function ExoticMath.rateLimit(
	tokens: number,
	lastT: number,
	now: number,
	rate: number,
	burst: number
): (boolean, number)
	local t = math.min(burst, tokens + (now - lastT) * rate)
	if t >= 1 then
		return true, t - 1
	end
	return false, t
end

-- ---------------------------------------------------------------- drops
-- A random EXOTIC car the player does not own yet: equal chance among the unowned ones. r in
-- [0, 1). Returns nil when the player owns all of them (the caller pays DuplicateCash).
function ExoticMath.pickExotic(ids: { string }, owned: { [string]: boolean }, r: number): string?
	local pool = {}
	for _, id in ids do
		if not owned[id] then
			table.insert(pool, id)
		end
	end
	if #pool == 0 then
		return nil
	end
	return pool[math.floor(math.clamp(r, 0, 0.999999) * #pool) + 1]
end

-- Display odds for the four (always shown before a paid roll): equal shares of the unowned.
function ExoticMath.exoticOdds(ids: { string }, owned: { [string]: boolean }): { [string]: number }
	local n = 0
	for _, id in ids do
		if not owned[id] then
			n += 1
		end
	end
	local odds = {}
	for _, id in ids do
		odds[id] = if owned[id] or n == 0 then 0 else 100 / n
	end
	return odds
end

-- Playtime: add dt of qualifying driving; returns (seconds carried over, rolls earned now).
function ExoticMath.accruePlaytime(seconds: number, dt: number, qualifies: boolean, every: number): (number, number)
	if not qualifies or not ExoticMath.finite(dt) or dt <= 0 then
		return seconds, 0
	end
	local total = seconds + math.min(dt, 60) -- a stalled tick can't dump hours at once
	local rolls = math.floor(total / every)
	return total - rolls * every, rolls
end

-- ---------------------------------------------------------------- flight (AETHER)
export type FlightState = {
	mode: string, -- "Ground" | "Deploy" | "Flight" | "Landing" | "EmergencyLand"
	energy: number,
	cooldown: number,
	t: number, -- seconds in this mode
}

function ExoticMath.newFlight(cfg: any): FlightState
	return { mode = "Ground", energy = cfg.energy, cooldown = 0, t = 0 }
end

-- Can the driver start flying now? (reason string when not)
function ExoticMath.canTakeOff(s: FlightState, cfg: any, grounded: boolean, zoneOk: boolean): (boolean, string?)
	if s.mode ~= "Ground" then
		return false, "busy"
	elseif not zoneOk then
		return false, "no-fly zone"
	elseif not grounded then
		return false, "not grounded"
	elseif s.cooldown > 0 then
		return false, "cooldown"
	elseif s.energy < cfg.energy * 0.25 then
		return false, "low energy"
	end
	return true, nil
end

-- Advance energy, cooldown and timed transitions. Events: "deployed", "depleted", "landed".
-- landedNow = wheels on the ground and upright (server's multi-point check).
function ExoticMath.flightTick(s: FlightState, cfg: any, dt: number, landedNow: boolean): (FlightState, string?)
	local n = table.clone(s)
	n.t += dt
	local event = nil
	if n.mode == "Ground" then
		n.energy = math.min(cfg.energy, n.energy + cfg.groundRegen * dt)
		n.cooldown = math.max(0, n.cooldown - dt)
	elseif n.mode == "Deploy" then
		n.energy = math.max(0, n.energy - cfg.flightDrain * dt)
		if n.t >= cfg.deployTime then
			n.mode, n.t, event = "Flight", 0, "deployed"
		end
	elseif n.mode == "Flight" then
		n.energy = math.max(0, n.energy - cfg.flightDrain * dt)
		if n.energy <= 0 then
			n.mode, n.t, event = "EmergencyLand", 0, "depleted"
		end
	elseif n.mode == "Landing" or n.mode == "EmergencyLand" then
		-- lift is never shut off in the air: the reserve lander holds the descent until contact
		if landedNow and n.t >= 0.2 then
			n.mode, n.t, n.cooldown, event = "Ground", 0, cfg.flightCooldown, "landed"
		end
	end
	return n, event
end

-- Vertical target speed (studs/s, +up) for the reserve lander: emergency cap, slowed near ground.
function ExoticMath.landingVy(heightAboveGround: number, cfg: any, emergency: boolean): number
	local fast = if emergency then cfg.emergencyDescent else cfg.descent
	local slow = cfg.landingSpeed
	local f = math.clamp((heightAboveGround - 6) / 30, 0, 1)
	return -(slow + (fast - slow) * f)
end

-- Clamp the climb near the ceiling: full climb below the soft band, zero at the ceiling.
function ExoticMath.ceilingClimb(vy: number, height: number, ceiling: number, band: number): number
	if vy <= 0 then
		return vy
	end
	local room = ceiling - height
	if room <= 0 then
		return math.min(vy, -4) -- above the ceiling: push back down gently
	end
	return vy * math.clamp(room / band, 0, 1)
end

-- Heading yaw rate (rad/s) from steer -1..1, lower at high speed.
function ExoticMath.flightYawRate(steer: number, speed: number, cfg: any): number
	local hi = math.clamp(speed / cfg.flight, 0, 1)
	return math.clamp(steer, -1, 1) * cfg.turnRate * (1 - 0.45 * hi)
end

-- ---------------------------------------------------------------- combat (HAVOC)
-- One accepted shot: shared fire lock, per-mode interval, heat and ammo. Rejected = no change.
export type CombatState = {
	heat: number,
	locked: boolean,
	lastShot: number,
	lastByMode: { [string]: number },
	modeSince: number,
	ammo: number,
	reloadAt: number?,
}

function ExoticMath.newCombat(cfg: any): CombatState
	return { heat = 0, locked = false, lastShot = -1e9, lastByMode = {}, modeSince = -1e9, ammo = cfg.Missile.ammo }
end

function ExoticMath.tryFire(c: CombatState, cfg: any, mode: string, now: number): (CombatState, boolean, string?)
	local m = cfg[mode]
	if not m then
		return c, false, "mode"
	elseif c.locked then
		return c, false, "overheated"
	elseif now - c.modeSince < cfg.modeSwitchLock then
		return c, false, "switching"
	elseif now - c.lastShot < cfg.fireLock or now - (c.lastByMode[mode] or -1e9) < m.interval then
		return c, false, "cooldown"
	elseif mode == "Missile" and c.ammo <= 0 then
		return c, false, "reloading"
	elseif c.heat + m.heat > cfg.heatMax then
		local n = table.clone(c)
		n.locked = true -- a shot that would pass the cap locks the guns
		return n, false, "overheated"
	end
	local n = table.clone(c)
	n.lastByMode = table.clone(c.lastByMode)
	n.heat += m.heat
	n.locked = n.heat >= cfg.heatMax
	n.lastShot, n.lastByMode[mode] = now, now
	if mode == "Missile" then
		n.ammo -= 1
		if n.ammo <= 0 then
			n.reloadAt = now + cfg.Missile.reload
		end
	end
	return n, true, nil
end

function ExoticMath.combatTick(c: CombatState, cfg: any, dt: number, now: number): CombatState
	local n = table.clone(c)
	n.heat = math.max(0, n.heat - cfg.coolRate * dt)
	if n.locked and n.heat <= cfg.overheatRelease then
		n.locked = false
	end
	if n.reloadAt and now >= n.reloadAt then
		n.ammo, n.reloadAt = cfg.Missile.ammo, nil
	end
	return n
end

-- Splash falloff: full damage at the centre, linear to 0 at radius.
function ExoticMath.splash(damage: number, distance: number, radius: number): number
	if distance >= radius then
		return 0
	end
	return damage * (1 - math.max(distance, 0) / radius)
end

-- Damage as a CarDamage fraction (Damage attribute 0..1 = wreck) for a target with hp.
function ExoticMath.damageFraction(hpDamage: number, targetHp: number): number
	if not ExoticMath.finite(hpDamage) or hpDamage <= 0 or targetHp <= 0 then
		return 0
	end
	return math.clamp(hpDamage / targetHp, 0, 1)
end

-- ---------------------------------------------------------------- phase (NULL)
-- Highest speed that can still stop (bounded deceleration) inside the clear runout.
function ExoticMath.phaseCap(runout: number, brake: number, cap: number): number
	if runout <= 0 then
		return 0
	end
	return math.min(cap, math.sqrt(2 * brake * runout))
end

function ExoticMath.stopDistance(v: number, brake: number): number
	return v * v / (2 * brake)
end

-- Partition a move into equal sub-steps no longer than maxStep; `allowed(traveledSoFar, step)`
-- must do the authoritative full-hull sweep. Over budget = no movement at all (never skip checks).
function ExoticMath.sweepSteps(
	distance: number,
	maxStep: number,
	maxSteps: number,
	allowed: (number, number) -> boolean
): (number, boolean, string)
	local n = math.max(1, math.ceil(distance / maxStep))
	if n > maxSteps then
		return 0, false, "budget"
	end
	local step = distance / n
	local traveled = 0
	for _ = 1, n do
		if not allowed(traveled, step) then
			return traveled, false, "blocked"
		end
		traveled += step
	end
	return traveled, true, "ok"
end

-- Phase eligibility before the charge starts.
function ExoticMath.canPhase(
	energy: number,
	cooldown: number,
	speed: number,
	cfg: any,
	corridorOk: boolean,
	runout: number
): (boolean, string?)
	if cooldown > 0 then
		return false, "cooldown"
	elseif energy < cfg.energy then
		return false, "charging energy"
	elseif speed < cfg.minEntrySpeed then
		return false, "too slow"
	elseif not corridorOk then
		return false, "no phase corridor"
	elseif ExoticMath.phaseCap(runout, cfg.phaseBrake, cfg.phase) < cfg.minEntrySpeed then
		return false, "not enough runout"
	end
	return true, nil
end

-- ---------------------------------------------------------------- rewind (CHRONOS)
export type Sample = { t: number, epoch: number, zone: string, grounded: boolean, pos: any, cf: any }

function ExoticMath.pushHistory(history: { Sample }, s: Sample, now: number, maxAge: number, maxCount: number)
	table.insert(history, s)
	while #history > maxCount or (#history > 0 and now - history[1].t > maxAge) do
		table.remove(history, 1)
	end
end

-- Candidates inside the age window, best first (closest to the target age). `dist(sample)` gives
-- the distance from the current position; the caller re-checks each at commit (hull clear, zone).
function ExoticMath.rewindCandidates(
	history: { Sample },
	now: number,
	cfg: any,
	epoch: number,
	zone: string,
	dist: (Sample) -> number
): { Sample }
	local out = {}
	for _, s in history do
		local age = now - s.t
		if
			age >= cfg.rewindWindow[1]
			and age <= cfg.rewindWindow[2]
			and s.epoch == epoch
			and s.zone == zone
			and s.grounded
			and dist(s) <= cfg.maxReturnDistance
		then
			table.insert(out, s)
		end
	end
	table.sort(out, function(a, b)
		return math.abs(now - a.t - cfg.rewindAge) < math.abs(now - b.t - cfg.rewindAge)
	end)
	return out
end

return ExoticMath
