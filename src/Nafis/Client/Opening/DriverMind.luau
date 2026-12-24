--!strict
-- What the driver notices while the player drives: police in the mirror or at the window, metal
-- going past too close, the car letting go, a way out closing. Every reaction has a cause on the
-- road and is only as big as that cause. They start out sure of themselves; the chase (ctx.heat,
-- 0..1), every hit and every officer alongside takes a little of that away, and it comes back slowly.
-- Looks only.
local DriverMind = {}

function DriverMind.Start(ctx: any): () -> ()
	local driver, world, car, body, where = ctx.driver, ctx.world, ctx.car, ctx.body, ctx.where
	local t, scare = 0, 0
	local mirrorAt, sideAt, nearAt, fightAt, searchAt, gripAt, quietAt = 2.5, 0, 0, 0, 0, 3, 0
	local nitro = false
	local shaken = 0 -- what the hits have done so far: this part does not come back
	driver.nerve, driver.playing = 0.08, true
	local damage = tonumber(car:GetAttribute("Damage")) or 0
	local before: { [any]: number } = {}
	-- A small thing after a big one, and never two in a row.
	local function after(seconds: number, name: string, strength: number?)
		if t > quietAt then
			quietAt = t + 5 + math.random() * 5
			task.delay(seconds, function()
				if not ctx.hook.frozen and driver.playing then
					driver:Do(name, nil, strength)
				end
			end)
		end
	end
	local beat = game:GetService("RunService").Heartbeat:Connect(function(dt)
		if world.film or ctx.hook.frozen then
			return
		end
		t += dt
		scare = math.max(scare - dt * 0.3, 0)
		local speed = body.AssemblyLinearVelocity.Magnitude
		local nerve = driver.nerve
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
			sideAt = t + 3 - nerve + math.random() * 1.6
			mirrorAt = math.max(mirrorAt, t + 1.8)
			scare = math.max(scare, 0.3)
			driver:Do("glance", beside, 0.7 + 0.3 * nerve)
		elseif nearest < 110 and t > mirrorAt and not driver:Playing() then
			-- Sure of themselves they look now and then; later they cannot leave it alone.
			mirrorAt = t + (if nearest < 45 then 5 - 2.6 * nerve else 7 - 2.5 * nerve) + math.random() * 2.5
			driver:Do("mirror", nil, 0.7 + 0.3 * nerve)
		end
		-- Traffic: what is ahead tightens them up, what just went past too close makes them duck.
		local tight = 0
		for _, c in world.cars do
			if not c.police then
				local ds, dx = c.s - where.s, c.x - where.x
				if ds > 0 and ds < speed * 0.9 and math.abs(dx) < 13 then
					tight = math.max(tight, 1 - ds / (speed * 0.9 + 1))
				end
				local was = before[c]
				if was and was > 0 and ds <= 0 and math.abs(dx) < 9.6 and speed - (c.v or 0) > 45 and t > nearAt then
					nearAt = t + 1.4
					local close = math.clamp((10.4 - math.abs(dx)) / 3, 0, 1)
					scare = math.min(scare + 0.25 * close, 1)
					if close > 0.3 then
						driver:Do("flinch", if dx > 0 then 1 else -1, close * (0.35 + 0.55 * nerve))
						after(0.7, if nerve < 0.3 then "smirk" else "blow", 0.8)
					end
				end
				before[c] = ds
			end
		end
		for c in before do
			if not table.find(world.cars, c) then
				before[c] = nil
			end
		end
		if tight > 0.35 and t > gripAt and not driver:Playing() then -- lining it up: the hands take hold again
			gripAt = t + 3.5 + math.random() * 3
			driver:Do("grip", if math.random() < 0.5 then -1 else 1)
		end
		-- The car.
		local hurt = tonumber(car:GetAttribute("Damage")) or 0
		if hurt > damage + 0.01 then
			scare = 1
			shaken = math.min(shaken + 0.14, 0.35)
			driver:Do("brace", nil, 0.9)
			after(1, "mutter")
		end
		damage = hurt
		local v = body.CFrame:VectorToObjectSpace(body.AssemblyLinearVelocity)
		if speed > 40 and math.abs(math.atan2(v.X, -v.Z)) > 0.24 and t > fightAt then
			fightAt = t + 1.8
			scare = math.max(scare, 0.5)
			driver:Do("fight", nil, 0.8)
		end
		local on = car:GetAttribute("NitroActive") == true
		if on and not nitro then
			driver:Do("nitro")
		end
		nitro = on
		if ctx.trapped and t > searchAt then
			searchAt = t + 4.5
			scare = 1
			driver:Do("search", if where.x > 0 then -1 else 1)
		end
		-- The tighter it gets, the quieter they are.
		driver.calm = math.clamp((tight - 0.45) * 2.4, 0, 0.9)
		local pressure = 0.08 + 0.5 * (ctx.heat or 0) + shaken + 0.25 * scare + (if ctx.trapped then 0.3 else 0)
		driver.nerve += (math.clamp(pressure, 0, 0.95) - nerve) * math.min(dt * (if pressure > nerve then 1.2 else 0.25), 1)
		local mood = driver.mood
		local ease = math.min(dt * 2.5, 1)
		mood.focus += (math.clamp(0.3 + tight * 0.8, 0, 1) - mood.focus) * ease
		mood.fear += (math.max(scare * 0.8, if nearest < 26 then 0.15 + 0.3 * nerve else 0.05) - mood.fear) * ease
		mood.relief += (0 - mood.relief) * ease
	end)
	return function()
		beat:Disconnect()
	end
end

return DriverMind
