--!strict
-- The city as the film sees it: a lit skyline standing along the inside of the beltway, streams of
-- far-off traffic, and reflector posts whipping past the lens. On this client only, gone before the
-- chase leaves the beltway. Neon boxes that never move are drawn together, so it costs very little.
local UserInputService = game:GetService("UserInputService")

local Skyline = {}

local SMALL = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled -- phones: half the windows

local WARM, COOL, WHITE = Color3.fromRGB(255, 196, 120), Color3.fromRGB(150, 196, 255), Color3.fromRGB(255, 236, 208)
local CROWNS = { Color3.fromRGB(255, 92, 48), Color3.fromRGB(64, 150, 255), Color3.fromRGB(196, 90, 255), Color3.fromRGB(80, 226, 220) }

local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Size, p.CFrame, p.Color, p.Material, p.Parent = size, cf, color, material, parent
	return p
end

-- `world`: the scene (World.At). `from`..`to`: the stretch of road it stands along, in studs.
-- Returns { Stream(t), Destroy() }.
-- Low graphics levels stop drawing about a thousand studs away, and a script cannot tell which level
-- "Automatic" has settled on: so the back rows stand nearer and smaller for everybody, which looks the
-- same from the road.
local SHRINK = 0.6

-- Does this device draw far away? Phones, a low graphics setting, or "Automatic" on a machine too
-- slow to have climbed (`fps`: what it managed just now) do not.
function Skyline.Short(fps: number): boolean
	local ok, level = pcall(function()
		return (UserSettings():GetService("UserGameSettings") :: any).SavedQualityLevel.Value
	end)
	return SMALL or ok and (level > 0 and level <= 4 or level == 0 and fps < 40)
end

-- For those devices: the rest of the city as a painted backdrop would have it. A few dozen small
-- towers that go along with the camera at a distance that is always drawn, so they read as miles
-- away. `dir`: the way the road runs. Call Move every frame with the camera's place.
function Skyline.Backdrop(parent: Instance, dir: Vector3): any
	local m = Instance.new("Model")
	m.Name = "FilmBackdrop"
	local rng = Random.new(41)
	local R = 470
	local parts: { BasePart }, rest = {}, {}
	local flat = CFrame.lookAt(Vector3.zero, Vector3.new(dir.X, 0, dir.Z))
	local function put(size: Vector3, cf: CFrame, color: Color3, material: Enum.Material)
		table.insert(parts, part(m, size, cf, color, material))
		table.insert(rest, cf)
	end
	for i = 1, 34 do
		local angle = math.rad(2.5 + 62 * (i / 34) ^ 1.35) -- bunched together where the road runs out
		local near = i / 34
		local high = rng:NextNumber(26, 60) * (0.55 + 0.9 * near) * (if rng:NextNumber() < 0.3 then 1.7 else 1)
		local wide = rng:NextNumber(9, 16) * (0.6 + 0.7 * near)
		local base = flat * CFrame.Angles(0, -angle, 0) * CFrame.new(0, -14, -R - rng:NextNumber(0, 30))
		put(Vector3.new(wide, high, wide), base * CFrame.new(0, high / 2, 0), Color3.fromRGB(4, 5, 10), Enum.Material.SmoothPlastic)
		local tint = if rng:NextNumber() < 0.62 then WARM else COOL
		for _ = 1, 4 do
			put(Vector3.new(wide * rng:NextNumber(0.15, 0.4), 0.8, 0.3), base * CFrame.new(rng:NextNumber(-0.28, 0.28) * wide, high * rng:NextNumber(0.3, 0.94), wide / 2 + 0.2), tint:Lerp(Color3.new(), rng:NextNumber(0.1, 0.5)), Enum.Material.Neon)
		end
		if high > 58 then
			put(Vector3.new(wide + 0.4, 0.7, wide + 0.4), base * CFrame.new(0, high - 2.5, 0), CROWNS[rng:NextInteger(1, #CROWNS)], Enum.Material.Neon)
		end
	end
	m.Parent = parent
	local poses = table.clone(rest)
	return {
		Move = function(_: any, eye: Vector3, road: number)
			-- Stands on the ground far off: its foot stays near the horizon however high the camera is.
			local at = Vector3.new(eye.X, road + (eye.Y - road) * 0.9, eye.Z)
			for i, cf in rest do
				poses[i] = cf + at
			end
			workspace:BulkMoveTo(parts, poses, Enum.BulkMoveMode.FireCFrameChanged)
		end,
		Destroy = function()
			m:Destroy()
		end,
	}
end

function Skyline.Build(world: any, from: number, to: number, plain: boolean?): any
	local m = Instance.new("Model")
	m.Name = "FilmSkyline"
	local rng = Random.new(77 + from)

	-- Towers in three rows, the tallest at the back; `side` 1 is the inside of the loop.
	local function tower(s: number, x: number, wide: number, deep: number, high: number)
		local k = if x > 760 then SHRINK else 1
		x, wide, deep, high = x * k, wide * k, deep * k, high * k
		local base = world:At(s, x, 0)
		local shell = Color3.fromRGB(17, 21, 34):Lerp(Color3.fromRGB(28, 32, 48), rng:NextNumber())
		part(m, Vector3.new(wide, high, deep), base * CFrame.new(0, high / 2 - 6, 0), shell, Enum.Material.SmoothPlastic)
		local facing = -math.sign(x) -- the side that looks at the road
		local floors = math.max(math.floor(high / 17), 3)
		local tint = if rng:NextNumber() < 0.62 then WARM else COOL
		for _ = 1, math.floor((8 + high / 24) * (if SMALL then 0.5 else 1)) do
			local y = rng:NextInteger(1, floors) * 17 - 4
			local color = (if rng:NextNumber() < 0.15 then WHITE else tint):Lerp(Color3.new(), rng:NextNumber(0.05, 0.5))
			if rng:NextNumber() < 0.55 then
				local long = rng:NextNumber(0.07, 0.34) * deep
				part(m, Vector3.new(0.6, 3.2, long), base * CFrame.new(facing * (wide / 2 + 0.3), y, rng:NextNumber(-0.5, 0.5) * (deep - long - 6)), color, Enum.Material.Neon)
			else -- facing back down the road, where the camera comes from
				local long = rng:NextNumber(0.07, 0.34) * wide
				part(m, Vector3.new(long, 3.2, 0.6), base * CFrame.new(rng:NextNumber(-0.5, 0.5) * (wide - long - 6), y, deep / 2 + 0.3), color, Enum.Material.Neon)
			end
		end
		if high > 420 * k then
			local crown = CROWNS[rng:NextInteger(1, #CROWNS)]
			part(m, Vector3.new(wide + 1.5, 3, deep + 1.5), base * CFrame.new(0, high - 14, 0), crown, Enum.Material.Neon)
			part(m, Vector3.new(3, 60, 3), base * CFrame.new(0, high + 22, 0), shell, Enum.Material.SmoothPlastic)
			part(m, Vector3.new(6, 6, 6), base * CFrame.new(0, high + 54, 0), Color3.fromRGB(255, 40, 30), Enum.Material.Neon)
		end
	end
	-- The real exits cross every 6000 studs (first at 15000): keep their ramps clear.
	local function exitNear(s: number, room: number): boolean
		local along = -world:At(s, 0, 0).Position.Z
		return math.abs((along - 15000 + 3000) % 6000 - 3000) < room
	end
	local function box(s: number, x: number, size: Vector3, y: number, color: Color3, lit: boolean?)
		part(m, size, world:At(s, x, 0) * CFrame.new(0, y, 0), color, if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic)
	end
	-- What lies between the road and the towers, and over on the far side: a service road under its
	-- lamps, yards and shops with their signs on, and a town going up the hill in the dark.
	local TARMAC, STEEL, SODIUM = Color3.fromRGB(19, 20, 24), Color3.fromRGB(46, 49, 56), Color3.fromRGB(255, 178, 96)
	local step = if SMALL then 260 else 150
	for _, side in { 1, -1 } do
		local edge = if side > 0 then 78 else -146 -- the other carriageway is on that side
		for at = from + 40, (if plain then to else to + 700), step do
			if not exitNear(at, 760) then
				box(at + step / 2, edge, Vector3.new(24, 0.3, step), 0.45, TARMAC)
				local post = edge - side * 15
				box(at, post, Vector3.new(0.7, 26, 0.7), 13, STEEL)
				box(at, post + side * 4, Vector3.new(8, 0.5, 1.4), 26, SODIUM, true)
				local wide, deep, high = rng:NextNumber(46, 92), rng:NextNumber(60, step * 0.7), rng:NextNumber(16, 34)
				local x = edge + side * (rng:NextNumber(34, 60) + wide / 2)
				local shell = Color3.fromRGB(66, 71, 88):Lerp(Color3.fromRGB(98, 84, 76), rng:NextNumber())
				box(at + step / 2, x, Vector3.new(wide, high, deep), high / 2, shell)
				local face = x - side * (wide / 2 + 0.3)
				local glass = (if rng:NextNumber() < 0.65 then WARM else COOL):Lerp(Color3.new(), 0.4)
				local bays = if SMALL then 2 else rng:NextInteger(3, 5)
				for bay = 1, bays do -- shop windows; now and then one is dark
					if rng:NextNumber() < 0.8 then
						box(at + step / 2 + ((bay - 0.5) / bays - 0.5) * deep * 0.86, face, Vector3.new(0.5, 4.2, deep * 0.62 / bays), 3.6, glass, true)
					end
				end
				if rng:NextNumber() < 0.55 then
					box(at + step / 2, face, Vector3.new(0.6, 1.5, deep * 0.26), high - 3, CROWNS[rng:NextInteger(1, #CROWNS)], true)
				end
				if rng:NextNumber() < 0.4 then -- a second, taller block behind it
					box(at + step / 2, x + side * (wide / 2 + 60), Vector3.new(70, high * 2.2, deep), high * 1.1, shell:Lerp(Color3.new(), 0.3))
					box(at + step / 2, x + side * (wide / 2 + 24.7), Vector3.new(0.5, 2.6, deep * 0.6), high * 1.8, WARM:Lerp(Color3.new(), 0.3), true)
				end
			end
		end
		task.wait()
	end
	for _ = 1, math.floor((to - from) / (if SMALL then 90 else 34)) do -- the town on the far side
		local far = rng:NextNumber(330, 1150)
		local size = rng:NextNumber(1.6, 3.4) * (0.7 + far / 900)
		box(rng:NextNumber(from, to + 900), -far, Vector3.new(size, size * 0.7, size), 5 + (far - 330) * 0.085 + rng:NextNumber(-3, 9), if rng:NextNumber() < 0.75 then SODIUM else WHITE, true)
	end

	local s = if plain then from + 60 else from + 980
	while s < (if plain then to - 60 else to + 2600) do
		if exitNear(s, 260) then
			s += 520
		end
		tower(s, rng:NextNumber(520, 700), rng:NextNumber(70, 120), rng:NextNumber(70, 130), rng:NextNumber(110, 240))
		tower(s + rng:NextNumber(40, 160), rng:NextNumber(860, 1150), rng:NextNumber(90, 140), rng:NextNumber(90, 150), rng:NextNumber(260, 520))
		if rng:NextNumber() < 0.72 then
			tower(s + rng:NextNumber(40, 200), rng:NextNumber(1300, 1750), rng:NextNumber(110, 170), rng:NextNumber(110, 170), rng:NextNumber(560, 980))
		end
		s += rng:NextNumber(210, 300)
		task.wait()
	end

	-- Reflectors on the barriers: nothing says speed like something close going by.
	for at = from + 60, to, if SMALL then 110 else 62 do
		for _, side in { -1, 1 } do
			part(m, Vector3.new(0.25, 0.7, 0.25), world:At(at, side * 37.6, 3.4), if side > 0 then Color3.fromRGB(255, 118, 16) else Color3.fromRGB(255, 72, 48), Enum.Material.Neon)
		end
	end

	-- Two rivers of light on the city's own roads: white towards us, red away.
	local moving: { BasePart }, lanes = {}, {}
	for i = 1, if plain then 0 else 44 do
		local away = i % 2 == 0
		local p = part(m, Vector3.new(3.4, 1.2, 7), CFrame.new(0, -500, 0), if away then Color3.fromRGB(255, 46, 34) else Color3.fromRGB(255, 240, 214), Enum.Material.Neon)
		moving[i] = p
		lanes[i] = { x = (if away then 392 else 376) + rng:NextInteger(0, 1) * 7, at = rng:NextNumber(), v = rng:NextNumber(76, 110), away = away }
	end
	m.Parent = world.folder

	local span = 2300
	local poses = table.create(#moving, CFrame.new())
	return {
		-- Moves the far traffic (only worth calling while the picture shows it).
		Stream = function(_: any, t: number)
			for i, lane in lanes do
				local along = (lane.at * span + (if lane.away then 1 else -1) * lane.v * t) % span
				poses[i] = world:At(from + 260 + along, lane.x, 1.6)
			end
			workspace:BulkMoveTo(moving, poses, Enum.BulkMoveMode.FireCFrameChanged)
		end,
		Destroy = function()
			m:Destroy()
		end,
	}
end

-- For the chase: carries the skyline on beside the road, a stretch at a time, as far as `stop`.
-- `film`: the set the opening was shot on, dropped once it is behind us. Returns the undo.
local LENGTH = 3000
function Skyline.Follow(world: any, where: () -> number, film: any, stop: number): () -> ()
	local sets: { [number]: any } = {}
	local alive = true
	task.spawn(function()
		while alive do
			local s = where()
			local first, last = math.max((s - 900) // LENGTH, 3), (s + 3600) // LENGTH
			for k = first, last do
				if not sets[k] and (k + 1) * LENGTH < stop and alive then
					sets[k] = Skyline.Build(world, k * LENGTH, (k + 1) * LENGTH, true)
				end
			end
			for k, set in sets do
				if k < first or s > stop then
					set:Destroy()
					sets[k] = nil
				end
			end
			if film and s > 9600 then
				film:Destroy()
				film = nil
			end
			if s > stop then
				break
			end
			task.wait(0.5)
		end
	end)
	return function()
		alive = false
		for _, set in sets do
			set:Destroy()
		end
	end
end

return Skyline
