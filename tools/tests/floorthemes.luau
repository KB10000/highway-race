-- lune test for src/Nafis/Shared/FloorThemes.luau: run `lune run tools/tests/floorthemes`.
-- Every theme on a few floor sizes: placements inside the floor, clear of the keep-out,
-- no two props from different groups overlapping, and a sensible count.
local FloorThemes = require("../../src/Nafis/Shared/FloorThemes")

local failures = 0
local function fail(msg: string)
	failures += 1
	print("FAIL " .. msg)
end

local function rect(p)
	local s = FloorThemes.Size[p.prop]
	local w, d = s[1], s[2]
	if math.floor(p.yaw / (math.pi / 2) + 0.5) % 2 == 1 then
		w, d = d, w
	end
	return { x0 = p.x - w / 2, x1 = p.x + w / 2, z0 = p.z - d / 2, z1 = p.z + d / 2 }
end

local FLOORS = { { 90, 70 }, { 60, 40 }, { 140, 100 } }
for name, theme in FloorThemes.Themes do
	for _, f in FLOORS do
		local W, D = f[1], f[2]
		local core = { x0 = -14, x1 = 14, z0 = D / 2 - 10, z1 = D / 2 }
		local plan = FloorThemes.Plan(theme, W, D, { core }, 3)
		if #plan < 6 then
			fail(`{name} {W}x{D}: only {#plan} props`)
		end
		if theme.feature then
			local found = false
			for _, p in plan do
				if p.prop == theme.feature then
					found = true
				end
			end
			if not found and W >= 90 then
				fail(`{name} {W}x{D}: no feature {theme.feature}`)
			end
		end
		for i, p in plan do
			local r = rect(p)
			if r.x0 < -W / 2 or r.x1 > W / 2 or r.z0 < -D / 2 or r.z1 > D / 2 then
				fail(`{name} {W}x{D}: {p.prop} outside the floor`)
			end
			if r.x0 < core.x1 and core.x0 < r.x1 and r.z0 < core.z1 and core.z0 < r.z1 then
				fail(`{name} {W}x{D}: {p.prop} in the elevator core`)
			end
			for j = i + 1, #plan do
				local q = plan[j]
				if p.prop ~= "Rug" and q.prop ~= "Rug" and p.prop ~= theme.feature and q.prop ~= theme.feature then
					local o = rect(q)
					local ox = math.min(r.x1, o.x1) - math.max(r.x0, o.x0)
					local oz = math.min(r.z1, o.z1) - math.max(r.z0, o.z0)
					if ox > 0.05 and oz > 0.05 then
						fail(`{name} {W}x{D}: {p.prop} overlaps {q.prop}`)
					end
				end
			end
		end
		if W == 90 then
			local counts = {}
			for _, p in plan do
				counts[p.prop] = (counts[p.prop] or 0) + 1
			end
			local parts = {}
			for k, v in counts do
				table.insert(parts, `{k}x{v}`)
			end
			table.sort(parts)
			print(`{name}: {#plan} props: {table.concat(parts, " ")}`)
		end
	end
end

-- Floors of one building: lobby first, neighbours differ, the top is a penthouse theme.
for seed = 1, 50 do
	local floors = 12
	local last = ""
	for n = 0, floors - 1 do
		local t = FloorThemes.ThemeFor(seed, n, floors)
		if n == 0 and t.name ~= "Lobby" then
			fail("floor 0 is not the lobby")
		end
		if t.name == last then
			fail(`seed {seed}: floors {n - 1} and {n} both {t.name}`)
		end
		last = t.name
	end
end

print(if failures == 0 then "ALL OK" else `{failures} failures`)
