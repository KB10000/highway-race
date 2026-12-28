--!strict
-- The tutorial's police while somebody drives: solid cars that want to stop you (Nafis, 2026-12-24:
-- no phasing; a hit is a crash; they fight and box you in while you try to get away). The team work is
-- the game's own (Abdur's Shared/PursuitTactics: chase and take turns hitting, form a rolling road
-- block, squeeze, pin); here it runs on the opening's road, on this client only.
--    local cops = Cops.new(ctx); cops:Step(dt)      every frame, after the player's place is known
--    ctx.hunting = true       they attack (the final chase); otherwise they only follow
--    ctx.struck = fn(kind, side, mph)    told of every hit they land
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tactics = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("PursuitTactics")) :: any
local CarSounds = require(script.Parent.Parent:WaitForChild("CarSounds")) :: any

-- Our own numbers: a first chase, not a five star one. (What each means: Abdur's Config.Police.Tactics.)
local T = {
	BoxEvery = { 14, 12, 10, 9, 8, 7, 6 }, FormTime = 7, SqueezeTime = 5, BoxBrake = 22, BoxMinSpeed = 40,
	FormFrontGap = 15, FormSideGap = 4, FormRearGap = 8, TightFrontGap = 3, TightSideGap = 1, TightRearGap = 2, ReadyWithin = 9,
	HoldClosing = 4, BumpClosing = 26, SlamExtra = 8, Attackers = { 1, 1, 1, 2, 2, 2, 2 }, BumpFromStars = 1, SlamFromStars = 2, PitFromStars = 3,
}
local PUSH = 22 -- studs/s a side slam or PIT comes in with
local COP = { halfWidth = 3.75, halfLength = 10.3 }
local REACH = 170
-- Nearly as fast as the Zed (148 mph), never faster for long: pressure, not magic. One that has fallen
-- far behind or is coming in for a hit may use a little more.
local TOP, TOP_MORE = 144, 156

local Cops = {}
Cops.__index = Cops

function Cops.new(ctx: any): any
	local box = ctx.car:FindFirstChild("Hitbox")
	local size = if box and box:IsA("BasePart") then box.Size else ctx.body.Size
	return setmetatable({
		ctx = ctx, me = { halfWidth = math.min(size.X, size.Z) / 2, halfLength = math.max(size.X, size.Z) / 2 },
		tactic = Tactics.new(0), t = 0, minds = {}, solid = nil, random = Random.new(),
	}, Cops)
end

local function shoveSolid(self: any, on: boolean)
	for _, car in self.ctx.world.cars do
		if car.police and not car.parked and car.box and car.box.CanCollide ~= on then
			car.box.CanCollide = on
		end
	end
end

function Cops.Step(self: any, dt: number)
	local ctx = self.ctx
	local world, where, body, hook = ctx.world, ctx.where, ctx.body, ctx.hook
	local flying = hook.drive ~= nil or hook.frozen or world.film
	shoveSolid(self, not flying)
	dt *= world.scale
	if world.film or hook.drive then -- a scene looks at them: everyone is whole again
		for cop, mind in self.minds do
			if mind.hidden then
				mind.hidden = false
				for _, d in cop.model:GetDescendants() do
					if d:IsA("BasePart") then
						d.LocalTransparencyModifier = 0
					end
				end
			end
		end
	end
	if dt <= 0 or world.film then
		return
	end
	self.t += dt
	local now = self.t
	local studs = ctx.studs
	local dir = world:Dir(where.s)
	local right = dir:Cross(Vector3.yAxis).Unit
	local velocity = body.AssemblyLinearVelocity
	local ps, px = velocity:Dot(dir), velocity:Dot(right)
	local half = world:Half(where.s)
	local hunting = (ctx.hunting == true or ctx.practiceThreat == true) and not flying
	local tactic = self.tactic
	-- A car that is being spun round takes up more road than one going straight.
	local look = body.CFrame.LookVector
	local along, across = math.min(math.abs(look:Dot(dir)), 1), math.min(math.abs(look:Dot(right)), 1)
	local me = {
		halfWidth = self.me.halfWidth * along + self.me.halfLength * across,
		halfLength = self.me.halfLength * along + self.me.halfWidth * across,
	}

	---------------------------------------------------------------- who is here, and what the team does
	local team, spots = {}, {}
	local attackers = 0
	for i, cop in ctx.cops do
		if cop.parked then
			continue
		end
		local mind = self.minds[cop]
		if not mind then
			mind = { vx = 0, mode = "Tail", nextAttempt = now + 3 + self.random:NextNumber(0, 4), pushing = false, side = 1, untilT = 0, touchedAt = nil }
			self.minds[cop] = mind
		end
		mind.rank = i
		local spot = { cop.x - where.x, cop.s - where.s }
		mind.spot = spot
		mind.slot = nil
		if math.abs(spot[2]) < REACH then
			table.insert(team, cop)
			table.insert(spots, spot)
			if mind.mode ~= "Tail" then
				attackers += 1
			end
		end
	end
	local stars = ctx.stars or 3
	-- A first chase has to be winnable long enough to become one: for the first three quarters of a minute
	-- they hit less often and a block slows you down without stopping you.
	local mercy = math.clamp(1 - (now - (self.began or now)) / 45, 0, 1)
	local slow = ctx.trapped == true
	local roomRight, roomLeft = half + me.halfWidth - where.x, half + me.halfWidth + where.x
	local open = if roomRight > roomLeft then 1 else -1
	local placed, front = 0, false
	local function fill()
		placed, front = 0, false
		for _, cop in team do
			self.minds[cop].slot = nil
		end
		local needed = me.halfWidth + COP.halfWidth * 2 + 1.5
		local slots = {}
		for _, slot in Tactics.slots(T, tactic.phase, 6, me, COP, open, 0) do
			local room = if slot.x > 1 then roomRight elseif slot.x < -1 then roomLeft else math.huge
			if #slots < #team and room >= needed then
				table.insert(slots, slot)
			end
		end
		for i, j in Tactics.assign(spots, slots) do
			local slot = slots[j]
			self.minds[team[i]].slot = slot
			if Tactics.ready(T, slot, spots[i][1], spots[i][2]) then
				placed += 1
				front = front or slot.role == "Front"
			end
		end
	end
	if hunting and not self.hunted then -- a moment to find out that nobody is helping any more
		self.hunted = true
		self.tactic = Tactics.new(now + 12)
		self.began = now
		tactic = self.tactic
		for _, mind in self.minds do
			mind.nextAttempt = now + self.random:NextNumber(4, 9)
		end
	end
	if hunting then
		if tactic.phase ~= "Chase" then
			fill()
		end
		local was = tactic.phase
		Tactics.step(T, tactic, now, stars, #team, placed, front, slow, ps)
		if tactic.phase == "Squeeze" and mercy > 0 and now - tactic.since > 3.4 then
			self.tactic = Tactics.new(now + 6) -- lets go again
			tactic = self.tactic
		end
		if tactic.phase ~= was and tactic.phase ~= "Chase" then
			fill()
		end
	elseif tactic.phase ~= "Chase" then
		self.tactic = Tactics.new(now)
		tactic = self.tactic
	end
	local hold = if tactic.phase == "Squeeze" then math.max(Tactics.boxSpeed(T, tactic, now), (45 + 50 * mercy) * studs) elseif tactic.phase == "Pin" then math.max(ps * 0.5, 0) else math.huge

	---------------------------------------------------------------- each of them
	for _, cop in ctx.cops do
		if cop.parked then
			continue
		end
		local mind = self.minds[cop]
		local x, y = mind.spot[1], mind.spot[2]
		local slot = mind.slot
		local hitSpeed: number? = nil
		-- One or two come in at a time; each lands one hit and drops back.
		if hunting and mind.mode == "Tail" and tactic.phase == "Chase" and now > mind.nextAttempt and attackers < T.Attackers[stars] and math.abs(y) < 70 and ps > 40 * studs then
			local attack = Tactics.pickAttack(T, stars, self.random:NextNumber())
			if attack == "Pit" and ps > 105 * studs then
				attack = "Slam" -- at this speed a PIT is the end of them, not a fight
			end
			if attack then
				mind.mode, mind.side, mind.pushing, mind.touchedAt = attack, open, false, nil
				mind.untilT = now + (if attack == "Bump" then 3.2 else 5.5)
				attackers += 1
			end
		elseif mind.mode ~= "Tail" and (now > mind.untilT or slot or not hunting or mind.touchedAt and now - mind.touchedAt > 0.3) then
			mind.mode = "Tail"
			mind.nextAttempt = now + self.random:NextNumber(3.5, 7.5) - 2 * (ctx.heat or 0) + 5 * mercy
		end
		local aimX, aimY
		if slot then
			aimX, aimY = Tactics.approach(x, y, slot.x, slot.y, me, COP)
		elseif mind.mode ~= "Tail" then
			local ax, ay, lined = Tactics.attack(mind.mode, mind.pushing, mind.side, x, y, me, COP)
			if mind.mode ~= "Bump" then
				ax, ay = Tactics.approach(x, y, ax, ay, me, COP)
				mind.pushing = mind.pushing or lined
				hitSpeed = if mind.pushing then PUSH + (if mind.mode == "Slam" then T.SlamExtra else 0) else nil
			else
				hitSpeed = T.BumpClosing
			end
			aimX, aimY = ax, ay
		else -- behind, two and two
			local row, side = (mind.rank - 1) // 2, if mind.rank % 2 == 1 then 1 else -1
			aimY = -math.max(ctx.copDistance(), me.halfLength + COP.halfLength + 3) - row * 27 - (if side > 0 then 0 else 9)
			aimX = side * (7 + 2 * math.sin(world.time * 0.7 + mind.rank))
		end
		local wantV = ps + math.clamp((aimY - y) * 1.7, -90, if slot then 80 else 70)
		if slot and slot.role == "Front" and tactic.phase ~= "Form" and Tactics.inFront(x, y, me, COP) then
			wantV = math.min(wantV, hold)
		end
		if slot and Tactics.parked(slot.x - x, slot.y - y, ps) then
			wantV = 0
		end
		wantV = math.clamp(wantV, if slow then -12 else 0, (if y < -95 or slot or mind.mode ~= "Tail" then TOP_MORE else TOP) * studs)
		if hunting then
 local ceiling=134+3*(stars-3)+(if cop.kind=="PoliceInterceptor" then 10 else 0)
 wantV=math.min(wantV,ceiling*studs)
 end
 -- Round the traffic, or behind it: they do not drive through people either.
		local goalX = where.x + aimX
		for _, c in world.cars do
			if not c.police or c.parked then
				local ds, dx = c.s - cop.s, cop.x - c.x
				if ds > -26 and ds < 30 + cop.v * 0.55 and math.abs(goalX - c.x) < 8.8 and c ~= cop then
					goalX = c.x + (if dx >= 0 then 9 else -9)
					if math.abs(goalX) > half + 1 then
						goalX = c.x - (if dx >= 0 then 9 else -9)
					end
				end
				if ds > 0 and ds < 24 + math.max(cop.v - c.v, 0) * 0.4 and math.abs(dx) < 7.2 then
					wantV = math.min(wantV, c.v * 0.98)
				end
			end
		end
		local copHalf = world:Half(cop.s)
		goalX = math.clamp(goalX, -copHalf - 1, copHalf + 1)
		-- A car goes sideways only by rolling: standing still it stays in its lane.
		local sideways = math.min(if mind.pushing then PUSH + 14 else 26, 0.4 * math.abs(cop.v) + 0.3)
		local wantX = math.clamp((goalX - cop.x) * 2.1, -sideways, sideways)
		mind.vx += math.clamp(wantX - mind.vx, -75 * dt, 75 * dt)
		cop.v += math.clamp(wantV - cop.v, -120 * dt, 70 * dt)

		------------------------------------------------------------ never through each other, or through us
		for _, other in ctx.cops do
			if other ~= cop then
				local gap, nx, ny = Tactics.gap(other.x - cop.x, other.s - cop.s, 0, COP, COP)
				if gap < 25 then
					local theirs = self.minds[other]
					local closing = (mind.vx - (if theirs then theirs.vx else 0)) * nx + (cop.v - other.v) * ny
					local allowed = if gap < 0 then gap * 5 else math.max(gap - 1, 0) * 2.5
					if closing > allowed then
						mind.vx -= nx * (closing - allowed)
						cop.v -= ny * (closing - allowed)
					end
				end
			end
		end
		local gap, nx, ny = Tactics.gap(x, y, 0, me, COP)
		local closing = -((mind.vx - px) * nx + (cop.v - ps) * ny)
		if hitSpeed and gap < 0.4 and not mind.touchedAt and not flying then
			mind.touchedAt = now
			self:Hit(mind.mode, if nx ~= 0 then nx else (if x >= 0 then 1 else -1), math.max(closing, 8), cop, right)
		end
		local allowed = Tactics.closingLimit(T, gap, if mind.touchedAt then nil else hitSpeed)
		if closing > allowed then -- what the player drives into them with moves them too
			mind.vx += nx * (closing - allowed)
			cop.v += ny * (closing - allowed)
		end
		-- Whatever is still inside goes out the shortest way, at once: nobody is ever seen in two places.
		if gap < -0.6 and not flying then
			local out = math.min(-gap - 0.6, (4 + 0.25 * math.abs(cop.v)) * dt)
			cop.x += nx * out
			cop.s += ny * out
		end
		cop.s += cop.v * dt
		cop.x += mind.vx * dt
		cop.wantX, cop.wantV = cop.x, cop.v
		world:Pose(cop, math.clamp(-math.atan2(mind.vx, math.max(math.abs(cop.v), 30)) * 0.8, -0.32, 0.32))
		if cop.box then
			cop.box.AssemblyLinearVelocity = world:Dir(cop.s) * cop.v + right * mind.vx -- (so that rubbing along it is rubbing along a moving car)
		end
		-- One that sits right under the chase camera must not hide the player's own car.
		local camera = workspace.CurrentCamera
		if camera then
			local at = cop.root.CFrame:PointToObjectSpace(camera.CFrame.Position)
			local hide = math.abs(at.X) < 6.5 and math.abs(at.Z) < 15 and at.Y < 11 and y < -self.me.halfLength
			if hide ~= (mind.hidden == true) then
				mind.hidden = hide
				for _, d in cop.model:GetDescendants() do
					if d:IsA("BasePart") then
						d.LocalTransparencyModifier = if hide then 0.82 else 0
					end
				end
			end
		end
		local shown = cop.model:GetAttribute("Speed") or 0
		if math.abs(shown - cop.v) > 1.5 then
			cop.model:SetAttribute("Speed", cop.v)
			cop.model:SetAttribute("Braking", cop.v < shown - 1 or nil)
		end
	end
end

-- They landed one: what it does to our car, and to whoever watches. It shoves, it never slows us down
-- (Nafis, 2026-12-24).
function Cops.Hit(self: any, kind: string, side: number, closing: number, cop: any, right: Vector3)
	local ctx = self.ctx
	local body = ctx.body
	local mph = closing / ctx.studs
	if kind == "Bump" then
		ctx.hook.knock = { keep = 1, push = right * self.random:NextNumber(-5, 5) + body.CFrame.LookVector * closing * 0.35 }
	elseif kind == "Slam" then
		ctx.hook.knock = { keep = 1, push = right * -side * closing * 0.6 }
	else
		ctx.hook.knock = { keep = 1, push = right * -side * closing * 0.7 }
	end
	CarSounds.Crash(25 + mph)
	ctx.lens:Kick(if kind == "Bump" then 0.8 else 1.1)
	local at = (cop.root.Position + body.Position) / 2
	ctx.burst(Vector3.new(at.X, body.Position.Y, at.Z), body.CFrame.LookVector)
	if ctx.struck then
		ctx.struck(kind, side, mph)
	end
end

return Cops
