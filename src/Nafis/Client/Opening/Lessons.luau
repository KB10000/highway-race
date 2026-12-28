--!strict
-- Driving stays live during instruction. Only a failed attempt rewinds.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ContextActionService = game:GetService("ContextActionService")
local UserInputService = game:GetService("UserInputService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Keybinds = require(ReplicatedStorage.Shared.Keybinds)

local Lessons = {}

local GREEN, RED = Color3.fromRGB(70, 255, 150), Color3.fromRGB(255, 60, 50)
local CRUISE = 98 -- restart speed after a rewind
local LOST = 16 -- seconds to reach a lesson; spun round, wedged or parked, they are set back on the road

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

local function label(move:string):string
 local kind=device()
 if move=="gas" then return if kind=="pad" then "HOLD RT" elseif kind=="touch" then "STICK UP" else "HOLD W" end
 if move=="left" then return if kind=="keys" then "A" else "◀ STICK" end
 if move=="right" then return if kind=="keys" then "D" else "STICK ▶" end
 local key=Players.LocalPlayer:GetAttribute("KeybindNitro")
 local name=if Keybinds.IsValidKeyName(key) then tostring(key) else Keybinds.Defaults.Nitro
 return if kind=="pad" then "RB" elseif kind=="touch" then "NITRO" else string.upper(name)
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

 local hint=0
 -- Two seconds of driving history, sampled independently of the render rate.
 local history={}
 local nextSample=0
 local function record()
  local now=ctx.now()
  if now<nextSample then return end
  nextSample=now+1/30
  local cars={}
  for _,c in world.cars do
   cars[c]={c.s,c.x,c.v}
  end
  table.insert(history,{t=now,pose=body.CFrame,cars=cars})
  if #history>64 then table.remove(history,1) end
 end
 local function dismiss()
  hint+=1
  if RunService:IsStudio() then screen.gui:SetAttribute("Instruction",nil) end
  screen:Lesson(nil)
  screen:Point(nil)
  clear()
 end
 local function prompt(gapS:number,gapX:number,big:string,sub:string,move:string,first:boolean?)
  hint+=1
  local serial=hint
 if RunService:IsStudio() then screen.gui:SetAttribute("Instruction",big) end
  local want=label(move)
  if first then
   world.scale=1
   hook.frozen=false
   ctx.lens.source=nil
   ctx.hud(true)
   score:Muffle(0,.15)
   score:Loop("heart",0,.1)
   ctx.duck(1)
   ctx.look(.25,{Saturation=.04,Contrast=.1,Brightness=0})
  end
  screen:Lesson(big,sub,if move=="block" and device()=="keys" then "A / D   •   "..want else want)
  if (move=="nitro" or move=="block") and device()=="touch" then screen:Point(ContextActionService:GetButton("NafisNitro")) end
  local start=ctx.now()
  task.spawn(function()
   while serial==hint and live() and ctx.now()-start<2.3 do
    if gapS>where.s+16 then path(where.s,where.x,gapS,gapX,ctx.now()-start) else ribbon.Transparency=1 for _,arrow in arrows do arrow.Transparency=1 end end
    ctx.step()
   end
   if serial==hint then dismiss() end
  end)
 end

	local learned = 0
	local hit, armed = false, false -- armed: the move itself has begun; a wall touched before it is nobody's mistake
	local hitAt = ""
	hook.onHit = function(mph: number)
		hit = hit or armed and (mph or 0) > 22 -- a scrape is not a crash
		hitAt = string.format("%.0fmph s%.0f x%.1f", mph or 0, where.s, where.x)
		return "ignore"
	end
 hook.minSpeed,hook.steer,hook.slide=nil,nil,nil
	local function lesson(set: (number, number) -> any)
		local tries = 0
		while live() do
			tries += 1
			hit, armed = false, false

			hook.limit, hook.limitRate = nil, nil
			dismiss()
			world:Clear(true)
			table.clear(history)
 local plan = set(where.s, where.x)
			local result: boolean? = nil
			local came = ctx.now()
			local lost = false
			while live() and not hit and result == nil do -- close in
				record()
 local closing = math.max(speed() - plan.v, 20)
				if plan.at() - where.s < (if plan.good=="BREAKTHROUGH" then 330 else 135) + closing * 1.25 or (ctx.now() - came > 5.5 and plan.at() - where.s < 420) then
					break -- there, or hanging back: the lesson comes to them
				elseif ctx.now() - came > LOST then
					lost = true
					note(plan.good, tries, "lost", string.format("gap%.0f v%.0f x%.1f", plan.at() - where.s, speed(), where.x))
					break
				end
				ctx.step()
			end
			if live() and not hit and not lost then
				if tries == 1 and plan.knows and plan.knows() then
					-- They have seen it already: a beat of slow motion, no lecture.
					world.scale = 1
				else

					plan.show()
				end

				hit, armed = false, true
				local limit = ctx.now() + (plan.limit or 8)
				while live() and result == nil do
					record()
 if hit or ctx.now() > limit then
						result = false
					else
						result = plan.check()
					end
					ctx.step()
				end

				hook.limit, hook.limitRate = nil, nil
				note(plan.good, tries, if result then "ok" elseif hit then "hit " .. hitAt elseif ctx.now() > limit then "slow" else "missed", string.format("gap%.0f v%.0f", plan.at() - where.s, speed()))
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

			if hit and result == nil then
				note(plan.good, tries, "hit-before", hitAt)
			end
			if tries >= 3 then -- nobody is held here: they have seen it, the chase goes on
				dismiss()
 screen:Call("KEEP MOVING", nil)
				ctx.wait(0.8)
				return
			end
			-- Rewind: the picture runs backwards for a moment and the same second comes again.
			score:Hit("rewind", 1)
			score:Muffle(0.6, 0.1)
			dismiss()
 screen:Rewind(ctx.calm)
			local fromS = where.s
 world.scale=0
			hook.frozen = true
			local lane = plan.lane or -7
			local elapsed=0
 local n=#history
 local index=n
 while live() and n>1 and elapsed<.64 do
  elapsed+=RunService.PreRender:Wait()
  local u=math.min(1,elapsed/.64)
  local target=history[n].t-(history[n].t-history[1].t)*u*u*(3-2*u)
  while index>2 and history[index-1].t>target do index-=1 end
  local a,b=history[index-1],history[index]
  local w=math.clamp((target-a.t)/math.max(.001,b.t-a.t),0,1)
  body.CFrame=a.pose:Lerp(b.pose,w)
  for c,f in a.cars do
   local g=b.cars[c]
   if c.live and g and not c.parked and table.find(world.cars,c) then
    world:Set(c,f[1]+(g[1]-f[1])*w,f[2]+(g[2]-f[2])*w,f[3])
   end
  end
 end
 if n>0 then fromS=world:Where(history[1].pose.Position) end
			hook.place = { cf = world:At(fromS, lane, ctx.height), speed = CRUISE * STUDS }
			hook.frozen = false
			for i, cop in ctx.cops do
				cop.s, cop.v = fromS - 130 - i * 12, CRUISE * STUDS
			end
			task.wait(0.06)
 world.scale=1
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
	prompt(where.s + 110, where.x, "FLOOR IT", "They're right behind you.", "gas", true)
	score:Stop("opening", 0.3)
	score:Intensity(3, 0.05) -- the crescendo lands on the beat, then settles
	task.delay(4, function()
		if live() then
			score:Intensity(1.5, 2.5)
		end
	end)
	score:Hit("impact", 0.6, 1.1)
	ctx.copGap(46)
 while #ctx.cops>2 do world:Remove(table.remove(ctx.cops)) end
 while #ctx.cops<2 do if not ctx.addCop(100) then break end end
 local air=world:Helicopter()
 if air then
  ctx.practiceAir=air
  score:Loop("heli",.32,2.4)
 end
	ctx.wait(2.8)

	------------------------------------------------------------------ 2. GO AROUND
	lesson(function(s, x)
		local lane = nearest(x)
		local dir = if lane > -14 then -1 else 1
		local block = world:Add("SUV", s + 440, lane, 46)
		world:Add("Sedan", s + 640, lane + dir * 28, 52)
		return {
			v = block.v, lane = lane, good = "CLEAN",

			at = function() return block.s end,
			knows = function() return math.abs(where.x - block.x) > 9 end,
			show = function()
				mark(block, RED)
				prompt(block.s, lane + dir * 14, "GO AROUND", "Small moves at this speed.", toward(dir))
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

			at = function() return a.s end,
			show = function()
				mark(a, RED)
				mark(b, RED)
				prompt(a.s, gap, "THREAD IT", "Look at the gap, not the cars.", toward(if gap < where.x then -1 else 1))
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

			at = function() return one.s end,
			show = function()
				mark(one, GREEN)
				mark(two, GREEN)
				prompt(one.s, one.x - dir * 10.6, "CUT IT CLOSE", "Close passes pay. Chain them and they multiply.", toward(dir))
			end,
			check = function()
				for _, c in { one, two } do
					if not counted[c] and where.s > c.s + 4 then
						counted[c] = true
						best = math.abs(where.x - c.x) - ctx.half[c.kind] - 3
						if best < 6.2 then
							chain += 1
							screen:Call("CLOSE CALL" .. (if chain > 1 then "  x2" else ""), nil)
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
		dismiss()
 world:Clear(true)
		ctx.practiceThreat=true
 ctx.copGap(24)
		ctx.say("Box him in. Move in. Move in!", "3")
		score:Intensity(4, 1)
		ctx.wait(2.2)
		if live() then
 ctx.fillNitro()
 prompt(where.s+150,where.x,"HIT THE NITRO","Leave them behind.","nitro")
			local burned, waited = 0, 0
			while live() and burned < 0.9 and waited < 7 do
				local dt = ctx.step()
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
			if burned>0 then score:Hit("good", 0.8)  screen:Call("GONE", GREEN) ctx.say("We're losing him!", "2") end
			ctx.wait(1.6)
		end
	end

 -- A training blockade before the first scored pursuit.
 lesson(function(s,x)
  local at=s+740
  local lanes=world:Lanes(at)
  local open=if x>0 then 2 else math.min(#lanes,3)
  local gap=lanes[open]
  local cars=world:Block(at,open)
  ctx.fillNitro()
  return {v=0,lane=nearest(x),good="BREAKTHROUGH",limit=12,
   at=function() return at end,
   show=function()
    for _,c in cars do mark(c,RED) end
    prompt(at,gap,"ROADBLOCK","Take the gap or boost through.","block")
   end,
   check=function() return if where.s>at+25 then true else nil end}
 end)
 dismiss()
	clear()
	ctx.practiceThreat=false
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
