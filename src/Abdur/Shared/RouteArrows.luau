--!strict
-- The glowing arrows on the road that lead to the waypoint (Abdur 2027-01-01: "a faint glowing
-- arrow pathway for the players to follow"). Client only. Nafis/Client/MapGui plans the route
-- (MapRoute) and calls Update; the arrows lie in the driver's own lanes, turn the corners and
-- a soft light runs along them in the direction to drive.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MapPlan = require(script.Parent:WaitForChild("MapPlan"))
local Quality = require(script.Parent:WaitForChild("Quality"))
local Tags = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Contract")).Tags

local RouteArrows = {}

local SPACING = 18 -- studs between arrows
local COUNT, COUNT_LOW = 22, 11
local FIRST = 16 -- studs ahead of the car
local COLOR = Color3.fromRGB(196, 72, 255) -- the waypoint's colour on the map
local ARM = Vector3.new(1, 0.12, 5.2)
local LEFT = CFrame.new(-1.75, 0, 0) * CFrame.Angles(0, math.rad(-42), 0)
local RIGHT = CFrame.new(1.75, 0, 0) * CFrame.Angles(0, math.rad(42), 0)
-- from the road's centre line to the middle of the lanes on the driver's side
local ASIDE: { [string]: number } = { beltway = 41, ramp = 0, lane = 6 }
local CORNER = 16 -- studs either side of a bend the arrows are rounded over
local RETRY = 0.4 -- seconds before looking for the road again where none was found

type Arrow = { left: BasePart, right: BasePart, slot: number?, at: Vector3?, triedAt: number }
local arrows: { Arrow } = {}
local folder: Folder? = nil
local pts: { { number } } = {}
local cum: { number } = {}

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true

local function arm(): BasePart
	local part = Instance.new("Part")
	part.Name = "RouteArrow"
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Material = Enum.Material.Neon
	part.Color = COLOR
	part.Size = ARM
	part.Transparency = 1
	part.Parent = folder
	return part
end

-- Plan point, direction and sideways offset at `s` studs along the route.
local function at(s: number): (number, number, number, number, number)
	local i = 2
	while i < #pts and cum[i] < s do
		i += 1
	end
	local p, q = pts[i - 1], pts[i]
	local len = math.max(cum[i] - cum[i - 1], 0.01)
	local t = math.clamp((s - cum[i - 1]) / len, 0, 1)
	local road = q[3] and MapPlan.Get().roads[q[3]]
	local aside = if road then ASIDE[road.kind] or 14 else 0
	return p[1] + (q[1] - p[1]) * t, p[2] + (q[2] - p[2]) * t, (q[1] - p[1]) / len, (q[2] - p[2]) / len, aside
end

-- Where the arrow at `s` lies: on the road, in the lanes on the right. nil: no road loaded there.
local function place(s: number, nearY: number): CFrame?
	local ax, aa, aux, aua, aOff = at(s - CORNER)
	local bx, ba, bux, bua, bOff = at(s + CORNER)
	-- the driver's right of (ux, ua) is (ua, -ux); plan a is world -Z
	local a = Vector3.new(ax + aua * aOff, 0, -(aa - aux * aOff))
	local b = Vector3.new(bx + bua * bOff, 0, -(ba - bux * bOff))
	if (b - a).Magnitude < 1 then
		return nil
	end
	local mid = (a + b) / 2 + Vector3.yAxis * (nearY + 9)
	local hit = workspace:Raycast(mid, Vector3.yAxis * -40, params)
	if not hit then
		return nil
	end
	local ahead = (b - a).Unit
	local along = ahead - hit.Normal * ahead:Dot(hit.Normal)
	return CFrame.lookAlong(hit.Position + hit.Normal * 0.15, along, hit.Normal)
end

local function hide(arrow: Arrow)
	arrow.slot, arrow.at = nil, nil
	arrow.left.Transparency, arrow.right.Transparency = 1, 1
end

-- `route`: MapRoute points (nil = no waypoint), `seg` the piece the car is on, `me` its position.
function RouteArrows.Update(route: { { number } }?, seg: number, me: Vector3)
	if not route or #route < 2 then
		if #pts > 0 then
			pts = {}
			for _, arrow in arrows do
				hide(arrow)
			end
		end
		return
	end
	if route ~= pts then
		pts, cum = route, { 0 }
		for i = 2, #pts do
			cum[i] = cum[i - 1] + math.sqrt((pts[i][1] - pts[i - 1][1]) ^ 2 + (pts[i][2] - pts[i - 1][2]) ^ 2)
		end
		for _, arrow in arrows do
			hide(arrow)
		end
	end
	if not folder then
		local f = Instance.new("Folder")
		f.Name = "RouteArrows"
		f.Parent = workspace
		folder = f
		for i = 1, COUNT do
			arrows[i] = { left = arm(), right = arm(), triedAt = 0 }
		end
	end
	local p, q = pts[seg], pts[seg + 1]
	local len = cum[seg + 1] - cum[seg]
	local mine = cum[seg]
		+ math.clamp(((me.X - p[1]) * (q[1] - p[1]) + (-me.Z - p[2]) * (q[2] - p[2])) / math.max(len, 0.01), 0, len)
	local count = if Quality.Get().low then COUNT_LOW else COUNT
	-- (the route's first piece only joins the car to the road's middle: start past it)
	local join = if cum[2] < 80 then cum[2] + CORNER else 0
	local first = math.ceil(math.max(mine + FIRST, join) / SPACING)
	local total, now = cum[#cum], os.clock()
	local y, filtered = me.Y, false
	for slot = first, first + COUNT - 1 do
		local arrow = arrows[slot % COUNT + 1]
		local s = slot * SPACING
		if slot >= first + count or s > total - 8 then
			hide(arrow)
			continue
		end
		if arrow.slot ~= slot or (not arrow.at and now - arrow.triedAt > RETRY) then
			if not filtered then
				filtered = true
				local ignore: { Instance } = {}
				for _, tag in { Tags.PlayerCar, Tags.TrafficCar, "PoliceCar", "AccidentScene" } do
					for _, model in CollectionService:GetTagged(tag) do
						table.insert(ignore, model)
					end
				end
				for _, player in game:GetService("Players"):GetPlayers() do
					table.insert(ignore, player.Character :: Instance)
				end
				params.FilterDescendantsInstances = ignore
			end
			arrow.slot, arrow.triedAt = slot, now
			local frame = place(s, y)
			arrow.at = if frame then frame.Position else nil
			if frame then
				arrow.left.CFrame, arrow.right.CFrame = frame * LEFT, frame * RIGHT
			end
		end
		local show = 1
		if arrow.at then
			y = arrow.at.Y
			-- faint, a little brighter where the light runs, gone at the far end
			local far = math.clamp((slot - first) / count, 0, 1)
			local wave = math.max(math.cos((s / 110 - now * 1.1) * 2 * math.pi), 0) ^ 3
			show = 1 - (0.26 + 0.36 * wave) * (1 - far ^ 2)
		end
		arrow.left.Transparency, arrow.right.Transparency = show, show
	end
end

return RouteArrows
