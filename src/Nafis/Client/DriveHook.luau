--!strict
-- Lets a scripted scene (Client/Prologue) take the wheel of the local player's own car. Read by
-- CarController every step; everything nil / false = the car drives as always.
export type Pose = { cf: CFrame, velocity: Vector3, rpm: number, gear: number, throttle: number }

local DriveHook = {
	-- The car hangs still in the air of the moment, speed kept, until this goes false again.
	frozen = false,
	-- Puts the car on this pose every step (cutscenes).
	drive = nil :: ((number) -> Pose)?,
	-- What the speedometer in the car shows (mph) while a scene plays with time; nil = the real speed.
	dial = nil :: number?,
	-- One shot: set the car down here at this speed (studs/s), wrecks and slides cleared.
	place = nil :: { cf: CFrame, speed: number }?,
	-- Foot off the gas below this speed (studs/s): the car keeps itself rolling. Brakes still work.
	minSpeed = nil :: number?,
	-- The car can't hold more than this (studs/s): burst tyres, a dying engine. Steering stays theirs.
	limit = nil :: number?,
	-- How hard `limit` brakes, as a share of the car's own brakes (nil = a gentle quarter).
	limitRate = nil :: number?,
	-- A hand on the wheel (tutorials): gets the driver's steering (-1..1, right = +), returns what is used.
	steer = nil :: ((number) -> number)?,
	-- And a pull sideways, as lane keeping does it: gets the sideways speed (studs/s, right = +) and dt,
	-- returns what is used. Crash checks still come after it.
	slide = nil :: ((number, number) -> number)?,
	-- One shot, from a scene's own cars: keep this share of the speed, take this push (studs/s), lose the
	-- back end by this much (radians/s; nil = no spin).
	knock = nil :: { keep: number, push: Vector3, spin: number? }?,
	-- Hard contact, before the car reacts: "ignore" = no reaction, "wreck" = always a full wreck.
	onHit = nil :: ((number) -> string?)?,
}

return DriveHook
