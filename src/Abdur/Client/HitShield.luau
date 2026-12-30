--!strict
-- The shield you only see when it works (Abdur 2026-12-25): nothing on the car, but when a car with
-- a shield is hit a small honeycomb patch of reflective tiles lights up just where the hit landed (his
-- wish: not a shell round the whole car). It ripples out from the hit, a harder hit makes a bigger
-- patch, and it is gone in under a second. Client/DriveFX says when a car was hit;
-- for shots the server says which side they came from.
-- Tiles are pooled, stand clear of the body, and any tile that would be inside a wall stays hidden.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local ShieldMath = require(AbdurShared:WaitForChild("ShieldMath"))
local Quality = require(AbdurShared:WaitForChild("Quality"))
local Contract = require(ReplicatedStorage:WaitForChild("Shared").Contract)

local RINGS, RINGS_LOW = 3, 2 -- rings of tiles round the middle one, at the hardest hit
local TILES, TILES_LOW = 37, 19 -- 1 + 3 * rings * (rings + 1)
local PITCH, PITCH_LOW = 1.05, 1.45 -- studs from tile to tile
local SHELLS = 3 -- cars that can show it at the same time
local LIFE = 0.8 -- seconds
local WAVE = 22 -- studs/s the light runs out from the hit
local GAP = 0.55 -- studs between the bodywork and the patch
local POWER = 4 -- how square the shape round the car is (2 = an egg)
local TOUCH = 3.5 -- studs outside the car still counted as what it hit
local REST = 0.22 -- seconds before the same car can show it again
local NEAR = 260 -- studs from the camera
local THICK = 0.05
local SILVER = Color3.fromRGB(206, 228, 246)
local WORN = Color3.fromRGB(255, 196, 120) -- one plate left
local UP = Vector3.yAxis
local WHITE = Color3.new(1, 1, 1)
local FACE = Color3.fromRGB(128, 186, 232) -- the mirror faces, away from the glint
local AWAY = CFrame.new(0, -5000, 0)

type Patch = { middle: Vector3, spots: { CFrame }, widths: { number } }

type Shell = {
	tiles: { BasePart }, -- mirror faces
	rims: { BasePart }, -- the glowing edge of each tile
	light: PointLight?,
	car: Model?,
	body: BasePart?,
	centre: CFrame,
	spots: { CFrame },
	delay: { number },
	strength: { number },
	clear: { boolean }, -- false while the tile would be inside what the car hit
	nextCheck: number,
	startedAt: number,
	color: Color3,
}

local HitShield = {}

local shells: { Shell } = {}
local shownAt: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

-- A honeycomb of `rings` rings round `at` (from the middle of the car's box), laid over a rounded
-- box a little bigger than the car. Nothing goes under the car.
local function patchFor(size: Vector3, at: Vector3, rings: number, pitch: number): Patch
	local half = size / 2 + Vector3.one * GAP
	local floorY = -half.Y * 0.62
	local function onto(v: Vector3): Vector3
		local x, y, z = math.abs(v.X / half.X), math.abs(v.Y / half.Y), math.abs(v.Z / half.Z)
		local d = (x ^ POWER + y ^ POWER + z ^ POWER) ^ (1 / POWER)
		return v / math.max(d, 1e-4)
	end
	local function outAt(p: Vector3): Vector3
		return Vector3.new(
			math.sign(p.X) * math.abs(p.X / half.X) ^ (POWER - 1) / half.X,
			math.sign(p.Y) * math.abs(p.Y / half.Y) ^ (POWER - 1) / half.Y,
			math.sign(p.Z) * math.abs(p.Z / half.Z) ^ (POWER - 1) / half.Z
		).Unit
	end
	local middle = onto(Vector3.new(at.X, math.max(at.Y, floorY * 0.4), at.Z))
	local out = outAt(middle)
	local across = if math.abs(out.Y) > 0.9 then Vector3.xAxis else UP:Cross(out).Unit
	across = (across - out * across:Dot(out)).Unit
	local up = across:Cross(out)

	local points = {}
	for q = -rings, rings do
		for r = math.max(-rings, -q - rings), math.min(rings, -q + rings) do
			local p = onto(middle + across * pitch * (q + r / 2) + up * pitch * r * 0.866)
			if p.Y >= floorY then
				table.insert(points, p)
			end
		end
	end
	local spots, widths = table.create(#points), table.create(#points)
	for i, p in points do
		-- Round a corner of the car the tiles come closer together: make them smaller, never overlapping.
		local nearest = pitch
		for j, q in points do
			if j ~= i then
				nearest = math.min(nearest, (q - p).Magnitude)
			end
		end
		local n = outAt(p)
		-- Tile: thin along Y, flat side towards its neighbour in the row (X).
		spots[i] = CFrame.fromMatrix(p, (across - n * across:Dot(n)).Unit, n)
		widths[i] = nearest * 0.92
	end
	return { middle = middle, spots = spots, widths = widths }
end

-- What a ray from inside the car should ignore: the car, the people in it and the patch itself.
local folder: Folder? = nil
local function outside(car: Model): RaycastParams
	local skip: { Instance } = { car, folder :: Instance }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(skip, player.Character)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = skip
	return params
end

-- Where along that side the car really touched something: a pole at one corner lights that corner,
-- not the middle of the bumper. `at` comes back unchanged when nothing is close enough.
local function contact(body: BasePart, size: Vector3, at: Vector3, params: RaycastParams): Vector3
	local away = (at - body.Position) * Vector3.new(1, 0, 1)
	if away.Magnitude < 0.1 then
		return at
	end
	local way = away.Unit
	local side = UP:Cross(way)
	local right, back = body.CFrame.RightVector, body.CFrame.LookVector
	local function span(v: Vector3): number
		return math.abs(v:Dot(right)) * size.X / 2 + math.abs(v:Dot(back)) * size.Z / 2
	end
	local wide = span(side)
	local reach = away.Magnitude + TOUCH
	local hits: { { off: number, far: number } } = {}
	local closest = math.huge
	for i = -4, 4 do
		local off = i / 4 * wide * 0.94
		local found = workspace:Raycast(body.Position + side * off, way * reach, params)
		if found then
			table.insert(hits, { off = off, far = found.Distance })
			closest = math.min(closest, found.Distance)
		end
	end
	local sum, count = 0, 0
	for _, h in hits do
		if h.far < closest + 0.8 then
			sum += h.off
			count += 1
		end
	end
	return if count > 0 then at + side * (sum / count) else at
end

-- The box the shell goes round, from the car's PrimaryPart: everything you see of the car (roof,
-- wing and mirrors too, the hitbox is smaller), down to the bottom of the hitbox.
local wraps: { [Model]: { centre: CFrame, size: Vector3 } } = setmetatable({}, { __mode = "k" }) :: any
local function wrap(car: Model): (CFrame, Vector3)
	local known = wraps[car]
	if known then
		return known.centre, known.size
	end
	local body = car.PrimaryPart
	if not body then
		return CFrame.identity, Vector3.one
	end
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	local hitbox = car:FindFirstChild("Hitbox")
	for _, part in car:GetDescendants() do
		if part:IsA("BasePart") and (part.Transparency < 0.95 or part == hitbox) then
			local at = body.CFrame:ToObjectSpace(part.CFrame)
			local half = part.Size / 2
			local reach = Vector3.new(
				math.abs(at.XVector.X) * half.X + math.abs(at.YVector.X) * half.Y + math.abs(at.ZVector.X) * half.Z,
				math.abs(at.XVector.Y) * half.X + math.abs(at.YVector.Y) * half.Y + math.abs(at.ZVector.Y) * half.Z,
				math.abs(at.XVector.Z) * half.X + math.abs(at.YVector.Z) * half.Y + math.abs(at.ZVector.Z) * half.Z
			)
			low, high = low:Min(at.Position - reach), high:Max(at.Position + reach)
		end
	end
	if hitbox and hitbox:IsA("BasePart") then
		local floor = body.CFrame:PointToObjectSpace(hitbox.Position).Y - hitbox.Size.Y / 2
		low = Vector3.new(low.X, floor, low.Z)
	end
	if low.X > high.X then
		low, high = -body.Size / 2, body.Size / 2
	end
	local centre, size = CFrame.new((low + high) / 2), high - low
	wraps[car] = { centre = centre, size = size }
	return centre, size
end

local function newTiles(kind: string, material: Enum.Material, count: number, home: Instance): { BasePart }
	local template = AbdurShared:FindFirstChild(kind)
	local tiles = table.create(count)
	for i = 1, count do
		local tile: BasePart
		if template and template:IsA("BasePart") then
			tile = template:Clone()
		else
			tile = Instance.new("Part")
		end
		tile.Name = kind
		tile.Anchored = true
		tile.CanCollide = false
		tile.CanQuery = false
		tile.CanTouch = false
		tile.CastShadow = false
		tile.Material = material
		tile.Transparency = 1
		tile.CFrame = AWAY
		tile.Parent = home
		tiles[i] = tile
	end
	return tiles
end

local function newShell(count: number, home: Instance): Shell
	local light: PointLight? = nil
	if count == TILES then
		local holder = Instance.new("Attachment")
		holder.Name = "ShieldLight"
		holder.Parent = workspace.Terrain
		local lamp = Instance.new("PointLight")
		lamp.Brightness = 0
		lamp.Range = 8 -- the spot that was hit, not the whole car
		lamp.Shadows = false
		lamp.Parent = holder
		light = lamp
	end
	return {
		tiles = newTiles("HitShieldTile", Enum.Material.Neon, count, home),
		rims = newTiles("HitShieldRim", Enum.Material.Neon, count, home),
		light = light,
		car = nil,
		body = nil,
		centre = CFrame.identity,
		spots = {},
		delay = table.create(count, 0),
		strength = table.create(count, 0),
		clear = table.create(count, false),
		nextCheck = 0,
		startedAt = 0,
		color = SILVER,
	}
end

local stepping: RBXScriptConnection? = nil

local function put(shell: Shell)
	shell.car, shell.body = nil, nil
	for i, tile in shell.tiles do
		local rim = shell.rims[i]
		tile.Transparency, rim.Transparency = 1, 1
		tile.CFrame, rim.CFrame = AWAY, AWAY
	end
	if shell.light then
		shell.light.Brightness = 0
	end
end

-- Hides the tiles that would be inside a wall or another car. The car is up against what it hit at
-- first; a tile lights up as it comes free.
local function check(shell: Shell, body: BasePart, age: number)
	local params = outside(shell.car :: Model)
	local base = body.CFrame * shell.centre
	for i, spot in shell.spots do
		if shell.strength[i] <= 0 then
			continue
		end
		local at = base * spot
		local from = base:PointToWorldSpace(spot.Position * Vector3.new(0.5, 0.7, 0.5))
		local clear = workspace:Raycast(from, at.Position + at.UpVector * 0.3 - from, params) == nil
		if clear and not shell.clear[i] then
			shell.delay[i] = math.max(shell.delay[i], age)
		end
		shell.clear[i] = clear
	end
end

local function step()
	local now = os.clock()
	local busy = false
	for _, shell in shells do
		local body = shell.body
		if not body then
			continue
		end
		local age = now - shell.startedAt
		if age > LIFE or not body:IsDescendantOf(workspace) then
			put(shell)
			continue
		end
		busy = true
		if now >= shell.nextCheck then
			shell.nextCheck = now + 0.05
			check(shell, body, age)
		end
		local base = body.CFrame * shell.centre
		-- (See-through parts show no reflections at night, so the mirror glint is worked out here:
		-- a tile is bright when it would throw the light into the camera, and the light moves.)
		local camera = workspace.CurrentCamera
		local eye = if camera then camera.CFrame.Position else base.Position
		local light = CFrame.Angles(0, age * 5, 0):VectorToWorldSpace(Vector3.new(0.75, 0.65, 0))
		local face = if shell.color == WORN then WORN else FACE
		local frames, tiles = table.create(#shell.spots * 2), table.create(#shell.spots * 2)
		if shell.light then
			shell.light.Brightness = 1.2 * math.exp(-age * 8)
		end
		local fade = 1 - math.clamp((age - LIFE * 0.45) / (LIFE * 0.55), 0, 1)
		for i, spot in shell.spots do
			local tile = shell.tiles[i]
			local strength = shell.strength[i]
			if strength <= 0 then
				continue
			end
			local rim = shell.rims[i]
			if not shell.clear[i] then
				tile.Transparency, rim.Transparency = 1, 1
				continue
			end
			local t = age - shell.delay[i]
			local at = base * spot
			local seen, edge = 0, 0
			if t > 0 then
				local flash = math.exp(-t * 7)
				local half = ((eye - at.Position).Unit + light).Unit
				local glint = math.max(at.UpVector:Dot(half), 0) ^ 14
				seen = strength * (0.1 + 0.3 * flash + 0.5 * glint) * fade
				edge = strength * (0.16 + 0.8 * flash) * fade
				tile.Color = face:Lerp(WHITE, math.min(glint * 1.2, 1))
			end
			tile.Transparency = 1 - seen
			rim.Transparency = 1 - edge
			table.insert(tiles, tile)
			table.insert(frames, at)
			table.insert(tiles, rim)
			table.insert(frames, at)
		end
		workspace:BulkMoveTo(tiles, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	if not busy and stepping then
		stepping:Disconnect()
		stepping = nil
	end
end

-- `at`: where the hit landed (world). `power`: 0..1. `exact`: `at` is the spot itself (a shot), so
-- don't look for what the car ran into.
function HitShield.Hit(car: Model, at: Vector3, power: number, exact: boolean?)
	local now = os.clock()
	local body, camera = car.PrimaryPart, workspace.CurrentCamera
	if not folder or not body or not camera or now - (shownAt[car] or 0) < REST then
		return
	end
	if (body.Position - camera.CFrame.Position).Magnitude > NEAR then
		return
	end
	local left, showing = ShieldMath.Read(car)
	if not showing then
		return
	end
	local low = Quality.Get().low
	local count = if low then TILES_LOW else TILES
	local shell: Shell? = nil
	for _, s in shells do
		if s.car == car then
			shell = s
			break
		end
	end
	if not shell then
		for _, s in shells do
			if #s.tiles == count and (not shell or s.startedAt < shell.startedAt) then
				shell = s
			end
		end
	end
	if not shell then
		return
	end
	shownAt[car] = now
	put(shell)
	local centre, size = wrap(car)
	local base = body.CFrame * centre
	if not exact then
		at = contact(body, size, at, outside(car))
	end

	low = #shell.tiles == TILES_LOW
	local most, pitch = if low then RINGS_LOW else RINGS, if low then PITCH_LOW else PITCH
	local rings = math.clamp(math.ceil(most * (0.4 + 0.6 * power)), 2, most)
	local patch = patchFor(size, base:PointToObjectSpace(at), rings, pitch)
	shell.car, shell.body, shell.startedAt = car, body, now
	shell.centre = centre
	shell.spots = patch.spots
	shell.nextCheck = 0
	shell.color = if left <= 1 then WORN else SILVER

	local middle = base:PointToWorldSpace(patch.middle)
	local edge = (rings + 0.8) * pitch
	for i, spot in patch.spots do
		local tile = shell.tiles[i]
		local spotAt = (base * spot).Position
		local far = (spotAt - middle).Magnitude
		shell.strength[i] = math.clamp(1 - far / edge, 0, 1) ^ 0.8 * (0.7 + 0.3 * power)
		shell.clear[i] = false
		shell.delay[i] = far / WAVE
		local width = patch.widths[i]
		tile.Size = Vector3.new(width, THICK, width * 1.1547)
		local rim = shell.rims[i]
		rim.Size = tile.Size + Vector3.new(0, 0.02, 0)
		rim.Color = shell.color
	end
	local lamp = shell.light
	if lamp then
		(lamp.Parent :: Attachment).WorldPosition = middle + (middle - body.Position).Unit * 2 + Vector3.yAxis
		lamp.Color = shell.color
	end
	if not stepping then
		stepping = RunService.PreRender:Connect(step)
	end
end

-- A shot (guns, tank shells, the saucer's laser): the server says where it came from
-- (Server/Lethal), and the patch shows on that side.
local function watch(car: Instance)
	if not car:IsA("Model") then
		return
	end
	car:GetAttributeChangedSignal("AbdurHitFrom"):Connect(function()
		local from, body = car:GetAttribute("AbdurHitFrom"), car.PrimaryPart
		if typeof(from) == "Vector3" and body and (from - body.Position).Magnitude > 0.1 then
			HitShield.Hit(car, body.Position + (from - body.Position).Unit * 4, 0.3, true)
		end
	end)
end

function HitShield.Start()
	local home = Instance.new("Folder")
	home.Name = "AbdurHitShield"
	home.Parent = workspace
	folder = home
	local function build()
		local count = if Quality.Get().low then TILES_LOW else TILES
		if shells[1] and #shells[1].tiles == count then
			return
		end
		for _, shell in shells do
			for i, tile in shell.tiles do
				tile:Destroy()
				shell.rims[i]:Destroy()
			end
			if shell.light and shell.light.Parent then
				shell.light.Parent:Destroy()
			end
		end
		table.clear(shells)
		for i = 1, SHELLS do
			shells[i] = newShell(count, home)
		end
	end
	build()
	Quality.Changed:Connect(build)
	CollectionService:GetInstanceAddedSignal(Contract.Tags.PlayerCar):Connect(watch)
	for _, car in CollectionService:GetTagged(Contract.Tags.PlayerCar) do
		watch(car)
	end
end

return HitShield
