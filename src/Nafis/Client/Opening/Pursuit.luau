--!strict
-- No more help. Traffic thickens, more units join, they come alongside, roadblocks, a helicopter.
-- Always a way through: every row leaves a lane open that can be reached from the last one. It ends
-- when the car is wrecked or boxed in; a driver good enough to outlast it all meets the spikes.
local Pursuit = {}

local RED = Color3.fromRGB(255, 60, 50)
local SPIKES_AT = 165 -- seconds

function Pursuit.Run(ctx: any): any
	local world, screen, score, hook, where, body = ctx.world, ctx.screen, ctx.score, ctx.hook, ctx.where, ctx.body
	local STUDS, LANES = ctx.studs, ctx.lanes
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
	local health, grace = 1, os.clock() + 2.5
	hook.onHit = function(mph: number): string?
		if over then
			return nil
		elseif os.clock() < grace then
			return "ignore"
		end
		ctx.lens:Kick(0.9)
		health -= 0.1 + mph / 170
		grace = os.clock() + 0.9
		if mph >= 56 or health <= 0 then
			over = "wreck"
			return "wreck"
		end
		screen:Call(if health < 0.4 then "ONE MORE AND YOU'RE DONE" else "CAREFUL", RED)
		return nil
	end

	local LINES = {
		{ 7, "Suspect is weaving through traffic.", "3" }, { 20, "All available units, respond.", "2" }, { 33, "Requesting air support.", "3" },
		{ 47, "Air One on scene. I have the vehicle.", "4" }, { 62, "He's not slowing down.", "2" }, { 78, "Block the next exit.", "3" },
		{ 96, "Every unit, close it up.", "2" }, { 118, "Do not lose him.", "3" }, { 140, "Spike team, get in position.", "4" }, { 158, "Spikes are out. Everybody back off.", "4" },
	}
	local nextLine = 1
	local began, startS = os.clock(), where.s
	local nextRow, nextBlock = where.s + 640, where.s + 9000
	local openLane = 2
	local points, chain, chainUntil, boxed, slowFor = 0, 0, 0, 0, 0
	local heli: any = nil
	local heliAt: Vector3? = nil
	local spikesAt: number? = nil
	local blockAt = -1e6
	local calmFrom = 38 -- seconds; now and then the music lets the engine have the road
	while ctx.alive() and not over do
		local dt = task.wait()
		local t = os.clock() - began
		local heat = math.clamp(t / 110, 0, 1)
		local speed = body.AssemblyLinearVelocity.Magnitude

		-------------------------------------------------------------- the road ahead
		while nextRow < where.s + 1250 and not spikesAt do
			openLane = math.clamp(openLane + rng:NextInteger(-1, 1), 1, 4)
			if nextRow > nextBlock then
				world:Block(nextRow + 120, openLane)
				blockAt = nextRow + 120
				nextBlock = nextRow + rng:NextNumber(5200, 7000) - 2200 * heat
				nextRow += 420
				continue
			end
			-- Breathe: about one row in five is nearly empty.
			local roll = rng:NextNumber()
			local count = if roll < 0.2 then 1 elseif roll < 0.82 - 0.45 * heat then 2 else 3
			local lanes = { 1, 2, 3, 4 }
			for i = 4, 2, -1 do
				local j = rng:NextInteger(1, i)
				lanes[i], lanes[j] = lanes[j], lanes[i]
			end
			local pace = rng:NextNumber(52, 64)
			for _, lane in lanes do
				if lane ~= openLane and count > 0 then
					count -= 1
					local pick = rng:NextNumber()
					local kind = if pick < 0.4 then "Sedan" elseif pick < 0.64 then "SUV" elseif pick < 0.82 then "Hatchback" elseif pick < 0.97 then "BoxTruck" else "CityBus"
					-- Within a row everybody keeps one pace, so a gap you can see stays a gap.
					local c = world:Add(kind, nextRow + rng:NextNumber(-18, 18), LANES[lane], pace)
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
		slowFor = if speed < 62 * STUDS then slowFor + dt else math.max(slowFor - dt * 3, 0)
		ctx.box(slowFor > 0.9)
		ctx.copGap(48 - 20 * heat)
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
			heliAt = if heliAt then heliAt:Lerp(want, math.min(dt * 2.2, 1)) + ctx.origin.LookVector * speed * dt * 0 else want
			local aim = world:At(where.s + 6 + 5 * math.sin(a * 2.1), where.x + 4 * math.sin(a * 1.7), 0).Position
			heli:Fly(Vector3.new((heliAt :: Vector3).X, (heliAt :: Vector3).Y, want.Z), aim, ctx.origin.LookVector)
		end
		if nextLine <= #LINES and t >= LINES[nextLine][1] then
			ctx.say(LINES[nextLine][2], LINES[nextLine][3])
			nextLine += 1
		end
		if t > SPIKES_AT and not spikesAt then
			spikesAt = nextRow + 260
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
		if speed < 26 * STUDS and near and t > 4 then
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
	return { how = over or "left", seconds = os.clock() - began, miles = (where.s - startS) * 0.28 / 1609, points = points, heli = heli }
end

return Pursuit
