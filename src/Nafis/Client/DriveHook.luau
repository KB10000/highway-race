--!strict
-- Lets a scripted scene (Client/Prologue) take the wheel of the local player's own car. Read by
-- CarController every step; everything nil / false = the car drives as always.
export type Pose = { cf: CFrame, velocity: Vector3, rpm: number, gear: number, throttle: number }

local DriveHook = {
	-- The car hangs still in the air of the moment, speed kept, until this goes false again.
	frozen = false,
	-- Puts the car on this pose every step (cutscenes).
	drive = nil :: ((number) -> Pose)?,
	-- One shot: set the car down here at this speed (studs/s), wrecks and slides cleared.
	place = nil :: { cf: CFrame, speed: number }?,
	-- Foot off the gas below this speed (studs/s): the car keeps itself rolling. Brakes still work.
	minSpeed = nil :: number?,
	-- The car can't hold more than this (studs/s): burst tyres, a dying engine. Steering stays theirs.
	limit = nil :: number?,
	-- Hard contact, before the car reacts: "ignore" = no reaction, "wreck" = always a full wreck.
	onHit = nil :: ((number) -> string?)?,
}

return DriveHook
