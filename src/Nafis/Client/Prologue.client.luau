--!strict
-- The prologue for new players, start to finish: film -> the player has the wheel -> lessons ->
-- the hunt -> captured -> black -> THE TITLE -> an empty garage and a first car. This script is only
-- the conductor: it borrows the car and the road, runs the parts in Opening/, and puts back
-- everything it touched whatever happens (skip, error, reset, leaving).
--   Server/Prologue lends the car and a private road; what happens on it exists on this client only.
--   Starts by itself for brand new players (attribute PrologueOffer). Watch it again: set
--   LocalPlayer "PlayPrologue" = true in the menu.
--   Options, LocalPlayer attributes: ReduceMotion, ReduceFlashing, SubtitlesOff.
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local CarConfig = require(ReplicatedStorage.Nafis:WaitForChild("CarConfig")) :: any
local Rigs = require(ReplicatedStorage.Nafis:WaitForChild("Rigs"))
local DriverEyes = require(ReplicatedStorage.Nafis:WaitForChild("DriverEyes"))
local hook = require(script.Parent:WaitForChild("DriveHook")) :: any
local CarSounds = require(script.Parent:WaitForChild("CarSounds"))
local RigDriver = require(script.Parent:WaitForChild("Rig"):WaitForChild("RigDriver")) :: any
local RigExhaust = require(script.Parent:WaitForChild("Rig"):WaitForChild("RigExhaust")) :: any
local Cinema, Opening = script.Parent:WaitForChild("Cinema"), script.Parent:WaitForChild("Opening")
local Lens = require(Cinema:WaitForChild("Lens")) :: any
local Score = require(Cinema:WaitForChild("Score")) :: any
local Voice = require(Cinema:WaitForChild("Voice")) :: any
local World = require(Opening:WaitForChild("World")) :: any
local Screen = require(Opening:WaitForChild("Screen")) :: any
local SideTab = require(Opening:WaitForChild("SideTab")) :: any
local Skyline = require(Opening:WaitForChild("Skyline")) :: any
local DriverMind = require(Opening:WaitForChild("DriverMind")) :: any
local Film = require(Opening:WaitForChild("Film")) :: any
local Lessons = require(Opening:WaitForChild("Lessons")) :: any
local Pursuit = require(Opening:WaitForChild("Pursuit")) :: any
local Alone = require(Opening:WaitForChild("Alone")) :: any
local Cops = require(Opening:WaitForChild("Cops")) :: any
local Ending = require(Opening:WaitForChild("Ending")) :: any
local Ram = require(Opening:WaitForChild("Ram")) :: any
local Seat = require(Opening:WaitForChild("Seat")) :: any
local OwnLook = require(Opening:WaitForChild("OwnLook")) :: any
local FirstCar = require(Opening:WaitForChild("FirstCar")) :: any

local player = Players.LocalPlayer
local remote = ReplicatedStorage.Nafis:WaitForChild("Remotes"):WaitForChild("Nafis_Prologue") :: RemoteEvent
local STUDS = Contract.Units.MphToStudsPerSecond(1)
-- Screens that may show while driving; everything else waits until the prologue is over.
-- What the tutorial's Zed wears. Nafis chose the hero colour on 2026-12-23: metallic golden yellow,
-- black roof (the rig's own), satin black wheels, red calipers. The others stay for DevPaint.
local HERO = "yellow"
local DARK_RIMS, RED_CALIPERS = Color3.fromRGB(38, 39, 43), Color3.fromRGB(255, 40, 30)
local PAINTS: { [string]: { gain: number?, body: Color3, rims: Color3?, calipers: Color3? } } = {
	yellow = { gain = 1.25, body = Color3.fromRGB(206, 160, 48), rims = DARK_RIMS, calipers = RED_CALIPERS },
	blue = { gain = 2.4, body = Color3.fromRGB(58, 78, 122), rims = DARK_RIMS, calipers = RED_CALIPERS },
	red = { gain = 2, body = Color3.fromRGB(128, 30, 34), rims = DARK_RIMS, calipers = RED_CALIPERS },
	grey = { gain = 1.9, body = Color3.fromRGB(108, 112, 117), rims = DARK_RIMS, calipers = RED_CALIPERS },
	silver = { gain = 1.3, body = Color3.fromRGB(136, 140, 148), rims = DARK_RIMS, calipers = RED_CALIPERS },
}
local HERO_VOICE: { [string]: any } = {
	-- (the v5 recordings are already balanced: only a touch on top)
	SndLoud = 0.2, SndRaw = 0.2, SndPops = 0, SndRange = 900, SndBass = 2, SndMid = 1, SndTreble = 1, SndClimb = 0, TuneTurbo = 3,
	-- Anti-lag cracks with a flame, now and then: never on every lift or shift.
	PopPattern = "Clean", PopEvery = 8, FlameColor = "Classic", FlameLength = 0.45, FlameSize = 0.4, FlameTrigger = "Bangs",
}
local KEEP = { DriverChoice = true, Opening = true, DriveControls = true, RigMirror = true }
local THUMBS = { TouchGui = true, ContextActionGui = true } -- a phone's stick and buttons: only while somebody drives

-- The loaner comes tagged "LoanerCar" and without a VehicleId: the server's scoring, police and
-- records must not take it for a player's car. For its own driver's client it is one.
-- For everyone else it isn't there: somebody else's prologue runs on this same road, in a world of
-- its own.
local function loanerCar(car: Instance)
	local owner = car:GetAttribute(Contract.Attributes.OwnerUserId)
	if owner == player.UserId then
		if not car:GetAttribute("OwnLoan") then
			car:SetAttribute("SndTrial", true) -- the new recordings (EngineBanks.Trial): before the tag, so its sound is built with them
		end
		car:SetAttribute("VehicleId", car:GetAttribute("LoanerId"))
		CollectionService:AddTag(car, Contract.Tags.PlayerCar)
		return
	end
	Alone.Ghost(car)
	local driver = Players:GetPlayerByUserId(owner or 0)
	local character = driver and driver.Character
	if character then
		Alone.Ghost(character) -- goes with that character: they respawn when it is over
	end
end
for _, car in CollectionService:GetTagged("LoanerCar") do
	loanerCar(car)
end
CollectionService:GetInstanceAddedSignal("LoanerCar"):Connect(loanerCar)

local route: any = nil
remote.OnClientEvent:Connect(function(what: string, payload: any)
	if what == "Route" then
		route = payload
	end
end)

Score.Fetch()
Voice.Fetch(player)

local running = false

local function loaner(seconds: number): (Model, BasePart)
	local began = os.clock()
	while os.clock() - began < seconds do
		local car = Contract.GetPlayerCar(player)
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local seat = humanoid and humanoid.SeatPart
		if car and car:GetAttribute("Loaner") and car.PrimaryPart and seat and seat:IsDescendantOf(car) and character and not character:GetAttribute("Fitting") then
			return car, car.PrimaryPart
		end
		task.wait(0.1)
	end
	error("the loaner car never came")
end

local function play()
	if running then
		return
	end
	running = true
	local undo: { () -> () } = {}
	local alive, skipped = true, false
	local skipNow: (() -> ())? = nil
	local screen = Screen.new(function()
		skipped = true
		if skipNow then
			skipNow()
		end
	end)
	screen.skip.Visible = false
	if RunService:IsStudio() then
		player:GetAttributeChangedSignal("DevSkip"):Connect(function() -- tests: the skip button
			if screen.skip.Visible then
				skipped = true
				if skipNow then
					skipNow()
				end
			end
		end)
	end
	local score = Score.new()
	local voice = Voice.new(score.group, player)
	local dispatch = 0 -- and until when the police radio is: a smaller step back
	local thinking = 0 -- until when a thought is being heard: the car and the band step back
	voice.duck = function(seconds: number, words: boolean)
		score:Room(seconds, if words then 0.62 else 0.85)
		if words then
			thinking = os.clock() + seconds - 0.15
		end
	end
	local lens = Lens.new("PrologueLens")
	local calm = Lens.Calm()
	local flashing = not calm and player:GetAttribute("ReduceFlashing") ~= true
	local cardSeen = screen:Studio(calm) -- first of all, and alone: whatever loads or is built stops the picture for moments

	---------------------------------------------------------------- the picture around the picture
	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name, grade.Saturation, grade.Contrast, grade.TintColor, grade.Parent = "PrologueGrade", 0.04, 0.1, Color3.fromRGB(240, 246, 255), Lighting
	local NIGHT: { [Instance]: { [string]: any } } = {
		[Lighting] = {
			ClockTime = 22.6, Brightness = 1.3, ExposureCompensation = 0.55, Ambient = Color3.fromRGB(66, 73, 96), OutdoorAmbient = Color3.fromRGB(82, 92, 122), ColorShift_Top = Color3.fromRGB(110, 125, 170), EnvironmentSpecularScale = 1,
		},
	}
	for _, e in Lighting:GetChildren() do
		if e:IsA("Atmosphere") then
			NIGHT[e] = { Color = Color3.fromRGB(58, 72, 108), Decay = Color3.fromRGB(24, 28, 48), Density = 0.22, Haze = 0.8, Glare = 0 }
		elseif e:IsA("BloomEffect") then
			NIGHT[e] = { Intensity = 0.5, Size = 22, Threshold = 2 }
		elseif e:IsA("ColorCorrectionEffect") and e ~= grade then
			NIGHT[e] = { Enabled = false } -- one grade at a time
		end
	end
	-- The cloud layer is the dearest thing in the picture: phones never draw it here, the chase drops it.
	local small = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	-- Soft lighting works a moving lamp out only every half second or so: at 120 mph the car drives
	-- into its own old headlight and the whole picture pulses. Realistic does not (and makes the paint
	-- metal), but a running game may not switch the style, only Studio can. Under Soft the loaner's
	-- headlights are therefore held down (below, `heads`).
	local pace = 1 / 60 -- seconds a frame takes on this device, measured on the way in
	local pacing = RunService.RenderStepped:Connect(function(dt)
		pace += (math.min(dt, 0.2) - pace) * 0.03
	end)
	task.delay(8, pacing.Disconnect, pacing)
	local realistic = Lighting.LightingStyle == Enum.LightingStyle.Realistic
	local sky = workspace.Terrain:FindFirstChildOfClass("Clouds")
	-- Always a dry night: a shower follows the camera, and would fall inside the car in every close-up.
	-- (On this client only; whatever the server says about the weather meanwhile is given back after.)
	local shower = Lighting:GetAttribute("Rain")
	local function dry()
		local now = Lighting:GetAttribute("Rain")
		if now ~= 0 then
			shower = now
			Lighting:SetAttribute("Rain", 0)
		end
	end
	dry()
	local weather = Lighting:GetAttributeChangedSignal("Rain"):Connect(dry)
	if sky then
		NIGHT[sky] = { Enabled = sky.Enabled and not small }
	end
	local day: { [Instance]: { [string]: any } } = {}
	for thing, look in NIGHT do
		day[thing] = {}
		for key in look do
			day[thing][key] = (thing :: any)[key]
		end
	end
	local wasNight = Lighting:GetAttribute("IsNight")
	local master = SoundService:FindFirstChild("HighwayAudio")
	local loudness = if master and master:IsA("SoundGroup") then master.Volume else 1
	local reverb = SoundService.AmbientReverb
	local duck, hudOn, rushOn = 0, false, false -- (0: the car idles behind the studio card) rushOn: somebody is driving, the nitro streaks may show
	local hidden: { [LayerCollector]: boolean } = {}
	local exposeWant, exposeRate = 0.55, 50
	local tick10, hudWas = 0, nil :: boolean?
	local airWant: { Density: number, Haze: number }, airRate = { Density = 0.22, Haze = 0.8 }, 50
	local view = player:GetAttribute("PreferredCameraMode")
	player:SetAttribute("DeathCameraActive", true) -- side menus, map and pop-ups stand down
	-- On a slow device the map can stream in behind the film; Roblox then puts a "Gameplay Paused" box
	-- over it. The car is on rails here, there is nothing to pause.
	GuiService:SetGameplayPausedNotificationEnabled(false)
	-- A phone held upright turns the picture: a film of a road has no place in a tall, narrow one.
	local gui = player:WaitForChild("PlayerGui") :: PlayerGui
	local held = gui.ScreenOrientation
	gui.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor
	RunService:BindToRenderStep("PrologueStage", Enum.RenderPriority.Last.Value + 4, function(dt)
		local exposure = NIGHT[Lighting].ExposureCompensation
		NIGHT[Lighting].ExposureCompensation = exposure + math.clamp(exposeWant - exposure, -dt * exposeRate, dt * exposeRate)
		for thing, look in NIGHT do
			if thing:IsA("Atmosphere") then
				for key, value in airWant do
					look[key] += (value - look[key]) * math.min(dt * airRate, 1)
				end
			end
			for key, value in look do
				(thing :: any)[key] = value
			end
		end
		Lighting:SetAttribute("IsNight", true)
		tick10 = (tick10 + 1) % 6
		for _, g in if tick10 == 0 or hudOn ~= hudWas then player.PlayerGui:GetChildren() else {} do
			if g:IsA("LayerCollector") then
				local show = KEEP[g.Name] == true or (g.Name == "AbdurHud" and hudOn) or ((g.Name == "AbdurBoostFX" or THUMBS[g.Name]) and rushOn)
				if not show and g.Enabled then
					hidden[g], g.Enabled = true, false
				elseif show and hidden[g] then
					hidden[g], g.Enabled = nil, true
				end
			end
		end
		hudWas = hudOn
		if master and master:IsA("SoundGroup") then
			-- (down in a quarter of a second, back up over a whole one: the ear must not notice)
			local rate = if thinking == 0 or os.clock() > thinking + 1.6 then 9 elseif os.clock() < thinking then 11 else 2.6
			master.Volume += (loudness * duck * (if os.clock() < thinking then 0.32 elseif os.clock() < dispatch then 0.5 else 1) - master.Volume) * math.min(dt * rate, 1)
		end
	end)
	-- The server's own clock keeps arriving (Server/DayNight), and between our render step and the
	-- picture a frame of its daylight used to get through: in the daytime the whole film strobed.
	-- So whatever it writes is put back the moment it lands.
	local guards: { RBXScriptConnection } = {}
	local function same(a: any, b: any): boolean
		if typeof(a) == "number" then
			return math.abs(a - b) < 1e-3
		elseif typeof(a) == "Color3" then
			return math.abs(a.R - b.R) + math.abs(a.G - b.G) + math.abs(a.B - b.B) < 4e-3
		end
		return a == b
	end
	for thing, look in NIGHT do
		for key in look do
			table.insert(guards, thing:GetPropertyChangedSignal(key):Connect(function()
				if not same((thing :: any)[key], look[key]) then
					(thing :: any)[key] = look[key]
				end
			end))
		end
	end
	local function restore()
		for _, guard in guards do
			guard:Disconnect()
		end
		table.clear(guards)
		RunService:UnbindFromRenderStep("PrologueStage")
		for thing, look in day do
			for key, value in look do
				(thing :: any)[key] = value
			end
		end
		Lighting:SetAttribute("IsNight", wasNight)
		SoundService.AmbientReverb = reverb
		if master and master:IsA("SoundGroup") then
			master.Volume = loudness
		end
		weather:Disconnect() -- (here and not with the road: it rained inside the garage)
		Lighting:SetAttribute("Rain", shower)
		grade:Destroy()
		GuiService:SetGameplayPausedNotificationEnabled(true)
		gui.ScreenOrientation = held
		player:SetAttribute("DeathCameraActive", nil)
		player:SetAttribute("PreferredCameraMode", view)
		for g in hidden do
			-- (The crash scene belongs to a death in here and is long over: shown again, its flash stayed on the menu.)
			if g.Parent and g.Name ~= "AbdurAftermath" then
				g.Enabled = true
			end
		end
	end
	local function letGo() -- everything that belongs to the car and the road
		hook.dial = nil
		hook.frozen, hook.drive, hook.place, hook.minSpeed, hook.limit, hook.limitRate, hook.steer, hook.slide, hook.onHit, hook.knock = false, nil, nil, nil, nil, nil, nil, nil, nil, nil
		for i = #undo, 1, -1 do
			pcall(undo[i])
		end
		table.clear(undo)
	end

	local world: any = nil
	local finished = false -- the server has been told
	local escaped = false
 local told = false -- the title has been shown
	local function home(): boolean
		return player:GetAttribute("InMenu") == true and player:GetAttribute("Prologue") == nil and player.PlayerGui:FindFirstChild("MainMenu") ~= nil
			or player:GetAttribute("InMenu") == true and player:GetAttribute("Prologue") == nil and finished
	end
	local function goHome()
		if not finished then
			finished = true
			letGo()
			remote:FireServer("Done")
		end
	end

	local only = RunService:IsStudio() and player:GetAttribute("DevOnly") -- tests: "title" or "garage"
	local own = false
	local ok, problem = pcall(function()
		if only then
			told = only == "garage"
			return
		end
		cardSeen()
		task.delay(0.6, function() -- after a breath of silence the night is heard before it is seen
			if alive then
				score:Loop("wind", 0.16, 1.6)
				score:Loop("city", 0.4, 2.4)
			end
		end)
		task.spawn(score.Preload, score, 12)
		remote:FireServer("Start")
		local asked = os.clock()
		while not route and os.clock() - asked < 12 do
			task.wait(0.05)
		end
		assert(route, "the road never came")
		world = World.new(route)
		table.insert(undo, function()
			world:Destroy()
		end)
		local choice = game:GetService("ReplicatedFirst"):FindFirstChild("DriverChoice", true)
		if choice then -- (somebody from before the question existed: once, after the card and still on the black)
			(require(choice) :: any).Ask()
		end
		local car, body = loaner(25)
		table.insert(undo, Alone.Start(car, world.folder))
		hook.frozen = true
		world:Warm({ Sedan = 8, SUV = 6, Hatchback = 4, BoxTruck = 5, CityBus = 2, Police = 11 })
		score:Preload(6)
		local rig = Rigs.Get(car)
		-- The film's places inside a car are the Zed's. In another car with a rig (the Elantis N) they move
		-- with the driver's eyes, and the close-ups of the Zed's own mirror and button are left to the Zed.
		local zed = rig ~= nil and rig == Rigs.Load("NissonZed")
		local shift = if rig and not zed then rig.Cockpit.Eye - (Rigs.Load("NissonZed") :: any).Cockpit.Eye else Vector3.zero
		local shell = car:FindFirstChild(if rig then rig.Anchor.Part else "Body") :: BasePart
		-- A replay in a car of their own: its paint, its parts and its sound stay as they built them.
		own = car:GetAttribute("OwnLoan") == true
		if own then
			local dressed, fault = pcall(OwnLook.Wear, car)
			if not dressed then
				warn(`[Prologue] look: {fault}`)
			end
		end
		local cast_, set: BasePart? = rig, nil
		if not rig then
			local unseat
			cast_, set, unseat = Seat.Fit(car, body)
			table.insert(undo, unseat)
		end
		local pipes = if rig then RigExhaust.new(car, rig) else nil
		if pipes then
			table.insert(undo, function()
				RigExhaust.Destroy(pipes)
			end)
		end

		-- The loaner's paint, on this client only (HERO; tests: the attribute DevPaint).
		local function dress(name: string)
			local look = PAINTS[name]
			local bodywork = car:FindFirstChild("Body")
			if not rig or not look or not bodywork or not bodywork:IsA("BasePart") then
				return
			end
			bodywork.Color = look.body
			lens.gain = (look.gain or 1) * (if realistic then 1.9 else 1) -- a dark car is lit harder, as on any set; metal needs more to show
			local k = rig.Paint.Tone
			for _, p in car:GetDescendants() do
				local skin = p:IsA("SurfaceAppearance") and p or nil
				local part = skin and skin.Parent
				if skin and part then
					if table.find(rig.Paint.To, part.Name) then
						skin.Color = Color3.new(look.body.R ^ k, look.body.G ^ k, look.body.B ^ k)
					elseif part.Name:find("^Rim_") and look.rims then
						skin.Color = look.rims
					elseif part.Name:find("^Caliper_") and look.calipers then
						skin.Color = look.calipers
					end
				end
			end
		end
		local dev = RunService:IsStudio() and player:GetAttribute("DevPaint")
		if own then
			lens.gain = 1.25 * (if realistic then 1.9 else 1)
		else
			dress(if typeof(dev) == "string" then dev else HERO)
		end
		if RunService:IsStudio() then
			local watch = player:GetAttributeChangedSignal("DevPaint"):Connect(function()
				if not own then dress(tostring(player:GetAttribute("DevPaint"))) end
			end)
			table.insert(undo, function()
				watch:Disconnect()
			end)
		end

		-- Its voice (Nafis, 2026-12-24): a fully built twin-turbo V6. The loaner comes from the server with
		-- a stock exhaust, which nobody could hear over the music. On this client only.
		for name, value in if own then {} else HERO_VOICE do
			car:SetAttribute(name, value)
		end

		-- What the light strips would throw on the trim: black leather needs something to shine in.
		local cabinGlow: { PointLight } = {}
		local strip = car:FindFirstChild("Ambient_Dash", true)
		if strip and strip:IsA("BasePart") then
			for _, g in { { at = CFrame.new(0, 0.5, 1.6), color = Color3.fromRGB(255, 96, 80), power = 1.5 }, { at = CFrame.new(0, 0.9, 3.2), color = Color3.fromRGB(190, 205, 255), power = 2 } } do
				local holder = Instance.new("Attachment")
				local light = Instance.new("PointLight")
				light.Color, light.Brightness, light.Range, light.Shadows, light.Enabled, light.Parent = g.color, g.power * (if realistic then 0.18 else 1), 8, false, false, holder
				holder.CFrame, holder.Parent = g.at, strip
				table.insert(cabinGlow, light)
			end
		end

		-- The lead: the player's own avatar, acting (Rig/RigDriver). Without one the seated avatar stays.
		local driver: any = nil
		local cast, why = pcall(function()
			driver = RigDriver.new(car, cast_, player.Character :: Model)
		end)
		if not cast then
			warn(`[Prologue] driver: {why}`)
		end
		if driver then
			driver.heard = function(name: string, strength: number, nerve: number)
				voice:Heard(name, strength, nerve)
			end
			table.insert(undo, function()
				driver:Destroy()
			end)
		end

		local cops: { any } = {}
		local gapNow, gapWant = 46, 46
		local tank = 1
		local showTank: ((number) -> ())? = nil
		local where = { s = 0, x = 0 }
		local ctx: any
		local borrowed, chosen = false, if typeof(view) == "string" and view ~= "" then view else "Chase"
		player:SetAttribute("PreferredCameraMode", "")
		player:SetAttribute("PreferredCameraMode", "Chase") -- the film is shot from outside unless it says otherwise
		ctx = {
			paintName = if not own and typeof(dev) == "string" and PAINTS[dev] then dev else HERO,
			beam = 0.16, glow = 0.8, flash1 = 1.7, steady = not flashing,
			driver = driver, rigged = zed, own = own, short = RunService:IsStudio() and player:GetAttribute("DevShort") == true or Skyline.Short(1 / math.max(pace, 1e-3)),
			world = world, car = car, body = body, screen = screen, score = score, lens = lens, hook = hook, cops = cops, where = where,
			height = body.Size.Y / 2 + 0.05, studs = STUDS, lanes = World.LANES, half = World.HALF_WIDTH, accent = Screen.ACCENT, calm = calm,
			alive = function()
				-- (the server can also call it off: then they are back in the menu)
				return alive and body.Parent ~= nil and player:GetAttribute("InMenu") ~= true
			end,
			skipped = function()
				return skipped
			end,
			onSkip = function(fn: () -> ())
				skipped, skipNow = false, fn
			end,
			wait = function(seconds: number)
				local t = 0
				while t < seconds and alive and not skipped do
					t += task.wait()
				end
			end,
			cabin = function(x: number, y: number, z: number): Vector3
				if set then
					return set.CFrame:PointToWorldSpace(Vector3.new(x, y, z))
				end
				local anchor = if rig then rig.Anchor.At else Vector3.zero
				return shell.CFrame:PointToWorldSpace(Vector3.new(x, y, z) + shift - anchor)
			end,
			-- Low through the ring of the Zed's wheel. Other wheels stand elsewhere: past the side of those.
			lookIn = function(x: number, y: number, z: number): Vector3
				return if zed then ctx.cabin(x, y, z) elseif rig then ctx.cabin(x + 0.62, y + 0.72, z - 0.33) else ctx.cabin(x + 0.7, y + 0.42, z - 0.2)
			end,
			-- The other cars with a cabin of their own (Elantis N): their driver sits lower behind the wheel,
			-- an arm stood before the mouth. So look down over the arm, at a face a little lower.
			over = function(x: number, y: number, z: number): Vector3
				return ctx.cabin(x, if rig and not zed then y + 0.38 else y, z)
			end,
			atFace = function(x: number, y: number, z: number): Vector3
				return ctx.cabin(x, if rig and not zed then y - 0.2 else y, z)
			end,
			-- The key light is the moon: it does not travel with the car, so it cannot lag behind it the way
			-- every lamp does under Soft lighting. `sun` its strength (1.3 = the plain night), `amb` how
			-- far the shadows open, `hour` where it stands (21..27).
			key = function(sun: number, amb: number, hour: number?)
				local night = NIGHT[Lighting]
				local try = RunService:IsStudio() and player:GetAttribute("DevKey") -- tests: "sun,amb,hour"
				if typeof(try) == "string" then
					local n = string.split(try, ",")
					sun, amb, hour = tonumber(n[1]) or sun, tonumber(n[2]) or amb, tonumber(n[3]) or hour
				end
				local base, out = Color3.fromRGB(66, 73, 96), Color3.fromRGB(82, 92, 122)
				night.Brightness = sun
				night.Ambient = Color3.new(math.min(base.R * amb, 1), math.min(base.G * amb, 1), math.min(base.B * amb, 1))
				night.OutdoorAmbient = Color3.new(math.min(out.R * amb, 1), math.min(out.G * amb, 1), math.min(out.B * amb, 1))
				night.ClockTime = (hour or 4.2) % 24 -- low over the road ahead: long shadows, a line of light along the car
				for name in { Brightness = true, Ambient = true, OutdoorAmbient = true, ClockTime = true } do
					(Lighting :: any)[name] = night[name]
				end
			end,
			-- The camera the player drives with is theirs (C changes it, also in here): a scene inside the
			-- car borrows the cockpit view and gives theirs back.
			inside = function(on: boolean, moving: boolean?)
				if on ~= borrowed then
					if on then
						local now = player:GetAttribute("CarView")
						chosen = if ctx.driving and typeof(now) == "string" then now else chosen
					end
					borrowed = on
					player:SetAttribute("PreferredCameraMode", "") -- (so that it always counts as a change)
					player:SetAttribute("PreferredCameraMode", if on then "FirstPerson" else chosen)
					DriverEyes.OpenShell(car, on or chosen == "FirstPerson") -- now, not when the camera hears of it a frame later
				end
				for _, light in cabinGlow do
					light.Enabled = on and not moving
				end
			end,
			-- Mist: how thick the night air is, and how fast it gets there.
			air = function(density: number, haze: number, rate: number?)
				airWant, airRate = { Density = density, Haze = haze }, rate or 50
			end,
			nextView = function()
				local modes = CarConfig.Camera.Modes
				local now = player:GetAttribute("CarView")
				chosen = modes[(table.find(modes, now) or 1) % #modes + 1]
				if not borrowed then
					player:SetAttribute("PreferredCameraMode", "")
					player:SetAttribute("PreferredCameraMode", chosen)
				end
			end,
			-- Do they drive from inside the car? Then nothing may fly the camera in or out through the roof.
			cockpit = function(): boolean
				local now = if borrowed then chosen else player:GetAttribute("CarView")
				return now == "FirstPerson" or now == "Dashboard"
			end,
			-- The searchlight straight through the windscreen: 0 = the cabin as always, 1 = white.
			flood = function(k: number)
				local light = cabinGlow[2]
				if light then
					light.Range, light.Brightness = 8 + 6 * k, (if realistic then 0.36 else 2) + 9 * k
				end
			end,
			-- The driver's acting. All of these do nothing when there is no actor.
			act = function(name: string, side: number?, strength: number?)
				if driver then
					driver:Do(name, side, strength)
				end
			end,
			mood = function(mood: { [string]: number })
				if driver then
					for name, value in mood do
						driver.mood[name] = value
					end
				end
			end,
			-- A close-up of the driver: moonlight reaches the face, and from outside the glass is clear.
			face = function(on: boolean, glass: boolean?)
				if driver then
					driver.clear = on and glass == true
					for _, name in cast_.Driver.Shell do
						local p = car:FindFirstChild(name)
						if p and p:IsA("BasePart") and p.CastShadow == on then
							p.CastShadow = not on
						end
					end
				end
			end,
			-- Police light on a face: lamps lag behind a moving car, the colour of the moonlight does not.
			tint = function(k: number)
				local now = Color3.fromRGB(110, 125, 170)
				if k > 0 then
					local red = math.floor(os.clock() * (if flashing then 5.2 else 1.6)) % 2 == 0
					now = now:Lerp(if red then Color3.fromRGB(255, 20, 30) else Color3.fromRGB(20, 60, 255), k)
				end
				NIGHT[Lighting].ColorShift_Top, Lighting.ColorShift_Top = now, now
			end,
			flames = function(strength: number)
				if pipes then
					RigExhaust.Fire(pipes, strength)
					CarSounds.FlameShot(body)
				end
			end,
			flash = function(strength: number)
				if flashing then
					screen:Flash(strength)
				end
			end,
			look = function(seconds: number, goal: any)
				Screen.Tween(grade, seconds, goal, Enum.EasingStyle.Sine)
			end,
			hush = function(on: boolean)
				voice.hush = on
			end,
			duck = function(amount: number, now: boolean?)
				duck = amount
				if now and master and master:IsA("SoundGroup") then
					master.Volume = loudness * amount
				end
			end,
			echo = function(on: boolean)
				SoundService.AmbientReverb = if on then Enum.ReverbType.StoneCorridor else reverb
			end,
			undo = function(fn: () -> ())
				table.insert(undo, fn)
			end,
			expose = function(value: number, seconds: number?)
				exposeWant, exposeRate = value, 1 / math.max(seconds or 0.02, 0.02)
			end,
			hud = function(on: boolean)
				hudOn = on
			end,
			say = function(line: string, voice: string?)
				screen:Radio(line, score:Radio(line, voice) + 0.2)
				-- (most of the line, not its tail: the first one runs into the flyby, which must hit in full)
				dispatch = os.clock() + 0.3 + #line * 0.036
			end,
			rewardNitro=function(n:number) tank=math.min(1,tank+n) end,
 fillNitro = function()
				tank = 1
			end,
			copDistance = function(): number
				return gapNow
			end,
			copGap = function(studs: number)
				gapWant = studs
			end,
			box = function(on: boolean)
				ctx.trapped = on
			end,
			addCop = function(behind: number,kind:string?): any
				local side = if #cops % 2 == 0 then 1 else -1
				local cop = world:Add(kind or "Police", where.s - behind, math.clamp(where.x + side * 9, -world:Half(where.s - behind), world:Half(where.s - behind)), 112)
				if cop then
					table.insert(cops, cop)
				end
				return cop
			end,
			-- Two rear tyres letting go; call it with true / false.
			tyreSmoke = function(): (boolean) -> ()
				local list = {}
				for _, x in { -3.2, 3.2 } do
					local a = Instance.new("Attachment")
					a.Position, a.Parent = Vector3.new(x, -body.Size.Y / 2, 5.4), body
					local p = Instance.new("ParticleEmitter")
					p.Texture, p.Rate, p.Lifetime, p.Speed, p.Enabled = "rbxasset://textures/particles/smoke_main.dds", 46, NumberRange.new(0.7, 1.5), NumberRange.new(2, 6), false
					p.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(1, 9) })
					p.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
					p.Color, p.LightInfluence, p.Parent = ColorSequence.new(Color3.fromRGB(150, 152, 160)), 0.8, a
					table.insert(list, p)
				end
				return function(on: boolean)
					for _, p in list do
						p.Enabled = on
					end
				end
			end,
			clouds = function(on: boolean)
				if sky then
					NIGHT[sky].Enabled = on and not small and day[sky].Enabled
				end
			end,
			warm = function()
				if pipes then
					RigExhaust.Fire(pipes, 0.6)
				end
				ctx.burst(workspace.CurrentCamera.CFrame * Vector3.new(0, 0, -20), Vector3.zAxis)
			end,
			-- Grit and sparks off the road, once: what a car this fast drags along with it.
			burst = function(at: Vector3, dir: Vector3)
				local spot = Instance.new("Part")
				spot.Size, spot.Transparency, spot.Anchored = Vector3.one * 0.2, 1, true
				spot.CanCollide, spot.CanTouch, spot.CanQuery = false, false, false
				spot.CFrame, spot.Parent = CFrame.lookAt(at, at + dir), world.folder
				local dust = Instance.new("ParticleEmitter")
				dust.Texture, dust.Enabled, dust.Lifetime, dust.Speed = "rbxasset://textures/particles/smoke_main.dds", false, NumberRange.new(0.5, 1.1), NumberRange.new(14, 46)
				dust.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, 7) })
				dust.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.62), NumberSequenceKeypoint.new(1, 1) })
				dust.Color, dust.LightInfluence, dust.Drag, dust.SpreadAngle, dust.EmissionDirection = ColorSequence.new(Color3.fromRGB(120, 122, 134)), 0.8, 2.5, Vector2.new(24, 24), Enum.NormalId.Front
				dust.Parent = spot
				local sparks = Instance.new("ParticleEmitter")
				sparks.Texture, sparks.Enabled, sparks.Lifetime, sparks.Speed = "rbxasset://textures/particles/sparkles_main.dds", false, NumberRange.new(0.15, 0.5), NumberRange.new(50, 130)
				sparks.Size, sparks.LightEmission, sparks.SpreadAngle, sparks.EmissionDirection = NumberSequence.new(0.22, 0), 1, Vector2.new(16, 12), Enum.NormalId.Front
				sparks.Color, sparks.Acceleration, sparks.Parent = ColorSequence.new(Color3.fromRGB(255, 190, 110)), Vector3.new(0, -60, 0), spot
				dust:Emit(16)
				sparks:Emit(26)
				task.delay(1.6, spot.Destroy, spot)
			end,
			spikes = function(s: number)
				local strip = Instance.new("Part")
				strip.Anchored, strip.CanCollide, strip.CanTouch, strip.CanQuery = true, false, false, false
				strip.Size, strip.CFrame = Vector3.new(world:Half(s) * 2 + 12, 0.25, 2.2), world:At(s, 0, 0.13)
				strip.Color, strip.Material, strip.Parent = Color3.fromRGB(28, 28, 30), Enum.Material.DiamondPlate, world.folder
				for i = -9, 9 do
					local flare = strip:Clone()
					flare.Size, flare.CFrame = Vector3.new(0.4, 0.4, 1.6), world:At(s - 6, i * (world:Half(s) + 5) / 9, 0.3)
					flare.Color, flare.Material, flare.Parent = Color3.fromRGB(255, 70, 40), Enum.Material.Neon, world.folder
				end
				world:Block(s + 210, 0)
			end,
		}

		-- Their headlights stay lamps, not floodlights: half a dozen of them sit right behind us.
		local heads: { SpotLight } = {}
		local headsNow = 1
		local dim = task.spawn(function()
			while true do
				if not realistic then
					-- Off while the film looks at the car from close by, one soft beam while driving.
					if #heads == 0 or not heads[1].Parent then
						table.clear(heads)
						for _, d in car:GetDescendants() do
							if d:IsA("SpotLight") and d.Parent and (d.Parent.Name == "RigLow" or d.Parent.Name == "RigHigh") then
								table.insert(heads, d)
							end
						end
					end
					headsNow += ((ctx.lamps or (if world.film then 0 else 1)) - headsNow) * 0.45
					for _, d in heads do
						d.Brightness = if (d.Parent :: Instance).Name == "RigLow" then 1.5 * headsNow else 0
					end
				end
				for _, c in world.cars do
					if not c.beam then -- NightLights adds it the first time the car comes near
						c.beam = c.model:FindFirstChild("NightBeam", true)
					end
					if c.beam then
						c.beam.Brightness = if c.police then ctx.beam elseif c.s < where.s + 12 then 0.15 elseif world.film then 0.4 elseif c.kind == "BoxTruck" then 0.45 else 1.3 -- one we just passed shines straight at our bumper
					end
				end
				task.wait(0.15)
			end
		end)
		table.insert(undo, function()
			task.cancel(dim)
		end)

		-- What a chase looks like from the front: their red and blue on the road and walls beside us.
		local wash = Instance.new("Part")
		wash.Size, wash.Transparency, wash.Anchored = Vector3.one * 0.2, 1, true
		wash.CanCollide, wash.CanTouch, wash.CanQuery, wash.CastShadow = false, false, false, false
		local washLight = Instance.new("PointLight")
		washLight.Range, washLight.Brightness, washLight.Shadows, washLight.Parent = 54, 0, false, wash
		wash.Parent = world.folder

		local crew = Cops.new(ctx)
		local flashPhase = 0
		-- Traffic and police move here while somebody is driving.
		local beat = RunService.PreRender:Connect(function(dt)
			if ctx.paused then return end
 if not world.film then
				where.s, where.x = world:Where(body.Position)
				if RunService:IsStudio() then -- for test drivers (DevDrive)
					local f = world.folder
					f:SetAttribute("S", where.s)
					f:SetAttribute("X", where.x)
					f:SetAttribute("Dir", world:Dir(where.s))
					f:SetAttribute("Lanes", table.concat(world:Lanes(where.s), ","))
				end
				gapNow += (gapWant - gapNow) * math.min(dt * 1.1, 1)
				local speed = body.AssemblyLinearVelocity.Magnitude
				car:SetAttribute("Speed", speed) -- on this client only: the server keeps no record of the loaner
			end
			-- Red, then blue: both at once is only pink.
			local phase = math.floor(os.clock() * (if flashing then 5.2 else 1.6))
			if phase ~= flashPhase then
				flashPhase = phase
				local crowd = 0 -- their lights add up: the closer the pack, the less from each
				for _, cop in cops do
					if math.abs(where.s - cop.s) < 48 then
						crowd += 1
					end
				end
				local level = ctx.flash1 / math.max(crowd, 1) ^ 0.8
				for i, cop in cops do
					local one = (phase + i) % 2 == 0
					if cop.flash and cop.flash[1] and cop.flash[2] then
						cop.flash[1].Brightness, cop.flash[2].Brightness = if one then level else 0, if one then 0 else level
					end
				end
			end
			local near = math.huge
			for _, cop in cops do
				near = math.min(near, math.abs(where.s - cop.s))
			end
			local beatTime = world.time * (if flashing then 2.6 else 0.8)
			washLight.Brightness = if world.film then 0 else ctx.glow * math.clamp((95 - near) / 60, 0, 1) * (0.35 + 0.65 * math.abs(math.sin(beatTime * math.pi)))
			washLight.Color = if math.floor(beatTime) % 2 == 0 then Color3.fromRGB(255, 36, 40) else Color3.fromRGB(44, 84, 255)
			wash.CFrame = world:At(where.s - 17, where.x + (if math.floor(beatTime) % 2 == 0 then -7 else 7), 4)
			world:Step(dt, where.s)
			crew:Step(dt)
 if ctx.practiceAir then ctx.practiceAir:Fly(world:At(where.s+65,38,64).Position,world:At(where.s+28,where.x,2).Position,world:Dir(where.s)) end
			rushOn = not world.film
			-- The tank: empty in four and a half seconds, like every car's (Server/Nitro), and slowly full again
			-- in half a minute. Slow motion slows it too.
			if not world.film then
				tank = math.clamp(tank + (if car:GetAttribute("NitroActive") == true then -0.22 else 0.033) * dt * world.scale, 0, 1)
				car:SetAttribute("Nitro", tank) -- on this client only: nobody else sees the loaner's tank
				if showTank then
					showTank(tank)
				end
			end
			Ram.Step(ctx, dt)
			voice.scene = world.film == true
			voice:Place((workspace.CurrentCamera.CFrame.Position - ctx.cabin(-1, 3.5, 0)).Magnitude)
		end)
		table.insert(undo, function()
			beat:Disconnect()
		end)

		duck = 1
		---------------------------------------------------------------- 1. the film
		skipNow = nil
		skipped = false
		task.delay(2.5, function()
			if alive then
				screen.skip.Visible = true
			end
		end)
		local watching: any = true
		ctx.onSkip(function() end)
		task.spawn(function() -- the skip button belongs to whatever part is on
			while watching do
				if skipped and ctx.filmNow then
					ctx.filmNow:Skip()
				end
				task.wait()
			end
		end)
		ctx.filmReady = function(film: any)
			ctx.filmNow = film
		end
		Film.Run(ctx)
		watching = false
		ctx.driving = true
		voice.hush = false -- (also after a skipped film)
		local closeTab = SideTab.Open(screen.gui, ctx.nextView)
		local show, closeTank = SideTab.Tank(screen.gui)
		showTank = show
		table.insert(undo, closeTab)
		table.insert(undo, closeTank)
		player:SetAttribute("PreferredCameraMode", "")
		player:SetAttribute("PreferredCameraMode", chosen)

		---------------------------------------------------------------- 2. lessons, their own skip
		ctx.onSkip(function() end)
		screen.skip.Text = "SKIP TUTORIAL  ›"
		screen.skip.Visible = true
		ctx.inside(false)
		if driver then
			driver.pace, driver.calm = 1, 0
			table.insert(undo, DriverMind.Start(ctx))
		end
		ctx.skipPractice=function() skipped=true end
 local closePause=require(Opening:WaitForChild("Pause")).open(ctx)
 Lessons.Run(ctx)
		screen.skip.Visible = false
		if skipped then
			score:Stop("opening", 0.3)
			score:Intensity(2, 0.3)
		end
		ctx.onSkip(function() end)
		if not ctx.alive() then
			error("the car went away")
		end

		---------------------------------------------------------------- 3. the hunt, 4. caught
		local from = RunService:IsStudio() and player:GetAttribute("DevFrom") -- tests: start the hunt here
		if typeof(from) == "number" then
			world.hint = from
			hook.place = { cf = world:At(from, 0, ctx.height), speed = 180 }
			for i, cop in cops do
				cop.s = from - 60 - i * 14
			end
			task.wait(0.3)
		end
		local result = Pursuit.Run(ctx)
		escaped=result.how=="escaped"
 closePause()
 result.cockpit = ctx.cockpit()
		closeTab()
		showTank = nil
		closeTank()
		ctx.driving = false
		if not ctx.alive() then
			error("the car went away")
		end
		screen.skip.Text = "SKIP  ›"
		if result.how == "lost" then
			Ending.Hide(ctx, result)
		end
		if result.how=="escaped" then Ending.Escape(ctx,result) else Ending.Capture(ctx,result) end
		player:SetAttribute("PrologueSeconds", math.floor(result.seconds))

		---------------------------------------------------------------- 5. black, the title, the garage
		Ending.Title(ctx)
		told = true
	end)
	if not ok then
		warn(`[Prologue] {problem}`)
	end
	-- Whatever happened out there, a reset or a fault included, it ends the same way: the title,
	-- what was lost, and the garage.
	alive, rushOn = false, false
	screen.black.BackgroundTransparency = 0
	screen:Lesson(nil)
	screen:Clock(nil)
	screen:Dash(false)
	screen:Bars(false, 0)
	lens.source = function() -- black: nobody sees the menu load behind it
		return { eye = Vector3.new(41600, 1400, 0), look = Vector3.new(41600, 2400, 1), fov = 50, shake = 0 }
	end
	goHome()
	local choice = "all"
	local ended, fault = pcall(function()
		local after = {
 escaped=escaped,
			screen = screen, score = score, lens = lens, calm = calm,
			expose = function(value: number)
				exposeWant, exposeRate = value, 50
			end,
			look = function(seconds: number, goal: any)
				Screen.Tween(grade, seconds, goal, Enum.EasingStyle.Sine)
			end,
			alive = function()
				return false
			end,
			onSkip = function(fn: () -> ())
				skipped, skipNow = false, fn
			end,
		}
		if not told then
			score:Silence(0)
			Ending.Title(after)
		end
		if own then -- nobody took anything from them: back to the menu
			choice = "menu"
			screen:Black(true, 0.9)
			task.wait(1)
			return
		end
		local garage = Ending.Garage(after, home)
		-- Their first car, chosen here. "all": the full garage opens instead.
		local fine, answer = pcall(FirstCar.Run, after, garage)
		if fine then
			choice = answer
		else
			warn(`[Prologue] {answer}`)
		end
		-- Through black into the menu.
		screen:Black(true, 0.9)
		task.wait(1)
		garage:Destroy()
	end)
	if not ended then
		warn(`[Prologue] {fault}`)
	end
	-- On the opening's own server this is the way back to the main game; the black stays until they are
	-- gone. If that fails the menu opens here after all.
	if player:GetAttribute("PrologueServer") then
		remote:FireServer("Home", if choice == "all" then "garage" else nil)
		local asked = os.clock()
		while not player:GetAttribute("PrologueTravel") and os.clock() - asked < 5 do
			task.wait()
		end
		while player:GetAttribute("PrologueTravel") do
			task.wait(0.1)
		end
	end
	local began = os.clock()
	while not home() and os.clock() - began < 12 do
		task.wait(0.1)
	end
	lens:Release()
	restore()
	score:Stop("garage", 4)
	task.wait(0.4)
	if player:GetAttribute("InMenu") and choice == "all" then
		player:SetAttribute("OpenPanel", "Garage")
		task.delay(0.1, function()
			player:SetAttribute("OpenPanel", nil)
		end)
	end
	screen.skip.Visible = false
	screen:Bars(false, 0)
	screen:Black(false, 1.1)
	task.wait(1.2)
	screen:Destroy()
	task.delay(3, function()
		score:Destroy()
	end)
	running = false
end

local consider: () -> ()
function consider()
	if running or not player:GetAttribute("InMenu") or not player:GetAttribute("Loaded") then
		return
	end
	if player:GetAttribute("PrologueOffer") or player:GetAttribute("PlayPrologue") then
		player:SetAttribute("PlayPrologue", nil)
		running = true
		task.spawn(function()
			running = false
			play()
			consider() -- (REPLAY pressed while the last picture was still fading)
		end)
	end
end
-- Back from the opening's own server, wanting to see every car: their menu opens on the garage.
task.spawn(function()
	while not player:GetAttribute("PrologueChecked") do
		task.wait(0.2)
	end
	if player:GetAttribute("PrologueGarage") then
		while not player.PlayerGui:FindFirstChild("MainMenu") do
			task.wait(0.2)
		end
		task.wait(0.5)
		player:SetAttribute("OpenPanel", "Garage")
		task.wait(0.1)
		player:SetAttribute("OpenPanel", nil)
	end
end)

for _, name in { "PrologueOffer", "PlayPrologue", "Loaded", "InMenu" } do
	player:GetAttributeChangedSignal(name):Connect(consider)
end
consider()
