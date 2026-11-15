--!strict
-- One place for "where am I on the highway" in Abdur's code, so it works on both roads:
--   * today's straight 40,000-stud road with the wrap teleport (Highway's old helpers), and
--   * Nafis's beltway loop (docs/design-beltway.md): Highway.Locate / Point / DirectionAt /
--     RightAt / Delta, no teleport, `along` wraps at LoopLength.
-- The loop is used once Nafis's step 3 sets Highway.LoopActive = true.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Highway = require(ReplicatedStorage.Shared.Highway)

local H = Highway :: any
local Road = {}

function Road.IsLoop(): boolean
	return H.LoopActive == true and typeof(H.Locate) == "function"
end

-- (along, lateral) of a world position. On the loop `along` is 0 .. LoopLength.
function Road.Locate(position: Vector3): (number, number)
	if Road.IsLoop() then
		return H.Locate(position)
	end
	return Highway.GetDistanceAlong(position), Highway.GetLateralOffset(position)
end

function Road.Along(position: Vector3): number
	local along = Road.Locate(position)
	return along
end

function Road.Lateral(position: Vector3): number
	local _, lateral = Road.Locate(position)
	return lateral
end

-- Direction of travel / right at `along` (any value; the loop wraps it).
function Road.DirectionAt(along: number): Vector3
	if Road.IsLoop() then
		return H.DirectionAt(along)
	end
	return Highway.Direction
end

function Road.RightAt(along: number): Vector3
	if Road.IsLoop() then
		return H.RightAt(along)
	end
	return Highway.GetRight()
end

-- World point on the road surface (with the viaduct height) at (along, lateral).
function Road.Point(along: number, lateral: number): Vector3
	if Road.IsLoop() then
		return H.Point(along, lateral)
	end
	return Highway.Origin
		+ Highway.Direction * along
		+ Highway.GetRight() * lateral
		+ Highway.Up * Highway.GetElevation(along)
end

-- Signed distance from `from` to `to` along the road (seam-safe on the loop).
function Road.Delta(from: number, to: number): number
	if Road.IsLoop() then
		return H.Delta(from, to)
	end
	return to - from
end

-- `raw` as a continuous value near `reference` (on the loop: never more than half a lap
-- away), so differences and comparisons work across the seam.
function Road.Unwrap(raw: number, reference: number): number
	return reference + Road.Delta(reference, raw)
end

return Road
