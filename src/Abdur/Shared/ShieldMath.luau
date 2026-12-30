--!strict
-- The shield you buy while driving (Abdur 2026-12-29: "you have to purchase every time they
-- break"). It blocks HITS hits completely, then it is gone until you buy the next one.
-- One crash is one hit, however many reports it makes; bullets add up to one.
local Workspace = if game then game:GetService("Workspace") else nil :: any

local ShieldMath = {}

ShieldMath.Hits = 3
ShieldMath.Price = 2500 -- cash
ShieldMath.Gap = 1 -- seconds after a blocked hit that belong to the same crash
ShieldMath.Full = 0.045 -- damage of a crash at about 25 mph: from here it costs a hit by itself
ShieldMath.Soak = 0.12 -- smaller knocks and bullets: this much together costs a hit
ShieldMath.BrokenFor = 1.2 -- seconds the broken shield still shows (Client/Speedo, HitShield)

-- What one report of `amount` damage does. `since` = seconds since the last blocked hit.
-- Returns whether it is blocked, the hits left and what has soaked in so far.
function ShieldMath.Take(
	hits: number,
	soak: number,
	since: number,
	amount: number,
	shot: boolean
): (boolean, number, number)
	if since < ShieldMath.Gap then
		return true, hits, soak
	end
	if hits <= 0 then
		return false, 0, 0
	end
	if not shot and amount >= ShieldMath.Full then
		return true, hits - 1, 0
	end
	soak += amount
	if soak >= ShieldMath.Soak then
		return true, hits - 1, 0
	end
	return true, hits, soak
end

-- Server: true when the car's shield takes this hit (then it must do no damage).
function ShieldMath.Block(car: Instance, amount: number, shot: boolean?): boolean
	local hits = tonumber(car:GetAttribute("ShieldHits"))
	if not hits then
		return false
	end
	local now = os.clock()
	local soak = tonumber(car:GetAttribute("ShieldSoak")) or 0
	local since = now - (tonumber(car:GetAttribute("ShieldAt")) or -math.huge)
	local blocked, left, soaked = ShieldMath.Take(hits, soak, since, amount, shot == true)
	if left < hits then
		car:SetAttribute("ShieldAt", now)
		car:SetAttribute("ShieldHits", left)
		if left == 0 then
			car:SetAttribute("ShieldBrokeAt", Workspace:GetServerTimeNow())
		end
	end
	if soaked ~= soak then
		car:SetAttribute("ShieldSoak", soaked)
	end
	return blocked
end

-- Server: a new shield.
function ShieldMath.Fit(car: Instance)
	car:SetAttribute("ShieldSoak", 0)
	car:SetAttribute("ShieldAt", nil)
	car:SetAttribute("ShieldBrokeAt", nil)
	car:SetAttribute("ShieldHits", ShieldMath.Hits)
end

-- Client: hits left, and whether there is anything to show (a shield, or one that just broke).
function ShieldMath.Read(car: Instance): (number, boolean)
	local hits = tonumber(car:GetAttribute("ShieldHits")) or 0
	if hits > 0 then
		return hits, true
	end
	local broke = tonumber(car:GetAttribute("ShieldBrokeAt"))
	return 0, broke ~= nil and Workspace:GetServerTimeNow() - broke < ShieldMath.BrokenFor
end

return ShieldMath
