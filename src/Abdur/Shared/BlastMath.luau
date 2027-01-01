--!strict
-- How big a vehicle's explosion is (Abdur 2026-12-23: "the explosion should be equal to the car
-- size; HUGE explosions only when multiple collisions happen, or between players, or bigger
-- vehicles"). Used by Nafis/Server/CrashPhysics and Server/NitroDemolition; the number travels
-- on the Explosion as attribute "BlastSize" and Client/StrikeFX draws it.

local BlastMath = {}

BlastMath.Attribute = "BlastSize"

local PER_LENGTH = 0.85 -- fireball size for each stud of vehicle length (one wreck on its own)
local PER_EXTRA_CAR = 0.5 -- each further wreck in the pile adds this share
local MAX_PILE = 2.6
local PILE_REACH = 24 -- studs: wrecks this close went into each other
local MIN_SIZE, MAX_PILE_SIZE, MAX_SIZE = 9, 38, 50
local TANKER_RADIUS, TANKER_SIZE = 34, 44 -- blasts stronger than any car's (oil tankers)
local PLAYERS_MPH = { 70, 160 } -- closing speed where two players' cars start to blow, and the full size
local PLAYERS_SIZE = { 22, 36 }

-- `length` = studs from nose to tail, `cars` = wrecks in the pile including this one.
function BlastMath.Size(length: number, cars: number): number
	local alone = math.clamp(length * PER_LENGTH, MIN_SIZE, MAX_SIZE)
	local pile = alone * math.min(1 + PER_EXTRA_CAR * math.max(cars - 1, 0), MAX_PILE)
	return math.max(alone, math.min(pile, MAX_PILE_SIZE))
end

-- Reach and strength of the shove for a car blast this size.
function BlastMath.Force(size: number): (number, number)
	local radius = math.clamp(size * 1.2, 14, 32)
	return radius, 75000 * math.clamp(radius / 24, 0.6, 1.35)
end

-- Chance that a car caught close to a blast goes up too (Abdur 2026-12-31: "rare but possible if there
-- is enough cars blowing up together"). `recent` = other blasts close by in the last few seconds.
function BlastMath.ChainChance(recent: number): number
	return math.min(0.06 + 0.12 * recent, 0.5)
end

-- Two players' cars meeting at `mph`: nil when it is not hard enough to explode.
function BlastMath.Players(mph: number): number?
	if mph < PLAYERS_MPH[1] then
		return nil
	end
	local t = math.clamp((mph - PLAYERS_MPH[1]) / (PLAYERS_MPH[2] - PLAYERS_MPH[1]), 0, 1)
	return PLAYERS_SIZE[1] + (PLAYERS_SIZE[2] - PLAYERS_SIZE[1]) * t
end

-- The size for `model` blowing up where it is now. `radius` = the blast it was given, if any.
function BlastMath.Of(model: Model, radius: number?): number
	local CollectionService = game:GetService("CollectionService")
	local extents = model:GetExtentsSize()
	local at = model:GetPivot().Position
	local cars = 1
	for _, tag in { "TrafficCar", "PoliceCar" } do
		for _, other in CollectionService:GetTagged(tag) do
			if
				other ~= model
				and other:IsA("Model")
				and other:GetAttribute("Wrecked")
				and (other:GetPivot().Position - at).Magnitude < PILE_REACH
			then
				cars += 1
			end
		end
	end
	local size = BlastMath.Size(math.max(extents.X, extents.Z), cars)
	return if radius and radius > TANKER_RADIUS then math.max(size, TANKER_SIZE) else size
end

return BlastMath
