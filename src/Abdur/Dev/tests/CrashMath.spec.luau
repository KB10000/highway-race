--!strict
-- lune run src/Abdur/Dev/tests/CrashMath.spec.luau
local M = require("../../Shared/CrashMath")

local failed = 0
local function check(name: string, ok: boolean)
	if not ok then
		failed += 1
		print(`FAIL {name}`)
	end
end

local function car(x: number, z: number, yaw: number): M.Box
	local s, c = math.sin(yaw), math.cos(yaw)
	return { x = x, z = z, rx = c, rz = -s, fx = -s, fz = -c, w = 4, l = 9 }
end

-- `a` drives towards -Z at 60 into `b`, who stands still.
local function crash(a: M.Box, b: M.Box): (number, number, number, number)
	local nx, nz, px, pz = M.Meet(a, b)
	local inertia = (4 * 4 + 9 * 9) / 3
	local ax, az, aSpin = M.Impulse(0, -60, 0, 0, nx, nz, px - a.x, pz - a.z, 1, inertia)
	local bx, bz, bSpin = M.Impulse(0, 0, 0, -60, -nx, -nz, px - b.x, pz - b.z, 1, inertia)
	check("momentum along the road is kept", math.abs(az + bz) < math.abs(bz) * 0.75 and ax * bx <= 0)
	return az, bz, aSpin, bSpin
end

local az, bz, aSpin, bSpin = crash(car(0, 0, 0), car(0, -17.5, 0))
check("from behind: we slow down", az > 20 and az < 45)
check("from behind: they are pushed on", bz < -20 and bz > -45)
check("from behind, square: nobody spins", math.abs(aSpin) < 0.1 and math.abs(bSpin) < 0.1)

local _, _, a2, b2 = crash(car(0, 0, 0), car(5, -17.5, 0))
check("at a corner: both spin", math.abs(a2) > 0.5 and math.abs(b2) > 0.5)

local nx, nz = M.Meet(car(0, 0, 0), car(0, -12.8, math.pi / 2))
check("into a flank: the push goes straight through it", math.abs(nx) < 0.01 and nz > 0.99)
local _, _, _, b3 = crash(car(0, 0, 0), car(6, -12.8, math.pi / 2))
check("into the tail of a flank: it spins round", math.abs(b3) > 0.5)
check("standing apart: no push", select(4, M.Impulse(0, 10, 0, 0, 0, 1, 0, 0, 1, 30)) == 0)

if failed > 0 then
	error(`{failed} failed`)
end
print("CrashMath: all passed")
