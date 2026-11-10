--!strict
-- One speed scale for the whole game, so the HUD, police and traffic agree.
-- Roblox's standard scale: 1 stud = 0.28 m.

local Units = {}

Units.METERS_PER_STUD = 0.28
Units.MPH_PER_METER_PER_SECOND = 2.236936
Units.MPH_PER_STUD_PER_SECOND = Units.METERS_PER_STUD * Units.MPH_PER_METER_PER_SECOND -- ~0.626

function Units.StudsPerSecondToMph(studsPerSecond: number): number
	return studsPerSecond * Units.MPH_PER_STUD_PER_SECOND
end

function Units.MphToStudsPerSecond(mph: number): number
	return mph / Units.MPH_PER_STUD_PER_SECOND
end

return Units
