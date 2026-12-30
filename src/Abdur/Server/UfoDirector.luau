--!strict
-- One roll per uninterrupted pursuit. The rules are pure so timing and
-- prediction can be exercised without spawning police or touching player data.
local Director = {}

function Director.Eligible(config: any, chaseAge: number, maxAge: number, speed: number, exposed: boolean): boolean
	return chaseAge >= config.ChaseTime and maxAge >= config.Delay and speed >= config.MinSpeed and exposed
end

function Director.Highway(highway: any, p: Vector3): (boolean, number, number)
	local along, lateral = highway.Locate(p)
	local south = highway.GetSouthboundOffset()
	local middle = if math.abs(lateral - south) < math.abs(lateral) then south else 0
	local height = p.Y - highway.Point(along, lateral).Y
	local width = highway.GetRoadWidth() / 2 + highway.ShoulderWidth
	return math.abs(lateral - middle) <= width and height > -3 and height < 11, along, lateral
end

-- Predict along the road, including bends and changes in elevation. Don't
-- project rapid lateral swerves across several lanes or through a barrier.
function Director.Predict(highway: any, p: Vector3, velocity: Vector3, lead: number): Vector3?
	local valid, along, lateral = Director.Highway(highway, p)
	if not valid then
		return nil
	end
	local travel = highway.DirectionAt(along):Dot(velocity)
	local side = math.clamp(highway.RightAt(along):Dot(velocity) * 0.22, -3, 3)
	local south = highway.GetSouthboundOffset()
	local middle = if math.abs(lateral - south) < math.abs(lateral) then south else 0
	local span = highway.GetRoadWidth() / 2 + highway.ShoulderWidth - 3
	return highway.Point(along + travel * lead, math.clamp(lateral + side, middle - span, middle + span))
end

function Director.Inside(p: Vector3, target: Vector3, radius: number): boolean
	local delta = p - target
	return math.abs(delta.Y) < 9 and delta.X * delta.X + delta.Z * delta.Z <= radius * radius
end

return Director