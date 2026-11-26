--!strict
-- Loud car moments on this client (Nafis 2026-11-26: the "terrorizing" city drive). CarSounds
-- fires one for every pop, bang and hard rev it plays for any player car; Client/Backfire
-- spits exhaust flames from it and Abdur's Client/CityLife makes pedestrians react (some hate
-- it, some love it). Local signal only: every client hears and sees its own copy.
--
--   kind      "pop" (light crackle) | "bang" (backfire / anti-lag) | "rev" (screaming revs)
--   loudness  0..1 (how far it carries and how strongly people react)

local NoiseEvents = {}

export type Noise = { car: Model, position: Vector3, kind: string, loudness: number }

local listeners: { (Noise) -> () } = {}

function NoiseEvents.Connect(fn: (Noise) -> ())
	table.insert(listeners, fn)
end

function NoiseEvents.Emit(noise: Noise)
	for _, fn in listeners do
		task.spawn(fn, noise)
	end
end

return NoiseEvents
