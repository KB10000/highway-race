-- Tests the 3D loading scenes without Studio: lune run tools/stage/check.luau
-- Runs the game's own files (StageMoves, StageFrame, StageScenes, Stage) and measures what a player would see.
local fs, luau, roblox = require("@lune/fs"), require("@lune/luau"), require("@lune/roblox")
local DIR = "src/Nafis/First/"
local V2, V3 = roblox.Vector2, roblox.Vector3
local cache, load = {}, nil
local script = { Parent = { WaitForChild = function(_, name) return name end } }
local game = { GetService = function() return { FindFirstChild = function() return nil end } end }
load = function(name)
	if name == "StageEffects" then return { BLOB = "" } end
	if not cache[name] then
		cache[name] = luau.load(fs.readFile(DIR .. name .. ".luau"), { debugName = name, environment = {
			script = script, game = game, require = load, Vector3 = V3, Vector2 = V2, CFrame = roblox.CFrame, Color3 = roblox.Color3, Enum = roblox.Enum,
			math = math, table = table, string = string, setmetatable = setmetatable, pairs = pairs, ipairs = ipairs, type = type, tostring = tostring, pcall = pcall, warn = print,
		} })()
	end
	return cache[name]
end
local Stage, Frame, Scenes, Moves = load("Stage"), load("StageFrame"), load("StageScenes"), load("StageMoves")
local SIZE = {
	NissonZed = V3.new(8.15, 5.29, 17.5), OilTanker = V3.new(9.38, 10.04, 26.2), BoxTruck = V3.new(9.38, 10.6, 22.2), BmvM44 = V3.new(8.32, 5.73, 19.2),
	PoliceCruiser = V3.new(8.44, 6.28, 21.1), PoliceInterceptor = V3.new(8.44, 5.85, 21.1), MercK63Coupe = V3.new(8.02, 5.86, 19), AvdiRS3 = V3.new(8.27, 5.59, 18.2), Suprema = V3.new(8.07, 5.16, 17.5), AvdiS5 = V3.new(8.1, 5.68, 19),
}
local SCREENS = { ["16:9"] = V2.new(1920, 1080), ["laptop"] = V2.new(1701, 751), ["21:9"] = V2.new(2560, 1080), ["32:9"] = V2.new(3840, 1080), ["phone"] = V2.new(844, 390), ["tablet"] = V2.new(1180, 820) }
local bad = 0
local function fail(text) bad += 1 print("  FAIL " .. text) end
for _, scene in Scenes do
	print("== " .. scene.Name)
	local stage = setmetatable({ Cars = {} }, Stage)
	for i, c in scene.Cars do stage.Cars[i] = { move = if c.late then c.move(stage) else c.move, name = c.name, size = SIZE[c.name] } end
	local from, till = math.huge, -math.huge
	for _, s in scene.Shots do from, till = math.min(from, s.sim), math.max(till, s.sim + s.length * Stage.SLOW) end
	-- wheels against road
	for i, c in stage.Cars do
		local a, b = c.move(from), c.move(till)
		if not b.air then
			local want = 1 + ((scene.Cars[i].name == "MercK63Coupe" and 0.3) or (scene.Cars[i].name == "Suprema" and 0.12) or 0)
			local f, r = (b.rolled[1] - a.rolled[1]) / (b.s - a.s), (b.rolled[2] - a.rolled[2]) / (b.s - a.s)
			if math.abs(f - 1) > 1e-6 or math.abs(r - want) > 1e-6 then fail(`{c.name}: front rolls {f}, rear {r}`) end
		end
		local lean, dive, turn = 0, 0, 0
		for k = 0, 60 do local m = c.move(from + (till - from) * k / 60) lean, dive, turn = math.max(lean, math.abs(math.deg(m.roll))), math.max(dive, math.abs(math.deg(m.pitch))), math.max(turn, math.abs(math.deg(m.steer))) end
		print(string.format("  %-18s drives %5.1f studs  lean %.1f  dive %.1f  steer %.1f deg", c.name, b.s - a.s, lean, dive, turn))
	end
	-- gaps between the cars
	for i = 1, #stage.Cars do for j = i + 1, #stage.Cars do
		local gap = math.huge
		for k = 0, 80 do
			local t = from + (till - from) * k / 80
			local a, b = stage.Cars[i].move(t), stage.Cars[j].move(t)
			local dx = math.abs(a.x - b.x) - (stage.Cars[i].size.X + stage.Cars[j].size.X) / 2
			local dz = math.abs(a.s - b.s) - (stage.Cars[i].size.Z + stage.Cars[j].size.Z) / 2
			gap = math.min(gap, math.max(dx, dz))
		end
		if gap < 0.3 then fail(`{stage.Cars[i].name} and {stage.Cars[j].name}: gap {gap}`) else print(string.format("  gap %s / %s: %.1f studs", stage.Cars[i].name, stage.Cars[j].name, gap)) end
	end end
	for n, shot in scene.Shots do
		for name, screen in SCREENS do
			shot.settled = nil
			local free = Frame.Free(screen)
			local worst, near, jump, small, last = 0, math.huge, 0, math.huge, nil
			local fov
			for step = 0, 90 do
				local t = shot.length * step / 90
				local sim = shot.sim + t * Stage.SLOW
				for _, lean in { V2.zero, V2.new(1, 1), V2.new(-1, -1), V2.new(1, -1), V2.new(-1, 1) } do
					local cf
					cf, fov = stage:View(shot, t, sim, lean, screen)
					local eye, points = stage:Eye(shot, Stage.Path(shot, t), lean, t)
					local m = stage.Cars[shot.on].move(sim)
					local base = Stage.HOME + (if m.air then V3.new(m.air.X, 0, m.air.Z) else V3.new(if shot.steady then stage.Cars[shot.on].move(0).x else m.x, 0, -m.s))
					local tall = math.tan(math.rad(fov) / 2)
					for q, p in points do points[q] = base + p end
					local x, y, w, h = Frame.Box(cf.Position, cf - cf.Position, points, tall, tall * screen.X / screen.Y)
					local top, low = (1 - (y + h)) / 2, (1 - (y - h)) / 2
					worst = math.max(worst, free.y0 - top, low - free.y1, free.x0 - (x - w + 1) / 2, (x + w + 1) / 2 - free.x1)
					small = math.min(small, math.max(w / (free.x1 - free.x0), h / (free.y1 - free.y0)))
					for _, c in stage.Cars do
						local a = c.move(sim)
						local middle = if a.air then Stage.HOME + a.air.Position else Stage.HOME + V3.new(a.x, c.size.Y / 2, -a.s)
						local d = cf.Position - middle
						near = math.min(near, math.max(math.abs(d.X) - c.size.X / 2, math.abs(d.Y) - c.size.Y / 2, math.abs(d.Z) - c.size.Z / 2))
					end
					if math.abs(cf.Position.X) > 34 or (scene.Name == "race" and math.abs(cf.Position.X) > 39) then fail(`shot {n} {name}: camera beside the road, x {cf.Position.X}`) end
					if lean == V2.zero then
						if last then jump = math.max(jump, math.deg(math.acos(math.clamp((cf - cf.Position):VectorToWorldSpace(V3.new(0, 0, -1)):Dot(last), -1, 1)))) end
						last = (cf - cf.Position):VectorToWorldSpace(V3.new(0, 0, -1))
					end
				end
			end
			if worst > 0.03 then fail(string.format("shot %d %s: hero %.0f %% of the screen outside the free part (fov %.0f)", n, name, worst * 100, fov)) end
			if near < 0.8 then fail(string.format("shot %d %s: camera %.1f studs from a car", n, name, near)) end
			if name == "16:9" or name == "phone" then print(string.format("  shot %d %-6s fov %.0f  hero fills %.0f %%  over the edge %.1f %%  camera clear %.1f  turns %.2f deg a step", n, name, fov, small * 100, math.max(worst, 0) * 100, near, jump)) end
		end
	end
end
print(if bad == 0 then "ALL GOOD" else `{bad} FAILED`)
