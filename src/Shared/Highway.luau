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
Highway.ShoulderWidth = 10 -- studs on each side, outside the lanes
-- Highway.Length (= LoopLength) and the beltway path are defined at the bottom. The old
-- straight road's WrapAt / WrapDistance teleport is gone: `along` wraps on its own.

-- Unit vector pointing to the right-hand side of the road.
function Highway.GetRight(): Vector3
	return Highway.Direction:Cross(Highway.Up).Unit
end

function Highway.GetRoadWidth(): number
	return Highway.LaneCount * Highway.LaneWidth
end

-- Signed sideways distance from the road's centre line (positive = right).
-- On the beltway (below) "right" is the local right at that point of the loop.
function Highway.GetLateralOffset(position: Vector3): number
	local _, lateral = Highway.Locate(position)
	return lateral
end

-- Position around the beltway loop, 0 .. LoopLength (wraps; see Highway.Delta).
function Highway.GetDistanceAlong(position: Vector3): number
	local along = Highway.Locate(position)
	return along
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
	return Highway.Point(distanceAlong, lateral)
end

-- World position of a lane's centre line at a given distance along the highway.
function Highway.GetLaneCenter(lane: number, distanceAlong: number): Vector3
	local fromLeft = (lane - 0.5) * Highway.LaneWidth
	local lateral = fromLeft - Highway.GetRoadWidth() / 2
	return Highway.Point(distanceAlong, lateral)
end

-- Beltway (docs/design-beltway.md): the highway is one closed stadium-shaped loop.
--   straight A  along 0 .. StraightLength            today's road (Origin + Direction * along)
--   curve 1     a half circle turning right, radius CurveRadius, centre to the right of A's end
--   straight B  back towards Origin, 2 * CurveRadius to the right of A (heading -Direction)
--   curve 2     a half circle turning right, back onto A at Origin
-- `along` runs 0 .. LoopLength and wraps. Lateral is always along the local right (on the
-- curves that points to the inside of the loop). On straight A every function below returns
-- exactly what the straight-road helpers above return. All analytic and cheap.
Highway.StraightLength = 30000
Highway.CurveRadius = 6000
local LA = Highway.StraightLength
local R = Highway.CurveRadius
local CURVE = math.pi * R
Highway.Curve1Start = LA
Highway.StraightBStart = LA + CURVE
Highway.Curve2Start = 2 * LA + CURVE
Highway.LoopLength = 2 * LA + 2 * CURVE
Highway.Length = Highway.LoopLength
-- Abdur's Shared/Road switches Police, radar and scoring to the loop API on this flag.
Highway.LoopActive = true
-- Deprecated (Abdur's Police still reads them until it moves to Delta): nothing teleports
-- any more; a jump of a whole LoopLength in `along` is the seam, as the old wrap was.
Highway.WrapAt = math.huge
Highway.WrapDistance = Highway.LoopLength

local DIR = Highway.Direction
local RIGHT = Highway.GetRight()

-- `along` wrapped into 0 .. LoopLength.
function Highway.Wrap(along: number): number
	return along % Highway.LoopLength
end

-- Shortest signed distance from `from` to `to` around the loop (positive = `to` is further
-- along the loop than `from`).
function Highway.Delta(from: number, to: number): number
	local L = Highway.LoopLength
	local d = (to - from) % L
	if d > L / 2 then
		d -= L
	end
	return d
end

-- Centre-line position (at Origin.Y, before elevation), direction of travel and right
-- vector at `along`.
local function centre(along: number): (Vector3, Vector3, Vector3)
	local s = along % Highway.LoopLength
	if s <= LA then
		return Highway.Origin + DIR * s, DIR, RIGHT
	elseif s <= Highway.StraightBStart then
		local t = (s - LA) / R
		local c, sn = math.cos(t), math.sin(t)
		local c1 = Highway.Origin + DIR * LA + RIGHT * R
		return c1 + (-RIGHT * c + DIR * sn) * R, RIGHT * sn + DIR * c, RIGHT * c - DIR * sn
	elseif s <= Highway.Curve2Start then
		local u = s - Highway.StraightBStart
		return Highway.Origin + DIR * (LA - u) + RIGHT * (2 * R), -DIR, -RIGHT
	end
	local t = (s - Highway.Curve2Start) / R
	local c, sn = math.cos(t), math.sin(t)
	local c2 = Highway.Origin + RIGHT * R
	return c2 + (RIGHT * c - DIR * sn) * R, -RIGHT * sn - DIR * c, DIR * sn - RIGHT * c
end

function Highway.DirectionAt(along: number): Vector3
	local _, d = centre(along)
	return d
end

function Highway.RightAt(along: number): Vector3
	local _, _, r = centre(along)
	return r
end

-- World position of (along, lateral) on the road surface, including elevation.
function Highway.Point(along: number, lateral: number): Vector3
	local p, _, r = centre(along)
	local s = along % Highway.LoopLength
	local up = if s <= LA then Highway.GetElevation(s) else 0
	return p + r * lateral + Highway.Up * up
end

-- CFrame at (along, lateral) facing the direction of travel (flat; no grade pitch).
function Highway.FrameAt(along: number, lateral: number?): CFrame
	local _, d = centre(along)
	local p = Highway.Point(along, lateral or 0)
	return CFrame.lookAt(p, p + d)
end

-- (along, lateral) of a world position: the nearest point on the loop's centre line.
function Highway.Locate(position: Vector3): (number, number)
	local rel = position - Highway.Origin
	local a = rel:Dot(DIR)
	local x = rel:Dot(RIGHT)
	if a > LA then
		local va, vx = a - LA, x - R
		local t = math.clamp(math.atan2(va, -vx), 0, math.pi)
		return LA + R * t, R - math.sqrt(va * va + vx * vx)
	elseif a < 0 then
		local vx = x - R
		local t = math.clamp(math.atan2(-a, vx), 0, math.pi)
		return Highway.Curve2Start + R * t, R - math.sqrt(a * a + vx * vx)
	elseif x > R then
		return Highway.StraightBStart + (LA - a), 2 * R - x
	end
	return a, x
end

return Highway
