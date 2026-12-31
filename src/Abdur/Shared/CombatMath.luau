--!strict
-- Weapon rules (Server/Combat, the roof turret and its heat bar). No Roblox APIs and no requires, so
-- Lune tests can load it. One "power" is one turret bullet; numbers live in Config.Combat.

local CombatMath = {}

-- Bullets a target takes at this many wanted stars (a short list keeps its last number).
function CombatMath.hits(list: { number }, stars: number): number
	return list[math.clamp(stars, 1, #list)]
end

-- Weapons between players only work when both have reached the level.
function CombatMath.mayFight(minLevel: number, shooterLevel: number, targetLevel: number): boolean
	return shooterLevel >= minLevel and targetLevel >= minLevel
end

-- Share of a blast that reaches `distance` (half at the edge, nothing beyond).
function CombatMath.falloff(distance: number, radius: number): number
	return if distance > radius then 0 else 1 - 0.5 * distance / radius
end

export type HeatConfig = {
	Interval: number, -- seconds between shots
	FillSeconds: number, -- non-stop fire until it overheats
	CoolDelay: number, -- seconds after the last shot before it cools
	CoolSeconds: number, -- full to cold
	LockSeconds: number, -- overheated: no shots
}
export type Heat = { heat: number, at: number, lockedUntil: number }

function CombatMath.newHeat(): Heat
	return { heat = 0, at = -math.huge, lockedUntil = -math.huge }
end

-- 0 = cold, 1 = overheated; drains to 0 during the lock.
function CombatMath.heatAt(state: Heat, now: number, config: HeatConfig): number
	if now < state.lockedUntil then
		return (state.lockedUntil - now) / config.LockSeconds
	end
	return math.max(0, state.heat - math.max(0, now - state.at - config.CoolDelay) / config.CoolSeconds)
end

-- One shot at `now`: true when the gun may fire (and warms it), false when locked or too soon.
function CombatMath.shoot(state: Heat, now: number, config: HeatConfig): boolean
	-- a little slack: shots arrive unevenly over the network
	if now < state.lockedUntil or now - state.at < config.Interval * 0.8 then
		return false
	end
	state.heat = CombatMath.heatAt(state, now, config) + config.Interval / config.FillSeconds
	state.at = now
	if state.heat >= 1 then
		state.heat = 0 -- cold once the lock is over
		state.lockedUntil = now + config.LockSeconds
	end
	return true
end

-- Distance along a ray (unit direction) to a flat round body `radius` wide and `height` high, seen
-- from its centre, or nil when it misses.
function CombatMath.raySaucer(
	x: number,
	y: number,
	z: number,
	dx: number,
	dy: number,
	dz: number,
	radius: number,
	height: number
): number?
	local px, py, pz = x / radius, y / height, z / radius
	local vx, vy, vz = dx / radius, dy / height, dz / radius
	local a = vx * vx + vy * vy + vz * vz
	local b = px * vx + py * vy + pz * vz
	local c = px * px + py * py + pz * pz - 1
	if c <= 0 then
		return 0
	end
	local d = b * b - a * c
	if d < 0 or b >= 0 then
		return nil
	end
	return (-b - math.sqrt(d)) / a
end

return CombatMath
