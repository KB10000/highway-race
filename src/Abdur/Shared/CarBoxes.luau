--!strict
-- Where every car on the map is right now, as flat boxes, so nothing drives or walks through one
-- (Abdur 2026-12-24: "police car phasing through ... other NPC cars", "NPCs walking over your car").
-- Used by the police (Server/Police), city traffic (Nafis's CityTraffic), officers on foot
-- (Server/PoliceNpcs) and the people on the pavement (Client/CityLife). Works on both sides; the
-- list is read at most once a frame.

local CollectionService = game:GetService("CollectionService")

local CarBoxes = {}

export type Box = {
	model: Model,
	kind: string, -- "Player" | "Police" | "Traffic"
	position: Vector3,
	look: Vector3, -- flat unit vectors
	right: Vector3,
	halfWidth: number,
	halfLength: number,
	halfHeight: number,
	velocity: Vector3, -- flat
	speed: number, -- along `look`
}

local KINDS = { PlayerCar = "Player", PoliceCar = "Police", TrafficCar = "Traffic" }
local FLAT = Vector3.new(1, 0, 1)
local FRESH = 0.012 -- seconds one reading is used for

local sizes: { [Model]: Vector3 } = setmetatable({}, { __mode = "k" }) :: any
local list: { Box } = {}
local readAt = -math.huge

local function sizeOf(model: Model, body: BasePart): Vector3
	local size = sizes[model]
	if not size then
		local skin = model:FindFirstChild("Hitbox")
		if skin and skin:IsA("BasePart") then
			size = skin.Size
			sizes[model] = size
		else
			size = body.Size -- (still streaming in: ask again next time)
		end
	end
	return size :: Vector3
end

function CarBoxes.List(): { Box }
	local now = os.clock()
	if now - readAt < FRESH then
		return list
	end
	readAt = now
	list = {}
	for tag, kind in KINDS do
		for _, model in CollectionService:GetTagged(tag) do
			local body = model:IsA("Model") and model.PrimaryPart
			if not body or not model:IsDescendantOf(workspace) then
				continue
			end
			local frame = body.CFrame
			local look = frame.LookVector * FLAT
			if look.Magnitude < 0.1 then
				look = frame.UpVector * FLAT -- on its nose
			end
			look = look.Unit
			local size = sizeOf(model, body)
			local velocity
			if body.Anchored then
				local speed = model:GetAttribute("Speed")
				velocity = look * (if typeof(speed) == "number" then speed else 0)
			else
				velocity = body.AssemblyLinearVelocity * FLAT
			end
			table.insert(list, {
				model = model,
				kind = kind,
				position = frame.Position,
				look = look,
				right = look:Cross(Vector3.yAxis),
				halfWidth = size.X / 2,
				halfLength = size.Z / 2,
				halfHeight = size.Y / 2,
				velocity = velocity,
				speed = velocity:Dot(look),
			})
		end
	end
	return list
end

-- Do two flat boxes overlap? (centre, look, half width, half length of the first; a car)
function CarBoxes.Overlaps(at: Vector3, look: Vector3, halfWidth: number, halfLength: number, box: Box): boolean
	local offset = box.position - at
	local right = look:Cross(Vector3.yAxis)
	local along, across = math.abs(look:Dot(box.look)), math.abs(look:Dot(box.right))
	return math.abs(offset:Dot(look)) < halfLength + box.halfLength * along + box.halfWidth * across
		and math.abs(offset:Dot(right)) < halfWidth + box.halfLength * across + box.halfWidth * along
		and math.abs(offset:Dot(box.look)) < box.halfLength + halfLength * along + halfWidth * across
		and math.abs(offset:Dot(box.right)) < box.halfWidth + halfLength * across + halfWidth * along
end

-- Someone at `point` with `radius` round them: the shortest flat way out of `box`, or nil when they
-- are clear of it. Also gives that way as a unit vector.
function CarBoxes.WayOut(point: Vector3, radius: number, box: Box): (Vector3?, Vector3)
	local offset = point - box.position
	local x, z = offset:Dot(box.right), offset:Dot(box.look)
	local overX = box.halfWidth + radius - math.abs(x)
	local overZ = box.halfLength + radius - math.abs(z)
	if overX <= 0 or overZ <= 0 then
		return nil, Vector3.zero
	end
	local way = if overX < overZ then box.right * (if x < 0 then -1 else 1) else box.look * (if z < 0 then -1 else 1)
	return way * math.min(overX, overZ), way
end

return CarBoxes
