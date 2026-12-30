-- Writes where cars and camera are in chosen moments, so Blender can draw them: lune run tools/stage/views.luau <file>
local fs, serde, process = require("@lune/fs"), require("@lune/serde"), require("@lune/process")
local env = require("./load")
local Stage, Scenes, V2 = env.Stage, env.Scenes, env.V2
local out = {}
for _, scene in Scenes do
	local stage = setmetatable({ Cars = {} }, Stage)
	for i, c in scene.Cars do stage.Cars[i] = { move = if c.late then c.move(stage) else c.move } end
	for n, shot in scene.Shots do
		for _, k in { 0.3, 0.8 } do
			local t = shot.length * k
			local sim = shot.sim + t * Stage.SLOW
			shot.settled = nil
			local cf, fov = stage:View(shot, t, sim, V2.zero, V2.new(1920, 1080))
			local cars = {}
			for i, c in stage.Cars do
				local m = c.move(sim)
				table.insert(cars, { name = scene.Cars[i].name, x = m.x, s = m.s, yaw = m.yaw, roll = m.roll, pitch = m.pitch, air = m.air and { m.air:GetComponents() } })
			end
			table.insert(out, { scene = scene.Name, shot = n, k = k, cam = { (cf - Stage.HOME):GetComponents() }, fov = fov, cars = cars })
		end
	end
end
fs.writeFile(process.args[1], serde.encode("json", out))
print(#out .. " views")
