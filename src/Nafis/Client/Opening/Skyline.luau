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
-- Low graphics settings stop drawing about a thousand studs away: there the back rows stand nearer
-- and smaller, which looks the same from the road.
local function near(): boolean
	local ok, level = pcall(function()
		return (UserSettings():GetService("UserGameSettings") :: any).SavedQualityLevel.Value
	end)
	return SMALL or ok and level > 0 and level <= 4
end

function Skyline.Build(world: any, from: number, to: number, plain: boolean?): any
	local m = Instance.new("Model")
	m.Name = "FilmSkyline"
	local rng = Random.new(77 + from)

	-- Towers in three rows, the tallest at the back; `side` 1 is the inside of the loop.
	local shrink = if near() then 0.6 else 1
	local function tower(s: number, x: number, wide: number, deep: number, high: number)
		local k = if x > 760 then shrink else 1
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
	local s = if plain then from + 60 else from + 980
	while s < (if plain then to - 60 else to + 2600) do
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
