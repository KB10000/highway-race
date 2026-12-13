-- Lune tests for Project EXOTIC rules. Run from the repo root:
--   lune run src/Abdur/Dev/tests/ExoticMath.spec.luau

local C = require("../../Shared/ExoticConfig")
local M = require("../../Shared/ExoticMath")

local failures, passes = 0, 0
local function check(name: string, actual: any, expected: any)
	if actual == expected then
		passes += 1
	else
		failures += 1
		print(`FAIL {name}: expected {expected}, got {actual}`)
	end
end
local function near(a: number, b: number, eps: number?): boolean
	return math.abs(a - b) <= (eps or 1e-6)
end

-- validation: NaN, infinity, non-numbers, objects
check("nan not finite", M.finite(0 / 0), false)
check("inf not finite", M.finite(math.huge), false)
check("string not finite", M.finite("1"), false)
check("table not finite", M.finite({}), false)
check("num clamps", M.num(5, -1, 1, 0), 1)
check("num nan -> default", M.num(0 / 0, -1, 1, 0), 0)
check("num object -> default", M.num({}, -1, 1, 0.5), 0.5)
check("seq must grow", M.acceptSeq(5, 5), false)
check("seq ok", M.acceptSeq(5, 6), true)
check("seq fractional rejected", M.acceptSeq(5, 6.5), false)
check("seq huge jump rejected", M.acceptSeq(5, 1e9), false)
do -- spam: 20/s with burst 5 -> 100 calls in the same instant pass only 5
	local tokens, last, ok = 5, 0, 0
	for _ = 1, 100 do
		local a
		a, tokens = M.rateLimit(tokens, last, 0, 20, 5)
		if a then
			ok += 1
		end
	end
	check("rate limit burst", ok, 5)
end

-- config numbers from the brief
check("NULL phase 1698.752", near(C.Cars.NullX03.phase, 1698.752, 0.01), true)
check("AETHER flight 572.21", near(C.Cars.AetherX01.flight, 572.21, 0.01), true)
check("pass disabled until a real id", C.Drops.KeyPassId, 0)

-- drops: random unowned, equal shares, nil when all owned
local ids = C.Ids
check("pick first", M.pickExotic(ids, {}, 0), "AetherX01")
check("pick last", M.pickExotic(ids, {}, 0.9999), "ChronosX04")
check("pick skips owned", M.pickExotic(ids, { AetherX01 = true }, 0), "HavocX02")
check(
	"all owned -> nil",
	M.pickExotic(ids, { AetherX01 = true, HavocX02 = true, NullX03 = true, ChronosX04 = true }, 0.5),
	nil
)
do
	local counts = {}
	for i = 0, 9999 do
		local id = M.pickExotic(ids, {}, i / 10000) :: string
		counts[id] = (counts[id] or 0) + 1
	end
	for _, id in ids do
		check(`{id} gets exactly 25%`, counts[id], 2500)
	end
	local odds = M.exoticOdds(ids, { NullX03 = true })
	check("odds owned 0", odds.NullX03, 0)
	check("odds rest equal", near(odds.AetherX01, 100 / 3), true)
end

-- playtime
do
	local every = C.Drops.Playtime.RollEverySeconds
	local s, r = M.accruePlaytime(every - 10, 15, true, every)
	check("playtime roll earned", r, 1)
	check("playtime carry", s, 5)
	s, r = M.accruePlaytime(100, 15, false, every)
	check("parked does not count", s, 100)
	s, r = M.accruePlaytime(0, 99999, true, every)
	check("stalled tick capped at 60 s", s, 60)
	check("no roll from a stall", r, 0)
	s, r = M.accruePlaytime(0, 0 / 0, true, every)
	check("nan dt ignored", s, 0)
end

-- flight energy: ~12.5 s powered, forced landing, cooldown after landing, regen only grounded
do
	local cfg = C.Cars.AetherX01
	local s = M.newFlight(cfg)
	local ok, why = M.canTakeOff(s, cfg, true, false)
	check("no-fly zone denied", ok, false)
	check("no-fly reason", why, "no-fly zone")
	ok = M.canTakeOff(s, cfg, false, true)
	check("airborne take-off denied", ok, false)
	ok = M.canTakeOff(s, cfg, true, true)
	check("take-off ok", ok, true)
	s.mode, s.t = "Deploy", 0
	local ev
	local t, depleted = 0, nil
	for _ = 1, 30 * 20 do
		s, ev = M.flightTick(s, cfg, 1 / 30, false)
		t += 1 / 30
		if ev == "depleted" then
			depleted = t
			break
		end
	end
	check("depletes near 12.5 s", depleted ~= nil and near(depleted, 12.5, 0.1), true)
	check("emergency land after depletion", s.mode, "EmergencyLand")
	s, ev = M.flightTick(s, cfg, 1 / 30, false)
	check("lander holds until contact", s.mode, "EmergencyLand")
	for _ = 1, 10 do
		s, ev = M.flightTick(s, cfg, 1 / 30, true)
	end
	check("landed", s.mode, "Ground")
	check("cooldown set", near(s.cooldown, cfg.flightCooldown, 0.5), true)
	ok, why = M.canTakeOff(s, cfg, true, true)
	check("cooldown blocks", why, "cooldown")
	check("emergency descent cap", M.landingVy(200, cfg, true), -cfg.emergencyDescent)
	check("slow near ground", M.landingVy(0, cfg, true), -cfg.landingSpeed)
	check("ceiling clamps climb", M.ceilingClimb(70, 349, 350, 25) < 3, true)
	check("full climb below band", M.ceilingClimb(70, 100, 350, 25), 70)
	check("above ceiling pushes down", M.ceilingClimb(70, 360, 350, 25) < 0, true)
	check("yaw lower at speed", math.abs(M.flightYawRate(1, cfg.flight, cfg)) < cfg.turnRate, true)
end

-- combat: shared lock, per-mode interval, heat lock and release, missile ammo, no mode-switch skip
do
	local cfg = C.Cars.HavocX02
	local c = M.newCombat(cfg)
	local ok
	c, ok = M.tryFire(c, cfg, "Laser", 10)
	check("first laser", ok, true)
	check("heat 9", c.heat, 9)
	local _, ok2, why2 = M.tryFire(c, cfg, "Raygun", 10.05)
	check("shared fire lock", ok2, false)
	check("shared lock reason", why2, "cooldown")
	_, ok2 = M.tryFire(c, cfg, "Laser", 10.2)
	check("laser interval", ok2, false)
	c, ok = M.tryFire(c, cfg, "Laser", 10.36)
	check("laser after interval", ok, true)
	local spam = 0
	for _ = 1, 500 do -- RemoteEvent spam: same instant, only nothing new
		local _, a = M.tryFire(c, cfg, "Laser", 10.36)
		if a then
			spam += 1
		end
	end
	check("spam same instant rejected", spam, 0)
	c.modeSince = 11
	_, ok2, why2 = M.tryFire(c, cfg, "Missile", 11.1)
	check("mode switch lock", why2, "switching")
	-- heat to the cap
	local h = M.newCombat(cfg)
	local now, shots = 0, 0
	for _ = 1, 50 do
		now += 1
		local a
		h, a = M.tryFire(h, cfg, "Laser", now)
		if a then
			shots += 1
		end
		if h.locked then
			break
		end
	end
	check("locks before passing 100", h.heat <= 100, true)
	check("locked", h.locked, true)
	_, ok2, why2 = M.tryFire(h, cfg, "Raygun", now + 5)
	check("locked rejects", why2, "overheated")
	h = M.combatTick(h, cfg, 3, now + 3)
	check("cooling unlocks at <=35", h.locked, h.heat > cfg.overheatRelease)
	-- missiles: 3 charges, 16 s reload once empty
	local m = M.newCombat(cfg)
	local fired = 0
	now = 0
	for _ = 1, 6 do
		now += 6
		m = M.combatTick(m, cfg, 6, now)
		local a
		m, a = M.tryFire(m, cfg, "Missile", now)
		if a then
			fired += 1
		end
	end
	check("missile charges then reload", fired >= 3 and fired <= 4, true)
	check("splash centre", M.splash(32, 0, 13), 32)
	check("splash edge", M.splash(32, 13, 13), 0)
	check("splash half", near(M.splash(32, 6.5, 13), 16), true)
	check("damage fraction", near(M.damageFraction(32, 100), 0.32), true)
	check("damage nan", M.damageFraction(0 / 0, 100), 0)
	check("damage negative", M.damageFraction(-5, 100), 0)
end

-- phase: caps from runout, sweep budget, eligibility
do
	local cfg = C.Cars.NullX03
	check("full cap with long runout", near(M.phaseCap(1e6, cfg.phaseBrake, cfg.phase), cfg.phase), true)
	check("stop distance ~4008", near(M.stopDistance(cfg.phase, cfg.phaseBrake), 4007.8, 1), true)
	check("short runout lowers cap", M.phaseCap(500, cfg.phaseBrake, cfg.phase) < cfg.phase, true)
	local d, pass = M.sweepSteps(28.3, cfg.maxStep, cfg.maxSteps, function()
		return true
	end)
	check("60 Hz step sweeps fully", pass and near(d, 28.3), true)
	local calls = 0
	d, pass = M.sweepSteps(300, cfg.maxStep, cfg.maxSteps, function()
		calls += 1
		return true
	end)
	check("over budget moves nothing", pass == false and d == 0 and calls == 0, true)
	d, pass = M.sweepSteps(36, 12, 24, function(traveled)
		return traveled < 12
	end)
	check("blocked keeps last clear", d, 12)
	local ok, why = M.canPhase(100, 0, 100, cfg, true, 1e5)
	check("too slow", why, "too slow")
	ok, why = M.canPhase(100, 0, cfg.minEntrySpeed + 1, cfg, false, 1e5)
	check("no corridor", why, "no phase corridor")
	ok, why = M.canPhase(100, 0, cfg.minEntrySpeed + 1, cfg, true, 50)
	check("no runout", why, "not enough runout")
	ok = M.canPhase(100, 0, cfg.minEntrySpeed + 1, cfg, true, 1e5)
	check("phase ok", ok, true)
	ok, why = M.canPhase(99, 0, cfg.minEntrySpeed + 1, cfg, true, 1e5)
	check("needs full energy", why, "charging energy")
end

-- rewind: window, epoch, zone, grounded, distance, best = closest to 3 s
do
	local cfg = C.Cars.ChronosX04
	local h = {}
	for i = 0, 60 do
		local t = i * 0.1
		M.pushHistory(
			h,
			{ t = t, epoch = 1, zone = "A", grounded = i ~= 30, pos = i, cf = i },
			t,
			cfg.historySeconds,
			cfg.maxSamples
		)
	end
	check("history capped at 51", #h <= cfg.maxSamples, true)
	local now = 6.0
	local cands = M.rewindCandidates(h, now, cfg, 1, "A", function()
		return 10
	end)
	check("candidates exist", #cands > 0, true)
	check("airborne sample skipped (t=3.0)", cands[1].t ~= 3.0, true)
	check("best is ~3 s old", math.abs(now - cands[1].t - 3) <= 0.11, true)
	check("wrong epoch none", #M.rewindCandidates(h, now, cfg, 2, "A", function()
		return 10
	end), 0)
	check("other zone none", #M.rewindCandidates(h, now, cfg, 1, "B", function()
		return 10
	end), 0)
	check("too far none", #M.rewindCandidates(h, now, cfg, 1, "A", function()
		return 501
	end), 0)
end

print(`ExoticMath: {passes} passed, {failures} failed`)
if failures > 0 then
	error("ExoticMath tests failed")
end
