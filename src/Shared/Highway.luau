--!strict
-- Highway layout helpers. The map is built to match these numbers, so police AI,
-- traffic and scoring can reason about lanes without reading the map geometry.
--
-- Lanes are numbered 1..LaneCount from left to right when facing Direction.

local Highway = {}

-- Centre of the road surface at the start of the highway (Y = road surface height).
Highway.Origin = Vector3.new(0, 0.5, 0)
-- Unit vector traffic and the player drive along.
Highway.Direction = Vector3.new(0, 0, -1)
Highway.Up = Vector3.new(0, 1, 0)
Highway.LaneCount = 4
Highway.LaneWidth = 14 -- studs
Highway.Length = 40000 -- studs
Highway.ShoulderWidth = 10 -- studs on each side, outside the lanes

-- The highway loops: when a player car passes WrapAt it is moved back by
-- WrapDistance (same lane, same speed) and Contract.CarTeleported fires.
Highway.WrapAt = Highway.Length - 400
Highway.WrapDistance = Highway.Length - 800

-- Unit vector pointing to the right-hand side of the road.
function Highway.GetRight(): Vector3
	return Highway.Direction:Cross(Highway.Up).Unit
end

function Highway.GetRoadWidth(): number
	return Highway.LaneCount * Highway.LaneWidth
end

-- Signed sideways distance from the road's centre line (positive = right).
function Highway.GetLateralOffset(position: Vector3): number
	return (position - Highway.Origin):Dot(Highway.GetRight())
end

-- Distance travelled along the highway from Origin.
function Highway.GetDistanceAlong(position: Vector3): number
	return (position - Highway.Origin):Dot(Highway.Direction)
end

-- Lane index (1 = leftmost) for a world position, or nil when off the lanes
-- (on a shoulder or off the road).
function Highway.GetLane(position: Vector3): number?
	local fromLeft = Highway.GetLateralOffset(position) + Highway.GetRoadWidth() / 2
	if fromLeft < 0 or fromLeft >= Highway.GetRoadWidth() then
		return nil
	end
	return math.floor(fromLeft / Highway.LaneWidth) + 1
end

-- Whether traffic in this lane drives against Direction. v1 is one-way (all
-- lanes run along Direction), so this is always false until opposite lanes exist.
function Highway.IsOncomingLane(_lane: number): boolean
	return false
end

-- Southbound carriageway (traffic driving against Direction). It sits to the LEFT of the
-- northbound one, across a median. Its lanes are numbered 1..LaneCount from left to right
-- as a southbound driver sees them, so lane 1 is next to the median.
Highway.MedianWidth = 6 -- studs between the two carriageways' inner shoulders

-- Lateral offset (along GetRight) of the southbound carriageway's centre line.
function Highway.GetSouthboundOffset(): number
	local carriageway = Highway.GetRoadWidth() + 2 * Highway.ShoulderWidth
	return -(carriageway + Highway.MedianWidth)
end

function Highway.GetSouthboundLaneCenter(lane: number, distanceAlong: number): Vector3
	-- Facing south, the driver's left is +Right, so lane 1 (left) is nearest the median.
	local fromLeft = (lane - 0.5) * Highway.LaneWidth
	local lateral = Highway.GetSouthboundOffset() + Highway.GetRoadWidth() / 2 - fromLeft
	return Highway.Origin + Highway.Direction * distanceAlong + Highway.GetRight() * lateral
end

-- World position of a lane's centre line at a given distance along the highway.
function Highway.GetLaneCenter(lane: number, distanceAlong: number): Vector3
	local fromLeft = (lane - 0.5) * Highway.LaneWidth
	local lateral = fromLeft - Highway.GetRoadWidth() / 2
	return Highway.Origin + Highway.Direction * distanceAlong + Highway.GetRight() * lateral
end

return Highway
