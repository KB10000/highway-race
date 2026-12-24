--!strict
-- The highway's left shoulder is not a free lane (Nafis 2026-12-23: players skipped all the
-- traffic by staying on it). A swerve onto it is fine; riding along it is not: the rumble strip
-- slows the car (Client/ShoulderRumble), near misses stop scoring there (Server/Scoring) and
-- the police notice (Server/Police). The right shoulder keeps its ramps and roadwork.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Highway = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Highway"))

local ShoulderRules = {
	Grace = 1.2, -- seconds on it before it costs anything (a swerve round a car)
	Forget = 2, -- the clock runs back this many times as fast once off it
	MaxClock = 2.4, -- so it always lets go within about a second
	CapMph = 85, -- what the rough strip lets a car hold
	Brake = 0.14, -- how hard it slows the car, as a share of the car's own brakes
	HeatPerSecond = 14, -- police attention, while not wanted yet
	MinMph = 40, -- slower than this is parking, not skipping traffic
}

local LANE_EDGE = Highway.GetRoadWidth() / 2
local FAR_EDGE = Highway.GetSouthboundOffset() + LANE_EDGE -- the other carriageway's left lane edge
local MARGIN = 2 -- studs past the line the middle of the car must be
local HEIGHT = 9 -- studs above or below the road: on a bridge or a street, not the shoulder

-- Whether a car's middle is on either carriageway's left shoulder (they share the median).
function ShoulderRules.IsOn(position: Vector3): boolean
	local along, lateral = Highway.Locate(position)
	if lateral > -LANE_EDGE - MARGIN or lateral < FAR_EDGE + MARGIN then
		return false
	end
	return math.abs(position.Y - Highway.Point(along, lateral).Y) < HEIGHT
end

-- One step of a car's shoulder clock. It costs something from Grace on.
function ShoulderRules.Step(clock: number, on: boolean, dt: number): number
	if on then
		return math.min(clock + dt, ShoulderRules.MaxClock)
	end
	return math.max(clock - dt * ShoulderRules.Forget, 0)
end

return ShoulderRules
