--!strict
-- The speed cameras (Abdur 2026-12-26): twelve invisible lines across long, clear roads. Drive
-- over one and it clocks you; your best speed at each is saved. No sign, prop, cash, XP or stars.
-- Server/SpeedCams measures, Client/SpeedCam shows the card, Client/Career has the board.
-- Spots are in the map frame (Shared/MapPlan): world X = x, world Z = -a. Each is at least 150
-- studs from any other freeway, or mid-block on a city street. Pure maths, so lune checks it:
-- Dev/tests/SpeedCams.spec.luau.

local SpeedCams = {}

export type Spot = {
	id: string, -- saved: never rename
	name: string,
	x: number,
	a: number,
	dx: number, -- the way the road runs (cars count in both directions)
	da: number,
	width: number,
}

SpeedCams.Remote = "Abdur_SpeedCam" -- client -> server: () "send my bests"; server -> client:
-- ("State", { [id]: mph }), ("Hit", id, mph, bestBefore)
SpeedCams.SaveKey = "SpeedCams"
SpeedCams.MinMph = 40 -- slower than this and it stays asleep
SpeedCams.Margin = 8 -- studs past the road's edge that still count

SpeedCams.Spots = {
	{ id = "Avenue", name = "City Avenue", x = 6415, a = 13900, dx = 0, da = 1, width = 80 },
	{ id = "Boulevard", name = "Boulevard", x = 6000, a = 17300, dx = 0, da = 1, width = 80 },
	{ id = "RingInner", name = "Inner Ring", x = 4118, a = 16599, dx = 0.0898, da = 0.996, width = 60 },
	{ id = "RingMiddle", name = "Middle Ring", x = 9769, a = 17403, dx = 0.0648, da = -0.9979, width = 60 },
	{ id = "LinkWest", name = "West Link", x = 1260, a = 15000, dx = 1, da = 0, width = 60 },
	{ id = "LinkEast", name = "East Link", x = 10740, a = 15000, dx = -1, da = 0, width = 60 },
	{ id = "SpurNorth", name = "North Spur", x = 6000, a = 31500, dx = 0, da = -1, width = 60 },
	{ id = "SpurSouth", name = "South Spur", x = 6000, a = -1500, dx = 0, da = 1, width = 60 },
	{ id = "BeltWestNorth", name = "Beltway NW", x = -41, a = 23700, dx = 0, da = 1, width = 180 },
	{ id = "BeltEastNorth", name = "Beltway NE", x = 12041, a = 23700, dx = 0, da = -1, width = 180 },
	{ id = "BeltWestSouth", name = "Beltway SW", x = -41, a = 6200, dx = 0, da = 1, width = 180 },
	{ id = "BeltEastSouth", name = "Beltway SE", x = 12041, a = 6200, dx = 0, da = -1, width = 180 },
} :: { Spot }

SpeedCams.ById = {} :: { [string]: Spot }
for _, spot in SpeedCams.Spots do
	SpeedCams.ById[spot.id] = spot
end

-- How far past the line a point is, and how far from the road's middle.
function SpeedCams.Offset(spot: Spot, x: number, a: number): (number, number)
	local ox, oa = x - spot.x, a - spot.a
	return ox * spot.dx + oa * spot.da, ox * spot.da - oa * spot.dx
end

-- Did a car that moved from (x0, a0) to (x1, a1) drive over this line?
function SpeedCams.Crossed(spot: Spot, x0: number, a0: number, x1: number, a1: number): boolean
	local along0, side0 = SpeedCams.Offset(spot, x0, a0)
	local along1, side1 = SpeedCams.Offset(spot, x1, a1)
	if (along0 < 0) == (along1 < 0) then
		return false
	end
	local t = along0 / (along0 - along1)
	return math.abs(side0 + (side1 - side0) * t) <= spot.width / 2 + SpeedCams.Margin
end

-- Only known cameras with a sensible number (a save is never trusted blindly).
function SpeedCams.Clean(saved: { [any]: any }): { [string]: number }
	local bests = {}
	for id in SpeedCams.ById do
		local mph = saved[id]
		if type(mph) == "number" and mph >= SpeedCams.MinMph and mph < 1000 then
			bests[id] = math.floor(mph)
		end
	end
	return bests
end

return SpeedCams
