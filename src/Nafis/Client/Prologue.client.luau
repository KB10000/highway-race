--!strict
-- The opening for new players: a police chase already under way. A short film, then the player has
-- the wheel; the world freezes at each move worth learning (go around, thread a gap, cut it close,
-- nitro, wait for it) and runs on the moment they press the key. A mistake rewinds a few seconds.
-- After the lessons nobody helps any more: it runs until they wreck or get caught, they lose the
-- car, and the menu opens on the garage for their first one.
--   Server/Prologue lends the car and a private stretch of road; road, traffic and police are ours
--   alone (Opening/World). Start: player attribute PrologueOffer (server, brand new players), or
--   set LocalPlayer "PlayPrologue" = true from the menu to watch it again.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local CarConfig = require(ReplicatedStorage.Nafis.CarConfig)
local Keybinds = require(ReplicatedStorage.Shared.Keybinds)
local DriveHook = require(script.Parent:WaitForChild("DriveHook"))
local CarSounds = require(script.Parent:WaitForChild("CarSounds"))
local Opening = script.Parent:WaitForChild("Opening")
local World = require(Opening:WaitForChild("World")) :: any
local Screen = require(Opening:WaitForChild("Screen")) :: any
local Rigs = require(ReplicatedStorage.Nafis:WaitForChild("Rigs"))
local RigExhaust = require(script.Parent:WaitForChild("Rig"):WaitForChild("RigExhaust")) :: any

local player = Players.LocalPlayer
local remote = ReplicatedStorage.Nafis:WaitForChild("Remotes"):WaitForChild("Nafis_Prologue") :: RemoteEvent
local Units = Contract.Units
local STUDS = Units.MphToStudsPerSecond(1)
local CRUISE = 96 -- mph the car holds by itself while learning
local GREEN, RED = Color3.fromRGB(70, 255, 150), Color3.fromRGB(255, 60, 50)
-- Screens that stay on while driving; everything else waits until the opening is over.
local KEEP = { Opening = true, AbdurHud = true, DriveControls = true, TouchGui = true, RigMirror = true, ContextActionGui = true }

local running = false

local function touch(): boolean
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

local function nitroKey(): string
	local name = player:GetAttribute("KeybindNitro")
	name = if Keybinds.IsValidKeyName(name) then name :: string else Keybinds.Defaults.Nitro
	return name
end

local function play()
	if running then
		return
	end
	running = true
	local skipped, alive = false, true
	local cleanup: { () -> () } = {}
	local screen = Screen.new(function()
		skipped = true
	end)
	screen.skip.Visible = false

	local world: any = nil
	local camera = workspace.CurrentCamera
	local function finish()
		if not alive then
			return
		end
		alive = false
		screen.black.BackgroundTransparency = 0
		DriveHook.frozen, DriveHook.drive, DriveHook.place, DriveHook.minSpeed, DriveHook.onHit = false, nil, nil, nil, nil
		for i = #cleanup, 1, -1 do
			pcall(cleanup[i])
		end
		remote:FireServer("Done")
		-- Hold black until the menu is back.
		local t = os.clock()
		while os.clock() - t < 8 and not (player:GetAttribute("InMenu") and player:GetAttribute("Prologue") == nil) do
			task.wait(0.1)
		end
		task.wait(0.8)
		if world then
			world:Destroy()
		end
		screen:Black(false, 0.8)
		task.wait(0.9)
		screen:Destroy()
		running = false
	end

	local ok, problem = pcall(function()
		remote:FireServer("Start")
		-- The loaner: ours, with us in the driver's seat.
		local car: Model, body: BasePart
		local began = os.clock()
		while true do
			local mine = Contract.GetPlayerCar(player)
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			local seat = humanoid and humanoid.SeatPart
			if
				mine and mine:GetAttribute("Loaner") and mine.PrimaryPart and seat and seat:IsDescendantOf(mine)
				and character and not character:GetAttribute("Fitting")
			then
				car, body = mine, mine.PrimaryPart
				break
			end
			if os.clock() - began > 20 then
				error("the loaner never came")
			end
			task.wait(0.1)
		end
		local origin = player:GetAttribute("PrologueAt") :: CFrame
		world = World.new(origin)
		DriveHook.frozen = true
		world:Warm({ Sedan = 7, SUV = 4, Hatchback = 3, BoxTruck = 3, CityBus = 1, Police = 4 })
		local height = body.Size.Y / 2 + 0.05

		-------------------------------------------------------------------- the look, held every frame
		local view = player:GetAttribute("PreferredCameraMode")
		player:SetAttribute("DeathCameraActive", true) -- side menus, map and pop-ups stand down
		local grade = Instance.new("ColorCorrectionEffect")
		grade.Name, grade.Saturation, grade.Contrast, grade.Parent = "OpeningGrade", 0.08, 0.1, Lighting
		local hidden: { [LayerCollector]: boolean } = {}
		local shot: ((number) -> (CFrame, number))? = nil
		local driving = false -- the player has the wheel: the speedometer may show
		table.insert(cleanup, function()
			grade:Destroy()
			player:SetAttribute("DeathCameraActive", nil)
			player:SetAttribute("PreferredCameraMode", view)
			for screenGui in hidden do
				if screenGui.Parent then
					screenGui.Enabled = true
				end
			end
			RunService:UnbindFromRenderStep("OpeningCamera")
		end)
		local group = SoundService:FindFirstChild("HighwayAudio")
		local groupVolume = if group and group:IsA("SoundGroup") then group.Volume else 1
		local loud = 1
		table.insert(cleanup, function()
			if group and group:IsA("SoundGroup") then
				group.Volume = groupVolume
			end
		end)
		local function sound(id: string, volume: number, speed: number)
			local s = Instance.new("Sound")
			s.SoundId, s.Volume, s.PlaybackSpeed, s.Parent = id, volume, speed, SoundService
			s:Play()
			task.delay(8, s.Destroy, s)
		end
		local function whoosh(speed: number)
			sound(CarConfig.Sounds.Whoosh, 1.1, speed)
		end

		local where = { s = 0, x = -7 }
		RunService:BindToRenderStep("OpeningCamera", Enum.RenderPriority.Last.Value + 5, function(dt)
			-- Deep blue night, whatever the server's clock says.
			Lighting.ClockTime, Lighting.Brightness, Lighting.ExposureCompensation = 22.5, 1.5, 0.45
			Lighting:SetAttribute("IsNight", true)
			for _, g in player.PlayerGui:GetChildren() do
				if g:IsA("LayerCollector") then
					local show = KEEP[g.Name] == true and (g.Name ~= "AbdurHud" or driving)
					if not show and g.Enabled then
						hidden[g], g.Enabled = true, false
					elseif show and hidden[g] then
						hidden[g], g.Enabled = nil, true
					end
				end
			end
			if group and group:IsA("SoundGroup") then
				group.Volume += (groupVolume * loud - group.Volume) * math.min(dt * 10, 1)
			end
			where.s, where.x = world:Where(body.Position)
			world:Step(dt, where.s)
			if shot then
				local cf, fov = shot(dt)
				camera.CameraType, camera.CFrame, camera.FieldOfView = Enum.CameraType.Scriptable, cf, fov
			end
		end)

		local function wait(seconds: number)
			local t = 0
			while t < seconds and alive and not skipped do
				t += task.wait()
			end
		end
		local function handheld(cf: CFrame, amount: number): CFrame
			local t = os.clock()
			return cf
				* CFrame.new(math.noise(t * 1.7, 1) * amount, math.noise(t * 1.9, 5) * amount, 0)
				* CFrame.Angles(math.noise(t * 1.3, 9) * amount * 0.03, math.noise(t * 1.1, 13) * amount * 0.03, math.noise(t * 0.9, 17) * amount * 0.02)
		end

		-------------------------------------------------------------------- police behind the player
		local cops: { any } = {}
		local copGap = 34
		local function addCop(gap: number)
			local side = if #cops % 2 == 0 then 1 else -1
			local cop = world:Add("Police", where.s - gap, where.x + side * 9, 110)
			if cop then
				table.insert(cops, cop)
			end
		end
		local function police(speed: number)
			for i, cop in cops do
				local row = (i - 1) // 2
				local side = if i % 2 == 1 then 1 else -1
				local gap = where.s - cop.s
				local want = copGap + row * 26 + (if side > 0 then 0 else 9)
				cop.wantV = math.clamp(speed + (gap - want) * 1.6, 0, 160 * STUDS)
				cop.wantX = math.clamp(where.x + side * (7 + 2 * math.sin(world.time * 0.7 + i)), -26, 26)
				if gap < 21 then -- never through our bumper
					cop.s, cop.v = where.s - 21, math.min(cop.v, speed)
				end
			end
		end

		-------------------------------------------------------------------- the film
		screen:Bars(true, 0)
		screen.skip.Visible = true
		local film = { s = 0, x = -7, v = 118 * STUDS, wantX = -7, rpm = 0.62, gear = 4, yaw = 0 }
		DriveHook.frozen = false
		DriveHook.drive = function(dt)
			local d = dt * world.scale
			film.rpm += d * 0.26
			if film.rpm > 0.97 then
				film.rpm, film.gear = 0.68, math.min(film.gear + 1, 6)
			end
			local before = film.x
			film.x += (film.wantX - film.x) * math.min(d * 2.6, 1)
			film.s += film.v * d
			film.yaw += ((before - film.x) / math.max(film.v * d, 0.01) - film.yaw) * math.min(dt * 8, 1)
			return {
				cf = world:At(film.s, film.x, height) * CFrame.Angles(0, math.clamp(film.yaw, -0.2, 0.2), 0),
				velocity = (origin.LookVector * film.v) * math.max(world.scale, 0.05),
				rpm = film.rpm, gear = film.gear, throttle = 1,
			}
		end
		local pipes = RigExhaust.new(car, Rigs.Get(car) or {} :: any)
		local function flames(strength: number)
			if pipes then
				RigExhaust.Fire(pipes, strength)
				CarSounds.FlameShot(body)
			end
		end
		if pipes then
			table.insert(cleanup, function()
				RigExhaust.Destroy(pipes)
			end)
		end
		local function carAt(x: number, y: number, ahead: number): Vector3
			return world:At(film.s + ahead, film.x + x, y).Position
		end
		local chase = RunService.Heartbeat:Connect(function()
			if DriveHook.drive then
				where.s, where.x = film.s, film.x
				police(film.v)
			elseif not DriveHook.frozen then
				police(body.AssemblyLinearVelocity.Magnitude)
			end
		end)
		table.insert(cleanup, function()
			chase:Disconnect()
		end)

		-- 1. An empty road. Something is coming.
		film.s = 0
		for _, gap in { 60, 78, 104 } do
			addCop(gap)
		end
		copGap = 46
		local post = 560
		local from = 0
		shot = function(dt)
			from += dt
			local eye = world:At(post, 30.5, 2).Position
			return handheld(CFrame.lookAt(eye, world:At(math.max(film.s, post - 420), 0, 5 + from * 0.4).Position), 0.35), 34 - from * 1.6
		end
		loud = 0.75
		screen:Black(false, 1.3)
		task.delay(0.7, function()
			if alive and not skipped then
				screen:Radio("All units: yellow Zed, northbound, well over a hundred.", 2.6)
			end
		end)
		while film.s < post - 46 and alive and not skipped do
			task.wait()
		end

		-- 2. It goes by. Time all but stops.
		if not skipped then
			loud = 0.45
			whoosh(0.5)
			local t = 0
			shot = function(dt)
				t += dt
				local eye = world:At(post - 6 + t * 5, 19 - t * 3, 1.5).Position
				return handheld(CFrame.lookAt(eye, carAt(0, 2.2, 1)), 0.12), 52
			end
			world.scale = 0.16
			wait(0.55)
			flames(1)
			wait(1.15)
			world.scale, loud = 1, 1
			whoosh(1.1)
			wait(0.28)
		end

		-- 3. Low, right on the bumper; police close in on both sides.
		if not skipped then
			copGap = 25
			film.rpm = 0.86
			local t = 0
			shot = function(dt)
				t += dt
				return handheld(CFrame.lookAt(carAt(-2.4, 1.5, -17 + t * 2), carAt(1, 2.4, 30)), 0.5), 74
			end
			wait(0.62)
			flames(0.9)
			wait(0.75)
		end

		-- 4. Head on: the Zed cuts between two cars with the whole chase behind it.
		if not skipped then
			world:Add("SUV", film.s + 190, -7, 60)
			world:Add("Sedan", film.s + 262, 7, 58)
			film.wantX = 7
			task.delay(0.85, function()
				film.wantX = -7
			end)
			local t = 0
			shot = function(dt)
				t += dt
				return handheld(CFrame.lookAt(world:At(film.s + 34 - t * 4, film.x * 0.4 + 9, 2.4).Position, carAt(-1, 2.4, -8)), 0.45), 48
			end
			wait(1.95)
		end

		-- 5. The wheel.
		if not skipped then
			shot = function()
				return handheld(CFrame.lookAt(carAt(-7.4, 1.15, -2.5), carAt(-2.6, 1.5, 7)), 0.55), 58
			end
			wait(0.75)
		end

		-- 6. Behind the wheel, mirrors full of blue light. Title.
		player:SetAttribute("PreferredCameraMode", "FirstPerson")
		shot = nil
		screen:Flash(0.5)
		if not skipped then
			whoosh(0.6)
			wait(0.5)
			screen:Title("UNTITLED HIGHWAY", "DON'T GET CAUGHT", 1.9)
			sound(CarConfig.Sounds.Whoosh, 1.4, 0.32)
			wait(2.5)
		end

		-------------------------------------------------------------------- the player has the wheel
		screen:Bars(false, 0.5)
		if skipped then
			skipped = false
			world:Clear(true)
			world.scale = 1
		end
		while #cops < 3 do
			addCop(70)
		end
		copGap, loud = 40, 1
		film.wantX = -7
		local speedNow = film.v
		DriveHook.place = { cf = world:At(film.s, film.x, height), speed = speedNow }
		DriveHook.drive = nil
		DriveHook.minSpeed = CRUISE * STUDS
		driving = true
		player:SetAttribute("PreferredCameraMode", "Chase")

		local ribbon = Instance.new("Part")
		ribbon.Anchored, ribbon.CanCollide, ribbon.CanTouch, ribbon.CanQuery, ribbon.CastShadow = true, false, false, false, false
		ribbon.Material, ribbon.Color, ribbon.Transparency, ribbon.Parent = Enum.Material.Neon, GREEN, 1, world.folder
		local marks: { Highlight } = {}
		local function unmark()
			for _, h in marks do
				h:Destroy()
			end
			table.clear(marks)
			ribbon.Transparency = 1
		end
		local function mark(target: any, color: Color3)
			local h = Instance.new("Highlight")
			h.Adornee, h.FillColor, h.OutlineColor = target.model, color, color
			h.FillTransparency, h.OutlineTransparency, h.DepthMode = 0.8, 0, Enum.HighlightDepthMode.Occluded
			h.Parent = screen.gui
			table.insert(marks, h)
		end
		local function speed(): number
			return body.AssemblyLinearVelocity.Magnitude
		end

		-- Which way did they answer the freeze? Any of the wanted keys, a pad button, or a tap.
		local function pressed(names: { string }): boolean
			for _, name in names do
				local code = (Enum.KeyCode :: any)[name]
				if UserInputService:IsKeyDown(code) then
					return true
				end
			end
			for _, input in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
				if input.UserInputState == Enum.UserInputState.Begin and input.KeyCode.Name:find("Button") then
					return true
				end
				if input.KeyCode == Enum.KeyCode.Thumbstick1 and math.abs(input.Position.X) > 0.5 then
					return true
				end
			end
			return touch() and #UserInputService:GetTouches() > 0
		end

		-- Stop the world, lift the camera over the gap, name the move, run on when they press it.
		local function freeze(gapS: number, gapX: number, big: string, sub: string, key: string, keys: { string })
			DriveHook.frozen = true
			world.scale, loud = 0, 0.16
			whoosh(0.42)
			driving = false
			Screen.Tween(grade, 0.3, { Saturation = -0.6, Contrast = 0.2 })
			local start, startFov = camera.CFrame, camera.FieldOfView
			local s, x = where.s, where.x
			local eye = world:At(s - 20, x * 0.7 - 3, 15).Position
			local goal = CFrame.lookAt(eye, world:At(gapS - 10, (gapX + x) / 2, 1).Position)
			local t = 0
			shot = function(dt)
				t += dt
				local k = 1 - (1 - math.clamp(t / 0.55, 0, 1)) ^ 4
				return handheld(start:Lerp(goal, k) * CFrame.new(math.sin(t * 0.5) * 0.7 * k, 0, 0), 0.1), startFov + (58 - startFov) * k
			end
			if gapX ~= x or gapS > s + 30 then
				local a, b = world:At(s + 12, x, 0.12).Position, world:At(gapS + 14, gapX, 0.12).Position
				ribbon.Size = Vector3.new(4.2, 0.1, (b - a).Magnitude)
				ribbon.CFrame = CFrame.lookAt((a + b) / 2, b)
			end
			screen:Bars(true, 0.3)
			screen:Lesson(big, sub, key)
			task.wait(0.35)
			local shown = 0
			while alive and not skipped and not (shown > 0.25 and pressed(keys)) do
				shown += task.wait()
				ribbon.Transparency = 0.42 + 0.2 * math.sin(shown * 5)
				screen.keyScale.Scale = 1 + 0.05 * math.sin(shown * 6)
			end
			-- Back behind the car and go.
			screen:Lesson(nil)
			screen:Bars(false, 0.25)
			Screen.Tween(grade, 0.25, { Saturation = 0.08, Contrast = 0.1 })
			whoosh(1.2)
			local back, lead = camera.CFrame, 0
			local rest = world:At(s, x)
			local home = world:At(s - 21, x, 7.5)
			local target = CFrame.lookAt(home.Position, world:At(s + 30, x, 3).Position)
			shot = function(dt)
				lead += dt
				local k = math.clamp(lead / 0.28, 0, 1)
				k = k * k * (3 - 2 * k)
				-- Follow the car if it is already moving again.
				local moved = world:At(where.s, where.x).Position - rest.Position
				return back:Lerp(target, k) + moved * k, 58 + (72 - 58) * k
			end
			task.wait(0.2)
			world.scale, loud, driving = 1, 1, true
			DriveHook.frozen = false
			task.wait(0.12)
			shot = nil
			unmark()
		end

		local hit = false
		DriveHook.onHit = function()
			hit = true
			return "ignore"
		end

		-- Runs one lesson until it is done right. `set` places the cars and returns what to watch.
		local function lesson(set: (number, number) -> any)
			local tries = 0
			while alive and not skipped do
				tries += 1
				hit = false
				world:Clear(true)
				local plan = set(where.s, where.x)
				-- Close in until it is time to look.
				local stop = os.clock() + 14
				while alive and not skipped and not hit and os.clock() < stop do
					local closing = math.max(speed() - (plan.v or 0), 20)
					if (plan.at and plan.at() or 0) - where.s < 62 + closing * 0.32 then
						break
					end
					task.wait()
				end
				if hit or skipped or not alive then
					if skipped or not alive then
						return
					end
				else
					plan.show()
					local limit = os.clock() + (plan.limit or 7)
					local result: boolean? = nil
					while alive and not skipped and result == nil do
						if hit or os.clock() > limit then
							result = false
						else
							result = plan.check()
						end
						task.wait()
					end
					if result then
						screen:Call(plan.good, GREEN)
						wait(1.1)
						return
					end
				end
				if skipped or not alive then
					return
				end
				-- Rewind: a blink of white, a clean lane, the same moment again.
				screen:Flash(1)
				whoosh(0.7)
				screen:Radio(if tries == 1 then "Rewind. Take it again." else "Rewind. Look for the green.", 2)
				local lane = if plan.lane then plan.lane else -7
				DriveHook.place = { cf = world:At(where.s, lane, height), speed = CRUISE * STUDS }
				for i, cop in cops do
					cop.s = where.s - 60 - i * 14
				end
				task.wait(0.2)
			end
		end

		local function nearestLane(x: number): number
			local best = -7
			for _, lane in World.LANES do
				if math.abs(lane - x) < math.abs(best - x) then
					best = lane
				end
			end
			return best
		end
		local function steerName(dir: number): (string, { string })
			if touch() then
				return if dir < 0 then "STEER LEFT" else "STEER RIGHT", {}
			end
			return if dir < 0 then "A" else "D", if dir < 0 then { "A", "Left" } else { "D", "Right" }
		end

		-- Lesson 0: the gas.
		task.wait(0.35)
		freeze(where.s + 90, where.x, "FLOOR IT", "They're right behind you.", if touch() then "GAS" else "W", { "W", "Up" })
		screen:Radio("Hold the gas. Everything else is timing.", 3)
		wait(2.4)

		-- Lesson 1: around a slow car.
		lesson(function(s, x)
			local lane = nearestLane(x)
			local dir = if lane > -14 then -1 else 1
			local block = world:Add("SUV", s + 430, lane, 44)
			world:Add("Sedan", s + 600, lane + dir * 28, 50)
			return {
				v = block.v, lane = lane, good = "CLEAN",
				at = function() return block.s end,
				show = function()
					mark(block, RED)
					local key, keys = steerName(dir)
					freeze(block.s, lane + dir * 14, "GO AROUND", "Small steering at this speed. Aim for the green.", key, keys)
				end,
				check = function() return if where.s > block.s + 14 then true else nil end,
			}
		end)

		-- Lesson 2: between two.
		lesson(function(s, x)
			local lane = if x < 0 then -7 else 7
			local gap = if math.abs(x - lane) < 4 then -lane else lane
			local a, b = world:Add("Sedan", s + 470, gap - 11.5, 46), world:Add("SUV", s + 466, gap + 11.5, 46)
			local dir = if gap < x then -1 else 1
			return {
				v = a.v, lane = lane, good = "THREADED",
				at = function() return a.s end,
				show = function()
					mark(a, RED)
					mark(b, RED)
					local key, keys = steerName(dir)
					freeze(a.s, gap, "THREAD IT", "Two cars, one gap. Look at the gap, not the cars.", key, keys)
				end,
				check = function()
					if where.s < a.s + 13 then
						return nil
					end
					return math.abs(where.x - gap) < 8
				end,
			}
		end)

		-- Lesson 3: close on purpose.
		lesson(function(s, x)
			local lane = nearestLane(x)
			local dir = if lane > 0 then -1 else 1
			local truck = world:Add("BoxTruck", s + 470, lane + dir * 14, 48)
			local clear = World.HALF_WIDTH.BoxTruck + 3
			local best = math.huge
			return {
				v = truck.v, lane = lane, good = "CLOSE CALL",
				at = function() return truck.s end,
				show = function()
					mark(truck, GREEN)
					local key, keys = steerName(dir)
					freeze(truck.s, truck.x - dir * (clear + 2.4), "CUT IT CLOSE", "The closer you pass, the more it pays. Don't touch.", key, keys)
				end,
				check = function()
					if math.abs(where.s - truck.s) < 14 then
						best = math.min(best, math.abs(where.x - truck.x) - clear)
					end
					if where.s < truck.s + 18 then
						return nil
					end
					return best < 5
				end,
			}
		end)

		-- Lesson 4: nitro, with the police all over us.
		if alive and not skipped then
			copGap = 23
			screen:Radio("Units, box them in. Now.", 2.5)
			wait(2)
			world:Clear(true)
			local name = nitroKey()
			freeze(where.s + 120, where.x, "NITRO", "They're on your bumper. Leave them.", if touch() then "NITRO" else name:upper(), { name })
			local t, burned = 0, 0
			while alive and not skipped and t < 6 and burned < 0.7 do
				local dt = task.wait()
				t += dt
				if car:GetAttribute("NitroActive") == true then
					burned += dt
				end
			end
			copGap = 75
			screen:Call("GONE", GREEN)
			wait(1.3)
		end

		-- Lesson 5: sometimes you wait.
		lesson(function(s, x)
			local lane = nearestLane(x)
			local row = {}
			for i, at in World.LANES do
				local kind = if i % 2 == 0 then "SUV" else "Sedan"
				row[i] = world:Add(kind, s + 520 + (i % 2) * 3, at, 58)
			end
			local open = if lane > 0 then 2 else 3
			local gap = World.LANES[open]
			local wall = row[1]
			return {
				v = wall.v, lane = lane, limit = 11, good = "PATIENCE",
				at = function() return wall.s end,
				show = function()
					for i, c in row do
						mark(c, if i == open then GREEN else RED)
					end
					freeze(wall.s, gap, "WAIT FOR IT", "No gap yet. Brake, let one open, then go.", if touch() then "BRAKE" else "S", { "S", "Down", "Space" })
					row[open].wantV = 96 * STUDS
					copGap = 40
				end,
				check = function()
					if where.s < wall.s + 14 then
						return nil
					end
					return true
				end,
			}
		end)
		if skipped then
			skipped = false
		end

		-------------------------------------------------------------------- the run
		world:Clear(true)
		screen.skip.Visible = false
		DriveHook.minSpeed = nil
		screen:Title("NOW SURVIVE", "NO MORE FREEZE FRAMES", 1.7)
		sound(CarConfig.Sounds.Whoosh, 1.4, 0.32)
		local over: string? = nil
		local health = 1
		local graceUntil = os.clock() + 1.5
		DriveHook.onHit = function(mph: number): string?
			if over then
				return nil
			end
			if os.clock() < graceUntil then
				return "ignore"
			end
			if mph >= 52 then
				over = "WRECKED"
				return "wreck"
			end
			health -= 0.12 + mph / 160
			graceUntil = os.clock() + 0.8
			if health <= 0 then
				over = "WRECKED"
				return "wreck"
			end
			screen:Call("CAREFUL", RED)
			return nil
		end
		local runStart, startS, nextRow = os.clock(), where.s, where.s + 620
		local points, chain, chainUntil, boxed = 0, 0, 0, 0
		local openLane = 2
		local rng = Random.new()
		copGap = 44
		while alive and not over do
			local dt = task.wait()
			local t = os.clock() - runStart
			-- Harder by the second, never unfair: every row leaves a lane open that can be reached.
			local heat = math.clamp(t / 75, 0, 1)
			while nextRow < where.s + 1150 do
				openLane = math.clamp(openLane + rng:NextInteger(-1, 1), 1, 4)
				local count = if rng:NextNumber() < 0.25 + 0.5 * heat then 3 elseif rng:NextNumber() < 0.7 then 2 else 1
				local lanes = { 1, 2, 3, 4 }
				for i = #lanes, 1, -1 do
					local j = rng:NextInteger(1, i)
					lanes[i], lanes[j] = lanes[j], lanes[i]
				end
				local base = rng:NextNumber(50, 60)
				for _, lane in lanes do
					if lane ~= openLane and count > 0 then
						count -= 1
						local pick = rng:NextNumber()
						local kind = if pick < 0.42 then "Sedan" elseif pick < 0.66 then "SUV" elseif pick < 0.84 then "Hatchback" else "BoxTruck"
						local c = world:Add(kind, nextRow + rng:NextNumber(-16, 16), World.LANES[lane], base + rng:NextNumber(-3, 3))
						if c then
							c.wantX += rng:NextNumber(-1.3, 1.3)
						end
					end
				end
				nextRow += rng:NextNumber(150, 190) - 45 * heat
			end
			if #cops < 3 + math.floor(heat * 1.99) and #world.pool > 0 then
				addCop(130)
				screen:Radio("More units joining.", 2.2)
			end
			copGap = 44 - 14 * heat
			-- Close passes.
			for _, c in world.cars do
				if not c.police and not c.passed and where.s > c.s then
					c.passed = true
					local gap = math.abs(where.x - c.x) - World.HALF_WIDTH[c.kind] - 3
					if gap < 6 and speed() > 60 * STUDS then
						chain = if os.clock() < chainUntil then chain + 1 else 1
						chainUntil = os.clock() + 4
						points += math.floor(100 * chain * (1.6 - gap / 6))
						screen:Call((if gap < 2 then "PAINT SCRATCHER" elseif gap < 4 then "CLOSE CALL" else "CLOSE") .. (if chain > 1 then `  x{chain}` else ""), if gap < 2 then Screen.ACCENT else nil)
					end
				end
			end
			screen:Clock(string.format("%d:%02d", t // 60, math.floor(t % 60)))
			-- Too slow with police on you: boxed in.
			local near = false
			for _, cop in cops do
				near = near or where.s - cop.s < 55
			end
			if speed() < 26 * STUDS and near and t > 3 then
				boxed += dt
				if boxed > 0.6 then
					screen:Call("BOXED IN", RED)
				end
				if boxed > 2.6 then
					over = "BUSTED"
				end
			else
				boxed = math.max(boxed - dt * 2, 0)
			end
		end

		-------------------------------------------------------------------- the end of the road
		if not alive then
			return
		end
		local lasted, distance = os.clock() - runStart, where.s - startS
		driving, DriveHook.minSpeed = false, nil
		screen:Clock(nil)
		screen:Bars(true, 0.5)
		screen:Flash(if over == "WRECKED" then 0.8 else 0.2)
		Screen.Tween(grade, 0.8, { Saturation = -0.7, Contrast = 0.16 })
		if over == "WRECKED" then
			world.scale, loud = 0.3, 0.5
		end
		copGap = 16
		for _, c in world.cars do
			if not c.police then
				c.wantV = 0
			end
		end
		local turn = 0
		local look = body.Position
		shot = function(dt)
			turn += dt
			look = look:Lerp(body.Position, math.min(dt * 6, 1))
			local a = -0.7 + turn * 0.16
			local eye = look + origin:VectorToWorldSpace(Vector3.new(math.sin(a) * 26, 7 + turn * 0.7, math.cos(a) * 26))
			return handheld(CFrame.lookAt(eye, look + Vector3.new(0, 1.5, 0)), 0.3), 50
		end
		task.wait(1)
		world.scale, loud = 1, 0.7
		-- Police pull up around the car.
		for i, cop in cops do
			cop.s = math.min(cop.s, where.s - 40 - i * 12)
		end
		task.wait(1.2)
		screen:Title(over :: string, string.format("%d:%02d  ·  %.1f MILES  ·  %s POINTS", lasted // 60, math.floor(lasted % 60), distance * 0.28 / 1609, tostring(points)), 2.7)
		task.wait(3.1)
		loud = 0.3
		screen:Black(true, 0.9)
		task.wait(1.1)
		screen.black.ZIndex = 7
		screen:Title("THEY TOOK THE CAR", "BUILD IT ALL BACK", 2.4)
		task.wait(2.9)
		screen.black.ZIndex = 20
	end)
	if not ok then
		warn(`[Prologue] {problem}`)
	end
	finish()
	-- First thing after the opening: a car of their own.
	if ok and player:GetAttribute("PrologueOver") then
		task.wait(1.2)
		if player:GetAttribute("InMenu") then
			player:SetAttribute("OpenPanel", "Garage")
			task.delay(0.1, function()
				player:SetAttribute("OpenPanel", nil)
			end)
		end
	end
end

local function consider()
	if running or not player:GetAttribute("InMenu") or not player:GetAttribute("Loaded") then
		return
	end
	if player:GetAttribute("PrologueOffer") or player:GetAttribute("PlayPrologue") then
		player:SetAttribute("PlayPrologue", nil)
		task.spawn(play)
	end
end
for _, name in { "PrologueOffer", "PlayPrologue", "Loaded", "InMenu" } do
	player:GetAttributeChangedSignal(name):Connect(consider)
end
consider()
