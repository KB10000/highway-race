--!strict
-- What the driver notices while the player drives: police in the mirror or at the window, metal
-- going past too close, the car letting go, a way out closing. Every reaction has a cause on the
-- road, and time to get over it. Looks only.
local DriverMind = {}

function DriverMind.Start(ctx: any): () -> ()
	local driver, world, car, body, where = ctx.driver, ctx.world, ctx.car, ctx.body, ctx.where
	local t, scare = 0, 0
	local mirrorAt, sideAt, nearAt, fightAt, searchAt = 1.5, 0, 0, 0, 0
	local nitro = false
	local loudAt, steadyAt = 2.5, 0 -- when the next outburst may come, and when it is put away again
	driver.nerve, driver.playing = 1, true
	-- Losing it, and driving perfectly: something loud, and a moment later nothing at all.
	local function loud(name: string, strength: number?)
		if t > loudAt then
			loudAt = t + 3.4 + math.random() * 3.6
			steadyAt = t + 1.35
			driver:Do(name, nil, strength)
		end
	end
	local damage = tonumber(car:GetAttribute("Damage")) or 0
	local before: { [any]: number } = {}
	local beat = game:GetService("RunService").Heartbeat:Connect(function(dt)
		if world.film or ctx.hook.frozen then
			return
		end
		t += dt
		scare = math.max(scare - dt * 0.35, 0)
		local speed = body.AssemblyLinearVelocity.Magnitude
		-- The police.
		local nearest, beside = math.huge, 0
		for _, cop in ctx.cops do
			local gap = where.s - cop.s
			nearest = math.min(nearest, if gap > -14 then math.abs(gap) else math.huge)
			if math.abs(gap) < 11 and math.abs(cop.x - where.x) < 14 then
				beside = if cop.x > where.x then 1 else -1
			end
		end
		if beside ~= 0 and t > sideAt then
			sideAt = t + 2.2 + math.random() * 1.6
			mirrorAt = math.max(mirrorAt, t + 1.8)
			scare = math.max(scare, 0.45)
			driver:Do("glance", beside)
		elseif nearest < 110 and t > mirrorAt and not driver:Playing() then
			mirrorAt = t + (if nearest < 45 then 2.6 else 4.5) + math.random() * 3
			driver:Do("mirror")
			if nearest < 60 then
				task.delay(0.8, loud, if math.random() < 0.6 then "curse" else "yell")
			end
		end
		-- Traffic: what is ahead tightens them up, what just went past too close makes them jump.
		local tight = 0
		for _, c in world.cars do
			if not c.police then
				local ds, dx = c.s - where.s, c.x - where.x
				if ds > 0 and ds < speed * 0.9 and math.abs(dx) < 13 then
					tight = math.max(tight, 1 - ds / (speed * 0.9 + 1))
				end
				local was = before[c]
				if was and was > 0 and ds <= 0 and math.abs(dx) < 9.6 and speed - (c.v or 0) > 45 and t > nearAt then
					nearAt = t + 1.1
					scare = math.min(scare + 0.35, 1)
					driver:Do("flinch", if dx > 0 then 1 else -1, math.clamp((10.6 - math.abs(dx)) / 3, 0.35, 1))
					task.delay(0.35, loud, if math.random() < 0.55 then "laugh" else "yell")
				end
				before[c] = ds
			end
		end
		for c in before do
			if not table.find(world.cars, c) then
				before[c] = nil
			end
		end
		-- The car.
		local hurt = tonumber(car:GetAttribute("Damage")) or 0
		if hurt > damage + 0.01 then
			scare = 1
			driver:Do("brace")
			loudAt = math.min(loudAt, t + 0.4)
			task.delay(0.6, loud, "yell")
		end
		damage = hurt
		local v = body.CFrame:VectorToObjectSpace(body.AssemblyLinearVelocity)
		if speed > 40 and math.abs(math.atan2(v.X, -v.Z)) > 0.24 and t > fightAt then
			fightAt = t + 1.5
			scare = math.max(scare, 0.7)
			driver:Do("fight")
		end
		local on = car:GetAttribute("NitroActive") == true
		if on and not nitro then
			driver:Do("nitro")
		end
		nitro = on
		if ctx.trapped and t > searchAt then
			searchAt = t + 3.6
			scare = 1
			driver:Do("search", if where.x > 0 then -1 else 1)
		end
		if steadyAt > 0 and t > steadyAt then
			steadyAt = 0
			driver:Do("compose")
		end
		-- The tighter it gets, the quieter they are.
		driver.calm = math.clamp((tight - 0.45) * 2.4, 0, 0.9)
		local mood = driver.mood
		local ease = math.min(dt * 2.5, 1)
		mood.focus += (math.clamp(0.35 + tight * 0.8, 0, 1) - mood.focus) * ease
		mood.fear += (math.max(scare, if nearest < 26 then 0.4 else 0.1) - mood.fear) * ease
		mood.relief += (0 - mood.relief) * ease
	end)
	return function()
		beat:Disconnect()
	end
end

return DriverMind
