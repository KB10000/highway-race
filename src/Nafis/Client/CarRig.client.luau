--!strict
-- Plays detailed cars (Shared/Rigs): wheels that roll, steer and tuck, suspension with a bump
-- stop, doors, hatch, live cockpit and lamps. Runs for your car and other players' cars near the
-- camera. Purely visual: the chassis, the Hitbox and the server's welds are never moved, so the
-- driving physics are the same as for every other car.
--
-- How: one small invisible local part per joint (a "carrier") is welded to the chassis. Each mesh
-- gets a local Weld to its carrier and its server WeldConstraint is switched off on this client
-- only. So a 70-mesh car needs about 20 weld updates a frame, not 70.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local CarConfig = require(ReplicatedStorage.Nafis.CarConfig)
local CarPhysicsMath = require(ReplicatedStorage.Nafis.CarPhysicsMath)
local Rigs = require(ReplicatedStorage.Nafis:WaitForChild("Rigs"))
local RigMath = require(ReplicatedStorage.Nafis.Rigs:WaitForChild("RigMath"))
local BrakeColour = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("BrakeColour")) :: any
local Parts = script.Parent:WaitForChild("Rig")
local RigLights = require(Parts:WaitForChild("RigLights")) :: any
local RigCluster = require(Parts:WaitForChild("RigCluster")) :: any
local RigScreen = require(Parts:WaitForChild("RigScreen")) :: any
local RigCabin = require(Parts:WaitForChild("RigCabin")) :: any
local DriveHook = require(script.Parent:WaitForChild("DriveHook"))
local RigMirrors = require(Parts:WaitForChild("RigMirrors")) :: any

local B = CarConfig.BodyMotion
local player = Players.LocalPlayer
local FAR = 260 -- studs from the camera: beyond this a car's rig rests
local BEAM_RANGE = 170
local COCKPIT_RATE = 1 / 30
local HIGH_BEAM_SPEED = 75 -- studs/s at night, the same as NightLights
local DOOR_TIME = 0.55

type Carrier = { part: BasePart, weld: Weld, rest: CFrame }
type State = { [string]: any }
local cars: { [Model]: State } = {}

local function smooth(x: number): number
	return x * x * (3 - 2 * x)
end

------------------------------------------------------------------------------------------------
-- Building

local function carrier(state: State, name: string, at: Vector3): Carrier
	local part = Instance.new("Part")
	part.Name = "Rig" .. name
	part.Size = Vector3.new(0.05, 0.05, 0.05)
	part.Transparency = 1
	part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow, part.Massless = false, false, false, false, true
	local rest = state.origin * CFrame.new(at)
	part.CFrame = state.body.CFrame * rest
	local weld = Instance.new("Weld")
	weld.Name = "RigJoint"
	weld.Part0, weld.Part1, weld.C0 = state.body, part, rest
	weld.Parent = part
	part.Parent = state.folder
	local c = { part = part, weld = weld, rest = rest }
	state.carriers[name] = c
	return c
end

local function adopt(state: State, part: Instance)
	if not part:IsA("BasePart") or state.members[part] or part == state.body or part.Name == "Hitbox" then
		return
	end
	if part:IsA("Seat") or part:IsA("VehicleSeat") or part:IsDescendantOf(state.folder) then
		return
	end
	local fixed: WeldConstraint? = nil
	for _, child in part:GetChildren() do
		if child:IsA("WeldConstraint") and child.Enabled and child.Part0 == state.body and child.Part1 == part then
			fixed = child
			break
		end
	end
	if not fixed then
		return
	end
	local c: Carrier = state.carriers[state.group[part.Name] or "Frame"]
	local weld = Instance.new("Weld")
	weld.Name = "RigPart"
	weld.Part0, weld.Part1 = c.part, part
	weld.C0 = c.rest:Inverse() * state.body.CFrame:ToObjectSpace(part.CFrame)
	weld.Parent = part
	fixed.Enabled = false
	state.members[part] = { weld = weld, fixed = fixed }
end

-- Tuning-shop looks: the shop colours the part, a textured mesh shows it through its texture's tint.
local function looks(state: State)
	for _, look in { "Rims", "Interior" } do
		for _, name in Rigs.LookParts(state.car, look) do
			local p = state.car:FindFirstChild(name)
			local sa = p and p:FindFirstChildOfClass("SurfaceAppearance")
			local stock = p and p:GetAttribute("StockColor")
			if sa and typeof(stock) == "Color3" then
				if (p :: BasePart).Color ~= stock then
					state.tinted[sa] = state.tinted[sa] or sa.Color
					sa.Color = (p :: BasePart).Color
				elseif state.tinted[sa] then
					sa.Color = state.tinted[sa]
					state.tinted[sa] = nil
				end
			end
		end
	end
end

local function paint(state: State)
	local rig, car = state.rig, state.car
	local from = car:FindFirstChild(rig.Paint.From)
	if not from then
		return
	end
	local c, k = from.Color, rig.Paint.Tone
	local tint = Color3.new(c.R ^ k, c.G ^ k, c.B ^ k)
	for _, name in rig.Paint.To do
		local p = car:FindFirstChild(name)
		local sa = p and p:FindFirstChildOfClass("SurfaceAppearance")
		if sa then
			sa.Color = tint
		end
	end
	local roof = car:FindFirstChild("Roof")
	local roofSkin = roof and roof:FindFirstChildOfClass("SurfaceAppearance")
	if roofSkin then
		roofSkin.Color = car:GetAttribute("RoofColour") or rig.RoofColour
	end
end

local function remove(car: Model)
	local state = cars[car]
	if not state then
		return
	end
	cars[car] = nil
	for _, connection in state.connections do
		connection:Disconnect()
	end
	if state.cockpit then
		state.cockpit.cabin:Destroy()
		state.cockpit.mirrors:Destroy()
		for _, screen in state.cockpit.screens do
			screen.Gui:Destroy()
		end
	end
	state.lights:Destroy()
	for _, m in state.members do
		if m.fixed.Parent then
			m.fixed.Enabled = true
		end
		m.weld:Destroy()
	end
	state.folder:Destroy()
end

local function build(car: Instance)
	if not car:IsA("Model") or cars[car] or not car.PrimaryPart then
		return
	end
	local rig = Rigs.Get(car)
	local anchor = rig and car:FindFirstChild(rig.Anchor.Part)
	if not rig or not anchor or not anchor:FindFirstChildOfClass("WeldConstraint") then
		return
	end
	local body = car.PrimaryPart :: BasePart
	local folder = Instance.new("Folder")
	folder.Name = "RigLocal"
	local state: State = {
		car = car, body = body, rig = rig, folder = folder, carriers = {}, members = {}, group = {}, connections = {},
		origin = body.CFrame:ToObjectSpace(anchor.CFrame) * CFrame.new(-rig.Anchor.At),
		pitch = 0, pitchV = 0, roll = 0, rollV = 0, heave = 0, heaveV = 0, accel = 0, lateral = 0, forward = 0,
		keep = 1, amount = 1, spin = 0, yaw = 0, fall = 0, airborne = false,
		tinted = {}, doorL = 0, doorR = 0, doorUntil = 0, hatch = 0, t = 0, shift = Vector2.zero, handbrake = 0, throttle = 0, brake = 0, boost = 0,
	}
	folder.Parent = car
	carrier(state, "Frame", Vector3.zero)
	for name, parts in rig.Groups do
		local pivot = rig.Pivots["Hinge_" .. name] or rig.Pivots[name]
		carrier(state, name, pivot.At)
		for _, partName in parts do
			state.group[partName] = name
		end
	end
	for corner, lists in rig.Wheels do
		local at = rig.Pivots["Wheel_" .. corner].At
		carrier(state, "Roll_" .. corner, at)
		carrier(state, "Hub_" .. corner, at)
		for _, partName in lists.Roll do
			state.group[partName] = "Roll_" .. corner
		end
		for _, partName in lists.Still do
			state.group[partName] = "Hub_" .. corner
		end
	end
	state.lights = RigLights.new(car, rig)
	cars[car] = state
	for _, part in car:GetChildren() do
		adopt(state, part)
	end
	paint(state)
	-- Tuning kits and streamed parts: their weld is made after they are parented.
	table.insert(state.connections, car.DescendantAdded:Connect(function(item)
		task.defer(function()
			if cars[car] == state then
				adopt(state, if item:IsA("WeldConstraint") then item.Parent :: Instance else item)
				if item:IsA("SurfaceAppearance") then
					paint(state)
				end
			end
		end)
	end))
	table.insert(state.connections, anchor:GetPropertyChangedSignal("Color"):Connect(function()
		paint(state)
	end))
	looks(state)
	for _, look in { "Rims", "Interior" } do
		for _, name in Rigs.LookParts(car, look) do
			local p = car:FindFirstChild(name)
			if p and p:IsA("BasePart") then
				table.insert(state.connections, p:GetPropertyChangedSignal("Color"):Connect(function()
					looks(state)
				end))
			end
		end
	end
	table.insert(state.connections, car:GetAttributeChangedSignal("CosHeadlights"):Connect(function()
		state.lights:Recolour()
	end))
	for _, connection in BrakeColour.Changed(car, function()
		state.lights:Recolour()
	end) do
		table.insert(state.connections, connection)
	end
	-- A mirror knocked off: let go of it, or it would hang in the air beside the car.
	table.insert(state.connections, car.ChildRemoved:Connect(function(part)
		local m = state.members[part]
		if m then
			state.members[part] = nil
			m.weld:Destroy()
		end
	end))
	table.insert(state.connections, car:GetAttributeChangedSignal("RoofColour"):Connect(function()
		paint(state)
	end))
	-- Somebody gets in or out: that side's door swings.
	for _, seat in car:GetDescendants() do
		if seat:IsA("VehicleSeat") or (seat:IsA("Seat") and seat.Name == "PassengerSeat") then
			table.insert(state.connections, (seat :: any):GetPropertyChangedSignal("Occupant"):Connect(function()
				state[if seat:IsA("VehicleSeat") then "doorLUntil" else "doorRUntil"] = os.clock() + 1.1
			end))
		end
	end
end

------------------------------------------------------------------------------------------------
-- Every frame

local function motion(state: State, dt: number, mine: boolean)
	local body, car = state.body, state.car
	local velocity = body.CFrame:VectorToObjectSpace(body.AssemblyLinearVelocity)
	local forward = -velocity.Z
	state.accel += (math.clamp((forward - state.forward) / dt, -250, 250) - state.accel) * math.min(dt * 8, 1)
	state.forward = forward
	state.lateral += (math.clamp(body.AssemblyAngularVelocity.Y * forward, -250, 250) - state.lateral) * math.min(dt * 8, 1)

	-- Eased off for your own inside views (as CarBodyMotion does) and in a wreck.
	local camera = workspace.CurrentCamera
	local inside = mine and camera ~= nil and (camera.CFrame.Position - body.Position).Magnitude < body.Size.Z * 0.5
	local wrecked = car:GetAttribute(Contract.Attributes.Wrecked) == true
	state.amount += ((if inside or wrecked then 0 else 1) - state.amount) * math.min(dt * 6, 1)

	if (tonumber(car:GetAttribute("AirTime")) or 0) > 0 then
		state.airborne = true
		state.fall = math.max(-body.AssemblyLinearVelocity.Y, 0)
	elseif state.airborne then
		state.airborne = false
		local fall = math.min(state.fall, B.MaxLandingSpeed)
		state.heaveV -= fall * B.LandingKick * 4
		state.pitchV -= fall * B.LandingKick * 0.6
		car:SetAttribute("LandingImpact", math.floor(fall)) -- for CameraShake
	end
	local pitchTo = if state.airborne then 0 else math.clamp(state.accel * B.PitchPerAccel, -B.MaxPitchDeg, B.MaxPitchDeg)
	local rollTo = if state.airborne then 0 else math.clamp(-state.lateral * B.RollPerAccel, -B.MaxRollDeg, B.MaxRollDeg)
	state.pitch, state.pitchV = CarPhysicsMath.springStep(state.pitch, state.pitchV, pitchTo, B.Stiffness, B.Damping, dt)
	state.roll, state.rollV = CarPhysicsMath.springStep(state.roll, state.rollV, rollTo, B.Stiffness, B.Damping, dt)
	state.heave, state.heaveV = CarPhysicsMath.springStep(state.heave, state.heaveV, 0, B.Stiffness, B.Damping, dt)
	state.heave = math.clamp(state.heave, -B.MaxHeave, B.MaxHeave)
	return forward
end

local function wheels(state: State, dt: number, forward: number)
	local rig, car, body = state.rig, state.car, state.body
	local input = car:GetAttribute("SteerInput")
	local lock = math.rad(rig.SteerDeg)
	if typeof(input) == "number" then
		state.yaw = -math.clamp(input, -1, 1) * lock
	else
		-- Other players' cars: worked out from how the car is turning.
		local to = if math.abs(forward) > 2 then math.clamp(math.atan(body.AssemblyAngularVelocity.Y * rig.WheelBase / forward), -lock, lock) else 0
		state.yaw += (to - state.yaw) * math.min(dt * 9, 1)
	end
	state.spin = (state.spin - forward * dt / rig.TyreRadius) % (math.pi * 2)

	local travels = {}
	for corner in rig.Wheels do
		local at = rig.Pivots["Wheel_" .. corner].At
		table.insert(travels, RigMath.travel(at.X, at.Z, state.heave, state.pitch, state.roll))
	end
	state.keep = RigMath.release(state.keep, RigMath.keep(RigMath.worst(travels), rig.StopMax), dt, rig.StopRelease)
	local k = state.keep * state.amount
	local heave, pitch, roll = state.heave * k, state.pitch * k, state.roll * k

	local frame: Carrier = state.carriers.Frame
	local tilt = state.origin * CFrame.new(0, heave, 0) * CFrame.Angles(math.rad(pitch), 0, math.rad(roll))
	frame.weld.C0 = tilt
	state.tilt = tilt

	for corner in rig.Wheels do
		local at = rig.Pivots["Wheel_" .. corner].At
		local side = math.sign(at.X)
		local front = string.sub(corner, 1, 1) == "F"
		local yaw = if front then state.yaw else 0
		local travel = RigMath.travel(at.X, at.Z, heave, pitch, roll)
		local inset = math.max(
			RigMath.inset(if front then rig.Inset.Front else rig.Inset.Rear, rig.TravelStep, travel, math.deg(yaw), side < 0),
			RigMath.rollInset(travel, roll, rig.RollInset, rig.RollFade)
		)
		local lean = math.rad(RigMath.lean(inset, rig.LeanDegPerStud, rig.LeanMaxDeg))
		local hub = Vector3.new(at.X - side * rig.HubInset, at.Y, at.Z)
		local pose = state.origin
			* CFrame.new(hub - Vector3.new(side * inset, 0, 0))
			* CFrame.Angles(0, 0, side * lean)
			* CFrame.Angles(0, yaw, 0)
			* CFrame.new(at - hub)
		state.carriers["Hub_" .. corner].weld.C0 = pose
		state.carriers["Roll_" .. corner].weld.C0 = pose * CFrame.Angles(state.spin, 0, 0)
	end
end

local function swing(state: State, name: string, angle: number)
	local pivot = state.rig.Pivots["Hinge_" .. name] or state.rig.Pivots[name]
	state.carriers[name].weld.C0 = state.tilt * CFrame.new(pivot.At) * CFrame.fromAxisAngle(pivot.Axis.Unit, angle)
end

local function doors(state: State, dt: number)
	local rig, now = state.rig, os.clock()
	for _, side in { "L", "R" } do
		local key = "door" .. side
		local to = if now < (state[key .. "Until"] or 0) then 1 else 0
		state[key] = math.clamp(state[key] + math.sign(to - state[key]) * dt / DOOR_TIME, 0, 1)
		swing(state, "Door_" .. side, math.rad(rig.DoorDeg["Door_" .. side]) * math.sign(rig.Pivots["Hinge_Door_" .. side].Axis.Y) * smooth(state[key]))
	end
	local hatch = if state.car:GetAttribute("RigHatch") == true and math.abs(state.forward) < 12 then 1 else 0
	state.hatch = math.clamp(state.hatch + math.sign(hatch - state.hatch) * dt / (DOOR_TIME * 1.6), 0, 1)
	swing(state, "Hatch", math.rad(rig.DoorDeg.Hatch) * smooth(state.hatch))
end

local function lamps(state: State, mine: boolean, distance: number)
	local car, lights = state.car, state.lights
	local ok = car:GetAttribute("LightsBroken") ~= true and car:GetAttribute(Contract.Attributes.Wrecked) ~= true
	local on = ok and car:GetAttribute("EngineOff") ~= true and car:GetAttribute("Parked") ~= true
	-- LampsOn: fog, rain or the tunnel by day (Abdur/Client/CarLamps).
	local night = Lighting:GetAttribute("IsNight") == true or car:GetAttribute("LampsOn") == true
	local braking = car:GetAttribute("Braking")
	if braking == nil then
		braking = state.accel < -22 and state.forward > 3 -- other players' pedals aren't sent
	end
	if BrakeColour.Previewing(car) then
		braking = true -- choosing a brake light colour in the tuning shop
	end
	local signal = tonumber(car:GetAttribute("RigSignal")) or 0
	local wrecked = car:GetAttribute(Contract.Attributes.Wrecked) == true and car:GetAttribute("LightsBroken") ~= true
	if wrecked then
		signal = 2 -- hazards
	end
	local blink = RigLights.blink(os.clock())
	lights:Beams(if distance < BEAM_RANGE or mine then state.carriers.Frame.part else nil, mine)
	lights:Set("DRL", on)
	lights:Set("Low", on and night)
	lights:Set("High", on and night and mine and state.forward > HIGH_BEAM_SPEED)
	lights:Set("Running", on and night)
	lights:Set("Brake", ok and braking == true)
	lights:Set("Brake3", ok and braking == true)
	lights:Set("Reverse", on and state.forward < -1.5)
	lights:Set("Left", (ok or wrecked) and blink and (signal == -1 or signal == 2))
	lights:Set("Right", (ok or wrecked) and blink and (signal == 1 or signal == 2))
end

local COMPASS = { "N", "NE", "E", "SE", "S", "SW", "W", "NW" }

local function cockpit(state: State, dt: number, seated: boolean)
	local rig, car = state.rig, state.car
	local C = rig.Cockpit
	if not seated then
		if state.cockpit then
			state.cockpit.cabin:Destroy()
			state.cockpit.mirrors:Destroy()
			for _, screen in state.cockpit.screens do
				screen.Gui:Destroy()
			end
			state.cockpit = nil
		end
		return
	end
	if not state.cockpit then
		local cluster, screen = car:FindFirstChild(C.Cluster), car:FindFirstChild(C.Screen)
		if not cluster or not screen then
			return
		end
		state.cockpit = {
			cabin = RigCabin.new(car, rig, state.carriers.Frame.part),
			mirrors = RigMirrors.new(car, rig, state.carriers.Frame.part),
			screens = {
				RigCluster.new(cluster, (Enum.NormalId :: any)[C.ClusterFace]),
				RigScreen.new(screen, (Enum.NormalId :: any)[C.ScreenFace]),
			},
			t = 0,
		}
	end

	-- Moving controls.
	local throttle = math.max(tonumber(car:GetAttribute("Throttle")) or 0, 0)
	local braking = car:GetAttribute("Braking") == true
	local rpm = math.clamp(tonumber(car:GetAttribute("RpmFraction")) or 0, 0, 1)
	local gear = tostring(car:GetAttribute("Gear") or "N")
	local shifted = os.clock() - (tonumber(car:GetAttribute("ShiftedAt")) or 0)
	local clutch = if shifted < 0.28 then math.sin(math.clamp(shifted / 0.28, 0, 1) * math.pi) else 0
	local ease = math.min(dt * 14, 1)
	state.throttle += (throttle * (1 - clutch) - state.throttle) * ease
	state.brake += ((if braking then 1 else 0) - state.brake) * ease
	state.handbrake += ((if UserInputService:IsKeyDown(Enum.KeyCode.Space) or car:GetAttribute("Parked") == true then 1 else 0) - state.handbrake) * ease
	state.boost += (throttle * rpm - state.boost) * math.min(dt * 3, 1)
	swing(state, "SteeringWheel", state.yaw / math.rad(rig.SteerDeg) * math.rad(C.WheelTurnDeg))
	local pedal = math.rad(C.PedalDeg)
	swing(state, "PedalThrottle", -state.throttle * pedal)
	swing(state, "PedalBrake", -state.brake * pedal)
	swing(state, "PedalClutch", -clutch * pedal)
	swing(state, "Handbrake", -state.handbrake * math.rad(C.HandbrakeDeg))
	-- Shifter: odd gears forward, even back; gates left to right.
	local n = tonumber(string.match(gear, "%d+"))
	local to = if n then Vector2.new((math.ceil(math.min(n, 6) / 2) - 2) * 0.6, if n % 2 == 1 then 1 else -1) elseif gear == "R" then Vector2.new(1, -1) else Vector2.zero
	state.shift = state.shift:Lerp(to * (1 - clutch * 0.7), ease)
	local shiftAt = rig.Pivots.Shifter.At
	state.carriers.Shifter.weld.C0 = state.tilt * CFrame.new(shiftAt) * CFrame.Angles(-state.shift.Y * math.rad(C.ShiftDeg), 0, -state.shift.X * math.rad(C.ShiftDeg))
	-- Small gauges: boost, turbo speed, battery.
	local sweep = math.rad(C.NeedleSweepDeg)
	local volts = if car:GetAttribute("EngineOff") == true then 0.42 else 0.62 + 0.02 * math.sin(os.clock() * 2)
	for i, v in { state.boost, math.clamp(state.boost * 0.6 + rpm * 0.4, 0, 1), volts } do
		swing(state, "Needle" .. i, (1 - v) * sweep)
	end

	local panel = state.cockpit
	-- The dash reads the same eased speed as the on-screen speedometer (Abdur/Client/Hud), so the
	-- two never disagree.
	local body = car.PrimaryPart
	local velocity = if body then body.AssemblyLinearVelocity else Vector3.zero
	local real = DriveHook.dial or Contract.Units.StudsPerSecondToMph(Vector3.new(velocity.X, 0, velocity.Z).Magnitude)
	panel.mph = (panel.mph or real) + (real - (panel.mph or real)) * math.min(dt * 12, 1)
	if math.abs(real - panel.mph) < 0.5 then
		panel.mph = real
	end
	panel.mirrors:Update(panel.cabin:Inside(), panel.cabin.Night)
	panel.t += dt
	if panel.t < COCKPIT_RATE then
		return
	end
	local step = panel.t
	panel.t = 0
	local night = Lighting:GetAttribute("IsNight") == true
	local nitro = tonumber(car:GetAttribute("Nitro")) or 0
	local active = car:GetAttribute("NitroActive") == true
	panel.cabin:Update(step, night, active, nitro)
	local signal = tonumber(car:GetAttribute("RigSignal")) or 0
	local blink = RigLights.blink(os.clock())
	local damage = math.clamp((tonumber(car:GetAttribute("Damage")) or 0), 0, 1)
	local mph = panel.mph
	panel.screens[1]:Update({
		Mph = mph, Rpm = rpm, Redline = C.Redline, Gear = gear, Nitro = nitro, Boost = state.boost,
		Left = blink and (signal == -1 or signal == 2), Right = blink and (signal == 1 or signal == 2),
		Warn = if car:GetAttribute("LightsBroken") == true
			then "LIGHTS"
			elseif damage > 0.7 then "ENGINE"
			elseif car:GetAttribute("AbsActive") == true then "ABS"
			elseif state.handbrake > 0.5 then "BRAKE"
			else nil,
	})
	local look = state.body.CFrame.LookVector
	local on, colour = RigCabin.Choice()
	local hour = Lighting.ClockTime
	panel.screens[2]:Update({
		Name = tostring((CarConfig :: any).Vehicles and (CarConfig :: any).Vehicles[car:GetAttribute("VehicleId")] and (CarConfig :: any).Vehicles[car:GetAttribute("VehicleId")].Name or ""),
		Mode = string.upper(tostring(car:GetAttribute("Transmission") or "Auto")),
		Nitro = nitro, Health = 1 - damage,
		Time = string.format("%02d:%02d", math.floor(hour), math.floor(hour % 1 * 60)),
		Heading = COMPASS[math.floor((math.deg(math.atan2(look.X, -look.Z)) % 360) / 45 + 0.5) % 8 + 1],
		Ambient = if on then colour else nil,
	})
end

RunService:BindToRenderStep("NafisCarRig", Enum.RenderPriority.Camera.Value - 1, function(dt)
	if DriveHook.frozen then
		return -- a freeze frame: wheels, springs and dials hold too
	end
	if dt <= 0 then
		return
	end
	local camera = workspace.CurrentCamera
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	for car, state in cars do
		if not car.Parent or not state.body.Parent then
			remove(car)
			continue
		end
		local mine = car:GetAttribute(Contract.Attributes.OwnerUserId) == player.UserId
		local distance = if camera then (camera.CFrame.Position - state.body.Position).Magnitude else 0
		if not mine and distance > FAR then
			state.lights:Beams(nil, false)
			continue
		end
		local forward = motion(state, dt, mine)
		wheels(state, dt, forward)
		doors(state, dt)
		lamps(state, mine, distance)
		cockpit(state, dt, mine and seat ~= nil and seat:IsDescendantOf(car))
	end
end)

------------------------------------------------------------------------------------------------
-- Which cars, and the driver's switches

local TAG = Contract.Tags.PlayerCar
local function try(car: Instance)
	-- The skin's welds can arrive a moment after the tag.
	for _ = 1, 40 do
		if cars[car :: Model] or not car.Parent then
			return
		end
		build(car)
		task.wait(0.25)
	end
end
CollectionService:GetInstanceAddedSignal(TAG):Connect(function(car)
	task.spawn(try, car)
end)
CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(car)
	remove(car :: Model)
end)
for _, car in CollectionService:GetTagged(TAG) do
	task.spawn(try, car)
end

local function myRig(): (Model?, State?)
	local car = Contract.GetPlayerCar(player)
	return car, car and cars[car]
end

local function press(on: boolean)
	player:SetAttribute("CockpitNitro", on or nil) -- Client/CarController burns nitro while this is set
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	local car, state = myRig()
	if not car or not state or not state.cockpit then
		return
	end
	local remote = ReplicatedStorage.Nafis.Remotes:FindFirstChild("Nafis_CarRig")
	local signal = tonumber(car:GetAttribute("RigSignal")) or 0
	local key = input.KeyCode
	if remote and remote:IsA("RemoteEvent") then
		if key == Enum.KeyCode.Z then
			remote:FireServer("Signal", if signal == -1 then 0 else -1)
		elseif key == Enum.KeyCode.X then
			remote:FireServer("Signal", if signal == 1 then 0 else 1)
		elseif key == Enum.KeyCode.Y then
			remote:FireServer("Signal", if signal == 2 then 0 else 2)
		elseif key == Enum.KeyCode.O then
			remote:FireServer("Hatch", car:GetAttribute("RigHatch") ~= true)
		end
	end
	if key == Enum.KeyCode.U then
		RigCabin.Next()
	elseif input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		-- The N2O button on the steering wheel can be pressed.
		local camera = workspace.CurrentCamera
		local button = car:FindFirstChild(state.rig.Cockpit.NitroButton)
		if camera and button and button:IsA("BasePart") and (camera.CFrame.Position - button.Position).Magnitude < 5 then
			local at, visible = camera:WorldToViewportPoint(button.Position)
			local ray = camera:ViewportPointToRay(at.X, at.Y)
			local pointer = UserInputService:GetMouseLocation()
			local size = button.Size.Magnitude / math.max((button.Position - ray.Origin).Magnitude, 0.1) * camera.ViewportSize.Y
			if visible and (Vector2.new(at.X, at.Y) - pointer).Magnitude < math.max(size, 26) then
				press(true)
			end
		end
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		press(false)
	end
end)
