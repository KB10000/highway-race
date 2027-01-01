--!strict
-- Tuning shops on the client (Abdur 2026-11-26; Server/TuneShops builds them, Server/TuneGarages
-- moves your car into a private bay when it drives into a shop's TuneZone):
--   * shop doors open for any player's car driving up to them or out of them, and shut behind it:
--     roll-up metal on tiers 1-3, sliding glass on tier 4, an energy field on tier 5. Shut doors are
--     solid, and stay shut for a wanted car or one above the shop's tier. Each client moves them itself.
--   * in your bay (LocalPlayer "TuneBay"): other cars are muted (their sounds go to a silent
--     SoundGroup), and the bay comes alive: tier 2's lift raises the car while you tune, tier 3's
--     dyno rollers spin and read out horsepower, tier 4/5 telemetry screens show the car's stats,
--     tier 5's turntable turns the car and the laser arch sweeps over it. Models with a
--     "SpinSpeed" (radians a second, tier 5's black hole) turn about their own Z axis.
--   * a LEAVE GARAGE button (and closing the tuning screen) takes you back out of the door.
--   * "TuneZoneMsg" (why the shop won't let you in) shows as a banner.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Contract = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Contract"))
local CarBoxes = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("CarBoxes"))
local CarConfig = require(ReplicatedStorage:WaitForChild("Nafis"):WaitForChild("CarConfig"))
local UiKit = require(script.Parent.UiKit)

local TuneBay = {}

local player = Players.LocalPlayer
local OPEN_WITHIN = 30 -- studs in front of the door, plus OPEN_LEAD seconds of its approach
local OPEN_LEAD = 1
local WALK_WITHIN = 12 -- on foot
local CAR_TAGS = { "PlayerCar", "TrafficCar", "PoliceCar" }

local function myCar(): Model?
	return Contract.GetPlayerCar(player)
end

local function myPosition(): Vector3?
	local car = myCar()
	if car then
		return car:GetPivot().Position
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position else nil
end

------------------------------------------------------------------------------------------------
-- Doors

local doorOpen: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local doorTurn: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any
local DOOR_TWEEN = TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)

local function setDoor(door: Instance, open: boolean)
	doorTurn[door] = (doorTurn[door] or 0) + 1
	local turn = doorTurn[door]
	local style = door:GetAttribute("Style")
	for _, panel in door:GetChildren() do
		if panel:IsA("BasePart") and panel.Name == "Panel" then
			local goal: { [string]: any } = {}
			if style == "Field" then
				local t = panel:GetAttribute(if open then "OpenTransparency" else "ClosedTransparency")
				goal.Transparency = if typeof(t) == "number" then t else 1
			else
				local cf = panel:GetAttribute(if open then "OpenCFrame" else "ClosedCFrame")
				if typeof(cf) == "CFrame" then
					goal.CFrame = cf
				end
				local size = panel:GetAttribute(if open then "OpenSize" else "ClosedSize")
				if typeof(size) == "Vector3" then
					goal.Size = size
				end
			end
			TweenService:Create(panel, DOOR_TWEEN, goal):Play()
			if open then
				panel.CanCollide = false
			else
				task.delay(DOOR_TWEEN.Time, function()
					if doorTurn[door] == turn then
						panel.CanCollide = true -- shut: solid again
					end
				end)
			end
		end
	end
end

-- May this car come in at a shop of `tier`? (The server decides; this is for the door.)
local function welcome(box: CarBoxes.Box, tier: number): boolean
	local id = box.model:GetAttribute("VehicleId")
	local vehicle: any = if typeof(id) == "string" then CarConfig.Vehicles[id] else nil
	local owner = Players:GetPlayerByUserId(tonumber(box.model:GetAttribute(Contract.Attributes.OwnerUserId)) or 0)
	return (vehicle and vehicle.Tier or 1) <= tier
		and not (owner and owner:GetAttribute("TuneWanted"))
end

-- Should the door be open for what is around it? `hinge` faces out of the shop (-Z).
local function wanted(hinge: BasePart, half: number, tier: number, isOpen: boolean): boolean
	local entering = player:GetAttribute("TuneEntering") == true
	local mine = myCar()
	for _, box in CarBoxes.List() do
		if box.kind ~= "Player" then
			continue
		end
		local p = hinge.CFrame:PointToObjectSpace(box.position)
		if math.abs(p.X) > half + 4 or math.abs(p.Y) > 16 then
			continue
		end
		local through = math.abs(p.Z) < box.halfLength + 1.5
		if through and isOpen then
			return true -- in the doorway: never shut on a car
		elseif p.Z > 0 then
			-- Inside: on its way out (nose to the door), not the one that has just come in.
			if p.Z < 30 and box.look:Dot(hinge.CFrame.LookVector) > 0 and not (entering and box.model == mine) then
				return true
			end
		elseif welcome(box, tier) then
			local closing = math.max(-box.velocity:Dot(hinge.CFrame.LookVector), 0)
			if -p.Z < OPEN_WITHIN + closing * OPEN_LEAD and (closing > 1 or -p.Z < box.halfLength + 10) then
				return true
			end
		end
	end
	local here = if mine then nil else myPosition()
	return here ~= nil and (hinge.CFrame:PointToObjectSpace(here) * Vector3.new(1 / half, 0, 1 / WALK_WITHIN)).Magnitude < 1
end

local function updateDoors()
	for _, door in CollectionService:GetTagged("AbdurTuneDoor") do
		local hinge = door:FindFirstChild("DoorHinge")
		if hinge and hinge:IsA("BasePart") then
			local half = tonumber(door:GetAttribute("HalfSpan")) or 12
			local want = wanted(hinge, half, tonumber(door:GetAttribute("Tier")) or 5, doorOpen[door] or false)
			if want ~= (doorOpen[door] or false) then
				doorOpen[door] = want
				setDoor(door, want)
			end
		end
	end
end

------------------------------------------------------------------------------------------------
-- Muting other cars while in the bay

local muteGroup = Instance.new("SoundGroup")
muteGroup.Name = "AbdurTuneBayMute"
muteGroup.Volume = 0
muteGroup.Parent = SoundService
local muted: { [Sound]: SoundGroup? } = {}

local function muteOthers()
	local mine = myCar()
	for _, tag in CAR_TAGS do
		for _, car in CollectionService:GetTagged(tag) do
			if car ~= mine then
				for _, sound in car:GetDescendants() do
					if sound:IsA("Sound") and sound.SoundGroup ~= muteGroup then
						muted[sound] = sound.SoundGroup
						sound.SoundGroup = muteGroup
					end
				end
			end
		end
	end
end

local function unmuteAll()
	for sound, group in muted do
		if sound.Parent and sound.SoundGroup == muteGroup then
			sound.SoundGroup = group
		end
	end
	table.clear(muted)
end

------------------------------------------------------------------------------------------------
-- The bay's props

type Live = {
	bay: Model,
	tier: number,
	spot: CFrame,
	base: CFrame?, -- the car's pivot as the server parked it
	lift: number,
	spin: number,
	parts: { [BasePart]: CFrame }, -- moving props and where they started
	arch: Model?,
	archBase: CFrame?,
	rings: { { model: Model, base: CFrame, speed: number } },
	turn: number,
	nextScreen: number,
}
local live: Live? = nil

local function stats(car: Model): (any, any)
	local id = car:GetAttribute("VehicleId")
	local vehicle: any = if typeof(id) == "string" then CarConfig.Vehicles[id] else nil
	return vehicle, vehicle and vehicle.Real or {}
end

local function startLive(bay: Model)
	local spot = bay:GetAttribute("Spot")
	local tier = bay:GetAttribute("Tier")
	if typeof(spot) ~= "CFrame" or typeof(tier) ~= "number" then
		return
	end
	local l: Live = {
		bay = bay,
		tier = tier,
		spot = spot,
		base = nil,
		lift = 0,
		spin = 0,
		parts = {},
		arch = nil,
		archBase = nil,
		rings = {},
		turn = 0.16,
		nextScreen = 0,
	}
	for _, p in bay:GetDescendants() do
		local speed = p:GetAttribute("SpinSpeed")
		if p:IsA("Model") and typeof(speed) == "number" then
			table.insert(l.rings, { model = p, base = p:GetPivot(), speed = speed })
		end
		if p:IsA("BasePart") and (p.Name == "LiftArm" or p.Name == "Roller" or p.Name == "Turntable") then
			l.parts[p] = p.CFrame
		end
	end
	local arch = bay:FindFirstChild("LaserArch", true)
	if arch and arch:IsA("Model") then
		l.arch, l.archBase = arch, arch:GetPivot()
	end
	live = l
end

local function screens(l: Live, car: Model)
	local vehicle, real = stats(car)
	if not vehicle then
		return
	end
	local throttle = tonumber(player:GetAttribute("PreviewThrottle")) or 0
	local rpm = tonumber(player:GetAttribute("PreviewRpm")) or (850 + math.noise(os.clock() * 0.7) * 120)
	-- the tuned dyno peaks once the menu has read them (Client/TuneCamera), stock until then
	local hp = tonumber(player:GetAttribute("TunePeakHp")) or tonumber(real.Hp) or 200
	local torque = tonumber(player:GetAttribute("TunePeakTorque")) or real.Torque or "?"
	local i = 0
	for _, p in l.bay:GetDescendants() do
		if p:IsA("BasePart") and (p.Name == "DynoScreen" or p.Name == "TelemetryScreen") then
			local gui = p:FindFirstChildOfClass("SurfaceGui")
			local label = gui and gui:FindFirstChild("Text")
			if label and label:IsA("TextLabel") then
				i += 1
				if p.Name == "DynoScreen" then
					local reading = hp
						* (0.18 + 0.82 * math.clamp(throttle, 0, 1))
						* (1 + math.noise(os.clock() * 3) * 0.03)
					label.Text = `DYNO  {math.floor(reading)} HP\n{math.floor(rpm)} RPM`
				else
					local pages = {
						`{string.upper(vehicle.DisplayName)}\nTIER {vehicle.Tier or 1}  ·  {real.Drive or "RWD"}`,
						`TOP {vehicle.MaxSpeedMph} MPH\n0-60 {real.ZeroTo60 or "?"} s`,
						`{hp} HP  ·  {torque} LB-FT\n{math.floor(rpm)} RPM LIVE`,
					}
					label.Text = pages[(i - 1) % #pages + 1]
				end
			end
		end
	end
end

local function stepLive(dt: number)
	local l = live
	local car = myCar()
	if not l or not car or not l.bay.Parent then
		return
	end
	local body = car.PrimaryPart
	if not body or not body.Anchored or (car:GetPivot().Position - l.spot.Position).Magnitude > 40 then
		return -- not parked on the spot (got out, or already on the way out)
	end
	if not l.base then
		l.base = car:GetPivot()
	end
	local base = l.base :: CFrame
	local tuning = player:GetAttribute("InTuning") == true
	for _, ring in l.rings do
		ring.model:PivotTo(ring.base * CFrame.Angles(0, 0, os.clock() * ring.speed))
	end
	local throttle = tonumber(player:GetAttribute("PreviewThrottle")) or 0
	local carCf = base
	if l.tier == 2 then
		local target = if tuning then 4 else 0
		l.lift += math.clamp(target - l.lift, -dt * 2.5, dt * 2.5)
		carCf = base + Vector3.new(0, l.lift, 0)
		for p, start in l.parts do
			p.CFrame = start + Vector3.new(0, l.lift, 0)
		end
	elseif l.tier == 3 then
		l.spin += dt * (2 + 28 * math.clamp(throttle, 0, 1))
		for p, start in l.parts do
			p.CFrame = start * CFrame.Angles(l.spin, 0, 0)
		end
	elseif l.tier == 5 then
		-- the table turns the car on show and stands still while the player looks round it
		l.turn += ((if tuning then 0 else 0.16) - l.turn) * (1 - math.exp(-2 * dt))
		l.spin += dt * l.turn
		local centre = CFrame.new(l.spot.Position)
		carCf = centre * CFrame.Angles(0, l.spin, 0) * centre:ToObjectSpace(base)
		for p, start in l.parts do
			p.CFrame = start * CFrame.Angles(l.spin, 0, 0) -- the disc's axis is its local X
		end
		if l.arch and l.archBase then
			local sweep = math.sin(os.clock() * 0.9) * 11
			l.arch:PivotTo(l.archBase * CFrame.new(0, 0, sweep))
		end
	end
	if carCf ~= car:GetPivot() then
		car:PivotTo(carCf)
	end
	if os.clock() >= l.nextScreen then
		l.nextScreen = os.clock() + 0.25
		screens(l, car)
	end
end

------------------------------------------------------------------------------------------------
-- UI: LEAVE GARAGE, and the "can't come in" banner

-- The street's grade is made for daylight; indoors, under warm lamps, it burns the colours out.
local function buildGrade()
	local grade: ColorCorrectionEffect? = nil
	local function refresh()
		if grade then
			grade:Destroy()
			grade = nil
		end
		if player:GetAttribute("TuneBay") == true then
			local g = Instance.new("ColorCorrectionEffect")
			g.Name = "TuneBayGrade"
			g.Saturation, g.Contrast, g.Brightness = -0.2, -0.04, -0.02
			g.Parent = game:GetService("Lighting")
			grade = g
		end
	end
	player:GetAttributeChangedSignal("TuneBay"):Connect(refresh)
	refresh()
end

local function buildUi(remote: RemoteEvent)
	buildGrade()
	local gui = Instance.new("ScreenGui")
	gui.Name = "AbdurTuneBay"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 6
	gui.Parent = player:WaitForChild("PlayerGui")
	UiKit.HideInMenu(gui)
	local leave = UiKit.Button({
		Name = "Leave",
		Text = "LEAVE GARAGE",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -16, 1, -16), -- under the side menu, clear of the gauge
		Size = UDim2.fromOffset(220, 52),
		BackgroundColor3 = Color3.fromRGB(220, 70, 60),
		Visible = false,
	})
	leave.Parent = gui
	leave.Activated:Connect(function()
		remote:FireServer("Leave")
	end)
	local banner = UiKit.Text({
		Name = "Refused",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 88), -- under the SAFE ZONE pill
		Size = UDim2.new(0.6, 0, 0, 30),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = Color3.fromRGB(255, 120, 110),
		TextStrokeTransparency = 0.4,
		Visible = false,
	})
	banner.Parent = gui
	local function refresh()
		leave.Visible = player:GetAttribute("TuneBay") == true and player:GetAttribute("InTuning") ~= true
		local msg = player:GetAttribute("TuneZoneMsg")
		banner.Visible = typeof(msg) == "string"
		banner.Text = if typeof(msg) == "string" then msg else ""
	end
	for _, name in { "TuneBay", "InTuning", "TuneZoneMsg" } do
		player:GetAttributeChangedSignal(name):Connect(refresh)
	end
	refresh()
end

function TuneBay.Start()
	local remote =
		ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("Remotes"):WaitForChild("Abdur_TuneBay") :: RemoteEvent
	buildUi(remote)

	-- Closing the tuning screen in the bay drives you back out.
	local wasTuning = player:GetAttribute("InTuning") == true
	player:GetAttributeChangedSignal("InTuning"):Connect(function()
		local now = player:GetAttribute("InTuning") == true
		if wasTuning and not now and player:GetAttribute("TuneBay") then
			remote:FireServer("Leave")
		end
		wasTuning = now
	end)

	local function onBay()
		if player:GetAttribute("TuneBay") then
			local folder = workspace:WaitForChild("TuneBays", 10)
			local bay = folder and folder:WaitForChild(`Bay_{player.UserId}`, 10)
			if bay and bay:IsA("Model") and player:GetAttribute("TuneBay") then
				startLive(bay)
			end
		else
			live = nil
			player:SetAttribute("TunePeakHp", nil)
			player:SetAttribute("TunePeakTorque", nil)
			unmuteAll()
		end
	end
	player:GetAttributeChangedSignal("TuneBay"):Connect(function()
		task.spawn(onBay)
	end)
	task.spawn(onBay)

	RunService.RenderStepped:Connect(stepLive)
	task.spawn(function()
		while true do
			task.wait(0.2)
			updateDoors()
			if player:GetAttribute("TuneBay") then
				muteOthers()
			end
		end
	end)
end

return TuneBay
