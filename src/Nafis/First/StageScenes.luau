--!strict
-- The four chapters of the loading screen. Each has its own place, hour, colours and way of filming:
--   sunset  golden hour    the gold Zed squeezes between two lorries         tracking, low and close
--   chase   midnight rain  the blue BMV with two police cars behind it       backing away, then over a roof
--   race    neon downtown  RS3, K63 and Suprema leave the lights together    drifting across, then beside a wheel
--   crash   dark highway   a cruiser goes over in a blast behind the S5      wide and still, then long and close
-- Read by Stage (what is where) and StageShow (light, shots).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Moves = require(script.Parent:WaitForChild("StageMoves")) :: any

local rgb, v3, v2 = Color3.fromRGB, Vector3.new, Vector2.new
local at, looking = CFrame.new, CFrame.Angles(0, math.pi, 0) -- looking: back along the car

-- Tyre and pipe places in a car's own frame, looking back.
local function wheels(x: number, z: number): { [string]: any }
	return { Wheel1 = { road = true, at = at(-x, 0.35, z) * looking }, Wheel2 = { road = true, at = at(x, 0.35, z) * looking } }
end

local function spray(car: number, speed: number, x: number, z: number, much: number, tint: Color3?): any
	return { name = "Spray", car = car, setup = { wheels = 2, speed = speed, wide = 1, much = much, tint = tint }, frames = wheels(x, z) }
end

-- Places -------------------------------------------------------------------------------------------------------

-- The game's own highway deck with barriers and light poles, and a floor below so nobody sees the city.
local function highway(folder: Instance, assets: any, kit: any, o: any)
	for i = -2, 1 do
		kit.Copy(folder, assets.HighwayHD:FindFirstChild("HwDeck"), kit.At(0, -1, i * 256))
		for _, side in { -1, 1 } do
			kit.Copy(folder, assets.HighwayHD:FindFirstChild("HwBarrier"), kit.At(side * 36.6, 0, i * 256))
		end
		local film = kit.Part(folder, "Film", v3(72, 0.02, 256), rgb(10, 10, 13), Enum.Material.SmoothPlastic)
		film.Reflectance, film.Transparency, film.CastShadow, film.CFrame = 1, o.wet, false, kit.At(0, 0.02, i * 256)
	end
	local count = math.floor(330 / o.gap)
	for i = -count, count - 1 do
		for _, side in { -1, 1 } do
			local z = i * o.gap + (if side > 0 then o.gap / 2 else 0) - 60
			local pole = kit.Copy(folder, assets.Highway:FindFirstChild("LightPole"), kit.At(side * 38, 0, z, if side > 0 then 0 else math.pi))
			local lamp = pole and pole:FindFirstChild("Lamp", true)
			if lamp and lamp:IsA("BasePart") then
				lamp.Material, lamp.Color = Enum.Material.Neon, o.lamp
				if math.abs(z) < 170 then
					kit.Lamp(lamp, o.light, 58, o.bright, 118)
				end
			end
		end
	end
	for _, z in { -235, 215 } do
		kit.Copy(folder, assets.Roadside:FindFirstChild("Overpass"), kit.At(0, 0, z))
	end
	kit.Copy(folder, assets.City:FindFirstChild("BridgeTower"), kit.At(0, -26, -620))
	for i = -4, 3 do
		for _, side in { -1, 1 } do -- each lamp's long reflection on the road
			kit.Glow(folder, kit.At(side * 27, 0.06, i * o.gap + (if side > 0 then o.gap / 2 else 0) - 60), 9, 34, o.light, 0.8)
		end
	end
	local ground = kit.Part(folder, "Ground", v3(2040, 4, 2040), o.ground, Enum.Material.SmoothPlastic)
	ground.CFrame, ground.CastShadow = kit.At(0, -26, 0), false
end

local function skyline(folder: Instance, assets: any, kit: any, count: number, seed: number, near: number, far: number, lit: { Color3 }?)
	local r = Random.new(seed)
	local plain, city = { "Slab", "Twist", "Drum", "Spire", "Needle", "Obelisk" }, { "GlassTower", "ArtDecoTower", "Tenement", "ArtDecoTower" }
	for i = 1, count do
		local side = if i % 2 == 0 then 1 else -1
		if i % 4 == 0 then
			local red = kit.Part(folder, "Warning", v3(3, 3, 3), rgb(255, 40, 34), Enum.Material.Neon, Enum.PartType.Ball)
			red.CastShadow, red.CFrame = false, kit.At(side * r:NextNumber(near, far), r:NextNumber(150, 330), -900 + (i / count) * 1500)
		end
		local z = -960 + (i / count) * 1900
		local lift = kit.At(side * r:NextNumber(near, far), -26, z, math.pi / 2 * r:NextInteger(0, 3) + r:NextNumber(-0.2, 0.2))
		if lit and i % 3 ~= 0 then -- towers of the city, their windows lit
			kit.Windows(kit.Copy(folder, assets.City:FindFirstChild(city[r:NextInteger(1, #city)]), lift, r:NextNumber(0.7, 1.15)), lit[r:NextInteger(1, #lit)])
		else
			kit.Copy(folder, assets.Skyline:FindFirstChild(plain[r:NextInteger(1, #plain)]), lift, r:NextNumber(0.13, 0.3))
		end
	end
end

-- Headlights and tail lights far away, on the clock like everything else.
local function farTraffic(folder: Instance, kit: any, seed: number, count: number): (number) -> ()
	local r, list = Random.new(seed), {}
	for i = 1, count do
		local away = i % 2 == 0
		local pair = {}
		for _, side in { -1, 1 } do
			local p = kit.Part(folder, "FarLight", v3(0.5, 0.35, 0.2), if away then rgb(255, 40, 30) else rgb(255, 238, 208), Enum.Material.Neon)
			p.CastShadow = false
			table.insert(pair, { p = p, side = side })
		end
		table.insert(list, { pair = pair, x = (if away then 22 else -26) + r:NextInteger(0, 1) * 6, z = -r:NextNumber(160, 480), v = if away then 120 else -130 })
	end
	return function(sim: number)
		for _, c in list do
			for _, l in c.pair do
				l.p.CFrame = kit.At(c.x + l.side * 1.5, 1.6, c.z - c.v * sim)
			end
		end
	end
end

local WARM = { rgb(120, 84, 48), rgb(104, 78, 54), rgb(70, 74, 92) }
local COLD = { rgb(92, 108, 140), rgb(150, 116, 70), rgb(60, 78, 120) }

-- 1. Sunset -------------------------------------------------------------------------------------------------------

local ZED, TANKER, BOX = 197, 108, 116
local sunset = {
	Name = "sunset",
	Cars = {
		{ kind = "rig", name = "NissonZed", paint = rgb(206, 160, 48), coat = 0.7, beams = 3, move = Moves.Drive({ at = 0, x = 0, speed = ZED, pull = 26, weave = { 0.3, 9, 0.4 }, base = 10.2 }) },
		{ kind = "lorry", name = "OilTanker", axles = { -9.6, 5.9, 9.6 }, colour = rgb(196, 200, 208), cab = rgb(128, 24, 28), brake = 0.17, move = Moves.Drive({ at = 13, x = 11.3, speed = TANKER, turns = { { -0.1, 0.45, -1.5 } }, brake = { 0.17, 22 }, weave = { 0.1, 3, 2 }, soft = 0.4, base = 17 }) },
		{ kind = "lorry", name = "BoxTruck", axles = { -7.4, 6.8 }, colour = rgb(214, 216, 220), cab = rgb(24, 62, 84), move = Moves.Drive({ at = 6, x = -11.4, speed = BOX, turns = { { -0.1, 0.45, 1.6 } }, weave = { 0.1, 3, 3 }, soft = 0.4, base = 14 }) },
	},
	Effects = {
		spray(1, ZED, 3.1, 6.5, 0.9),
		spray(2, TANKER, 2.9, 11.2, 1.2),
		spray(3, BOX, 2.9, 8.4, 1.1),
		{ name = "Exhaust", car = 1, setup = { pipes = 2, speed = ZED, pops = { 0.155, 0.171, 0.262 }, radius = 0.26 }, frames = { Pipe1 = { at = at(-1.676, 1.112, 8.51) * looking }, Pipe2 = { at = at(1.676, 1.112, 8.51) * looking } } },
	},
	Kicks = {
		-- tail lamps on the road behind the lorries
		{ car = 2, at = v3(0, 1.8, 14.4), range = 9, bright = 0.7, colour = rgb(255, 40, 30) },
		{ car = 3, at = v3(0, 1.8, 12.4), range = 9, bright = 0.7, colour = rgb(255, 40, 30) },
		{ car = 1, at = v3(-6.5, 1.4, -5), range = 11, bright = 0.9, colour = rgb(255, 214, 170) },
		{ car = 1, at = v3(5.5, 1.2, 9), range = 11, bright = 0.7, colour = rgb(255, 170, 120) },
	},
	Set = function(folder: Instance, assets: any, quality: number, kit: any): any
		highway(folder, assets, kit, { wet = 0.84, gap = 52, lamp = rgb(255, 196, 128), light = rgb(255, 178, 104), bright = 2.6, ground = rgb(22, 20, 28) })
		skyline(folder, assets, kit, if quality < 1 then 14 else 34, 5, 230, 720, WARM)
		return { Pose = farTraffic(folder, kit, 3, 8) }
	end,
	Look = {
		ClockTime = 17.62, GeographicLatitude = -10, Brightness = 2.6, ExposureCompensation = 0.12, ShadowSoftness = 0.2,
		Ambient = rgb(62, 54, 74), OutdoorAmbient = rgb(100, 84, 110), EnvironmentDiffuseScale = 0.75, EnvironmentSpecularScale = 1,
		ColorShift_Top = rgb(255, 176, 104), ColorShift_Bottom = rgb(0, 0, 0), GlobalShadows = true, FogEnd = 100000,
	},
	Air = { Density = 0.38, Offset = 0.1, Color = rgb(226, 160, 128), Decay = rgb(96, 58, 92), Glare = 0.4, Haze = 2.6 },
	Grade = { Contrast = 0.14, Saturation = 0.1, TintColor = rgb(255, 240, 228) },
	Shots = {
		-- low between the lanes, both lorries towering beside it
		{ sim = 0, length = 9, on = 1, from = { v3(-3.6, 0.9, -28), v3(-1.6, 1.5, -31) }, hero = { { v3(-4.1, 0, -8.8), v3(-4.1, 0, -8.8) }, { v3(4.1, 4.9, 7), v3(4.1, 4.9, 7) } }, fov = { 22, 52 }, lean = v2(4, 2.4) },
		-- from under the tanker, between its axles: the Zed's wheels go by an arm's length away
		{ sim = 0.05, length = 6.5, on = 1, ride = 2, under = 2, from = { v3(1, 1, 0.6), v3(0.6, 1.05, 1.4) }, hero = { { v3(1, 0, -7.4), v3(1, 0, 1.6) }, { v3(4, 3.4, -1.6), v3(4, 3.4, 7.6) } }, fov = { 26, 76 }, lean = v2(2.5, 1.5) },
		-- close behind the pipes, almost on the road
		{ sim = 0.1, length = 9, on = 1, from = { v3(2.9, 0.75, 21), v3(1.5, 1.1, 18.8) }, hero = { { v3(-4, 0, 3), v3(-4, 0, 3) }, { v3(4, 4.4, 8.8), v3(4, 4.4, 8.8) } }, fov = { 26, 72 }, lean = v2(4, 2.2) },
	},
}

-- 2. Midnight chase ---------------------------------------------------------------------------------------------------

local BMV, COP = 184, 196
local chase = {
	Name = "chase",
	Cars = {
		-- one lane to the left, away from the car that wants to come alongside
		{ kind = "rig", name = "BmvM44", paint = rgb(18, 58, 150), beams = 3, move = Moves.Drive({ at = 0, x = 5, speed = BMV, turns = { { -0.1, 0.75, -10 } }, base = 11.4 }) },
		{ kind = "police", name = "PoliceCruiser", phase = 0, beams = 2.4, move = Moves.Drive({ at = -29, x = 9.5, speed = COP, pull = 10, turns = { { 0.1, 0.9, -8 } }, base = 12.2, soft = 0.9 }) },
		{ kind = "police", name = "PoliceInterceptor", phase = 0.42, beams = 2.4, move = Moves.Drive({ at = -41, x = -7.5, speed = COP + 4, pull = 14, weave = { 0.35, 7, 1 }, base = 12.2, soft = 0.9 }) },
	},
	Effects = {
		spray(1, BMV, 3.1, 7, 1.3, rgb(176, 190, 224)),
		spray(2, COP, 3.4, 7.3, 1.2, rgb(176, 190, 224)),
		spray(3, COP, 3.4, 7.3, 1.2, rgb(176, 190, 224)),
	},
	Kicks = {
		{ car = 1, at = v3(-6.5, 1.6, -6), range = 12, bright = 1, colour = rgb(150, 186, 255) },
		{ car = 1, at = v3(6.5, 3.4, 9), range = 13, bright = 0.8, colour = rgb(255, 70, 80) },
	},
	Set = function(folder: Instance, assets: any, quality: number, kit: any): any
		highway(folder, assets, kit, { wet = 0.62, gap = 40, lamp = rgb(206, 222, 255), light = rgb(168, 196, 255), bright = 2.4, ground = rgb(9, 10, 16) })
		skyline(folder, assets, kit, if quality < 1 then 16 else 40, 11, 95, 420, COLD)
		return { Pose = farTraffic(folder, kit, 8, 6) }
	end,
	Look = {
		ClockTime = 0.4, GeographicLatitude = 30, Brightness = 1.6, ExposureCompensation = 0.45, ShadowSoftness = 0.3,
		Ambient = rgb(26, 32, 54), OutdoorAmbient = rgb(40, 50, 82), EnvironmentDiffuseScale = 0.6, EnvironmentSpecularScale = 1,
		ColorShift_Top = rgb(120, 150, 255), ColorShift_Bottom = rgb(0, 0, 0), GlobalShadows = true, FogEnd = 100000,
	},
	Air = { Density = 0.42, Offset = 0, Color = rgb(74, 88, 130), Decay = rgb(24, 28, 52), Glare = 0, Haze = 2.2 },
	Grade = { Contrast = 0.2, Saturation = 0.12, TintColor = rgb(224, 234, 255) },
	Shots = {
		-- backing away in front of it, the lights swinging behind
		{ sim = 0.05, length = 9, on = 1, steady = true, from = { v3(8, 1.3, -25), v3(4.4, 1.9, -28) }, hero = { { v3(-5, 0, -9), v3(-5, 0, -9) }, { v3(5, 5.4, 8), v3(5, 5.4, 8) } }, fov = { 26, 54 }, lean = v2(6, 2.6) },
		-- over the roof of the first cruiser: its light bar in front, the BMV beyond
		{ sim = 0.16, length = 8, on = 1, from = { v3(7.2, 7.6, 40), v3(5, 6.6, 36) }, hero = { { v3(-4.2, 0, -6), v3(-4.2, 0, -6) }, { v3(4.2, 5.4, 9.6), v3(4.2, 5.4, 9.6) } }, fov = { 22, 46 }, lean = v2(4, 2.4) },
	},
}

-- 3. Neon race -----------------------------------------------------------------------------------------------------------

local NEON = { rgb(196, 60, 255), rgb(40, 214, 255), rgb(255, 46, 150), rgb(96, 92, 255) }
local GO = 74
local race = {
	Name = "race",
	Cars = {
		{ kind = "rig", name = "MercK63Coupe", paint = rgb(150, 154, 162), beams = 2.6, move = Moves.Drive({ at = 0, x = 0.6, speed = GO, pull = 35, slip = 0.3, weave = { 0.16, 8, 0.6 }, base = 11.4 }) },
		{ kind = "rig", name = "AvdiRS3", paint = rgb(9, 132, 83), beams = 2.6, move = Moves.Drive({ at = 7.5, x = -11, speed = GO + 6, pull = 38, base = 10.5 }) },
		{ kind = "rig", name = "Suprema", paint = rgb(176, 26, 30), beams = 2.6, move = Moves.Drive({ at = -5, x = 11.8, speed = GO - 3, pull = 33, slip = 0.12, weave = { 0.12, 7, 2 }, base = 9.9 }) },
	},
	Effects = {
		{ name = "TyreSmoke", car = 1, setup = { wheels = 2, slip = 0.3 }, frames = wheels(3.1, 6.3) },
		{ name = "TyreSmoke", car = 3, setup = { wheels = 2, slip = 0.12 }, frames = wheels(3.1, 5.6) },
		{ name = "Exhaust", car = 1, setup = { pipes = 4, speed = GO, pops = { 0.2, 0.214 }, radius = 0.2 }, frames = {
			Pipe1 = { at = at(-2.33, 1.35, 9.8) * looking }, Pipe2 = { at = at(-1.84, 1.35, 9.8) * looking }, Pipe3 = { at = at(1.84, 1.35, 9.8) * looking }, Pipe4 = { at = at(2.33, 1.35, 9.8) * looking },
		} },
	},
	Kicks = {
		{ car = 1, at = v3(-5.5, 1.6, -9), range = 12, bright = 1.1, colour = rgb(206, 110, 255) },
		{ car = 1, at = v3(5.5, 1.3, 7), range = 11, bright = 1, colour = rgb(80, 220, 255) },
	},
	Set = function(folder: Instance, assets: any, quality: number, kit: any): any
		local r = Random.new(21)
		local fronts = { "Tenement", "ArtDecoTower", "BillboardTower", "GlassTower", "Tenement", "ArtDecoTower" }
		for i = -3, 3 do
			kit.Copy(folder, assets.City:FindFirstChild("StreetSegment"), kit.At(0, -1, i * 90))
			local film = kit.Part(folder, "Film", v3(47, 0.02, 90), rgb(10, 10, 13), Enum.Material.SmoothPlastic)
			film.Reflectance, film.Transparency, film.CastShadow, film.CFrame = 1, 0.7, false, kit.At(0, 0.05, i * 90)
			for _, side in { -1, 1 } do
				local colour = NEON[r:NextInteger(1, #NEON)]
				local z = i * 90 + r:NextNumber(-6, 6)
				kit.Windows(kit.Copy(folder, assets.City:FindFirstChild(fronts[r:NextInteger(1, #fronts)]), kit.At(side * 78, 0, z, if side > 0 then math.pi / 2 else -math.pi / 2)), COLD[r:NextInteger(1, #COLD)])
				-- signs and edges of light on the fronts; every other one also lights the street
				for n = 1, 3 do
					local tube = kit.Part(folder, "Neon", if n == 1 then v3(0.5, r:NextNumber(26, 60), 0.5) elseif n == 2 then v3(0.5, 0.6, r:NextNumber(18, 34)) else v3(0.5, r:NextNumber(5, 9), 3), if n == 2 then NEON[r:NextInteger(1, #NEON)] else colour, Enum.Material.Neon)
					tube.CastShadow = false
					tube.CFrame = kit.At(side * 41.5, if n == 1 then 34 elseif n == 2 then 12.5 else 19, z + (n - 2) * 17)
				end
				if quality >= 1 or i % 2 == 0 then
					local spill = kit.Part(folder, "Spill", v3(0.2, 0.2, 0.2), Color3.new(), Enum.Material.SmoothPlastic)
					spill.Transparency, spill.CastShadow, spill.CFrame = 1, false, kit.At(side * 34, 9, z)
					kit.Lamp(spill, colour, 46, 2.2)
				end
				kit.Copy(folder, assets.City:FindFirstChild("StreetLamp"), kit.At(side * 26, 0.6, i * 90 + 40, if side > 0 then 0 else math.pi))
			end
		end
		local ground = kit.Part(folder, "Ground", v3(2040, 4, 2040), rgb(10, 8, 16), Enum.Material.SmoothPlastic)
		ground.CFrame, ground.CastShadow = kit.At(0, -4, 0), false
		-- the lights they left from
		kit.Copy(folder, assets.City:FindFirstChild("TrafficLight"), kit.At(-27, 0.6, -8))
		return {}
	end,
	Look = {
		ClockTime = 20.6, GeographicLatitude = 20, Brightness = 1.4, ExposureCompensation = 0.4, ShadowSoftness = 0.3,
		Ambient = rgb(48, 30, 76), OutdoorAmbient = rgb(66, 44, 104), EnvironmentDiffuseScale = 0.6, EnvironmentSpecularScale = 1,
		ColorShift_Top = rgb(170, 110, 255), ColorShift_Bottom = rgb(0, 0, 0), GlobalShadows = true, FogEnd = 100000,
	},
	Air = { Density = 0.4, Offset = 0, Color = rgb(112, 68, 160), Decay = rgb(46, 22, 78), Glare = 0, Haze = 2 },
	Grade = { Contrast = 0.18, Saturation = 0.2, TintColor = rgb(246, 232, 255) },
	Shots = {
		-- drifting across in front of all three
		{ sim = 0.02, length = 9, on = 1, from = { v3(-17, 1.6, -27), v3(15, 2.6, -30) }, hero = { { v3(-9, 0, -9), v3(-9, 0, -9) }, { v3(9, 5, 5), v3(9, 5, 5) } }, fov = { 28, 62 }, lean = v2(5, 2.6) },
		-- beside the spinning rear wheel, looking forward along the car
		{ sim = 0.1, length = 8, on = 1, from = { v3(-10, 1.4, 20), v3(-10.6, 1.9, 15.5) }, hero = { { v3(-4, 0, 3), v3(-4, 0, 2) }, { v3(-1.4, 3.8, 9), v3(-1.4, 3.8, 8.6) } }, fov = { 28, 66 }, lean = v2(4.5, 2.2) },
	},
}

-- 4. The cruiser goes over ---------------------------------------------------------------------------------------------------

local RUN = 40
local crash = {
	Name = "crash",
	Cars = {
		{ kind = "rig", name = "AvdiS5", paint = rgb(96, 30, 140), beams = 3, move = Moves.Drive({ at = 34, x = -7, speed = 172, pull = 30, weave = { 0.25, 8, 0 }, base = 11.8 }) },
		{ kind = "police", name = "PoliceCruiser", phase = 0.2, late = true, move = function(_stage: any)
			-- the flight belongs to the VFX system: its blast throws pieces along the same path
			local ours = ReplicatedStorage:FindFirstChild("Nafis")
			local system = ours and ours:FindFirstChild("WickedVFX")
			local films = system and system:FindFirstChild("Cinematics")
			local code = films and films:FindFirstChild("CruiserFlip")
			local path = nil
			if code and code:IsA("ModuleScript") then
				local ok, made = pcall(function()
					return (require(code) :: any).new({ road = CFrame.new(), height = 7.5, speed = RUN })
				end)
				path = if ok and made then made.At else nil
			end
			return Moves.Fly(RUN, 8, path)
		end },
		{ kind = "police", name = "PoliceInterceptor", phase = 0.6, beams = 2.4, move = Moves.Drive({ at = -46, x = -4, speed = 120, pull = -62, turns = { { 0, 0.8, -9 } }, base = 12.2, soft = 1.1 }) },
	},
	Effects = {
		{ name = "Blast", car = 2, setup = { at = 0, size = 26, x = 8, speed = RUN, paint = { rgb(235, 235, 235), rgb(20, 20, 23) } } },
		{ name = "Sparks", car = 2, setup = { from = 0.6, till = 1.6 }, frames = { Contact = { at = at(0, 6, 0) } } },
	},
	Kicks = { { car = 1, at = v3(6, 2.2, 8), range = 14, bright = 1.2, colour = rgb(255, 140, 60) } },
	Set = function(folder: Instance, assets: any, quality: number, kit: any): any
		highway(folder, assets, kit, { wet = 0.8, gap = 96, lamp = rgb(255, 190, 120), light = rgb(255, 160, 90), bright = 1.6, ground = rgb(6, 6, 8) })
		skyline(folder, assets, kit, if quality < 1 then 10 else 20, 31, 380, 900, COLD)
		return {}
	end,
	Look = {
		ClockTime = 1.5, GeographicLatitude = 30, Brightness = 1, ExposureCompensation = 0.35, ShadowSoftness = 0.25,
		Ambient = rgb(24, 22, 30), OutdoorAmbient = rgb(34, 32, 46), EnvironmentDiffuseScale = 0.4, EnvironmentSpecularScale = 0.9,
		ColorShift_Top = rgb(255, 170, 110), ColorShift_Bottom = rgb(0, 0, 0), GlobalShadows = true, FogEnd = 100000,
	},
	Air = { Density = 0.44, Offset = 0, Color = rgb(70, 58, 66), Decay = rgb(28, 18, 22), Glare = 0, Haze = 2.4 },
	Grade = { Contrast = 0.22, Saturation = 0.08, TintColor = rgb(255, 238, 224) },
	Shots = {
		-- wide and nearly still: the car that got away in front, the cruiser in the air behind it
		{ sim = -0.05, length = 9, on = 2, from = { v3(-26.5, 1.5, -46), v3(-25.5, 1.9, -47) }, hero = { { v3(-9, 1, -8), v3(-9, 1, -8) }, { v3(9, 13, 8), v3(9, 13, 8) } }, fov = { 24, 50 }, lean = v2(5, 2.4) },
		-- long and close on the cruiser as it turns over
		{ sim = -0.08, length = 8, on = 2, from = { v3(15, 3, -44), v3(17.5, 4.2, -40) }, hero = { { v3(-8, 1.5, -9), v3(-8, 1.5, -9) }, { v3(8, 12.5, 9), v3(8, 12.5, 9) } }, fov = { 24, 56 }, lean = v2(6, 3) },
	},
}

return { sunset, chase, race, crash }
