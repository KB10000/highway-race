--!strict
-- Caught. The last seconds of the chase, the car dying in a ring of police light, the climb away;
-- a hard cut to nothing; the title; and the garage where it really begins.
local Cinema = script.Parent.Parent:WaitForChild("Cinema")
local Timeline = require(Cinema:WaitForChild("Timeline")) :: any
local Screen = require(script.Parent:WaitForChild("Screen")) :: any
local StarterGarage = require(script.Parent:WaitForChild("StarterGarage")) :: any

local Skyline = require(script.Parent:WaitForChild("Skyline")) :: any

local Ending = {}

-- How much of a camera move is spoiled by something standing between it and the car (0 = clean).
-- The place is wherever the player was caught, so every move is checked before it is chosen.
local function spoiled(ctx: any, eyeAt: (number) -> Vector3, lookAt: Vector3, cars: { Vector3 }): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip: { Instance } = { ctx.car, ctx.world.folder }
	local character = game:GetService("Players").LocalPlayer.Character
	if character then
		table.insert(skip, character)
	end
	params.FilterDescendantsInstances = skip
	local near = OverlapParams.new()
	near.FilterType, near.FilterDescendantsInstances, near.MaxParts = Enum.RaycastFilterType.Exclude, skip, 6
	local bad = 0
	for i = 0, 6 do
		local eye = eyeAt(i / 6)
		for _, at in cars do -- a police car parked on the lens
			local along = lookAt - eye
			local k = math.clamp((at - eye):Dot(along) / along:Dot(along), 0, 1)
			if (at - eye).Magnitude < 12 or k < 0.75 and (eye + along * k - at).Magnitude < 7 then
				bad += 2 -- or between it and the car
			end
		end
		local hit = workspace:Raycast(lookAt, eye - lookAt, params)
		if hit and hit.Instance.Transparency < 0.9 then
			bad += 1
		end
		for _, p in workspace:GetPartBoundsInRadius(eye, 1.6, near) do
			if p.Transparency < 0.9 then
				bad += 2
				break
			end
		end
	end
	return bad
end

-- The first clean one of several versions of a move, or the least bad.
local function clearest(ctx: any, versions: { (number) -> Vector3 }, lookAt: Vector3, cars: { Vector3 }): (number) -> Vector3
	local best, least = versions[1], math.huge
	for _, version in versions do
		local bad = spoiled(ctx, version, lookAt, cars)
		if bad == 0 then
			return version
		elseif bad < least then
			best, least = version, bad
		end
	end
	return best
end

local function smoke(parent: BasePart, at: Vector3, size: number): ParticleEmitter
	local a = Instance.new("Attachment")
	a.Position, a.Parent = at, parent
	local p = Instance.new("ParticleEmitter")
	p.Texture, p.Rate, p.Lifetime, p.Speed = "rbxasset://textures/particles/smoke_main.dds", 14, NumberRange.new(1.6, 3.2), NumberRange.new(1, 3)
	p.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.4), NumberSequenceKeypoint.new(1, size * 2.4) })
	p.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.92), NumberSequenceKeypoint.new(0.3, 0.84), NumberSequenceKeypoint.new(1, 1) })
	p.Color, p.LightInfluence, p.Acceleration = ColorSequence.new(Color3.fromRGB(84, 86, 96)), 0.7, Vector3.new(0.6, 2.2, 0)
	p.Rotation, p.RotSpeed, p.EmissionDirection, p.Parent = NumberRange.new(0, 360), NumberRange.new(-20, 20), Enum.NormalId.Top, a
	return p
end

-- However it ended: what they say, and how the car stands.
local HOW: { [string]: { title: string, line: string, voice: string, yaw: number, smoke: number } } = {
	wreck = { title = "YOU WRECKED IT.", line = "Suspect vehicle is disabled. Roll an ambulance.", voice = "2", yaw = 118, smoke = 3.4 },
	boxed = { title = "BOXED IN.", line = "Dispatch, suspect in custody.", voice = "2", yaw = 24, smoke = 1.2 },
	spikes = { title = "SPIKE STRIP.", line = "He's stopped at the plaza. Suspect in custody.", voice = "3", yaw = 9, smoke = 1.8 },
	lost = { title = "CAUGHT FROM ABOVE.", line = "Dispatch, suspect in custody.", voice = "4", yaw = 0, smoke = 0.7 },
}

-- He lost them. Lights off by the kerb while they scream past; silence; and then the sky finds him.
-- Leaves the car standing where Capture carries on.
function Ending.Hide(ctx: any, result: any)
	local world, screen, score, hook, where, car, body = ctx.world, ctx.screen, ctx.score, ctx.hook, ctx.where, ctx.car, ctx.body
	if ctx.driver then
		ctx.driver.playing = false
	end
	hook.minSpeed, hook.limit, hook.onHit = nil, nil, function()
		return "ignore"
	end
	ctx.hud(false)
	ctx.glow, ctx.beam = 0, 0.08
	screen:Clock(nil)
	ctx.key(13, 1.5)
	screen:Bars(true, 0.8)
	score:Intensity(1, 1.5)
	world:Clear(true)
	world.film = true
	local s0, x0 = where.s, where.x
	local v0 = math.clamp(body.AssemblyLinearVelocity.Magnitude, 90, 230)
	local STOP = 3.4
	local kerb = world:Half(s0) + 1.5
	local now = 0
	local function at(t: number): (number, number, number)
		local k = math.clamp(t / STOP, 0, 1)
		return s0 + v0 * STOP * (k - k * k / 2), x0 + (kerb - x0) * k * k * (3 - 2 * k), v0 * (1 - k)
	end
	local endS = at(STOP)
	hook.drive = function(_dt: number)
		local s, x, v = at(now)
		return { cf = world:At(s, x, ctx.height), velocity = world:Dir(s) * v, rpm = math.max(0.14, 0.5 * v / v0), gear = if v > 90 then 3 else 1, throttle = 0 }
	end
	hook.frozen = false
	local heli = result.heli or world:Helicopter()
	result.heli = heli
	if heli then
		heli:Fly(world:At(endS - 900, 60, 190).Position, world:At(endS - 900, 0, 0).Position, world:Dir(s0))
	end
	local P = function(ds: number, dx: number, y: number): Vector3
		return world:At(endS + ds, kerb + dx, y).Position
	end
	local film = Timeline.new()
	film:Shot(0, function(_u, t)
		local s, x = at(t)
		return { eye = world:At(s + 24, x - 11, 2).Position, look = world:At(s, x, 2.6).Position, fov = 44, shake = 0.2 }
	end)
	film:Shot(3.3, function(u) -- every mirror, holding their breath
		return { eye = ctx.over(0.1 - 0.2 * u, 4.15, -1.25), look = ctx.atFace(-1.4, 3.7, 0.7), fov = 48 - 3 * u, shake = 0.03, amb = 2.1 }
	end, { inside = true, face = true })
	film:Shot(7.4, function(u) -- nothing. A parked car on an empty street
		return { eye = P(46 - 5 * u, -17, 2.2), look = P(0, 0, 3), fov = 36 - 3 * u, shake = 0.08, rim = 0.7, light = 0.3 }
	end)
	film:Shot(11.8, function(u) -- breathe out
		return { eye = ctx.lookIn(-0.96 - 0.05 * u, 3.5, -0.62), look = ctx.atFace(-1.42, 3.78, 0.72), fov = 62 - 6 * u, shake = 0.02, sun = 12, amb = 2.6, hour = 5 }
	end, { inside = true, face = true })
	film:Shot(14.6, function(u) -- far down the road, a light that was not there before
		return { eye = P(-19 - 2 * u, -5.5, 3.1), look = P(60, 6, 9 + 3 * u), fov = 44 - 5 * u, shake = 0.06, rim = 0.5, light = 0.25 }
	end)
	film:Shot(18.7, function(u) -- it went by. It went by...
		return { eye = ctx.lookIn(-1.0 - 0.05 * u, 3.48, -0.62), look = ctx.atFace(-1.42, 3.84, 0.72), fov = 60 - 8 * u, shake = 0.02, sun = 11, amb = 2.2, hour = 5 }
	end, { inside = true, face = true })
	film:Shot(20.4, function(u, t) -- white, from inside: they have been seen
		ctx.flood(0.22 * math.clamp((t - 20.4) / 0.12, 0, 1))
		return { eye = ctx.cabin(-0.3 - 0.1 * u, 4.15, -1.3), look = ctx.cabin(-1.42, 3.8, 0.7), fov = 54 - 6 * u, shake = 0.35, light = 0.5, amb = 1.9 }
	end, { inside = true, face = true })
	film:Shot(21.5, function(u)
		return { eye = P(17 - 3 * u, -10, 1.3), look = P(0, 0, 3.6 + 9 * u), fov = 48 + 12 * u, shake = 0.45, rim = 0.8, light = 0.3 }
	end)
	local relief: any = nil
	-- What it does to them.
	film:Cue(0, function()
		ctx.mood({ fear = 0.4, focus = 1, relief = 0 })
	end)
	film:Cue(3.5, function()
		ctx.act("mirrors")
		if ctx.driver then
			ctx.driver.nerve, ctx.driver.calm = 0.7, 0
		end
	end)
	film:Cue(9.4, function()
		ctx.mood({ fear = 0, focus = 0, relief = 0.7 })
	end)
	film:Cue(11.9, function()
		ctx.act("exhale")
		if ctx.driver then
			ctx.driver.nerve = 0.15
		end
		task.delay(1.5, ctx.act, "smirk") -- got away with it
		ctx.mood({ fear = 0, focus = 0, relief = 1 })
	end)
	film:Cue(14.5, function() -- they hear it before we see it
		ctx.mood({ fear = 0.3, focus = 0.5, relief = 0 })
	end)
	film:Cue(18.6, function()
		ctx.mood({ fear = 0.7, focus = 0.4 })
		if ctx.driver then -- not a breath
			ctx.driver.nerve, ctx.driver.calm = 0.8, 1
		end
	end)
	film:Cue(20.45, function()
		ctx.act("shield")
		if ctx.driver then
			ctx.driver.calm = 0
		end
		ctx.mood({ fear = 0.8 })
		task.delay(1.9, ctx.act, "no") -- not now. Not after all that
	end)
	film:Cue(3.1, function()
		score:Intensity(0, 1.2)
		score:Loop("heart", 0.7, 0.6)
		car:SetAttribute("EngineOff", true)
	end, true)
	film:Cue(7.5, function()
		score:Loop("heart", 0.35, 1.5)
		ctx.say("Negative. He's gone.", "3")
	end)
	film:Cue(9.3, function() -- for one moment it is over, and they won
		score:Loop("heart", 0, 1.2)
		score:Play("garage", 0.3, 1.4)
		ctx.look(1.6, { Saturation = 0.08, Contrast = 0.06, TintColor = Color3.fromRGB(255, 238, 218) })
		relief = screen:Say("YOU LOST THEM.", 0.8)
	end)
	film:Cue(12.2, function()
		if relief then
			relief(1.2)
			relief = nil
		end
	end, true)
	film:Cue(12.6, function() -- felt before it is heard
		score:Loop("heli", 0.07, 2.4)
	end)
	film:Cue(14.4, function()
		score:Stop("garage", 1.2)
		score:Loop("heart", 0.4, 2)
		score:Loop("heli", 0.3, 3.4)
		ctx.look(2.2, { Saturation = -0.3, Contrast = 0.16, TintColor = Color3.fromRGB(214, 226, 255) })
	end, true)
	film:Cue(17.5, function()
		score:Loop("heli", 0.6, 0.5)
	end)
	film:Cue(18.7, function()
		score:Loop("heart", 0.9, 0.2)
		score:Loop("heli", 0.16, 0.9)
	end)
	film:Cue(19.6, function() -- even the rotor goes quiet: this is the breath they let out
		score:Loop("heli", 0.03, 0.5)
		score:Loop("heart", 0.25, 0.5)
	end)
	film:Cue(20.4, function()
		score:Loop("heart", 0, 0.1)
		score:Hit("whoosh_big", 1, 0.8)
		ctx.flash(0.85)
		score:Hit("impact", 1.2)
		score:Loop("heli", 0.8, 0.1)
		ctx.lens:Kick(1.5)
		ctx.expose(0.6)
		ctx.look(0.1, { Saturation = -0.1, Contrast = 0.12, TintColor = Color3.new(1, 1, 1) })
		ctx.say("Air One. There he is.", "4")
	end, true)
	local inside = false
	local shotNow: any, uNow, tNow = nil, 0, 0
	ctx.lens.source = function()
		local f = if shotNow then shotNow.fn(uNow, tNow, tNow) else nil
		if f then
			ctx.key(f.sun or 13, f.amb or 1.5, f.hour)
			ctx.tint(f.tint or 0)
		end
		return f
	end
	screen.skip.Visible = true
	ctx.onSkip(function()
		film:Skip()
	end)
	-- Where its light falls: searching far ahead, over the car without seeing it, away, and back.
	local HUNT = { { 14.2, 620, -20 }, { 15.2, 460, 26 }, { 16.2, 300, -16 }, { 17.1, 120, 20 }, { 17.9, 20, 17 }, { 18.7, -90, -26 }, { 20.1, -70, 22 }, { 20.4, 0, 0 }, { 30, 0, 0 } }
	film:Cue(21.5, function()
		ctx.flood(0)
		ctx.expose(0.55, 0.9)
		score:Loop("heli", 1, 0.2)
	end, true)
	film:Play(23.9, function(t: number, _w: number, shot: any, u: number)
		now = t
		local s, x = at(t)
		where.s, where.x = s, x
		body.CFrame = world:At(s, x, ctx.height)
		for i, cop in ctx.cops do -- past, flat out, and gone
			world:Set(cop, endS - 330 - i * 34 + 215 * math.max(t - 3.4, 0), if i % 2 == 0 then -9 else 1, 215)
		end
		if heli then
			local ds, dx = 620, -20
			for i = 1, #HUNT - 1 do
				local p, q = HUNT[i], HUNT[i + 1]
				if t >= p[1] and t < q[1] then
					local k = (t - p[1]) / (q[1] - p[1])
					k = k * k * (3 - 2 * k)
					ds, dx = p[2] + (q[2] - p[2]) * k, p[3] + (q[3] - p[3]) * k
				end
			end
			local come = math.clamp((t - 14.2) / 6.2, 0, 1)
			come = come * come * (3 - 2 * come)
			local aim = world:At(endS + ds, kerb + dx, 0).Position
			heli:Power(if t < 14.2 then 0 elseif t < 20.4 then 3.4 else 3)
			if ctx.driver then -- up through the windscreen, after the sound of it
				ctx.driver:Look(if t > 16.4 and t < 20.4 then ctx.cabin(-1.42 + 5 * math.sin(t * 0.9), 11, -11) else nil)
			end
			-- Not on the picture at all until it starts to search.
			heli:Fly(world:At(endS + 900 - 960 * come, 70 - 54 * come, if t < 14.2 then 900 else 190 - 120 * come).Position, if t < 14.2 then aim + Vector3.new(0, -400, 0) else aim, world:Dir(endS) * -1)
		end
		if shot then
			if (shot.options.inside == true) ~= inside then
				inside = shot.options.inside == true
				ctx.inside(inside)
			end
			ctx.face(shot.options.face == true)
			shotNow, uNow, tNow = shot, u, t
		end
	end)
	if relief then -- skipped while it was up
		relief(0.2)
	end
	score:Stop("garage", 0.4)
	where.s, where.x = endS, kerb
	ctx.inside(false)
	ctx.face(false)
	ctx.tint(0)
	now = STOP
	world.film = false
	result.still = true
end

-- A police car stopping: hard on the brakes down its lane, across to its place, nose where it is going,
-- and the last few lengths on the handbrake if it has to end up across the road.
-- Returns how far from the player along the road, x, heading, speed.
local function driveIn(a: any, t: number): (number, number, number, number)
	local k = math.clamp(t / a.time, 0, 1)
	local function at(q: number): (number, number)
		local p = 1 - (1 - q) * (1 - q) -- steady braking
		local across = math.clamp((p - 0.25) / 0.7, 0, 1)
		return a.from + (a.s - a.from) * p, a.fromX + (a.x - a.fromX) * across * across * (3 - 2 * across)
	end
	local ds, x = at(k)
	local s0, x0 = at(math.max(k - 0.02, 0))
	local s1, x1 = at(math.min(k + 0.02, 1))
	local way = if a.ahead then -1 else 1
	local heading = if k < 0.97 then math.atan2(-(x1 - x0) * way, math.max((s1 - s0) * way, 1e-3)) else 0
	local slide = math.clamp((k - 0.52) / 0.44, 0, 1)
	slide = slide * slide * (3 - 2 * slide)
	local speed = if k >= 1 then 0 else 2 * math.abs(a.s - a.from) / a.time * (1 - k)
	return ds, x, (if a.ahead then math.pi else 0) + heading * (1 - slide) + a.yaw * slide, speed
end

function Ending.Escape(ctx:any,result:any)
 local world,screen,hook=ctx.world,ctx.screen,ctx.hook
 ctx.hud(false)
 screen:Clock(nil)
 screen:Bars(true,.45)
 ctx.score:Intensity(0,1.8)
 ctx.score:Loop("heli",0,.6)
 ctx.say("I've lost visual. Where did he go?","3")
 world:Clear(true)
 if result.heli then result.heli:Remove() result.heli=nil end
 world.film=true
 local s,x=ctx.where.s,ctx.where.x
 local t=0
 hook.onHit=function() return "ignore" end
 hook.drive=function(dt:number)
  t+=dt
  local a=s+t*135
  return {cf=world:At(a,x,ctx.height),velocity=world:Dir(a)*135,rpm=.66,gear=5,throttle=.6}
 end
 ctx.lens.source=function()
  local a=s+t*135
  local eye=if t<2 then world:At(a+26,x-9,2+t).Position else world:At(s+260,x+20+9*t,12+11*(t-2)).Position
  return {eye=eye,look=world:At(a,x,2).Position,fov=if t<2 then 48 else 57,shake=.04}
 end
 task.wait(2.3)
 local hide=screen:Result("ESCAPED",result)
 ctx.score:Hit("good",.8)
 task.wait(2.7)
 hide(.15)
 screen.black.BackgroundTransparency=0
 screen:Bars(false,0)
 ctx.score:Silence(0)
 ctx.duck(0,true)
end

function Ending.Capture(ctx: any, result: any)
	local how = HOW[result.how] or HOW.boxed
	local world, screen, score, hook, where, car, body = ctx.world, ctx.screen, ctx.score, ctx.hook, ctx.where, ctx.car, ctx.body
	if ctx.driver then
		ctx.driver.playing = false
	end
	hook.minSpeed, hook.onHit = nil, function()
		return "ignore"
	end
	ctx.hud(false)
	ctx.beam, ctx.glow, ctx.flash1 = 0.1, 0, 0.75 -- eight cars on one spot
	ctx.expose(-0.2)
	ctx.key(17, 1.7)
	screen:Clock(nil)
	screen:Bars(true, 0.9)
	score:Intensity(0, 1.6)
	score:Play("capture", 1, 0.9) -- the theme, losing
	score:Muffle(0.25, 1.6)
	ctx.look(1.2, { Saturation = -0.4, Contrast = 0.2 })
	ctx.duck(0.55)

	------------------------------------------------------------------ the moment itself, from outside
	world.scale = 0.35
	local start = workspace.CurrentCamera.CFrame
	local fov = workspace.CurrentCamera.FieldOfView
	local side = if where.x > 0 then -1 else 1
	local follow = body.Position
	local t = 0
	ctx.lens.source = function(dt: number)
		t += dt
		follow = follow:Lerp(body.Position, math.min(dt * 24, 1))
		local k = 1 - (1 - math.clamp(t / 0.9, 0, 1)) ^ 3
		local goal = CFrame.lookAt(follow + world:At(where.s, 0, 0):VectorToWorldSpace(Vector3.new(side * 13, 4.2 - t * 0.4, -13 + t * 4)), follow)
		if result.cockpit then
			k = 1 -- from the cockpit this is a cut: nobody flies out through the roof
		end
		local cf = start:Lerp(goal, k)
		-- Traffic does not drive through the shot.
		for i = #world.cars, 1, -1 do
			local c = world.cars[i]
			if not c.police then
				local to = follow - cf.Position
				local near = cf.Position + to * math.clamp((c.root.Position - cf.Position):Dot(to) / to:Dot(to), 0, 0.7)
				if (c.root.Position - near).Magnitude < 13 then
					world:Remove(c)
				end
			end
		end
		return { eye = cf.Position, look = cf.Position + cf.LookVector * 40, fov = fov + (46 - fov) * k, shake = 0.35 }
	end
	if not result.still then
		ctx.act(if result.how == "spikes" then "fight" elseif result.how == "wreck" then "brace" else "search", side)
		task.wait(1.9)
	end

	------------------------------------------------------------------ at rest: placed, so it is always composed
	local s, x = where.s, math.clamp(where.x, -math.min(16, world:Half(where.s) - 6), math.min(16, world:Half(where.s) - 6))
	local wide = world:Half(s) + 2
	world:Clear(true)
	world.scale, world.film = 1, true
	if result.still then
		x = where.x
	elseif wide < 26 then
		x = math.clamp(x, -4, 4)
	end
	local yaw = math.rad(side * how.yaw)
	hook.limit, hook.place = nil, nil
	local rpm, thrown = 0.16, 0
	hook.drive = function(_dt: number)
		return { cf = world:At(s, x, ctx.height) * CFrame.Angles(0, yaw, 0), velocity = Vector3.zero, rpm = math.max(rpm, 0), gear = 1, throttle = thrown }
	end
	hook.frozen = false
	local steam = smoke(body, Vector3.new(0, 1.4, -6.5), how.smoke)
	local breath = smoke(body, Vector3.new(1.5, 0.3, 8.6), 0.9)

	local fire: Instance? = nil
	if result.how == "wreck" then
		local a = Instance.new("Attachment")
		a.Position, a.Parent = Vector3.new(0.6, 1.2, -6), body
		local flames = Instance.new("Fire")
		flames.Size, flames.Heat, flames.Color, flames.SecondaryColor, flames.Parent = 5, 7, Color3.fromRGB(255, 140, 50), Color3.fromRGB(120, 40, 20), a
		local glow = Instance.new("PointLight")
		glow.Color, glow.Range, glow.Brightness, glow.Shadows, glow.Parent = Color3.fromRGB(255, 130, 50), 24, 1.4, false, a
		fire = a
	end

	-- Everybody arrives: each slides in from down the road to a place in the ring.
	local ring = {
		{ 27, 0, 191 }, { 17, 18, 216 }, { -21, 10, 20 }, { -20, -12, -24 }, { -2, 26, 82 }, { -46, -1, 5 }, { -50, 19, -14 }, { -57, -17, 14 }, -- x: away from the camera's side
	}
	if wide < 26 then -- a freeway or a street: nose to nose and nose to tail, nobody through a wall
		ring = { { 27, 0, 186 }, { 26, 12.5, 200 }, { -24, 8, 8 }, { -26, -6, -7 }, { 52, 3, 180 }, { -50, 8.5, 4 }, { -52, -6, -4 }, { -76, 1, 3 } }
	end
	while #ctx.cops < #ring do
		if not ctx.addCop(200) then
			break
		end
	end
	local arrive = {}
	for i, cop in ctx.cops do
		local place = ring[i]
		if place then
			-- They drive there (never slid into place): whoever ends up in front comes from ahead, the rest
			-- from behind, each down a lane of its own.
			local ahead = place[1] > 10
			local far = 175 + i * 9
			arrive[i] = {
				ahead = ahead, from = if ahead then far else -far, fromX = math.clamp(x + side * (place[2] * 1.12 + (if math.abs(place[3]) == 82 then 3 else 0)), -wide + 3, wide - 3),
				s = place[1], x = math.clamp(x + side * place[2], -wide, wide), yaw = math.rad(if ahead then place[3] - 180 else place[3]) * side,
				at = 0.1 + i * 0.3, time = 2.35,
			}
			cop.model:SetAttribute("Braking", true)
		else
			world:Set(cop, s - 700, 0, 0)
		end
	end
	local heli = result.heli or world:Helicopter()
	score:Loop("heli", 0.6, 0.8)

	if heli and result.still then
		heli:Power(1.3)
	end

	local film = Timeline.new()
	-- Stopped against the wall there is only one side to stand on: never film from behind it.
	local function room(dx: number): boolean
		return math.abs(x + dx) < wide - 0.5
	end
	local P = function(ds: number, dx: number, y: number): Vector3
		return world:At(s + ds, x + dx, y).Position
	end
	local centre = P(0, 0, 3.4)
	local lows, sides, cranes = {}, {}, {}
	for _, sx in { -1, 1 } do
		for _, ahead in if result.still then { -1, 1 } else { 1, -1 } do
			for _, reach in { 1, 0.72 } do
				if room(side * 14 * sx * reach) then
					table.insert(lows, function(u: number): Vector3
						return P((31 - 4 * u) * ahead * reach, side * 14 * sx * reach, if result.still then 11 else 1.6) -- (they come past it on that side: over their roofs)
					end)
				end
			end
		end
		if room(side * 8.4 * sx) or sx == 1 then
			table.insert(sides, function(u: number): Vector3
				return P(11 - 5 * u, side * 8.4 * sx, 2.6 + 0.5 * u)
			end)
		end
	end
	for _, sx in { -1, 1 } do -- tight streets: close in, beside the car
		for _, ahead in { 1, -1 } do
			if room(side * 9.5 * sx) or sx == 1 then
				table.insert(lows, function(u: number): Vector3
					return P((13 - 3 * u) * ahead, side * 9.5 * sx, 1.7)
				end)
			end
		end
	end
	local parked: { Vector3 } = {}
	for i in ctx.cops do
		local a = arrive[i]
		if a then
			table.insert(parked, world:At(s + a.s, a.x, 2).Position)
		end
	end
	for _, back in { -1, 1 } do
		for _, wideOut in { 1, 0.4, 0 } do
			table.insert(cranes, function(u: number): Vector3
				local k = u * u * (3 - 2 * u)
				return P((13 + 69 * k) * back, side * (6 + (if wide < 20 then 10 else 26) * k) * wideOut, 8.5 + 61.5 * k)
			end)
		end
	end
	table.insert(cranes, function(u: number): Vector3 -- nowhere to go but straight up
		return P(-20 - 10 * u, side * 5, 6 + 56 * u * u)
	end)
	local low, flank, crane = clearest(ctx, lows, centre, parked), clearest(ctx, sides, centre, parked), clearest(ctx, cranes, centre, {})
	-- Low, wide: the car, and the headlights sliding in around it.
	film:Shot(0, function(u)
		return { rim = 0.8, light = 0.2, eye = low(u), look = P(-2, 0, 3), fov = 50, shake = 0.22 }
	end)
	-- The driver. Left, right, behind: no way out.
	film:Shot(3.1, function(u)
		return { eye = ctx.over(0.05 - 0.25 * u, 4.15, -1.25), look = ctx.atFace(-1.42, 3.68, 0.65), fov = 48 - 5 * u, shake = 0.08, amb = 2.2, tint = 0.85 }
	end, { inside = true, face = true })
	if ctx.driver then -- looks out at it; then the hands come off the wheel and the head goes down, red and blue
		film:Shot(5.95, function(u)
			return { eye = ctx.lookIn(-0.96 - 0.04 * u, 3.5, -0.62), look = ctx.atFace(-1.42, 3.78, 0.72), fov = 60 - 5 * u, shake = 0.02, sun = 11, amb = 2.3, hour = 5, tint = 0.8 }
		end, { inside = true, face = true })
		film:Shot(7.2, function(u)
			return { eye = ctx.cabin(0.75 - 0.2 * u, 3.95, -0.75), look = ctx.cabin(-1.35, 3.45, 0.35), fov = 46 - 4 * u, shake = 0.04, amb = 2, tint = 1 }
		end, { inside = true, face = true })
	else
		film:Shot(6, function(u)
			return { rim = 0.5, light = 0.12, eye = flank(u), look = P(3 - 4 * u, 0, 2.7), fov = 38, shake = 0.1, blur = 0.4, focus = 9 }
		end)
	end
	-- Up, back, and away: how many of them it took.
	film:Shot(8.4, function(u)
		local k = u * u * (3 - 2 * u)
		return { eye = crane(u), look = P(4 + 8 * k, 0, 3 - 2 * k), fov = 50, shake = 0.16 }
	end)
	film:Cue(2.95, function()
		ctx.mood({ fear = 0.7, focus = 0.3, relief = 0 })
		if ctx.driver then
			ctx.driver.nerve, ctx.driver.calm = 0.85, 0
			ctx.driver:Stop()
		end
		ctx.act("search", side)
	end)
	film:Cue(4.95, function() -- the engine has just died under them
		if ctx.driver then
			ctx.driver:Stop()
		end
		ctx.mood({ fear = 0.2, focus = 0.2, defeat = 0.15 })
		ctx.act("strike")
	end)
	film:Cue(6.05, function() -- and out there it is still true
		ctx.mood({ fear = 0.1, focus = 0, defeat = 0.35 })
		ctx.act("no")
	end)
	film:Cue(7.1, function()
		ctx.act("letgo")
		ctx.act("bow")
		ctx.mood({ fear = 0, defeat = 0.55 })
		if ctx.driver then
			ctx.driver.nerve = 0.2
		end
	end)
	film:Cue(2.9, function()
		ctx.duck(0.8)
		thrown = 0.6
		rpm = 0.34
	end)
	film:Cue(3.6, function()
		thrown = 0
	end)
	film:Cue(4.7, function()
		score:Hit("die", 0.9)
		car:SetAttribute("EngineOff", true)
	end, true)
	film:Cue(6.2, function()
		score:Muffle(0.55, 4)
		ctx.duck(0.35)
	end)
	-- In plain words what ended it; "THEY TOOK YOUR CAR." follows on black.
	local why: any = nil
	film:Cue(6.3, function()
		why = screen:Result(how.title,result)
	end)
	film:Cue(9.8, function()
		if why then
			why(0.8)
			why = nil
		end
	end, true)
	film:Cue(10, function()
		ctx.say(how.line, how.voice)
		ctx.duck(0.15)
		score:Loop("heli", 0.25, 2.5)
	end)
	film:Cue(13.2, function()
		ctx.say("Pursuit terminated.", "2")
	end)
	local inside = false
	local shotNow: any, uNow, tNow = nil, 0, 0
	ctx.lens.source = function()
		local f = if shotNow then shotNow.fn(uNow, tNow, tNow) else nil
		if f then
			ctx.key(f.sun or 17, f.amb or 2.5, f.hour)
			ctx.tint(f.tint or 0)
		end
		return f
	end
	ctx.lens:Kick(0.6)
	screen.skip.Visible = true
	ctx.onSkip(function()
		film:Skip()
	end)
	film:Play(15.4, function(now: number, _w: number, shot: any, u: number)
		where.s, where.x = s, x
		if now > 3.6 then
			rpm = math.max(0, 0.34 - (now - 3.6) * 0.18) + (if now < 4.9 then 0.02 * math.sin(now * 31) else 0)
		end
		for i, cop in ctx.cops do
			local a = arrive[i]
			if a then
				local ds, cx, turned, speed = driveIn(a, now + 0.9 - a.at)
				world:Set(cop, s + ds, cx, 0, turned)
				local shown = cop.model:GetAttribute("Speed") or 0
				if math.abs(shown - speed) > 3 or speed == 0 and shown ~= 0 then
					cop.model:SetAttribute("Speed", speed) -- the wheels turn with it
				end
			end
		end
		if heli then
			local spin = now * 0.22
			heli:Fly(P(-16 + 34 * math.sin(spin), 34 * math.cos(spin), 58), P(4 * math.sin(now * 0.9), 5 * math.cos(now * 0.7), 0), world:Dir(s))
		end
		if shot then
			if (shot.options.inside == true) ~= inside then
				inside = shot.options.inside == true
				ctx.inside(inside)
			end
			ctx.face(shot.options.face == true)
			shotNow, uNow, tNow = shot, u, now
		end
	end)
	if why then
		why(0)
	end
	-- HARD CUT.
	screen.black.BackgroundTransparency = 0
	screen:Bars(false, 0)
	screen.radio.TextTransparency = 1
	score:Silence(0)
	ctx.duck(0, true)
	ctx.inside(false)
	ctx.face(false)
	ctx.tint(0)
	steam:Destroy()
	breath:Destroy()
	if fire then
		fire:Destroy()
	end
end

function Ending.Title(ctx: any)
	local screen, score = ctx.screen, ctx.score
	local skipped = false
	ctx.onSkip(function()
		skipped = true
	end)
	screen.skip.Visible = false
	local function wait(seconds: number)
		local t = 0
		while t < seconds and not skipped do
			t += task.wait()
		end
	end
	wait(2) -- nothing at all
	score:Wake()
	-- Behind the letters, once they have landed: the place they were caught, from high above, and the
	-- camera lifting slowly off the blue lights to the city that will still be there tomorrow.
	local where, world = ctx.where, ctx.world
	local seen = world ~= nil and ctx.alive()
	if seen then
		ctx.clouds(true)
		local s, x = where.s, where.x
		local city = Vector3.new(6000, 420, -15000)
		local beltway = s < world.marks.exit
		if beltway then -- caught out here, the skyline stands beside the road
			if ctx.skyline then
				ctx.skyline:Destroy()
			end
			ctx.skyline = Skyline.Build(world, s - 700, s + 2200)
			ctx.expose(0.5)
		end
		local low, high = world:At(s - 74, x + 20, 58).Position, world:At(s - 210, x + 34, 150).Position
		local from = world:At(s + 6, x, 0).Position
		local flat = (city - high) * Vector3.new(1, 0, 1)
		local to = if flat.Magnitude > 900 and flat.Magnitude < 5200 then city else high + world:Dir(s) * 900 + Vector3.new(0, 40, 0)
		if beltway then
			to = world:At(s + 1100, 620, 250).Position
		end
		local t = 0
		ctx.lens.source = function(dt: number)
			t += dt
			if beltway then
				ctx.skyline:Stream(t)
			end
			local k = math.clamp((t - 0.6) / 9.5, 0, 1)
			k = k * k * (3 - 2 * k)
			local eye = low:Lerp(high, k)
			local a, z = (from - eye).Unit, (to - eye).Unit
			return { eye = eye, look = eye + a:Lerp(z, k).Unit * 100, fov = 58 - 6 * k, shake = 0.12, light = 0 }
		end
	end
	local away = screen:Reveal("UNTITLED HIGHWAY", "DON'T GET CAUGHT.", ctx.calm, function()
		score:Play("title", 1.1, 0) -- its first sample is the hit
	end)
	if seen then
		task.delay(1.2, function()
			if not skipped then
				Screen.Tween(screen.black, 2.6, { BackgroundTransparency = 0.45 }, Enum.EasingStyle.Sine)
			end
		end)
	end
	wait(1.6)
	screen.skip.Visible = true
	wait(7.2) -- the theme, its answer on the tagline, and the tail
	Screen.Tween(screen.black, 1.6, { BackgroundTransparency = 0 }, Enum.EasingStyle.Sine)
	away(1.8)
	score:Stop("title", 5)
	wait(2.2)
end

-- The journey. Built and shown locally while the server takes the player back to the menu behind it.
function Ending.Garage(ctx: any, ready: () -> boolean)
	local screen, score = ctx.screen, ctx.score
	local skipped = false
	ctx.onSkip(function()
		skipped = true
	end)
	local function wait(seconds: number)
		local t = 0
		while t < seconds and not skipped do
			t += task.wait()
		end
	end
	if ctx.expose then
		ctx.expose(0.12)
	end
	if ctx.look then
		ctx.look(0.1, { Saturation = -0.12, Contrast = 0.06, TintColor = Color3.fromRGB(240, 246, 255) })
	end
	local garage = StarterGarage.Build(CFrame.new(41600, 340, 0))
	score:Play("garage", 0.75, 3)
	local first = screen:Say(if ctx.escaped then "YOU LOST THEM." else "THEY TOOK YOUR CAR.")
	wait(2.5)
	first(0.9)
	wait(1.5)
	local second = screen:Say(if ctx.escaped then "CHOOSE YOUR FIRST RIDE." else "BUILD IT ALL BACK.")
	wait(2.3)
	second(1.1)
	wait(0.7)

	local at: CFrame, half = garage.at, garage.wide / 2
	local t = 0
	local lit = 0
	ctx.lens.source = function(dt: number)
		t += dt
		local k = math.clamp((t - 1) / 10.5, 0, 1)
		k = k * k * (3 - 2 * k)
		local eye = at * Timeline.Path({
			{ 0, Vector3.new(-half + 9, 4.2, 25) }, { 0.45, Vector3.new(-13, 4.8, 21) }, { 0.8, Vector3.new(10, 5.6, 22) }, { 1, Vector3.new(0, 6.2, 29) },
		}, k)
		local look = at * Timeline.Path({ { 0, Vector3.new(-half + 24, 2.6, -4) }, { 0.45, Vector3.new(-2, 2.8, -4) }, { 0.8, Vector3.new(16, 3, -4) }, { 1, Vector3.new(0, 3.4, -4) } }, k)
		garage:Door(1 - (1 - math.clamp(t / 3.1, 0, 1)) ^ 2)
		return { eye = eye, look = look, fov = 58 + 10 * k, shake = 0.1, light = 0.5 + 0.9 * math.clamp(1 - (t - 2) / 3, 0, 1) }
	end
	score:Hit("door", 1)
	screen:Black(false, 2.6)
	screen:Bars(true, 0)
	wait(1.9)
	for i = 1, StarterGarage.Count do
		lit = i
		garage:Light(i, true)
		score:Hit("switch", 0.9, 0.97 + 0.02 * i)
		-- A tube never catches first time.
		task.delay(0.07, function()
			garage:Light(i, false)
			task.wait(0.06)
			garage:Light(i, true)
		end)
		wait(0.75)
	end
	for i = lit + 1, StarterGarage.Count do
		garage:Light(i, true)
	end
	wait(2.4)
	screen.skip.Visible = false
	screen:Bars(false, 1.1)
	local began = os.clock()
	while not ready() and os.clock() - began < 10 do
		task.wait(0.05)
	end
	return garage
end

return Ending
