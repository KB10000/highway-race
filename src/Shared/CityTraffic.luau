--!strict
-- City junctions and pedestrian signals, for NPC walkers (Abdur's city life). Works on
-- server and client: geometry comes from Shared/CityLayout, signal states from the
-- attributes Server/Signals keeps on ReplicatedStorage.RoadSignals.
--
--   local CityTraffic = require(ReplicatedStorage.Shared.CityTraffic)
--   for _, jn in CityTraffic.GetIntersections() do ... end
--   if CityTraffic.CanWalk(jn.id, "NS") then -- cross now
--   local disconnect = CityTraffic.OnChanged(jn.id, "EW", function(state) ... end)
--
-- Axes are the direction the PEDESTRIAN walks:
--   "NS" = along the highway (Highway.Direction), crossing a cross street,
--   "EW" = across the highway, crossing an avenue.
-- States: "Walk" (start crossing), "Flash" (don't start; finish if already crossing),
-- "DontWalk".

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CityLayout = require(script.Parent.CityLayout)
local Highway = require(script.Parent.Highway)

export type Axis = "NS" | "EW"
export type Crosswalk = { a: Vector3, b: Vector3, axis: Axis }
export type Intersection = {
	id: string, -- e.g. "E2_14": side, avenue k, cross street j
	side: "E" | "W",
	avenue: number, -- k, 0 = frontage
	street: number, -- j
	position: Vector3, -- centre of the junction on the road surface
	crosswalks: { Crosswalk },
}

local ROADWAY_HALF = 24 -- kerb to kerb is 4 lanes x 12 studs
local CROSSWALK_INSET = 6 -- crosswalk centre this far outside the junction box

local CityTraffic = {}

local cached: { Intersection }? = nil

function CityTraffic.GetIntersections(): { Intersection }
	if cached then
		return cached
	end
	local list: { Intersection } = {}
	local right = Highway.GetRight()
	local forward = Highway.Direction
	for _, side in { "E", "W" } :: { "E" | "W" } do
		for k = 0, CityLayout.Avenues - 1 do
			local x = CityLayout.AvenueX(side, k)
			for j = 0, CityLayout.Streets - 1 do
				local along = CityLayout.StreetAlong(j)
				if CityLayout.IsRiver(along) then
					continue
				end
				local centre = CityLayout.Point(x, along)
				local edge = ROADWAY_HALF + CROSSWALK_INSET
				local crosswalks: { Crosswalk } = {}
				-- Walking along the highway axis: across the cross street, on each avenue kerb line.
				for _, s in { -1, 1 } do
					local offset = right * (s * edge)
					table.insert(crosswalks, {
						a = centre + offset - forward * ROADWAY_HALF,
						b = centre + offset + forward * ROADWAY_HALF,
						axis = "NS",
					})
				end
				-- Walking across: over the avenue, just before and after the junction.
				for _, s in { -1, 1 } do
					local offset = forward * (s * edge)
					table.insert(crosswalks, {
						a = centre + offset - right * ROADWAY_HALF,
						b = centre + offset + right * ROADWAY_HALF,
						axis = "EW",
					})
				end
				table.insert(list, {
					id = `{side}{k}_{j}`,
					side = side,
					avenue = k,
					street = j,
					position = centre,
					crosswalks = crosswalks,
				})
			end
		end
	end
	cached = list
	return list
end

local function signals(): Instance?
	return ReplicatedStorage:FindFirstChild("RoadSignals")
end

local function attributeName(id: string, axis: Axis): string
	-- Walking along the highway axis moves with the A (avenue) traffic.
	return if axis == "NS" then `{id}_WalkA` else `{id}_WalkX`
end

-- "Walk" | "Flash" | "DontWalk" ("DontWalk" until the signals have started).
function CityTraffic.GetWalkState(id: string, axis: Axis): string
	local folder = signals()
	local state = folder and folder:GetAttribute(attributeName(id, axis))
	return if typeof(state) == "string" then state else "DontWalk"
end

-- True only on a steady WALK: the time to step off the kerb.
function CityTraffic.CanWalk(id: string, axis: Axis): boolean
	return CityTraffic.GetWalkState(id, axis) == "Walk"
end

-- Calls fn(state) whenever that crossing's signal changes. Returns a disconnect function.
function CityTraffic.OnChanged(id: string, axis: Axis, fn: (string) -> ()): () -> ()
	local folder = signals() or ReplicatedStorage:WaitForChild("RoadSignals")
	local name = attributeName(id, axis)
	local connection = folder:GetAttributeChangedSignal(name):Connect(function()
		fn(CityTraffic.GetWalkState(id, axis))
	end)
	return function()
		connection:Disconnect()
	end
end

-- The nearest junction to a position (for an NPC deciding where it is).
function CityTraffic.Nearest(position: Vector3): Intersection?
	local best, bestDistance = nil, math.huge
	for _, jn in CityTraffic.GetIntersections() do
		local distance = (jn.position - position).Magnitude
		if distance < bestDistance then
			best, bestDistance = jn, distance
		end
	end
	return best
end

return CityTraffic
