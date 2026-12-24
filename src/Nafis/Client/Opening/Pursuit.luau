--!strict
-- No more help. Traffic thickens, more units join, they come alongside, roadblocks, a helicopter.
-- Always a way through: every row leaves a lane open that can be reached from the last one. It ends
-- when the car is wrecked or boxed in; a driver good enough to outlast it all is led off the
-- beltway, down the freeway into the city, and meets the spikes at the plaza.
local CityLights = require(script.Parent:WaitForChild("CityLights")) :: any
local Move = require(script.Parent:WaitForChild("Move")) :: any

local Pursuit = {}

local RED = Color3.fromRGB(255, 60, 50)
local PATIENCE = 330 -- seconds: however slowly it goes, it ends

function Pursuit.Run(ctx: any): any
	local world, screen, score, hook, where, body = ctx.world, ctx.screen, ctx.score, ctx.hook, ctx.where, ctx.body
	local STUDS = ctx.studs
	local rng = Random.new()
	world:Clear(true)
	score:Hit("impact", 1)
	local gone = screen:Say("NO MORE HELP.", 0.3)
	task.delay(1.15, function()
		gone(0.25)
		local now = screen:Say("NOW SURVIVE.", 0.3)
		score:Hit("impact", 1, 0.9)
		task.delay(1.4, now, 0.4)
	end)

	local over: string? = nil
	local opened = os.clock()
	local health, grace = 1, opened + 2.5
	local player = game:GetService("Players").LocalPlayer
	local testing = game:GetService("RunService"):IsStudio() -- tests: DevHealth to start with, DevSafe = no damage
	if testing and typeof(player:GetAttribute("DevHealth")) == "number" then
		health = player:GetAttribute("DevHealth")
	end
	hook.onHit = function(mph: number): string?
		if over then
			return nil
		elseif os.clock() < grace or testing and player:GetAttribute("DevSafe") then
			return "ignore"
		end
		ctx.lens:Kick(0.9)
		-- The first three quarters of a minute forgive: one bad crash there hurts, it does not end the only chase a
		-- new player gets after a few seconds.
		local early = os.clock() - opened < 45
		health -= if early then math.min(0.1 + mph / 170, 0.3) else 0.1 + mph / 170
		grace = os.clock() + (if early then 1.6 else 0.9)
		if (mph >= 56 and not early) or health <= 0 then
			over = "wreck"
			return "wreck"
		end
		screen:Call(if health < 0.4 then "ONE MORE AND YOU'RE DONE" else "CAREFUL", RED)
		return nil
	end

	-- What their hits do: less than a wall, and it adds up.
	ctx.struck = function(kind: string, side: number, _mph: number)
		if over or testing and player:GetAttribute("DevSafe") then
			return
		end
		health -= (if kind == "Bump" then 0.012 elseif kind == "Slam" then 0.018 else 0.024) * (if os.clock() - opened < 45 then 0.4 else 1)
		if ctx.driver then
			ctx.driver:Do(if kind == "Bump" then "brace" else "flinch", side, 1)
		end
		if health <= 0 then
			over = "wreck"
		elseif health < 0.4 then
			screen:Call("ONE MORE AND YOU'RE DONE", RED)
		end
	end
	ctx.hunting = true
	local downed = 0
	ctx.blasted = function(car: any, by: string)
		ctx.lens:Kick(if by == "nitro" then 1 else 0.35)
		score:Hit("impact", if by == "nitro" then 0.75 else 0.45, 1.25)
		if by == "nitro" or car.police then
			downed += 1
			screen:Call(if car.police then "POLICE DOWN" else "BLASTED", if by == "nitro" then Color3.fromRGB(90, 170, 255) else nil)
		end
	end
	ctx.undo(function()
		ctx.hunting, ctx.struck, ctx.blasted = false, nil, nil
	end)

	local LINES = {
		{ 7, "Suspect is weaving through traffic.", "3" }, { 20, "All available units, respond.", "2" }, { 33, "Requesting air support.", "3" },
		{ 47, "Air One on scene. I have the vehicle.", "4" }, { 62, "He's not slowing down.", "2" }, { 78, "Every unit in the county, on me.", "3" },
		{ 96, "Close it up. Close it up.", "2" }, { 118, "Do not lose him.", "3" },
	}
	local nextLine = 1
	local began, startS = os.clock(), where.s
	local nextRow, nextBlock = where.s + 640, where.s + 9000
	local openLane = 2
	local M = world.marks
	local clean, lit = false, false
	local exited, slid = where.s > M.exit, where.s > M.drift
	local points, chain, chainUntil, boxed, slowFor = 0, 0, 0, 0, 0
	local heli: any = nil
	local heliAt: Vector3? = nil
	local spikesAt: number? = nil
	local blockAt = -1e6
	local calmFrom = 38 -- seconds; now and then the music lets the engine have the road
	local forced = testing and player:GetAttribute("DevEnd") -- tests: this ending, now
	if typeof(forced) == "string" then
		task.wait(1.5)
		return { how = forced, seconds = 1, miles = 0, points = 0, heli = nil }
	end
	ctx.clouds(false) -- a sixth of the frame, and nobody driving looks up
	while ctx.alive() and not over do
		local dt = task.wait()
		local t = os.clock() - began
		local heat = math.clamp(t / 110, 0, 1)
		ctx.heat = heat
		if t > PATIENCE + 75 or math.abs((body.Position - world:At(where.s, where.x, 0).Position).Y) > 60 then
			break -- whatever went wrong, the story goes on
		end
		local speed = body.AssemblyLinearVelocity.Magnitude
		local onward = body.AssemblyLinearVelocity:Dot(world:Dir(where.s)) -- backing up is not getting away

		-------------------------------------------------------------- the road ahead
		while nextRow < where.s + 1250 and not spikesAt and nextRow < M.plaza - 520 do
			if not world:Open(nextRow) or not world:Open(nextRow + 130) then
				nextRow += 60
				continue
			end
			local at = world:Lanes(nextRow)
			openLane = math.clamp(openLane + rng:NextInteger(-1, 1), 1, #at)
			if nextRow > nextBlock and #at == 4 then
				world:Block(nextRow + 120, openLane)
				blockAt = nextRow + 120
				nextBlock = nextRow + rng:NextNumber(5200, 7000) - 2200 * heat
				nextRow += 420
				continue
			end
			-- Breathe: about one row in five is nearly empty.
			local roll = rng:NextNumber()
			local count = if roll < 0.2 then 1 elseif roll < 0.82 - 0.45 * heat then 2 else 3
			count = math.min(count, if #at == 3 then 1 elseif nextRow > M.down then 2 else 3)
			local lanes = {}
			for i in at do
				lanes[i] = i
			end
			for i = #lanes, 2, -1 do
				local j = rng:NextInteger(1, i)
				lanes[i], lanes[j] = lanes[j], lanes[i]
			end
			local pace = if #at == 3 then 54 else rng:NextNumber(52, 64)
			for _, lane in lanes do
				if lane ~= openLane and count > 0 then
					count -= 1
					local pick = rng:NextNumber()
					local kind = if pick < 0.4 then "Sedan" elseif pick < 0.64 then "SUV" elseif pick < 0.82 then "Hatchback" elseif #at == 3 then "Sedan" elseif pick < 0.97 then "BoxTruck" else "CityBus"
					-- Within a row everybody keeps one pace, so a gap you can see stays a gap.
					local c = world:Add(kind, nextRow + rng:NextNumber(-18, 18), at[lane], pace)
					if c then
						c.wantX += rng:NextNumber(-1.2, 1.2)
					end
				end
			end
			nextRow += rng:NextNumber(165, 215) - 55 * heat
		end

		-------------------------------------------------------------- police
		if #ctx.cops < 4 + math.floor(heat * 2.99) then
			ctx.addCop(170)
		end
		-- Slow, and they stop following: one each side, one across the nose.
		slowFor = if onward < 62 * STUDS then slowFor + dt else math.max(slowFor - dt * 3, 0)
		ctx.box(slowFor > (if t < 45 then 2.4 else 0.9) and not clean)
		if not clean then
			ctx.copGap(48 - 20 * heat)
		end
		if nextBlock > where.s + 8000 and t > 26 then
			nextBlock = where.s + 1300
		end
		if t > 44 and not heli then
			heli = world:Helicopter()
			if heli then
				score:Loop("heli", 0.55, 2.5)
			end
		end
		if heli then
			local a = os.clock() * 0.35
			local want = world:At(where.s - 40 + 26 * math.sin(a), where.x * 0.3 + 34 * math.cos(a * 0.7), 74 + 6 * math.sin(a * 1.3)).Position
			heliAt = if heliAt then heliAt:Lerp(want, math.min(dt * 2.2, 1)) else want
			local aim = world:At(where.s + 6 + 5 * math.sin(a * 2.1), where.x + 4 * math.sin(a * 1.7), 0).Position
			heliAt = (heliAt :: Vector3) + world:Dir(where.s) * speed * dt * 0.93 -- keeps up; only the drift lags
			heli:Fly(heliAt :: Vector3, aim, world:Dir(where.s))
		end
		if nextLine <= #LINES and t >= LINES[nextLine][1] then
			ctx.say(LINES[nextLine][2], LINES[nextLine][3])
			nextLine += 1
		end
		-- A clean run through downtown: they lose him. (He will find out what that is worth.)
		if not clean and where.s > M.plaza - 3000 and health > 0.72 and t < PATIENCE then
			clean = true
			ctx.copGap(520)
			ctx.say("I've lost visual. Where did he go?", "3")
			screen:Call("YOU LOST THEM", Color3.fromRGB(70, 255, 150))
			score:Hit("good", 0.9)
		elseif clean and where.s > M.plaza - 1150 then
			over = "lost"
			break
		end
		if not clean and (where.s > M.plaza - 1500 or t > PATIENCE) and not spikesAt then
			spikesAt = if t > PATIENCE and world:Open(where.s + 1100) then where.s + 1100 else M.plaza - 240
			ctx.say("Spikes are out at the plaza. Everybody back off.", "4")
			ctx.spikes(spikesAt)
		end
		if spikesAt and where.s > spikesAt then
			score:Hit("impact", 0.9, 1.4)
			ctx.lens:Kick(1.4)
			screen:Call("SPIKES", RED)
			hook.limit = 38 * STUDS -- four bursts; the wheel is still theirs, the speed is not
			over = "spikes"
			local until_ = os.clock() + 3.2
			while ctx.alive() and os.clock() < until_ do
				ctx.box(true)
				task.wait()
			end
		end

		if not lit and where.s > M.drift - 2600 then
			lit = true
			ctx.undo(CityLights.Start(world.folder, function(): Vector3
				return world:At(where.s + 260, where.x, 0).Position
			end))
		end

		-------------------------------------------------------------- off the beltway, and into the city
		if not exited and where.s > M.exit then
			exited = true
			world:Clear(true)
			ctx.box(false)
			ctx.say("He's taking the exit. He's heading for the city!", "3")
			score:Intensity(4.5, 0.6)
			Move.Run(ctx, {
				to = M.down - 120,
				speed = function(s: number): number
					return if s > M.turn - 60 and s < M.turn + 330 then 158 else 214
				end,
				shots = {
					{ from = 0, fn = function(s: number, k: number)
						return { eye = world:At(s + 27 - k, -7 + k * 1.5, 1.9).Position, look = world:At(s, 0, 2.6).Position, fov = 46, shake = 0.4 }
					end },
					{ from = M.turn - 40, fn = function(s: number)
						local k = math.clamp((s - M.turn) / 700, 0, 1)
						return { eye = world:At(s - 62, -24 * (1 - k), 44 - 30 * k).Position, look = world:At(s + 70, 0, 4 + 10 * k).Position, fov = 62, shake = 0.35 }
					end },
				},
			})
			nextRow, nextBlock = M.down + 700, M.down + 4200
			grace = os.clock() + 2
		elseif not slid and where.s > M.drift then
			slid = true
			world:Clear(true)
			ctx.box(false)
			ctx.say("He's going downtown. Lock it down!", "2")
			ctx.copGap(120) -- the corner is ours: they come through after us
			local smoke = ctx.tyreSmoke()
			local C1, C2 = M.corner1, M.corner2
			local function bump(s: number, a: number, z: number): number
				local k = math.clamp((s - a) / (z - a), 0, 1)
				return math.sin(k * math.pi)
			end
			Move.Run(ctx, {
				to = M.avenue + 90,
				speed = function(s: number): number
					return if s < C1 - 230 then 190 elseif s < C2 + 30 then 82 else 190
				end,
				yaw = function(s: number): number
					local slide = 0.62 * bump(s, C1 - 60, C1 + 85) - 0.68 * bump(s, C2 - 30, C2 + 110)
					smoke(math.abs(slide) > 0.16)
					return slide
				end,
				shots = {
					{ from = 0, fn = function(s: number, k: number)
						return { eye = world:At(s - 20 + 3 * k, 9, 2.4).Position, look = world:At(s + 30, 0, 4).Position, fov = 64, shake = 0.45 }
					end },
					{ from = C1 - 120, fn = function(s: number) -- on the kerb, as it comes round at us
						return { eye = (world:At(C1 - 20, 6, 1.7) * CFrame.new(0, 0, -52)).Position, look = world:At(s, 0, 2.4).Position, fov = 54, shake = 0.4 }
					end },
					{ from = C1 + 74, fn = function(s: number) -- and out, into the towers
						local k = math.clamp((s - C1 - 74) / 190, 0, 1)
						return { eye = world:At(C2 - 24, 21, 3 + 3 * k).Position, look = world:At(s + 14, 0, 3 + 9 * k).Position, fov = 60, shake = 0.4 }
					end },
				},
			})
			smoke(false)
			nextRow, nextBlock = M.avenue + 480, math.huge
			grace = os.clock() + 2
			ctx.say("All units, the plaza. He goes no further.", "3")
		end

		-------------------------------------------------------------- close passes
		for _, c in world.cars do
			if not c.police and not c.passed and where.s > c.s then
				c.passed = true
				local gap = math.abs(where.x - c.x) - ctx.half[c.kind] - 3
				if gap < 6 and speed > 60 * STUDS then
					chain = if os.clock() < chainUntil then chain + 1 else 1
					chainUntil = os.clock() + 4
					points += math.floor(100 * chain * (1.7 - gap / 6))
					score:Hit("whoosh_fast", 0.9, 1 + math.min(chain, 8) * 0.03)
					screen:Call((if gap < 2 then "PAINT SCRATCHER" elseif gap < 4 then "CLOSE CALL" else "CLOSE") .. (if chain > 1 then `  x{chain}` else ""), if gap < 2 then ctx.accent else nil)
				end
			end
		end
		screen:Clock(string.format("%d:%02d", t // 60, math.floor(t % 60)))

		-------------------------------------------------------------- music follows the fear
		if math.floor(t * 2) ~= math.floor((t - dt) * 2) then
			local closest = math.huge
			for _, cop in ctx.cops do
				closest = math.min(closest, math.abs(where.s - cop.s))
			end
			local level = 2 + 2 * heat
			level += if closest < 30 then 0.7 else 0
			level += if blockAt - where.s > -20 and blockAt - where.s < 950 then 0.8 else 0
			level += if health < 0.4 then 0.6 else 0
			local pressed = boxed > 0.2 or spikesAt ~= nil or t > 140
			if pressed then
				level = 5
			elseif t > calmFrom and t < calmFrom + 6 and level < 4.4 then
				level = 1
			elseif t > calmFrom + 6 then
				calmFrom = t + rng:NextNumber(30, 42)
			end
			score:Intensity(level, if pressed then 0.5 else 1.4)
		end

		-------------------------------------------------------------- boxed in
		local near = false
		for _, cop in ctx.cops do
			near = near or math.abs(where.s - cop.s) < 34
		end
		-- Not in the first half minute (see onHit), unless they simply will not drive on: backing away
		-- faster than the police follow used to end off the start of the road, falling, for ever.
		if onward < 26 * STUDS and (near and t > 32 or slowFor > 7) then
			boxed += dt
			if boxed > 0.5 and boxed - dt <= 0.5 then
				screen:Call("BOXED IN", RED)
				ctx.say("Move in. Move in!", "3")
			end
			if boxed > 2.4 then
				over = "boxed"
			end
		else
			boxed = math.max(boxed - dt * 2, 0)
		end
	end
	if not over and ctx.alive() then
		over = "boxed"
	end
	ctx.hunting = false
	if testing then
		player:SetAttribute("PrologueHow", `{over} {math.floor(health * 100)}% s{math.floor(where.s)}`)
	end
	return { how = over or "left", seconds = os.clock() - began, miles = (where.s - startS) * 0.28 / 1609, points = points, heli = heli }
end

return Pursuit
