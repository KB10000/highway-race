--!strict
-- A set piece in the middle of the driving: the car is flown along the road for a few seconds while
-- the camera does something a chase camera can't, and then the wheel is back in the player's hands
-- at the same speed. No cut to black, no teleport: it starts and ends where the car is.
--   Move.Run(ctx, { to = s, speed = (s) -> studs/s, yaw = (s) -> radians?, shots = { { from = s, fn = (s, t) -> frame } } })
local RunService = game:GetService("RunService")

local Move = {}

function Move.Run(ctx: any, spec: any)
	local world, hook, where, body = ctx.world, ctx.hook, ctx.where, ctx.body
	local s, x0 = where.s, where.x
	local from = s
	local v = body.AssemblyLinearVelocity.Magnitude
	local t, done = 0, false
	local rpm = 0.8
	local function pose(): CFrame
		local k = math.clamp((s - from) / 260, 0, 1)
		return world:At(s, x0 * (1 - k * k * (3 - 2 * k)), ctx.height) * CFrame.Angles(0, if spec.yaw then spec.yaw(s) else 0, 0)
	end
	hook.drive = function(_dt: number)
		return { cf = pose(), velocity = world:Dir(s) * v, rpm = rpm, gear = if v < 95 then 2 elseif v < 150 then 3 else 4, throttle = 1 }
	end
	hook.frozen = false
	ctx.hud(false)
	ctx.screen:Clock(nil)
	ctx.screen:Bars(true, 0.35)
	RunService:BindToRenderStep("PrologueMove", Enum.RenderPriority.First.Value, function(dt)
		t += dt
		local want = spec.speed(s)
		v += math.clamp(want - v, -130 * dt, 80 * dt)
		s += v * dt
		rpm = 0.62 + 0.33 * ((t * 0.7) % 1)
		body.CFrame = pose()
		if s >= spec.to or not ctx.alive() then
			done = true
		end
	end)
	local cockpit = ctx.cockpit() -- then it is cut to and cut from, not flown
	local start = workspace.CurrentCamera.CFrame
	local startFov = workspace.CurrentCamera.FieldOfView
	ctx.lens.source = function(_dt: number)
		local shot = spec.shots[1]
		for _, c in spec.shots do
			if s >= c.from then
				shot = c
			end
		end
		local f = shot.fn(s, t)
		if shot == spec.shots[1] and t < 0.7 and not cockpit then -- flown to, not cut to
			local k = t / 0.7
			k = k * k * (3 - 2 * k)
			local cf = start:Lerp(CFrame.lookAt(f.eye, f.look), k)
			f.eye, f.look, f.fov = cf.Position, cf.Position + cf.LookVector * 50, startFov + (f.fov - startFov) * k
		end
		return f
	end
	while not done do
		task.wait()
	end
	RunService:UnbindFromRenderStep("PrologueMove")
	world.hint = s
	hook.place = { cf = world:At(s, 0, ctx.height), speed = v }
	hook.drive = nil
	-- Settle in behind the car, already theirs.
	local camera = workspace.CurrentCamera
	local offset = world:At(s, 0, 0):ToObjectSpace(camera.CFrame)
	local fov, k = camera.FieldOfView, 0
	ctx.screen:Bars(false, 0.5)
	ctx.hud(true)
	if cockpit then
		ctx.lens.source = nil
		return
	end
	ctx.lens.source = function(dt: number)
		k = math.min(k + dt / 0.55, 1)
		local e = k * k * (3 - 2 * k)
		local cf = (world:At(where.s, 0, 0) * offset):Lerp(ctx.lens.own, e)
		return { eye = cf.Position, look = cf.Position + cf.LookVector * 50, fov = fov + (ctx.lens.ownFov - fov) * e, shake = 0.1 * (1 - e) }
	end
	task.wait(0.57)
	ctx.lens.source = nil
end

return Move
