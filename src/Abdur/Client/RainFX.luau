--!strict
-- Rain drops on your own car (Abdur 2026-12-25), drawn on this client only. Beads land on the
-- windscreen, bonnet, roof and boot, grow, and run: down the glass when you stand still, back over
-- the car when you drive fast. When the shower ends they dry up.
-- Shared/RainSurfaces holds the measured top of every car as a height map, so a drop sits exactly on
-- the paint or glass; cells over an edge or a gap are marked and a drop that gets there is gone.
-- Lighting "Rain" (0..1) comes from Server/DayNight. No raycasts per drop, all parts are pooled.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Quality = require(AbdurShared:WaitForChild("Quality"))
local RainSurfaces = require(AbdurShared:WaitForChild("RainSurfaces"))
local Contract = require(ReplicatedStorage:WaitForChild("Shared").Contract)

local DROPS, DROPS_LOW = 200, 60
local FILL = 5 -- seconds of full rain until every drop is on the car
local LIFE_MIN, LIFE_MAX = 5, 10 -- seconds
local GROW = 0.25 -- seconds to land and spread
local DRY = 1.2 -- seconds to vanish
local SMALL, BIG = 0.05, 0.15 -- studs across
local FLAT = 0.42 -- height of a bead, share of its width
local RUN_SIZE = 0.085 -- beads bigger than this run on glass, smaller ones stick
local DOWN = 2.6 -- studs/s down a slope of 45 degrees
local WIND = 7 -- studs/s backwards at WIND_SPEED
local WIND_SPEED = 160 -- studs/s
local PAINT_WIND = 45 -- studs/s: slower than this nothing moves on the paint
local STRETCH = 0.32 -- extra length per stud/s
local ROOF = 70 -- studs: anything closer above the car keeps the rain off
local NEAR = 90 -- studs from the camera
local ON_GLASS = 0.45 -- share of the drops that look for glass first
-- Water shows what is under it, a little lighter. The beads are solid parts in that colour: see-through
-- ones disappear behind the car's own see-through windows.
local GLASS_COLOR = Color3.fromRGB(80, 98, 118)
local LIGHTER = 0.3
local EDGE = 0.4 -- studs
local AWAY = CFrame.new(0, -5000, 0)

type Surface = RainSurfaces.Surface
type Drop = {
	part: Part,
	mesh: SpecialMesh,
	on: boolean,
	x: number,
	z: number,
	size: number,
	born: number,
	dies: number,
	pace: number, -- every bead runs at its own speed
	beat: number,
	shown: number, -- size and stretch it was last drawn with
	long: number,
}

local RainFX = {}

local random = Random.new()
local drops: { Drop } = {}
local home: Folder? = nil
local surface: Surface? = nil
local body: BasePart? = nil
local car: Model? = nil
local open = true -- sky above the car
local owed = 0
local running: RBXScriptConnection? = nil

local function newDrop(parent: Instance): Drop
	local part = Instance.new("Part")
	part.Name = "RainDrop"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.Reflectance = 0.06
	part.Size = Vector3.new(0.1, 0.1, 0.1)
	part.CFrame = AWAY
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	part.Parent = parent
	return {
		part = part,
		mesh = mesh,
		on = false,
		x = 0,
		z = 0,
		size = 0,
		born = 0,
		dies = 0,
		pace = 1,
		beat = 0,
		shown = 0,
		long = 0,
	}
end

local function land(drop: Drop, s: Surface, paint: Color3, now: number)
	local glass = random:NextNumber() < ON_GLASS
	for try = 1, 12 do
		local x, z = random:NextNumber(-s.x, s.x), random:NextNumber(-s.z, s.z)
		local kind = RainSurfaces.Kind(s, x, z)
		if kind and (kind == "g" or not glass or try > 8) then
			-- (the black edge round a window counts as glass for the colour)
			local dark = kind == "g"
				or RainSurfaces.Kind(s, x, z - EDGE) == "g"
				or RainSurfaces.Kind(s, x, z + EDGE) == "g"
				or RainSurfaces.Kind(s, x - EDGE, z) == "g"
				or RainSurfaces.Kind(s, x + EDGE, z) == "g"
			drop.part.Color = if dark then GLASS_COLOR else paint:Lerp(Color3.new(1, 1, 1), LIGHTER)
			drop.on, drop.x, drop.z = true, x, z
			-- mostly small beads, now and then a fat one
			drop.size = SMALL + (BIG - SMALL) * random:NextNumber() ^ 1.8
			drop.born, drop.dies = now, now + random:NextNumber(LIFE_MIN, LIFE_MAX)
			drop.pace, drop.beat = random:NextNumber(0.6, 1.3), random:NextNumber(0, 6)
			return
		end
	end
end

local function step(dt: number)
	local s, hull = surface, body
	if not s or not hull or not hull.Parent then
		return
	end
	dt = math.min(dt, 0.1)
	local now = os.clock()
	local frame = hull.CFrame
	local camera = workspace.CurrentCamera
	local near = camera ~= nil and (camera.CFrame.Position - frame.Position).Magnitude < NEAR
	local rain = tonumber(Lighting:GetAttribute("Rain")) or 0
	owed = if near and open and rain > 0.05 then math.min(owed + #drops / FILL * rain * dt, 12) else 0

	local ahead = math.max(frame.LookVector:Dot(hull.AssemblyLinearVelocity), 0)
	local wind = WIND * (ahead / WIND_SPEED) ^ 1.5
	-- Which way is down, seen from the car (it may stand on a slope).
	local tip = frame:VectorToObjectSpace(Vector3.new(0, -1, 0))

	local parts, places = {}, {}
	local any = false
	for _, drop in drops do
		if not drop.on then
			if owed < 1 then
				continue
			end
			owed -= 1
			land(drop, s, hull.Color, now)
			if not drop.on then
				continue
			end
		end
		any = true
		local kind = RainSurfaces.Kind(s, drop.x, drop.z)
		if not near or now >= drop.dies or not kind then
			drop.on = false
			table.insert(parts, drop.part)
			table.insert(places, AWAY)
			continue
		end
		local y, sx, sz = RainSurfaces.At(s, drop.x, drop.z)
		local vx, vz = 0, 0
		if kind == "g" and drop.size > RUN_SIZE then
			-- Stop and go, as beads on glass do.
			local go = math.max(math.noise(drop.beat, now * 0.9 * drop.pace) + 0.35, 0) * 1.6 * drop.pace
			vx = (-sx * DOWN + tip.X * DOWN) * go
			vz = (-sz * DOWN + tip.Z * DOWN + wind) * go
		elseif ahead > PAINT_WIND then
			vz = wind * 0.5 * drop.pace * (drop.size / BIG)
		end
		drop.x += vx * dt
		drop.z += vz * dt

		local n = Vector3.new(-sx, 1, -sz).Unit
		local along = Vector3.new(vx, vx * sx + vz * sz, vz)
		local fast = along.Magnitude
		local way = if fast > 0.05 then along.Unit else (Vector3.zAxis - n * n.Z).Unit
		table.insert(parts, drop.part)
		table.insert(places, frame * CFrame.fromMatrix(Vector3.new(drop.x, y, drop.z), n:Cross(way), n, way))

		local grown = math.min((now - drop.born) / GROW, (drop.dies - now) / DRY, 1)
		local wide = drop.size * math.max(grown, 0.05)
		local long = 1 + math.min(fast * STRETCH, 2.2)
		if math.abs(wide - drop.shown) > 0.004 or math.abs(long - drop.long) > 0.08 then
			drop.shown, drop.long = wide, long
			drop.mesh.Scale = Vector3.new(wide / long ^ 0.35, wide * FLAT, wide * long) * 10
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, places, Enum.BulkMoveMode.FireCFrameChanged)
	end
	if not any and rain <= 0.05 and running then
		running:Disconnect()
		running = nil
	end
end

local function clear()
	for _, drop in drops do
		drop.on = false
		drop.part.CFrame = AWAY
	end
end

local function pool()
	local count = if Quality.Get().low then DROPS_LOW else DROPS
	local folder = home
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "AbdurRainDrops"
		folder.Parent = workspace
		home = folder
	end
	while #drops < count do
		table.insert(drops, newDrop(folder :: Folder))
	end
	while #drops > count do
		local drop = table.remove(drops) :: Drop
		drop.part:Destroy()
	end
end

-- Twice a second: which car is mine, is there sky above it, is there anything to do.
local function look()
	local mine = Contract.GetPlayerCar(Players.LocalPlayer)
	if mine ~= car or (mine and body and not body:IsDescendantOf(mine)) then
		clear()
		car, body, surface = mine, nil, nil
	end
	if mine and not body then
		local hull = mine:FindFirstChild("Body", true)
		local id = mine:GetAttribute("VehicleId")
		if hull and hull:IsA("BasePart") and typeof(id) == "string" then
			body, surface = hull, RainSurfaces.Get(id, hull.Size)
		end
	end
	local rain = tonumber(Lighting:GetAttribute("Rain")) or 0
	local hull = body
	if rain <= 0.05 or not hull or not surface then
		return
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { mine :: Instance }
	open = workspace:Raycast(hull.Position + Vector3.yAxis * 4, Vector3.yAxis * ROOF, params) == nil
	if #drops == 0 then
		pool()
	end
	if not running then
		running = RunService.PreRender:Connect(step)
	end
end

function RainFX.Start()
	Quality.Changed:Connect(function()
		if #drops > 0 then
			pool()
		end
	end)
	while true do
		task.wait(0.5)
		look()
	end
end

return RainFX
