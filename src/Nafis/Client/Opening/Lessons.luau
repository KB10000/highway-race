--!strict
-- Learning by surviving: the chase stands still at each move worth knowing, shows the way in green
-- and the one input to use, and runs on the instant it is given. Already doing it right? Then it
-- never stops. A mistake rewinds a couple of seconds, not the lesson before it.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ContextActionService = game:GetService("ContextActionService")
local UserInputService = game:GetService("UserInputService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Keybinds = require(ReplicatedStorage.Shared.Keybinds)

local Lessons = {}

local GREEN, RED = Color3.fromRGB(70, 255, 150), Color3.fromRGB(255, 60, 50)
local CRUISE = 98 -- mph the car holds by itself here
local LOST = 9 -- seconds to reach a lesson; spun round, wedged or parked, they are set back on the road
local PATIENCE = 30 -- seconds a frozen lesson waits for the key; then the chase goes on without it

-- Studio only: how every attempt ended, for the automated runs (player attribute LessonLog).
local function note(...: any)
	if RunService:IsStudio() then
		local parts = { ... }
		for i, v in parts do
			parts[i] = tostring(v)
		end
		local mine = Players.LocalPlayer
		mine:SetAttribute("LessonLog", tostring(mine:GetAttribute("LessonLog") or "") .. table.concat(parts, " ") .. "; ")
	end
end

type Input = { label: string, down: () -> boolean }

local function device(): string
	local last = UserInputService:GetLastInputType()
	if last.Name:find("Gamepad") or UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		return "pad"
	elseif UserInputService.PreferredInput == Enum.PreferredInput.Touch then
		return "touch"
	end
	return "keys"
end

local function key(...: string): boolean
	for _, name in { ... } do
		if UserInputService:IsKeyDown((Enum.KeyCode :: any)[name]) then
			return true
		end
	end
	return false
end

local function pad(name: string, axis: number?): boolean
	for _, input in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
		if input.KeyCode.Name == name then
			if axis then
				return input.Position.X * axis > 0.35
			end
			return input.UserInputState == Enum.UserInputState.Begin or input.Position.Z > 0.3
		end
	end
	return false
end

local function car(): VehicleSeat?
	local character = Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	return if seat and seat:IsA("VehicleSeat") then seat else nil
end

-- Studio tests answer a lesson with the player attribute DevLesson (like DevDrive in CarController).
local function tested(): boolean
	return RunService:IsStudio() and Players.LocalPlayer:GetAttribute("DevLesson") == true
end

-- What to press, on whatever they are holding, and how to tell that they did.
local function input(move: string): Input
	local kind = device()
	local function seat(property: string, sign: number): boolean
		local s = car()
		return s ~= nil and (s :: any)[property] * sign > 0.2
	end
	if move == "gas" then
		return { label = if kind == "pad" then "HOLD RT" elseif kind == "touch" then "STICK UP" else "HOLD W", down = function()
			return key("W", "Up") or pad("ButtonR2") or seat("ThrottleFloat", 1)
		end }
	elseif move == "brake" then
		return { label = if kind == "pad" then "LT" elseif kind == "touch" then "STICK DOWN" else "S", down = function()
			return key("S", "Down", "Space") or pad("ButtonL2") or seat("ThrottleFloat", -1)
		end }
	elseif move == "left" then
		return { label = if kind == "pad" then "◄ STICK" elseif kind == "touch" then "◄ STICK" else "A", down = function()
			return key("A", "Left") or pad("Thumbstick1", -1) or seat("SteerFloat", -1)
		end }
	elseif move == "right" then
		return { label = if kind == "pad" then "STICK ►" elseif kind == "touch" then "STICK ►" else "D", down = function()
			return key("D", "Right") or pad("Thumbstick1", 1) or seat("SteerFloat", 1)
		end }
	end
	local bound: any = Players.LocalPlayer:GetAttribute("KeybindNitro")
	local name = if Keybinds.IsValidKeyName(bound) then bound else (Keybinds.Defaults :: any).Nitro
	return { label = if kind == "pad" then "RB" elseif kind == "touch" then "NITRO" else string.upper(name), down = function()
		local mine = Players.LocalPlayer
		local character = mine.Character
		local s = character and car()
		local model = s and s:FindFirstAncestorOfClass("Model")
		return key(name) or pad("ButtonR1") or mine:GetAttribute("CockpitNitro") == true or mine:GetAttribute("NitroHeld") == true or (model ~= nil and model:GetAttribute("NitroActive") == true)
	end }
end

function Lessons.Run(ctx: any)
	local world, screen, score, hook, where, body = ctx.world, ctx.screen, ctx.score, ctx.hook, ctx.where, ctx.body
	local STUDS = ctx.studs
	local LANES = ctx.lanes
	local function live(): boolean
		return ctx.alive() and not ctx.skipped()
	end
	local function speed(): number
		return body.AssemblyLinearVelocity.Magnitude
	end

	local ribbon = Instance.new("Part")
	ribbon.Anchored, ribbon.CanCollide, ribbon.CanTouch, ribbon.CanQuery, ribbon.CastShadow = true, false, false, false, false
	ribbon.Material, ribbon.Color, ribbon.Transparency, ribbon.Parent = Enum.Material.Neon, GREEN, 1, world.folder
	ribbon.Name = "Way"
	local arrows = {}
	for i = 1, 6 do
		local a = ribbon:Clone()
		a.Size, a.Parent = Vector3.new(3.2, 0.12, 0.7), world.folder
		arrows[i] = a
	end
	local marks: { Highlight } = {}
	local function mark(target: any, color: Color3)
		if target then
			local h = Instance.new("Highlight")
			h.Adornee, h.FillColor, h.OutlineColor = target.model, color, color
			h.FillTransparency, h.OutlineTransparency, h.DepthMode = 0.82, 0, Enum.HighlightDepthMode.Occluded
			h.Parent = screen.gui
			table.insert(marks, h)
		end
	end
	local function clear()
		for _, h in marks do
			h:Destroy()
		end
		table.clear(marks)
		ribbon.Transparency = 1
		for _, a in arrows do
			a.Transparency = 1
		end
	end
	-- The way through, laid on the road, with light running along it.
	local function path(s: number, x: number, gapS: number, gapX: number, t: number)
		local a, b = world:At(s + 13, x, 0.14).Position, world:At(gapS + 16, gapX, 0.14).Position
		ribbon.Size, ribbon.CFrame = Vector3.new(3.4, 0.1, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b)
		ribbon.Transparency = 0.62
		for i, arrow in arrows do
			local k = ((t * 0.55 + i / #arrows) % 1)
			arrow.CFrame = CFrame.lookAt(a:Lerp(b, k) + Vector3.new(0, 0.06, 0), b)
			arrow.Transparency = 0.15 + 0.85 * math.abs(k * 2 - 1) ^ 3
		end
	end

	-- `first`: the film left everything standing still already; no stop, just the words.
	local function freeze(gapS: number, gapX: number, big: string, sub: string, move: string, first: boolean?)
		local want = input(move)
		hook.frozen = true
		world.scale = 0
		local s, x = where.s, where.x
		local camera = workspace.CurrentCamera
		local start = camera.CFrame
		local startFov = camera.FieldOfView
		if not first then
			score:Hit("freeze", 0.9)
			score:Muffle(0.85, 0.2)
			score:Loop("heart", 0.5, 0.2)
			ctx.duck(0.14)
			ctx.look(0.3, { Saturation = -0.5, Contrast = 0.04, Brightness = 0.03 })
		end
		ctx.hud(false)
		local eye = if first then world:At(s - 21, x, 7.5).Position else world:At(s - 20, x * 0.7 - 3, 15).Position
		local look = if first then world:At(s + 30, x, 3).Position else world:At(gapS - 10, (gapX + x) / 2, 1).Position
		local goal = CFrame.lookAt(eye, look)
		-- From the cockpit the world stops and they stay in their seat: only the eyes go to the gap.
		local cockpit = ctx.cockpit()
		local wide = if first then 72 else 58
		if cockpit then
			wide = ctx.lens.ownFov - (if first then 0 else 7)
		end
		local t = 0
		local slip: Vector3? = nil -- where the eye was, seen from the seat (it may come from a look at the dash)
		ctx.lens.source = function(dt: number)
			t += dt
			local k = 1 - (1 - math.clamp(t / 0.6, 0, 1)) ^ 4
			-- `own` is where their camera is this very frame: a place remembered from the last one is already
			-- eight studs behind a car at this speed.
			local own = ctx.lens.own
			if not slip then
				local off = start.Position - own.Position
				slip = if off.Magnitude < 1.6 then off else Vector3.zero
				if not first and not cockpit and off.Magnitude < 14 then -- (after the film: from the film's own last frame)
					start = start.Rotation + own.Position
				end
			end
			if cockpit then
				local eyes = own.Position + (slip :: Vector3) * (1 - k)
				local to = if first then own.Rotation else own.Rotation:Lerp(CFrame.lookAt(own.Position, look + Vector3.new(0, 2, 0)).Rotation, 0.45)
				start, goal = (if first then own.Rotation else start.Rotation) + eyes, to + eyes
			end
			local cf = start:Lerp(goal, k) * CFrame.new(math.sin(t * 0.45) * (if cockpit then 0.03 else 0.6) * k, 0, 0)
			path(s, x, gapS, gapX, t)
			return { eye = cf.Position, look = cf.Position + cf.LookVector * 50, fov = startFov + (wide - startFov) * k, shake = if cockpit then 0.01 else 0.08, light = if cockpit then 0 else 1.1 }
		end
		-- (their own nitro button is on a phone's screen already: ring that one, no second NITRO beside it)
		local real = if move == "nitro" and device() == "touch" then ContextActionService:GetButton("NafisNitro") else nil
		screen:Lesson(big, if real then "Hold the NITRO button." else sub, want.label)
		if real then
			screen:Point(real)
		end
		ribbon:SetAttribute("GapX", gapX)
		local shown = 0
		while live() and shown < PATIENCE and not (shown > 0.3 and (want.down() or tested())) do
			local dt = task.wait()
			shown += dt
			screen.keyScale.Scale = 1 + 0.045 * math.sin(shown * 6)
			if screen.ring then
				screen.ring.Pulse.Scale = 1 + 0.12 * math.sin(shown * 6)
			end
			local fresh = input(move) -- they may pick up a pad half-way
			if fresh.label ~= want.label then
				want = fresh
				screen.key.Text = fresh.label
			end
		end
		screen:Lesson(nil)
		screen:Point(nil)
		score:Hit("resume", 1)
		score:Muffle(0, 0.15)
		score:Loop("heart", 0, 0.1)
		ctx.duck(1)
		ctx.look(0.25, { Saturation = 0.04, Contrast = 0.1, Brightness = 0 })
		-- Down behind the car while it is already moving again: the chase camera takes over in flight.
		local back, backFov, lead = camera.CFrame, camera.FieldOfView, 0
		local ownFrom: Vector3? = nil -- their own camera moves with the car: go along with it, frame by frame
		ctx.lens.source = function(dt: number)
			lead += dt
			local k = math.clamp(lead / 0.4, 0, 1)
			k = k * k * (3 - 2 * k)
			ownFrom = ownFrom or ctx.lens.own.Position
			local cf = (back + (ctx.lens.own.Position - ownFrom :: Vector3)):Lerp(ctx.lens.own, k)
			if cockpit then -- in the seat all the way: only the look comes back
				cf = cf.Rotation + ctx.lens.own.Position
			end
			return { eye = cf.Position, look = cf.Position + cf.LookVector * 50, fov = backFov + (ctx.lens.ownFov - backFov) * k, shake = if cockpit then 0 else 0.1 * (1 - k), light = if cockpit then 0 else nil }
		end
		world.scale = 1
		hook.frozen = false
		ctx.hud(true)
		task.wait(0.42)
		ctx.lens.source = nil
		clear()
	end

	local learned = 0
	local hit, armed = false, false -- armed: the move itself has begun; a wall touched before it is nobody's mistake
	local hitAt = ""
	hook.onHit = function(mph: number)
		hit = hit or armed and (mph or 0) > 22 -- a scrape is not a crash
		hitAt = string.format("%.0fmph s%.0f x%.1f", mph or 0, where.s, where.x)
		return "ignore"
	end
	hook.minSpeed = CRUISE * STUDS

	-- A hand on the wheel. First time drivers press the right key too late and hold it too long; the
	-- help leans the car towards the green line, more with every try, and hardest against a key that
	-- pushes on past it. Whoever drives the line themselves never feels it.
	local HELP = { 0.6, 0.8, 1 }
	local line: ((number) -> number)? = nil
	local help = 0
	hook.steer = function(input: number): number
		local x = where.x
		local edge = world:Half(where.s) - 5
		if not line then
			return if math.abs(x) > edge and input * x > 0 then 0 else input -- not into the wall between lessons
		end
		local side = body.AssemblyLinearVelocity:Dot(world:At(where.s, 0, 0).RightVector)
		local off = line(where.s + speed() * 0.22) - x
		local want = math.clamp(off * 0.085 - side * 0.024, -1, 1)
		local share = if input * want < 0 or math.abs(off) < 2.5 then 1 else help
		return input + (want - input) * share
	end
	-- At this speed the wheel alone is too slow for somebody who pressed late: the car is also drawn
	-- across, evenly, and settles on the line without swinging past it.
	hook.slide = function(lateral: number, dt: number): number
		if not line then
			return lateral
		end
		local side = body.AssemblyLinearVelocity:Dot(world:At(where.s, 0, 0).RightVector)
		local want = math.clamp((line(where.s) - where.x) * 2.6, -27, 27)
		return lateral + (want - side) * help * (1 - math.exp(-dt * 11))
	end

	local function lesson(set: (number, number) -> any)
		local tries = 0
		while live() do
			tries += 1
			hit, armed = false, false
			line, help = nil, HELP[math.min(tries, #HELP)]
			hook.limit, hook.limitRate = nil, nil
			world:Clear(true)
			local plan = set(where.s, where.x)
			local result: boolean? = nil
			local came = os.clock()
			local lost = false
			while live() and not hit and result == nil do -- close in
				local closing = math.max(speed() - plan.v, 20)
				if plan.at() - where.s < 110 + closing * 0.7 or (os.clock() - came > 5.5 and plan.at() - where.s < 420) then
					break -- there, or hanging back: the lesson comes to them
				elseif os.clock() - came > LOST then
					lost = true
					note(plan.good, tries, "lost", string.format("gap%.0f v%.0f x%.1f", plan.at() - where.s, speed(), where.x))
					break
				end
				task.wait()
			end
			if live() and not hit and not lost then
				if tries == 1 and plan.knows and plan.knows() then
					-- They have seen it already: a beat of slow motion, no lecture.
					world.scale = 1
				else
					line = plan.line -- from the moment they may move again
					plan.show()
				end
				line = plan.line
				hit, armed = false, true
				local limit = os.clock() + (plan.limit or 8)
				while live() and result == nil do
					if hit or os.clock() > limit then
						result = false
					else
						result = plan.check()
					end
					task.wait()
				end
				line = nil
				hook.limit, hook.limitRate = nil, nil
				note(plan.good, tries, if result then "ok" elseif hit then "hit " .. hitAt elseif os.clock() > limit then "slow" else "missed", string.format("gap%.0f v%.0f", plan.at() - where.s, speed()))
				if result then
					score:Hit("good", 0.8)
					learned += 1
					score:Intensity(1.5 + 0.4 * learned, 1.2) -- every skill adds to the band
					screen:Call(plan.good, GREEN)
					ctx.wait(1)
					return
				end
			end
			if not live() then
				return
			end
			line = nil
			if hit and result == nil then
				note(plan.good, tries, "hit-before", hitAt)
			end
			if tries >= 3 then -- nobody is held here: they have seen it, the chase goes on
				screen:Call("KEEP MOVING", nil)
				ctx.wait(0.8)
				return
			end
			-- Rewind: the picture runs backwards for a moment and the same second comes again.
			score:Hit("rewind", 1)
			score:Muffle(0.6, 0.1)
			screen:Rewind(ctx.calm)
			local fromS = where.s
			hook.frozen = true
			local lane = plan.lane or -7
			local t = 0
			local held, seated = workspace.CurrentCamera.CFrame, ctx.cockpit()
			ctx.lens.source = function(dt: number)
				t += dt
				local cf = if seated then ctx.lens.own else held - world:Dir(where.s) * (t * 150)
				return { eye = cf.Position, look = cf.Position + cf.LookVector * 50, fov = if seated then ctx.lens.ownFov + 30 * t else 74 + 10 * t, shake = if seated then 0.04 else 0.3, light = if seated then 0 else nil }
			end
			task.wait(0.45)
			hook.place = { cf = world:At(fromS - 60, lane, ctx.height), speed = CRUISE * STUDS }
			hook.frozen = false
			for i, cop in ctx.cops do
				cop.s, cop.v = fromS - 130 - i * 12, CRUISE * STUDS
			end
			task.wait(0.06)
			ctx.lens.source = nil
			score:Muffle(0, 0.3)
			if tries == 2 then
				screen:Call("LOOK FOR THE GREEN", nil)
			end
		end
	end

	local function nearest(x: number): number
		local best = LANES[1]
		for _, lane in LANES do
			if math.abs(lane - x) < math.abs(best - x) then
				best = lane
			end
		end
		return best
	end
	local function toward(dir: number): string
		return if dir < 0 then "left" else "right"
	end

	------------------------------------------------------------------ 1. FLOOR IT (the film stops on it)
	freeze(where.s + 110, where.x, "FLOOR IT", "They're right behind you.", "gas", true)
	score:Stop("opening", 0.3)
	score:Intensity(3, 0.05) -- the crescendo lands on the beat, then settles
	task.delay(4, function()
		if live() then
			score:Intensity(1.5, 2.5)
		end
	end)
	score:Hit("impact", 0.6, 1.1)
	ctx.copGap(46)
	ctx.wait(2.8)

	------------------------------------------------------------------ 2. GO AROUND
	lesson(function(s, x)
		local lane = nearest(x)
		local dir = if lane > -14 then -1 else 1
		local block = world:Add("SUV", s + 440, lane, 46)
		world:Add("Sedan", s + 640, lane + dir * 28, 52)
		return {
			v = block.v, lane = lane, good = "CLEAN",
			line = function() return lane + dir * 14 end,
			at = function() return block.s end,
			knows = function() return math.abs(where.x - block.x) > 9 end,
			show = function()
				mark(block, RED)
				freeze(block.s, lane + dir * 14, "GO AROUND", "Small moves at this speed.", toward(dir))
			end,
			check = function() return if where.s > block.s + 14 then true else nil end,
		}
	end)

	------------------------------------------------------------------ 3. THREAD IT: two gaps, staggered
	lesson(function(s, x)
		local gap = if x < 0 then -7 else 7 -- on their side of the road: one lane over at most
		local a, b = world:Add("Sedan", s + 480, gap - 13.2, 48), world:Add("SUV", s + 476, gap + 13.2, 48)
		local c, d = world:Add("Hatchback", s + 800, -gap - 13.2, 48), world:Add("Sedan", s + 804, -gap + 13.2, 48)
		return {
			v = a.v, lane = nearest(x), good = "THREADED", limit = 11,
			line = function() return if where.s < a.s + 15 then gap else -gap end,
			at = function() return a.s end,
			show = function()
				mark(a, RED)
				mark(b, RED)
				freeze(a.s, gap, "THREAD IT", "Look at the gap, not the cars.", toward(if gap < where.x then -1 else 1))
			end,
			check = function()
				if where.s > a.s + 13 and where.s < a.s + 30 and math.abs(where.x - gap) > 9 then
					return false -- went round it
				end
				local _ = d
				return if where.s > c.s + 14 then true else nil
			end,
		}
	end)

	------------------------------------------------------------------ 4. CUT IT CLOSE: a pair, for the chain
	lesson(function(s, x)
		local lane = nearest(x)
		local dir = if lane > 0 then -1 else 1
		local one = world:Add("BoxTruck", s + 480, lane + dir * 12.6, 50)
		local two = world:Add("SUV", s + 640, lane + dir * 12.4, 50)
		local best, chain = math.huge, 0
		local counted: { [any]: boolean } = {}
		return {
			v = one.v, lane = lane, good = "CHAINED", limit = 11,
			line = function() return one.x - dir * 10.6 end,
			at = function() return one.s end,
			show = function()
				mark(one, GREEN)
				mark(two, GREEN)
				freeze(one.s, one.x - dir * 10.6, "CUT IT CLOSE", "Close passes pay. Chain them and they multiply.", toward(dir))
			end,
			check = function()
				for _, c in { one, two } do
					if not counted[c] and where.s > c.s + 4 then
						counted[c] = true
						best = math.abs(where.x - c.x) - ctx.half[c.kind] - 3
						if best < 6.2 then
							chain += 1
							screen:Call("CLOSE CALL" .. (if chain > 1 then "  x2" else "  +100"), nil)
							score:Hit("whoosh_fast", 1, 1.1)
						end
					end
				end
				return if where.s > two.s + 16 then chain > 0 else nil
			end,
		}
	end)

	------------------------------------------------------------------ 5. HIT THE NITRO
	if live() then
		world:Clear(true)
		ctx.copGap(24)
		ctx.say("Box him in. Move in. Move in!", "3")
		score:Intensity(4, 1)
		ctx.wait(2.2)
		if live() then
			-- Show where it is in the car: a glance at the glowing button on the wheel.
			hook.frozen, world.scale = true, 0
			score:Hit("freeze", 0.9)
			score:Muffle(0.85, 0.2)
			ctx.duck(0.14)
			ctx.hud(false)
			local seated = ctx.cockpit()
			local from, fromFov = ctx.lens.own, ctx.lens.ownFov
			ctx.inside(true)
			ctx.look(0.2, { Saturation = -0.4, Contrast = 0.05, Brightness = 0.03 })
			local t = 0
			ctx.lens.source = function(dt: number)
				t += dt
				local f = { eye = ctx.cabin(-1.12, 3.66 - 0.04 * t, 0.5 - 0.1 * t), look = ctx.cabin(-1.0, 3.31, -0.3), fov = 36, shake = 0.02 }
				if seated and from then -- they are already in there: a look down at it, not a cut
					from = from.Rotation + ctx.lens.own.Position
					local k = math.clamp(t / 0.35, 0, 1)
					k = k * k * (3 - 2 * k)
					local cf = from:Lerp(CFrame.lookAt(f.eye, f.look), k)
					f.eye, f.look, f.fov = cf.Position, cf.Position + cf.LookVector * 20, fromFov + (f.fov - fromFov) * k
				end
				return f
			end
			ctx.wait(1.05)
			ctx.inside(false)
			if live() then
				if not seated then
					workspace.CurrentCamera.CFrame = CFrame.lookAt(world:At(where.s - 21, where.x, 7.5).Position, world:At(where.s + 30, where.x, 3).Position)
				end
				ctx.fillNitro() -- (they may have spent it all on the way here)
				freeze(where.s + 150, where.x, "HIT THE NITRO", "Leave them behind.", "nitro")
			end
			local burned, waited = 0, 0
			while live() and burned < 0.9 and waited < 7 do
				local dt = task.wait()
				waited += dt
				if ctx.car:GetAttribute("NitroActive") == true then
					if burned == 0 then
						score:Hit("impact", 0.8, 1.15)
						ctx.lens:Kick(0.5)
					end
					burned += dt
				end
			end
			ctx.copGap(84)
			score:Intensity(2.5, 1.5)
			score:Hit("good", 0.8)
			screen:Call("GONE", GREEN)
			ctx.say("We're losing him!", "2")
			ctx.wait(1.6)
		end
	end

	------------------------------------------------------------------ 6. WAIT FOR IT
	lesson(function(s, x)
		local lane = nearest(x)
		local open = if lane > 0 then 3 else 2 -- the lane beside or under them
		local row = {}
		for i, at in LANES do
			row[i] = world:Add(if i % 2 == 0 then "SUV" else "BoxTruck", s + 540 + (i % 2) * 4, at, 60)
		end
		local first = row[1]
		return {
			v = first.v, lane = lane, limit = 13, good = "PATIENCE",
			line = function() return LANES[open] end,
			at = function() return first.s end,
			show = function()
				for i, c in row do
					mark(c, if i == open then GREEN else RED)
				end
				freeze(first.s, LANES[open], "WAIT FOR IT", "No gap yet. Slow down, let one open, then go.", "brake")
				row[open].wantV = 100 * STUDS
				hook.minSpeed = 62 * STUDS
				hook.limit, hook.limitRate = 60 * STUDS, 0.9 -- the brake they were asked for is held for them
			end,
			check = function()
				if row[open].s > first.s + 46 then
					hook.limit, hook.limitRate = nil, nil
				end
				if where.s < first.s + 14 then
					return nil
				end
				hook.minSpeed = CRUISE * STUDS
				return true
			end,
		}
	end)

	clear()
	ribbon:Destroy()
	for _, a in arrows do
		a:Destroy()
	end
	hook.minSpeed, hook.frozen = nil, false
	hook.steer, hook.slide, hook.limit, hook.limitRate = nil, nil, nil, nil
	world.scale = 1
	ctx.lens.source = nil
	ctx.hud(true)
	score:Muffle(0, 0.2)
	score:Loop("heart", 0, 0.1)
	score:Intensity(1, 0.4) -- a breath before the hunt
end

return Lessons
