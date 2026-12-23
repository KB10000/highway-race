--!strict
-- Caught. The last seconds of the chase, the car dying in a ring of police light, the climb away;
-- a hard cut to nothing; the title; and the garage where it really begins.
local Cinema = script.Parent.Parent:WaitForChild("Cinema")
local Timeline = require(Cinema:WaitForChild("Timeline")) :: any
local StarterGarage = require(script.Parent:WaitForChild("StarterGarage")) :: any

local Ending = {}

local function smoke(parent: BasePart, at: Vector3, size: number): ParticleEmitter
	local a = Instance.new("Attachment")
	a.Position, a.Parent = at, parent
	local p = Instance.new("ParticleEmitter")
	p.Texture, p.Rate, p.Lifetime, p.Speed = "rbxasset://textures/particles/smoke_main.dds", 14, NumberRange.new(1.6, 3.2), NumberRange.new(1, 3)
	p.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.4), NumberSequenceKeypoint.new(1, size * 2.4) })
	p.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.75), NumberSequenceKeypoint.new(0.3, 0.6), NumberSequenceKeypoint.new(1, 1) })
	p.Color, p.LightInfluence, p.Acceleration = ColorSequence.new(Color3.fromRGB(150, 150, 160)), 1, Vector3.new(0.6, 2.2, 0)
	p.Rotation, p.RotSpeed, p.EmissionDirection, p.Parent = NumberRange.new(0, 360), NumberRange.new(-20, 20), Enum.NormalId.Top, a
	return p
end

function Ending.Capture(ctx: any, result: any)
	local world, screen, score, hook, where, car, body = ctx.world, ctx.screen, ctx.score, ctx.hook, ctx.where, ctx.car, ctx.body
	hook.minSpeed, hook.onHit = nil, function()
		return "ignore"
	end
	ctx.hud(false)
	screen:Clock(nil)
	screen:Bars(true, 0.9)
	score:Play("pursuit_high", 0, 1.4)
	score:Play("pursuit_low", 0.25, 1.4)
	score:Play("pursuit_tension", 0.9, 0.8)
	score:Muffle(0.55, 1.6)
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
		follow = follow:Lerp(body.Position, math.min(dt * 7, 1))
		local k = 1 - (1 - math.clamp(t / 0.9, 0, 1)) ^ 3
		local goal = CFrame.lookAt(follow + ctx.origin:VectorToWorldSpace(Vector3.new(side * 17, 4.2 - t * 0.4, -13 + t * 4)), follow)
		local cf = start:Lerp(goal, k)
		return { eye = cf.Position, look = cf.Position + cf.LookVector * 40, fov = fov + (46 - fov) * k, shake = 0.35 }
	end
	task.wait(1.9)

	------------------------------------------------------------------ at rest: placed, so it is always composed
	local s, x = where.s, math.clamp(where.x, -16, 16)
	world:Clear(true)
	world.scale, world.film = 1, true
	local yaw = math.rad(side * 24)
	hook.limit, hook.place = nil, nil
	local rpm, thrown = 0.16, 0
	hook.drive = function(dt: number)
		return { cf = world:At(s, x, ctx.height) * CFrame.Angles(0, yaw, 0), velocity = Vector3.zero, rpm = math.max(rpm, 0), gear = 1, throttle = thrown }
	end
	hook.frozen = false
	local steam = smoke(body, Vector3.new(0, 1.4, -6.5), if result.how == "wreck" then 3.4 else 1.6)
	local breath = smoke(body, Vector3.new(1.5, 0.3, 8.6), 0.9)

	-- Everybody arrives: each slides in from down the road to a place in the ring.
	local ring = {
		{ 21, 8, 205 }, { 17, -13, 150 }, { -21, 10, 24 }, { -19, -11, -28 }, { 3, 22, 95 }, { -34, 0, 6 }, { -47, 17, -16 }, { -52, -15, 18 },
	}
	while #ctx.cops < #ring do
		if not ctx.addCop(200) then
			break
		end
	end
	local arrive = {}
	for i, cop in ctx.cops do
		local place = ring[i]
		if place then
			arrive[i] = { from = -170 - i * 26, fromX = math.clamp(x + place[2] * 1.3, -28, 28), s = place[1], x = math.clamp(x + place[2], -31, 31), yaw = math.rad(place[3]), at = 0.1 + i * 0.32 }
			cop.model:SetAttribute("Braking", true)
		else
			world:Set(cop, s - 700, 0, 0)
		end
	end
	local heli = result.heli or world:Helicopter()
	score:Loop("heli", 0.6, 0.8)

	local film = Timeline.new()
	local P = function(ds: number, dx: number, y: number): Vector3
		return world:At(s + ds, x + dx, y).Position
	end
	-- Low, wide: the car, and the headlights sliding in around it.
	film:Shot(0, function(u)
		return { eye = P(26 - 3 * u, side * -15, 1.5), look = P(-4, 0, 3), fov = 52, shake = 0.22 }
	end)
	-- The dash. The needle gives up.
	film:Shot(3.1, function(u)
		return { eye = ctx.cabin(-1.35, 4.0, 0.15 - 0.2 * u), look = ctx.cabin(-1.45, 3.55, -1.5), fov = 46 - 5 * u, shake = 0.05 }
	end, { inside = true })
	-- Police light crawling over the bodywork.
	film:Shot(6, function(u)
		return { eye = P(11 - 5 * u, side * -8.4, 2.6 + 0.5 * u), look = P(3 - 4 * u, 0, 2.7), fov = 38, shake = 0.1, blur = 0.4, focus = 9 }
	end)
	-- Up, back, and away: how many of them it took.
	film:Shot(8.4, function(u)
		local k = u * u * (3 - 2 * u)
		return { eye = P(-20 - 62 * k, side * (6 + 26 * k), 4 + 66 * k), look = P(4 + 8 * k, 0, 3 - 2 * k), fov = 50, shake = 0.16 }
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
		score:Muffle(0.9, 3.5)
		score:Play("pursuit_low", 0, 3)
		score:Play("pursuit_tension", 0.45, 3)
		ctx.duck(0.35)
	end)
	film:Cue(10, function()
		ctx.say("Dispatch, suspect in custody.", "2")
		ctx.duck(0.15)
		score:Loop("heli", 0.25, 2.5)
	end)
	film:Cue(13.2, function()
		ctx.say("Pursuit terminated.", "2")
	end)
	local inside = false
	local frame: any = nil
	ctx.lens.source = function()
		return frame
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
				local k = 1 - (1 - math.clamp((now + 0.9 - a.at) / 2.1, 0, 1)) ^ 2.6
				world:Set(cop, s + a.from + (a.s - a.from) * k, a.fromX + (a.x - a.fromX) * k, 0, a.yaw * k ^ 3)
			end
		end
		if heli then
			local spin = now * 0.22
			heli:Fly(P(-16 + 34 * math.sin(spin), 34 * math.cos(spin), 58), P(4 * math.sin(now * 0.9), 5 * math.cos(now * 0.7), 0), ctx.origin.LookVector:Lerp(ctx.origin.RightVector, 0.5))
		end
		if shot then
			if (shot.options.inside == true) ~= inside then
				inside = shot.options.inside == true
				ctx.inside(inside)
			end
			frame = shot.fn(u, now, now)
		end
	end)
	-- HARD CUT.
	screen.black.BackgroundTransparency = 0
	screen:Bars(false, 0)
	screen.radio.TextTransparency = 1
	score:Silence(0)
	ctx.duck(0, true)
	ctx.inside(false)
	steam:Destroy()
	breath:Destroy()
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
	wait(1.8) -- nothing at all
	score:Wake()
	local away = screen:Reveal("UNTITLED HIGHWAY", "DON'T GET CAUGHT.", ctx.calm, function()
		score:Hit("title", 1.6)
	end)
	task.delay(1.1, function()
		if not skipped then
			score:Hit("tag", 0.6)
		end
	end)
	task.delay(2.6, function()
		if not skipped then -- far away, something still running
			score:Hit("whoosh_big", 0.35, 0.55)
		end
	end)
	wait(1.6)
	screen.skip.Visible = true
	wait(4.4)
	away(1.5)
	wait(1.9)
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
	local garage = StarterGarage.Build(ctx.origin * CFrame.new(0, -260, 0))
	score:Play("garage", 0.85, 3)
	local first = screen:Say("THEY TOOK YOUR CAR.")
	wait(2.5)
	first(0.9)
	wait(1.5)
	local second = screen:Say("BUILD IT ALL BACK.")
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
			{ 0, Vector3.new(-half + 9, 4.2, 23) }, { 0.45, Vector3.new(-13, 4.8, 21) }, { 0.8, Vector3.new(10, 5.6, 22) }, { 1, Vector3.new(0, 6.6, 27.5) },
		}, k)
		local look = at * Timeline.Path({ { 0, Vector3.new(-half + 24, 2.6, -4) }, { 0.45, Vector3.new(-2, 2.8, -4) }, { 0.8, Vector3.new(16, 3, -4) }, { 1, Vector3.new(0, 3.4, -4) } }, k)
		garage:Door(1 - (1 - math.clamp(t / 3.1, 0, 1)) ^ 2)
		return { eye = eye, look = look, fov = 58, shake = 0.1 }
	end
	score:Hit("door", 1)
	screen:Black(false, 2.6)
	screen:Bars(true, 0)
	wait(3.3)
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
	wait(5)
	screen.skip.Visible = false
	screen:Bars(false, 1.1)
	local began = os.clock()
	while not ready() and os.clock() - began < 10 do
		task.wait(0.05)
	end
	return garage
end

return Ending
