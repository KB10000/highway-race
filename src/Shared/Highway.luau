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

-- Elevated section (viaduct): through the city and over both rivers the highway runs
-- ViaductHeight studs up. It climbs over two road tiles before the south river and comes
-- down over two tiles after the north river (tile edges are at -200 + 256n, so every
-- sloped tile has one constant grade). Everything that places things on the highway
-- adds Highway.GetElevation(along).
Highway.ViaductHeight = 24
Highway.ClimbStart = 1848 -- along: start of the climb (tile 8 start)
Highway.ClimbEnd = 2360 -- along: top of the climb (south river starts here)
Highway.DescendStart = 9784 -- along: north river ends here
Highway.DescendEnd = 10296

-- Height of the road surface above Origin.Y at `along`.
function Highway.GetElevation(along: number): number
	if along <= Highway.ClimbStart or along >= Highway.DescendEnd then
		return 0
	elseif along < Highway.ClimbEnd then
		return Highway.ViaductHeight * (along - Highway.ClimbStart) / (Highway.ClimbEnd - Highway.ClimbStart)
	elseif along <= Highway.DescendStart then
		return Highway.ViaductHeight
	end
	return Highway.ViaductHeight * (Highway.DescendEnd - along) / (Highway.DescendEnd - Highway.DescendStart)
end

-- Rise per stud along the highway at `along` (for tilting pieces on the slopes).
function Highway.GetGrade(along: number): number
	if along > Highway.ClimbStart and along < Highway.ClimbEnd then
		return Highway.ViaductHeight / (Highway.ClimbEnd - Highway.ClimbStart)
	elseif along > Highway.DescendStart and along < Highway.DescendEnd then
		return -Highway.ViaductHeight / (Highway.DescendEnd - Highway.DescendStart)
	end
	return 0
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
	return Highway.Origin
		+ Highway.Direction * distanceAlong
		+ Highway.GetRight() * lateral
		+ Highway.Up * Highway.GetElevation(distanceAlong)
end

-- World position of a lane's centre line at a given distance along the highway.
function Highway.GetLaneCenter(lane: number, distanceAlong: number): Vector3
	local fromLeft = (lane - 0.5) * Highway.LaneWidth
	local lateral = fromLeft - Highway.GetRoadWidth() / 2
	return Highway.Origin
		+ Highway.Direction * distanceAlong
		+ Highway.GetRight() * lateral
		+ Highway.Up * Highway.GetElevation(distanceAlong)
end

return Highway
