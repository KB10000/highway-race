--!strict
-- Armour you only see when it works (Abdur 2026-12-25): nothing on the car, but when an armoured
-- car is hit a shell of reflective tiles shows round it. It lights up where the hit landed, runs
-- over the car and is gone in under a second. Client/DriveFX says when a car was hit; damage without
-- a crash (guns, blasts) is seen here from the car's Damage.
-- Tiles are pooled, stand clear of the body, and any tile that would be inside a wall stays hidden.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local ArmorPlates = require(AbdurShared:WaitForChild("ArmorPlates"))
local Quality = require(AbdurShared:WaitForChild("Quality"))
local Contract = require(ReplicatedStorage:WaitForChild("Shared").Contract)

local TILES, TILES_LOW = 150, 54
local SHELLS = 3 -- cars that can show it at the same time
local LIFE = 0.8 -- seconds
local WAVE = 46 -- studs/s the light runs over the shell
local GAP = 0.55 -- studs between the bodywork and the shell
local REST = 0.22 -- seconds before the same car can show it again
local NEAR = 260 -- studs from the camera
local THICK = 0.05
local SILVER = Color3.fromRGB(206, 228, 246)
local WORN = Color3.fromRGB(255, 196, 120) -- one plate left
local WHITE = Color3.new(1, 1, 1)
local FACE = Color3.fromRGB(128, 186, 232) -- the mirror faces, away from the glint
local AWAY = CFrame.new(0, -5000, 0)

type Shape = { spots: { CFrame }, width: number }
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
	startedAt: number,
	color: Color3,
}

local HitShield = {}

local shapes: { [string]: Shape } = {}
local shells: { Shell } = {}
local shownAt: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

-- Even spots over a rounded box (an ellipsoid with full shoulders), open at the bottom.
local function shapeFor(size: Vector3, count: number): Shape
	local key = `{math.floor(size.X * 2)}|{math.floor(size.Y * 2)}|{math.floor(size.Z * 2)}|{count}`
	local known = shapes[key]
	if known then
		return known
	end
	local half = size / 2 + Vector3.one * GAP
	local power = 4
	local function onto(v: Vector3): Vector3
		local x, y, z = math.abs(v.X / half.X), math.abs(v.Y / half.Y), math.abs(v.Z / half.Z)
		local d = (x ^ power + y ^ power + z ^ power) ^ (1 / power)
		return v / math.max(d, 1e-4)
	end
	local floorY = -half.Y * 0.62
	local tall = half.Y - floorY
	local top, flank, nose = 4 * half.X * half.Z, 4 * half.Z * tall, 4 * half.X * tall
	local area = (top + flank + nose) * 0.86 -- (the rounded corners are shorter than a box's)
	local gap = math.sqrt(area / count * 1.1547) -- centre to centre in an even honeycomb
	-- Many spots by area, then always the one farthest from those already taken.
	local random = Random.new(7)
	local maybe, room = table.create(count * 6), table.create(count * 6, math.huge)
	for i = 1, count * 6 do
		local pick = random:NextNumber(0, top + flank + nose)
		local x, y, z = random:NextNumber(-1, 1), random:NextNumber(floorY / half.Y, 1), random:NextNumber(-1, 1)
		if pick < top then
			y = 1
		elseif pick < top + flank then
			x = if x < 0 then -1 else 1
		else
			z = if z < 0 then -1 else 1
		end
		maybe[i] = onto(Vector3.new(x, y, z) * half)
	end
	local points = table.create(count)
	local pick = 1
	for i = 1, count do
		local p = maybe[pick]
		points[i] = p
		local farthest = -1
		for j, q in maybe do
			local far = math.min(room[j], (q - p).Magnitude)
			room[j] = far
			if far > farthest then
				farthest, pick = far, j
			end
		end
	end
	-- Push neighbours apart until they are evenly spread.
	for _ = 1, 12 do
		local moved = table.create(count)
		for i, p in points do
			local push = Vector3.zero
			for j, q in points do
				if i ~= j then
					local away = p - q
					local far = away.Magnitude
					if far < gap * 1.5 and far > 1e-3 then
						push += away / far * (1 - far / (gap * 1.5)) ^ 2
					end
				end
			end
			local at = onto(p + push * gap * 0.55)
			if at.Y < floorY then
				at = onto(Vector3.new(at.X, floorY, at.Z))
			end
			moved[i] = at
		end
		points = moved
	end
	local spots = table.create(count)
	for i, p in points do
		local out = Vector3.new(
			math.sign(p.X) * math.abs(p.X / half.X) ^ (power - 1) / half.X,
			math.sign(p.Y) * math.abs(p.Y / half.Y) ^ (power - 1) / half.Y,
			math.sign(p.Z) * math.abs(p.Z / half.Z) ^ (power - 1) / half.Z
		).Unit
		local nearest, best = Vector3.zAxis, math.huge
		for j, q in points do
			local far = (q - p).Magnitude
			if j ~= i and far < best then
				nearest, best = q - p, far
			end
		end
		local side = nearest - out * nearest:Dot(out)
		side = if side.Magnitude > 1e-3 then side.Unit else out:Cross(Vector3.new(0.3, 0.8, 0.52)).Unit
		-- Tile: thin along Y, flat side towards the nearest neighbour (X).
		spots[i] = CFrame.fromMatrix(p, side, out)
	end
	local shape = { spots = spots, width = gap * 0.9 }
	shapes[key] = shape
	return shape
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

local function newTiles(kind: string, material: Enum.Material, count: number, folder: Instance): { BasePart }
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
		tile.Parent = folder
		tiles[i] = tile
	end
	return tiles
end

local function newShell(count: number, folder: Instance): Shell
	local light: PointLight? = nil
	if count == TILES then
		local holder = Instance.new("Attachment")
		holder.Name = "ShieldLight"
		holder.Parent = workspace.Terrain
		local lamp = Instance.new("PointLight")
		lamp.Brightness = 0
		lamp.Range = 16
		lamp.Shadows = false
		lamp.Parent = holder
		light = lamp
	end
	return {
		tiles = newTiles("HitShieldTile", Enum.Material.Neon, count, folder),
		rims = newTiles("HitShieldRim", Enum.Material.Neon, count, folder),
		light = light,
		car = nil,
		body = nil,
		centre = CFrame.identity,
		spots = {},
		delay = table.create(count, 0),
		strength = table.create(count, 0),
		startedAt = 0,
		color = SILVER,
	}
end

local stepping: RBXScriptConnection? = nil
local folder: Folder? = nil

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
		local base = body.CFrame * shell.centre
		-- (See-through parts show no reflections at night, so the mirror glint is worked out here:
		-- a tile is bright when it would throw the light into the camera, and the light moves.)
		local camera = workspace.CurrentCamera
		local eye = if camera then camera.CFrame.Position else base.Position
		local light = CFrame.Angles(0, age * 5, 0):VectorToWorldSpace(Vector3.new(0.75, 0.65, 0))
		local face = if shell.color == WORN then WORN else FACE
		local frames, tiles = table.create(#shell.spots * 2), table.create(#shell.spots * 2)
		if shell.light then
			shell.light.Brightness = 1.7 * math.exp(-age * 8)
		end
		local fade = 1 - math.clamp((age - LIFE * 0.45) / (LIFE * 0.55), 0, 1)
		for i, spot in shell.spots do
			local tile = shell.tiles[i]
			local strength = shell.strength[i]
			if strength <= 0 then
				continue
			end
			local t = age - shell.delay[i]
			local rim = shell.rims[i]
			local at = base * spot
			local seen, edge = 0, 0
			if t > 0 then
				local flash = math.exp(-t * 7)
				local half = ((eye - at.Position).Unit + light).Unit
				local glint = math.max(at.UpVector:Dot(half), 0) ^ 14
				seen = strength * (0.07 + 0.22 * flash + 0.5 * glint) * fade
				edge = strength * (0.1 + 0.8 * flash) * fade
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

-- `at`: where the hit landed (world). `power`: 0..1.
function HitShield.Hit(car: Model, at: Vector3, power: number)
	local now = os.clock()
	local body, camera = car.PrimaryPart, workspace.CurrentCamera
	if not folder or not body or not camera or now - (shownAt[car] or 0) < REST then
		return
	end
	if (body.Position - camera.CFrame.Position).Magnitude > NEAR then
		return
	end
	local left = ArmorPlates.Read(car)
	if left < 1 then
		return
	end
	local count = if Quality.Get().low then TILES_LOW else TILES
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
	local shape = shapeFor(size, #shell.tiles)
	shell.car, shell.body, shell.startedAt = car, body, now
	shell.centre = centre
	shell.spots = shape.spots
	shell.color = if left == 1 then WORN else SILVER

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { car, folder :: Instance }
	local base = body.CFrame * shell.centre
	local reach = 7 + 16 * power
	for i, spot in shape.spots do
		local tile = shell.tiles[i]
		local spotAt = (base * spot).Position
		local far = (spotAt - at).Magnitude
		local strength = math.clamp(1 - far / reach, 0, 1) ^ 0.7 * (0.65 + 0.35 * power)
		if strength > 0.03 then
			-- A tile past a wall or another car would stick into it.
			local from = base:PointToWorldSpace(spot.Position * Vector3.new(0.5, 0.7, 0.5))
			local out = (base * spot).UpVector * 0.3
			if workspace:Raycast(from, spotAt + out - from, params) then
				strength = 0
			end
		else
			strength = 0
		end
		shell.strength[i] = strength
		shell.delay[i] = far / WAVE
		tile.Size = Vector3.new(shape.width, THICK, shape.width * 1.1547)
		local rim = shell.rims[i]
		rim.Size = tile.Size + Vector3.new(0, 0.02, 0)
		rim.Color = shell.color
	end
	local lamp = shell.light
	if lamp then
		(lamp.Parent :: Attachment).WorldPosition = at + (at - body.Position).Unit * 2 + Vector3.yAxis * 2
		lamp.Color = shell.color
	end
	if not stepping then
		stepping = RunService.PreRender:Connect(step)
	end
end

local function watch(car: Instance)
	if not car:IsA("Model") then
		return
	end
	task.delay(2, function() -- work the shell out now, not in the middle of a crash
		if car.Parent and shells[1] and ArmorPlates.Read(car) > 0 then
			local _, size = wrap(car)
			shapeFor(size, #shells[1].tiles)
		end
	end)
	local last = tonumber(car:GetAttribute("Damage")) or 0
	car:GetAttributeChangedSignal("Damage"):Connect(function()
		local damage = tonumber(car:GetAttribute("Damage")) or 0
		local more = damage - last
		last = damage
		local body = car.PrimaryPart
		if more > 0.004 and body then
			-- (A crash has already shown it; this is a gun or a blast: light the side facing you.)
			local camera = workspace.CurrentCamera
			local way = if camera then camera.CFrame.Position - body.Position else Vector3.yAxis
			HitShield.Hit(car, body.Position + way.Unit * body.Size.X * 0.6, math.clamp(more * 4, 0.25, 1))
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
