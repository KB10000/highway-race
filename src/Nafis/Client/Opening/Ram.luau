--!strict
-- The tutorial's hard hits (Nafis, 2026-12-24), the same rules as on the real roads:
--   * burning nitro you go straight through whatever is in front, traffic or police: it blows up and
--     flies, and your own car does not feel it (main game: Abdur's Server/NitroDemolition);
--   * a police car that runs into traffic at speed wrecks itself and what it hit, and explodes;
--     slowly, they only push each other.
--    Ram.Step(ctx, dt)      every frame, after the police have moved
--    ctx.blasted = fn(car, by)      told of every one: by = "nitro" | "crash"
local Workspace = game:GetService("Workspace")

local Ram = {}

local NITRO_MPH = 55 -- slower than this nitro is just a boost
local CRASH_MPH = 45 -- a police car meets traffic at this much more: that is a wreck (Abdur's CruiserCrashMph)
local COP = { wide = 3.75, long = 10.3 }
local random = Random.new()

local function sizeOf(world: any, car: any): (number, number)
	if car.police then
		return COP.wide, COP.long
	end
	return world.HALF_WIDTH[car.kind] or 3, world.HALF_LENGTH[car.kind] or 7
end

-- Drawn by the game's own Client/StrikeFX; nothing is pushed by it.
local function boom(at: Vector3, size: number)
	local e = Instance.new("Explosion")
	e.Position, e.BlastRadius, e.BlastPressure, e.DestroyJointRadiusPercent = at, 0, 0, 0
	e.ExplosionType = Enum.ExplosionType.NoCraters
	e:SetAttribute("BlastSize", size)
	e.Parent = Workspace
end

local function blast(ctx: any, car: any, velocity: Vector3, by: string)
	local i = table.find(ctx.cops, car)
	if i then
		table.remove(ctx.cops, i)
	end
	local _, long = sizeOf(ctx.world, car)
	-- Right in front of the nose a full fireball hides the whole road: smaller there.
	boom(car.root.Position, if by == "nitro" then math.clamp(long * 1.1, 9, 15) else math.clamp(long * 1.7, 14, 34))
	ctx.world:Throw(car, velocity)
	if ctx.blasted then
		ctx.blasted(car, by)
	end
end

function Ram.Step(ctx: any, dt: number)
	local world, where, body, hook = ctx.world, ctx.where, ctx.body, ctx.hook
	if world.film or world.scale <= 0 or hook.drive or hook.frozen then
		return
	end
	local dir = world:Dir(where.s)
	local right = dir:Cross(Vector3.yAxis).Unit
	local studs = ctx.studs
	local velocity = body.AssemblyLinearVelocity
	local onward = velocity:Dot(dir)

	---------------------------------------------------------------- nitro
	if ctx.car:GetAttribute("NitroActive") == true and onward > NITRO_MPH * studs then
		local side = velocity:Dot(right)
		for i = #world.cars, 1, -1 do
			local car = world.cars[i]
			local wide, long = sizeOf(world, car)
			if car.parked then -- a road block stands across the lane
				wide, long = long, wide + 3
			end
			local ds, dx = car.s - where.s, car.x - where.x
			-- A frame or two before the bumpers meet: the physics must never get to stop us.
			local reach = long + 10 + math.max(onward - car.v, 0) * math.max(dt * 2.5, 0.05)
			if ds > -4 and ds < reach and math.abs(dx - side * 0.04) < wide + 3.9 then
				local out = if math.abs(dx) > 0.6 then math.sign(dx) else (if random:NextNumber() < 0.5 then -1 else 1)
				blast(ctx, car, dir * onward * random:NextNumber(0.95, 1.2) + right * out * onward * random:NextNumber(0.16, 0.34) + Vector3.new(0, 42 + onward * 0.16, 0), "nitro")
			end
		end
	end

	---------------------------------------------------------------- police into traffic
	for i = #ctx.cops, 1, -1 do
		local cop = ctx.cops[i]
		if not cop or cop.parked then
			continue
		end
		for _, car in world.cars do
			if car.police and not car.parked or car == cop then
				continue
			end
			local wide, long = sizeOf(world, car)
			local ds, dx = car.s - cop.s, car.x - cop.x
			if math.abs(ds) < long + COP.long - 0.6 and math.abs(dx) < wide + COP.wide - 0.7 then
				local closing = math.abs(cop.v - car.v)
				if closing > CRASH_MPH * studs then
					local out = if dx >= 0 then 1 else -1
					local lead = dir * (if cop.v >= car.v then 1 else -1)
					blast(ctx, car, dir * car.v + lead * closing * 0.55 + right * out * closing * 0.25 + Vector3.new(0, 26 + closing * 0.1, 0), "crash")
					blast(ctx, cop, dir * cop.v * 0.55 - right * out * closing * 0.2 + Vector3.new(0, 30 + closing * 0.14, 0), "crash")
					break
				end
				-- Slowly: two heavy cars leaning on each other. Speeds even out, both give way sideways.
				local even = math.min(dt * 5, 1) * 0.5 * (cop.v - car.v)
				if not car.parked and (cop.v - car.v) * ds > 0 then
					car.v += even
					cop.v -= even
				end
				local push = (if dx >= 0 then 1 else -1) * math.min(dt * 7, 0.5)
				if not car.parked then
					car.x += push
					car.wantX += push
				end
				cop.x -= push
			end
		end
	end
end

return Ram
