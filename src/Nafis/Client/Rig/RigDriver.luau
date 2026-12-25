--!strict
-- The driver as an actor: the player's own avatar (a copy on this client, R15 or R6), sized to the
-- car, sitting in it like a person. Both hands on the wheel and moving with it, a foot on the
-- pedals, weight thrown about by the car, breath, blinks, a face where the avatar has one, and
-- short pieces of acting on top (Clips). It only looks: nothing here touches driving or the camera.
--    local driver = RigDriver.new(car, rig, character)   -- nil if the car or the avatar can't
--    driver:Do("mirror")          a glance, a flinch, a gear change ... (Clips, below)
--    driver.mood.fear = 1         slower things, 0..1: fear, focus, relief, defeat
--    driver.nerve = 0.4           how far it has got to them: 0 = has done this a hundred times, 1 = nearly
--                                 lost it. It shows in breath, eyes and shoulders, never as shouting
--    driver.calm = 1              holding it together for this one moment
--    driver.playing = true        somebody is driving (not a scene): the head is out of their way
--    driver:Look(Vector3 | nil)   keep looking at this place in the world
--    driver:Destroy()
-- A car can have one if its rig (Shared/Rigs) has a `Driver` table.
local RunService = game:GetService("RunService")

local RigDriver = {}
RigDriver.__index = RigDriver

local V3, CF = Vector3.new, CFrame.new
local rad, sin, clamp = math.rad, math.sin, math.clamp

type Channels = { [string]: number }

-- What the acting can move. Speed = how quickly that part of a body answers (per second).
local SPEED: Channels = {
	yaw = 13, pitch = 13, roll = 8, eyeX = 34, eyeY = 34, lean = 7, side = 7, twist = 7, shrug = 9, sink = 4,
	left = 10, right = 12, leftX = 12, leftY = 12, leftZ = 12, rightX = 14, rightY = 14, rightZ = 14,
	brow = 14, frown = 12, wide = 20, squint = 12, jaw = 14, press = 12, stretch = 14, smile = 7, sad = 5, shut = 40, gripL = 11, gripR = 11, strike = 34,
}

local function bump(t: number, from: number, up: number, hold: number, down: number): number -- 0 .. 1 .. 0
	if t < from then
		return 0
	elseif t < from + up then
		local k = (t - from) / up
		return k * k * (3 - 2 * k)
	elseif t < from + up + hold then
		return 1
	end
	local k = clamp((t - from - up - hold) / down, 0, 1)
	return 1 - k * k * (3 - 2 * k)
end

-- Each clip: seconds, and what it asks for at time t. Angles in degrees, right / up / back = +.
-- `side` (-1 left, 1 right) and `k` (how strongly) come from whoever calls it.
local Clips: { [string]: { length: number, at: (number, number, number, any) -> Channels } } = {
	-- Eyes first, the head after them, and straight back to the road.
	mirror = { length = 0.95, at = function(t, _side, k)
		local e, h = bump(t, 0, 0.08, 0.5, 0.12), bump(t, 0.07, 0.16, 0.36, 0.24)
		return { eyeX = 0.8 * e, eyeY = 0.45 * e, yaw = 25 * h * k, pitch = 7 * h, brow = 0.35 * h }
	end },
	glance = { length = 0.85, at = function(t, side, k)
		local e, h = bump(t, 0, 0.07, 0.42, 0.12), bump(t, 0.05, 0.15, 0.3, 0.24)
		return { eyeX = 0.9 * e * side, yaw = 42 * h * side * k, pitch = -2 * h, wide = 0.3 * h, twist = 5 * h * side }
	end },
	flinch = { length = 0.9, at = function(t, side, k)
		local a, b = bump(t, 0, 0.05, 0.1, 0.45), bump(t, 0, 0.06, 0.05, 0.3)
		return { shrug = 0.9 * a * k, yaw = -13 * b * side * k, roll = -7 * b * side * k, lean = 3 * a * k, shut = 0.8 * bump(t, 0.02, 0.04, 0.05, 0.1), stretch = 0.6 * a * k, wide = 0.6 * bump(t, 0.18, 0.08, 0.2, 0.3) }
	end },
	brace = { length = 1.3, at = function(t, _side, k)
		local a = bump(t, 0, 0.06, 0.35, 0.8)
		return { shrug = a * k, lean = 9 * a * k, pitch = -9 * a * k, shut = 0.9 * bump(t, 0.02, 0.05, 0.16, 0.15), stretch = 0.9 * a, jaw = 0.25 * a }
	end },
	-- The hand leaves the wheel, pulls, and is back before the next gear needs it.
	shift = { length = 0.62, at = function(t)
		return { right = bump(t, 0, 0.17, 0.14, 0.24), side = 2 * bump(t, 0.05, 0.12, 0.1, 0.25) }
	end },
	nitro = { length = 1.7, at = function(t, _side, k)
		local a = bump(t, 0.3, 0.1, 0.7, 0.6)
		return { right = bump(t, 0, 0.14, 0.24, 0.3), rightX = 1, rightZ = bump(t, 0.14, 0.06, 0.16, 0.1), pitch = -10 * bump(t, 0, 0.1, 0.1, 0.12) + 5 * a, lean = 8 * a * k, wide = 0.7 * a, stretch = 0.35 * a, smile = 0.5 * a, press = 0.5 * bump(t, 0, 0.08, 0.14, 0.1) }
	end },
	press = { length = 1.1, at = function(t) -- the hand goes to the button and waits there
		return { right = bump(t, 0, 0.2, 0.75, 0.15), rightX = 1, rightZ = 1.9 * bump(t, 0.5, 0.07, 0.42, 0.1), press = 0.6, frown = 0.4 }
	end },
	-- Left, right, behind: is there any way out?
	search = { length = 2.7, at = function(t, side)
		local a, b, c = bump(t, 0, 0.16, 0.42, 0.18), bump(t, 0.72, 0.2, 0.46, 0.2), bump(t, 1.6, 0.18, 0.4, 0.4)
		local yaw = (-58 * a + 62 * b - 30 * c) * -side
		return { yaw = yaw, eyeX = clamp(yaw / 45, -1, 1), twist = yaw * 0.16, pitch = 3 * c, shrug = 0.35, wide = 0.7, jaw = 0.2, brow = 0.5 }
	end },
	mirrors = { length = 3.3, at = function(t) -- all three, taking their time
		local a, b, c = bump(t, 0, 0.3, 0.55, 0.3), bump(t, 0.95, 0.25, 0.5, 0.3), bump(t, 1.9, 0.35, 0.5, 0.5)
		local yaw = 24 * a - 44 * b + 50 * c
		return { yaw = yaw, eyeX = clamp(yaw / 40, -1, 1), pitch = 6 * a, brow = 0.3 * a }
	end },
	exhale = { length = 2.6, at = function(t)
		local up, out = bump(t, 0, 0.55, 0.1, 0.5), bump(t, 0.7, 0.7, 0.6, 0.6)
		return { shrug = 0.45 * up - 0.4 * out, lean = 2.5 * up + 2 * out, pitch = 3 * up - 6 * out, jaw = 0.3 * out, shut = 0.75 * out, smile = 0.25 * out }
	end },
	-- Small things, done without thinking: fingers opening and closing on the rim, shoulders set again.
	grip = { length = 1.15, at = function(t, side, k)
		local a, b = bump(t, 0, 0.2, 0.12, 0.25), bump(t, 0.42, 0.2, 0.1, 0.3)
		return { gripL = (if side < 0 then a else b) * k, gripR = (if side < 0 then b else a) * k, shrug = 0.1 * (a + b), press = 0.25 * (a + b) }
	end },
	settle = { length = 2.1, at = function(t, _side, k)
		local up, down = bump(t, 0, 0.45, 0.05, 0.4), bump(t, 0.6, 0.45, 0.4, 0.6)
		return { shrug = (0.3 * up - 0.3 * down) * k, lean = 2.2 * down * k, roll = -4 * bump(t, 0.25, 0.4, 0.15, 0.5) * k, pitch = 1.5 * down }
	end },
	-- What gets out, and it is not much: a word through the teeth, a breath, half a smile, a small no.
	mutter = { length = 1.1, at = function(t, _side, k)
		local a = bump(t, 0.05, 0.12, 0.4, 0.4)
		return { press = 0.5 * a * k, frown = 0.45 * a, pitch = -2.5 * a * k, yaw = 3 * sin(t * 6) * a * k }
	end },
	blow = { length = 1.5, at = function(t, _side, k)
		local up, out = bump(t, 0, 0.3, 0.02, 0.25), bump(t, 0.34, 0.25, 0.35, 0.5)
		return { shrug = (0.3 * up - 0.3 * out) * k, jaw = 0.16 * out * k, lean = 1.6 * out * k, pitch = -2 * out * k, shut = 0.35 * bump(t, 0.4, 0.1, 0.12, 0.2) }
	end },
	smirk = { length = 1.6, at = function(t, _side, k)
		local a = bump(t, 0.1, 0.3, 0.6, 0.6)
		return { smile = 0.45 * a * k, roll = 2.5 * a * k, pitch = 1.5 * a * k, squint = 0.25 * a }
	end },
	no = { length = 2.4, at = function(t, _side, k) -- this is not happening
		local a = bump(t, 0.1, 0.5, 1.1, 0.7)
		return { yaw = 8 * sin(t * 4.4) * a * k, pitch = -4 * a, brow = 0.55 * a, jaw = 0.1 * a, lean = 2 * a, shrug = -0.15 * a }
	end },
	strike = { length = 1.5, at = function(t, _side, k) -- the heel of the hand on the wheel, twice, the second one tired
		local a, b = bump(t, 0, 0.17, 0.03, 0.06), bump(t, 0.42, 0.16, 0.02, 0.07)
		local hit, again = bump(t, 0.24, 0.03, 0.02, 0.22), bump(t, 0.66, 0.03, 0.02, 0.3)
		return { strike = (a + 0.6 * b) * k, lean = (2.5 * a - 5 * hit - 3 * again) * k, pitch = (3 * a - 9 * hit - 6 * again) * k, shut = 0.9 * hit, stretch = 0.4 * (a + hit), press = 0.7 * hit, shrug = 0.35 * a, frown = 0.7 }
	end },
	-- The noise is put away: one breath, jaw shut, eyes on the road.
	compose = { length = 0.9, at = function(t)
		local a = bump(t, 0, 0.18, 0.3, 0.4)
		return { shut = 0.9 * bump(t, 0.02, 0.06, 0.08, 0.1), press = a, shrug = -0.3 * a, pitch = -2 * a, frown = 0.5 * a, lean = -1.5 * a }
	end },
	-- An arm up against the light.
	shield = { length = 2.9, at = function(t)
		local a, b = bump(t, 0.06, 0.2, 1.7, 0.8), bump(t, 0, 0.07, 1.3, 0.6)
		return { left = a, leftX = 0.22, leftY = 1, leftZ = 1, yaw = 9 * b, pitch = -11 * b, roll = 6 * b, squint = b, shut = 0.35 * b, stretch = 0.5 * b, shrug = 0.6 * b, lean = 5 * b }
	end },
	letgo = { length = 1e9, at = function(t) -- the hands come off the wheel and stay off
		return { left = bump(t, 0.2, 0.9, 1e9, 1), right = bump(t, 0, 0.8, 1e9, 1), leftY = -1, rightY = -1, rightX = 0 }
	end },
	bow = { length = 1e9, at = function(t) -- a last look at the roof, and then the head goes down and stays there
		local back, down = bump(t, 0, 0.55, 0.25, 0.8), bump(t, 0.8, 1.5, 1e9, 1)
		return { pitch = 15 * back - 27 * down, lean = 4 * back - 9 * down, shrug = -0.35 * down, shut = math.max(0.9 * bump(t, 0.35, 0.2, 0.3, 0.2), down), sad = down, jaw = 0.1 * back }
	end },
	fight = { length = 1.6, at = function(t) -- the wheel pulls, and they pull back
		local s = sin(t * 19) * bump(t, 0, 0.1, 0.9, 0.6)
		return { side = 5 * s, roll = -4 * s, twist = 4 * s, shrug = 0.7 * bump(t, 0, 0.1, 0.9, 0.6), press = 1, frown = 0.8, wide = 0.5 }
	end },
}
RigDriver.Clips = Clips

local FACE: { [string]: { string } } = {
	brow = { "LeftOuterBrowRaiser", "RightOuterBrowRaiser", "LeftInnerBrowRaiser", "RightInnerBrowRaiser" },
	frown = { "LeftBrowLowerer", "RightBrowLowerer", "Corrugator" },
	wide = { "LeftEyeUpperLidRaiser", "RightEyeUpperLidRaiser" },
	squint = { "LeftCheekRaiser", "RightCheekRaiser" },
	jaw = { "JawDrop" },
	press = { "LipPresser" },
	stretch = { "LeftLipStretcher", "RightLipStretcher" },
	smile = { "LeftLipCornerPuller", "RightLipCornerPuller" },
	sad = { "LeftLipCornerDown", "RightLipCornerDown" },
	shut = { "LeftEyeClosed", "RightEyeClosed" },
}

-- A copy of the avatar with nothing alive in it, in its own proportions at the given scale.
local function copy(character: Model): (Model?, Humanoid?)
	local was = character.Archivable
	character.Archivable = true
	local double = character:Clone()
	character.Archivable = was
	if not double then
		return nil, nil
	end
	double.Name = "RigDriver"
	for _, d in double:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("Sound") or d:IsA("ForceField") or d:IsA("BillboardGui") or d:IsA("NoCollisionConstraint") or d:IsA("BallSocketConstraint") or d:IsA("HingeConstraint") or d:IsA("Tool") or d:IsA("BodyMover") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.CanCollide, d.CanTouch, d.CanQuery, d.Massless, d.Anchored = false, false, false, true, false
			d.LocalTransparencyModifier = 0
		end
	end
	for name in double:GetAttributes() do
		double:SetAttribute(name, nil)
	end
	for _, tag in double:GetTags() do
		double:RemoveTag(tag)
	end
	local humanoid = double:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.EvaluateStateMachine, humanoid.RequiresNeck, humanoid.BreakJointsOnDeath = false, false, false
		humanoid.DisplayDistanceType, humanoid.HealthDisplayType = Enum.HumanoidDisplayDistanceType.None, Enum.HumanoidHealthDisplayType.AlwaysOff
		local animator = humanoid:FindFirstChildOfClass("Animator")
		if animator then
			animator:Destroy()
		end
	end
	return double, humanoid
end

-- A joint is { a = where it sits on the first part, b = on the second } (positions only).
type Joint = { a: Vector3, b: Vector3, motor: Motor6D }

function RigDriver.new(car: Model, rig: any, character: Model): any
	local D = rig and rig.Driver
	local folder = car:FindFirstChild("RigLocal")
	local frame = folder and folder:FindFirstChild("RigFrame")
	local wheel = folder and folder:FindFirstChild("RigSteeringWheel")
	if not D or not frame or not wheel or not frame:IsA("BasePart") or not wheel:IsA("BasePart") then
		return nil
	end
	local double, humanoid = copy(character)
	if not double or not humanoid then
		return nil
	end
	local r15 = humanoid.RigType == Enum.HumanoidRigType.R15
	local function part(name: string): BasePart
		return double:FindFirstChild(name) :: BasePart
	end
	local need = if r15
		then { "HumanoidRootPart", "LowerTorso", "UpperTorso", "Head", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot" }
		else { "HumanoidRootPart", "Torso", "Head", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }
	for _, name in need do
		if not part(name) then
			double:Destroy()
			return nil
		end
	end
	double:ScaleTo(1)

	-- The joints, by place. Whatever held the body together (constraints or motors) goes.
	local function sites(): { [string]: { a: Vector3, b: Vector3, p0: BasePart, p1: BasePart } }
		local out: any = {}
		for _, d in double:GetDescendants() do
			if d:IsA("Motor6D") and d.Part0 and d.Part1 then
				out[d.Part1.Name] = { a = d.C0.Position, b = d.C1.Position, p0 = d.Part0, p1 = d.Part1 }
			elseif d.ClassName == "AnimationConstraint" and (d :: any).Attachment0 and (d :: any).Attachment1 then
				local a, b = (d :: any).Attachment0, (d :: any).Attachment1
				out[b.Parent.Name] = { a = a.Position, b = b.Position, p0 = a.Parent, p1 = b.Parent }
			end
		end
		return out
	end
	local at1 = sites()
	local torso = if r15 then "UpperTorso" else "Torso"
	local armName = if r15 then "UpperArm" else " Arm"
	for _, name in need do
		if name ~= "HumanoidRootPart" and not at1[name] then
			double:Destroy()
			return nil
		end
	end

	-- How big: eyes at the car's eye line, shoulders between the door and the console.
	local neck, headB = at1.Head.a, at1.Head.b
	local seated = if r15
		then (at1.UpperTorso.a - at1.UpperTorso.b + neck - headB).Y - at1.LeftUpperLeg.a.Y
		else (neck - headB).Y + part("Torso").Size.Y / 2
	local half = math.abs(at1["Left" .. armName].a.X - at1["Left" .. armName].b.X) + part("Left" .. armName).Size.X / 2
	local scale = math.min((D.HeadY - D.Hip.Y) / math.max(seated, 0.5), (D.HalfWidth + 0.1) / math.max(half, 0.4))
	double:ScaleTo(scale)
	local J: { [string]: Joint } = {}
	local at = sites()

	local self: any = setmetatable({
		car = car, rig = rig, D = D, frame = frame, wheel = wheel, model = double, humanoid = humanoid, r15 = r15, scale = scale,
		mood = { fear = 0, focus = 0, relief = 0, defeat = 0 }, now = {}, want = {}, clips = {}, face = {}, looking = nil,
		t = math.random() * 10, blinkAt = 1, forward = 0, accel = 0, lateral = 0, pushV = 0, push = 0, swayV = 0, sway = 0, throttle = 0, brake = 0, handbrake = 0,
		shifted = car:GetAttribute("ShiftedAt"), real = {}, headParts = {}, chest = {}, character = character, visible = true, shake = 0,
	}, RigDriver)
	for name in SPEED do
		self.now[name] = 0
	end

	-- Hats, hair, wings: held by plain welds; what does not fit under a car's roof shrinks until it does.
	for _, item in double:GetChildren() do
		local handle = item:IsA("Accoutrement") and item:FindFirstChild("Handle")
		if handle and handle:IsA("BasePart") and not handle:FindFirstChildOfClass("WrapLayer") then
			local holder: BasePart?, offset: CFrame? = nil, nil
			for _, d in handle:GetDescendants() do
				if d:IsA("RigidConstraint") and d.Attachment0 and d.Attachment1 then
					local mine, theirs = d.Attachment0, d.Attachment1
					if mine.Parent ~= handle then
						mine, theirs = theirs, mine
					end
					holder, offset = theirs.Parent :: BasePart, theirs.CFrame * mine.CFrame:Inverse()
				elseif d:IsA("Weld") and d.Part0 and d.Part1 then
					if d.Part1 == handle then
						holder, offset = d.Part0, d.C0 * d.C1:Inverse()
					else
						holder, offset = d.Part1, d.C1 * d.C0:Inverse()
					end
				end
			end
			if holder and offset then
				table.insert(self.real, { handle = handle, holder = holder, offset = offset })
			else
				item:Destroy()
			end
		end
	end
	for _, d in double:GetDescendants() do
		if d:IsA("JointInstance") or d:IsA("Constraint") or d:IsA("WeldConstraint") then
			d:Destroy()
		end
	end

	-- Arms and legs made for this seat: a block avatar's are short, so they grow to reach.
	local function grow(name: string, k: number, slim: number)
		local p = part(name)
		p.Size *= V3(slim, k, slim)
		at[name].b *= V3(1, k, 1)
		for _, other in at do
			if other.p0 == p then
				other.a *= V3(1, k, 1)
			end
		end
	end
	local rim = D.Wheel.Radius
	for _, s in { "Left", "Right" } do
		local sign = if s == "Left" then -1 else 1
		local slim = clamp(0.62 / math.max(part(s .. armName).Size.X, 0.01), 0.75, 1)
		local shoulderY = D.HeadY - (neck.Y - headB.Y - at1[s .. armName].a.Y) * scale
		local reach = (V3(D.Hip.X + sign * half * scale * 0.8, shoulderY, D.Hip.Z + 0.12) - (rig.Pivots.SteeringWheel.At + V3(sign * rim, 0, 0))).Magnitude
		if r15 then
			local a = (at[s .. "UpperArm"].b - at[s .. "LowerArm"].a).Y
			local b = (at[s .. "LowerArm"].b - at[s .. "Hand"].a).Y + math.abs(at[s .. "Hand"].b.Y)
			local k = clamp(reach / (0.88 * (a + b)), 0.9, 1.45)
			grow(s .. "UpperArm", k, slim)
			grow(s .. "LowerArm", k, slim)
			grow(s .. "Hand", 1, slim)
			local c = (at[s .. "UpperLeg"].b - at[s .. "LowerLeg"].a).Y + (at[s .. "LowerLeg"].b - at[s .. "Foot"].a).Y
			local pedal = if s == "Left" then D.Rest else D.Throttle
			local m = clamp((pedal - D.Hip).Magnitude / (0.93 * c), 0.9, 2.3)
			for _, name in { "UpperLeg", "LowerLeg" } do
				grow(s .. name, m, clamp(0.56 / math.max(part(s .. name).Size.X, 0.01), 0.7, 1))
			end
			grow(s .. "Foot", 1, clamp(0.5 / math.max(part(s .. "Foot").Size.X, 0.01), 0.6, 1))
		else
			grow(s .. " Arm", clamp(reach / (at[s .. " Arm"].b.Y + part(s .. " Arm").Size.Y / 2) * 1.02, 0.8, 1.5), slim)
			grow(s .. " Leg", clamp((D.Throttle - D.Hip).Magnitude / part(s .. " Leg").Size.Y * 0.95, 0.8, 2), 0.8)
		end
	end
	for name, site in at do
		if site.p0 and site.p1 and double:IsAncestorOf(site.p1) and site.p1.Name ~= "Handle" then
			local motor = Instance.new("Motor6D")
			motor.Name, motor.Part0, motor.Part1, motor.C0, motor.C1 = name, site.p0, site.p1, CF(site.a), CF(site.b)
			motor.Parent = site.p1
			J[name] = { a = site.a, b = site.b, motor = motor }
		end
	end
	self.J, self.torso, self.armName, self.half = J, torso, armName, half * scale
	-- Shoulders in, so a square avatar is not in the door.
	self.squeeze = math.max(half * scale - D.HalfWidth, 0)

	local root = part("HumanoidRootPart")
	root.Transparency = 1
	double.PrimaryPart = root
	local seat = Instance.new("Weld")
	seat.Name, seat.Part0, seat.Part1, seat.Parent = "RigSeat", frame, root, root
	self.seat = seat

	-- Accessories against the roof, the doors and the seat, measured in the pose they are worn in.
	local headAt = CF(D.Hip.X, D.HeadY, D.Hip.Z)
	for _, r in self.real do
		local onHead = r.holder.Name == "Head"
		local rest = if onHead then headAt else CF(D.Hip.X, D.HeadY - 0.95 * scale * 1.4, D.Hip.Z)
		local function out(k: number): boolean
			local cf, h = rest * CF(r.offset.Position * (if onHead then 0.35 + 0.65 * k else k)) * r.offset.Rotation, r.handle.Size * k / 2
			for _, x in { -0.8, 0.8 } do
				for _, y in { -0.9, 0.9 } do
					for _, z in { -0.8, 0.8 } do
						local p = cf * V3(h.X * x, h.Y * y, h.Z * z)
						if p.Y > D.RoofY or p.X < D.Hip.X - D.HalfWidth - 0.1 or not onHead and (p.Z > D.BackZ or p.X > D.Hip.X + D.HalfWidth + 0.4) then
							return true
						end
					end
				end
			end
			return false
		end
		local k = 1
		while k > 0.45 and out(k) do
			k -= 0.05
		end
		if (k < 0.75 or out(k) or math.max(r.handle.Size.X, r.handle.Size.Z) * k > D.HalfWidth * 2) and not onHead then
			r.handle.Parent:Destroy() -- wings and auras don't wear a seatbelt
			continue
		end
		if k < 1 then
			r.offset = CF(r.offset.Position * (if onHead then 0.35 + 0.65 * k else k)) * r.offset.Rotation
			local mesh = r.handle:FindFirstChildOfClass("SpecialMesh")
			if mesh then
				mesh.Scale *= k
			end
			r.handle.Size *= k
		end
		local weld = Instance.new("Weld")
		weld.Name, weld.Part0, weld.Part1, weld.C0, weld.Parent = "RigWorn", r.holder, r.handle, r.offset, r.handle
		if onHead then
			table.insert(self.headParts, r.handle)
		end
	end
	for _, item in double:GetChildren() do -- brows and lashes that are fitted to the face
		local handle = item:IsA("Accoutrement") and item:FindFirstChild("Handle")
		if handle and handle:IsA("BasePart") and handle:FindFirstChildOfClass("WrapLayer") then
			handle.CFrame = part("Head").CFrame
			local weld = Instance.new("Weld")
			weld.Name, weld.Part0, weld.Part1, weld.Parent = "RigWorn", part("Head"), handle, handle
			if item:IsA("Accessory") and (item.AccessoryType == Enum.AccessoryType.Eyebrow or item.AccessoryType == Enum.AccessoryType.Eyelash) then
				table.insert(self.headParts, handle)
			else
				weld.Part0 = part(torso)
				table.insert(self.chest, handle)
			end
		end
	end
	table.insert(self.headParts, part("Head"))
	for _, name in { "UpperTorso", "LowerTorso", "Torso" } do
		local p = double:FindFirstChild(name)
		if p and p:IsA("BasePart") then
			table.insert(self.chest, p)
		end
	end
	for _, d in part("Head"):GetChildren() do
		if d:IsA("Decal") then
			table.insert(self.headParts, d)
		end
	end

	local controls = part("Head"):FindFirstChildOfClass("FaceControls")
	if controls then
		for channel, names in FACE do
			self.face[channel] = {}
			for _, name in names do
				if pcall(function()
					(controls :: any)[name] = 0
				end) then
					table.insert(self.face[channel], name)
				end
			end
		end
		self.controls = controls
	end

	-- The seated avatar itself steps aside for as long as this one plays.
	self.hidden = {}
	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") or d:IsA("Decal") then
			table.insert(self.hidden, d)
		end
	end
	self:Update(1 / 60)
	double.Parent = folder
	self.name = `NafisRigDriver{math.random(1, 1e6)}`
	RunService:BindToRenderStep(self.name, Enum.RenderPriority.Last.Value + 6, function(dt)
		self:Update(math.min(dt, 0.1) * (self.pace or 1))
	end)
	return self
end

-- A piece of acting. The same one is not started twice on top of itself.
function RigDriver.Do(self: any, name: string, side: number?, strength: number?)
	local clip = Clips[name]
	if not clip then
		return
	end
	for _, c in self.clips do
		if c.name == name and c.t < clip.length * 0.75 then
			return
		end
	end
	-- Nobody does it exactly the same way twice.
	table.insert(self.clips, { name = name, t = 0, pace = 0.92 + math.random() * 0.18, side = side or 1, k = (strength or 1) * (0.9 + math.random() * 0.2) })
	if self.heard then -- the voice (Cinema/Voice)
		task.spawn(self.heard, name, strength or 1, self.nerve or 0)
	end
end

function RigDriver.Stop(self: any, name: string?)
	for i = #self.clips, 1, -1 do
		if not name or self.clips[i].name == name then
			table.remove(self.clips, i)
		end
	end
end

function RigDriver.Playing(self: any, name: string?): boolean
	for _, c in self.clips do
		if not name or c.name == name then
			return true
		end
	end
	return false
end

function RigDriver.Look(self: any, at: Vector3?)
	self.looking = at
end

-- Two bones from `from` to `to`, bent towards `pole`: the two directions and the middle.
local function bend(from: Vector3, to: Vector3, a: number, b: number, pole: Vector3): (Vector3, Vector3, Vector3)
	local line = to - from
	local d = clamp(line.Magnitude, math.abs(a - b) + 0.02, (a + b) * 0.998)
	local dir = line.Unit
	local side = pole - dir * pole:Dot(dir)
	side = if side.Magnitude > 1e-3 then side.Unit else Vector3.yAxis
	local along = (a * a - b * b + d * d) / (2 * d)
	local mid = from + dir * along + side * math.sqrt(math.max(a * a - along * along, 0))
	return (mid - from).Unit, (from + dir * d - mid).Unit, side
end

-- A limb hangs along its own -Y; `front` is where its -Z looks.
local function limb(down: Vector3, front: Vector3): CFrame
	local z = -(front - down * front:Dot(down))
	z = if z.Magnitude > 1e-3 then z.Unit else Vector3.zAxis
	return CFrame.fromMatrix(Vector3.zero, (-down):Cross(z), -down, z)
end

function RigDriver.Update(self: any, dt: number)
	local car, D, J, now, want = self.car, self.D, self.J, self.now, self.want
	local body = car.PrimaryPart
	if not body or not self.frame.Parent then
		return
	end
	dt = math.max(dt, 1e-4)
	self.t += dt
	local t = self.t
	-- The nerve sits under every mood: it is let out, or held down (calm), but it does not go away.
	self.held = (self.held or 0) + ((self.calm or 0) - (self.held or 0)) * math.min(dt * 7, 1)
	local nerve = (self.nerve or 0) * (1 - 0.85 * self.held)
	local mood = {
		fear = math.max(self.mood.fear, 0.45 * nerve) * (1 - 0.5 * self.held), focus = math.max(self.mood.focus, 0.35 * nerve, self.held),
		relief = self.mood.relief, defeat = self.mood.defeat,
	}
	nerve *= 1 - 0.9 * mood.defeat

	---------------------------------------------------------------- what the car does to a body
	local velocity = body.CFrame:VectorToObjectSpace(body.AssemblyLinearVelocity)
	local forward = -velocity.Z
	local accel = clamp((forward - self.forward) / dt, -160, 160)
	self.forward = forward
	self.accel += (accel - self.accel) * math.min(dt * 9, 1)
	self.lateral += (clamp(body.AssemblyAngularVelocity.Y * forward, -160, 160) - self.lateral) * math.min(dt * 9, 1)
	-- A mass on a spring, so it goes past and comes back.
	self.pushV += ((clamp(self.accel * 0.1, -11, 7) - self.push) * 95 - self.pushV * 13) * dt
	self.push += self.pushV * dt
	self.swayV += ((clamp(self.lateral * 0.075, -8, 8) - self.sway) * 95 - self.swayV * 13) * dt
	self.sway += self.swayV * dt
	local throttle = self.foot or math.max(tonumber(car:GetAttribute("Throttle")) or 0, 0) -- (foot: a scene that shows it)
	local braking = car:GetAttribute("Braking") == true
	self.throttle += (throttle - self.throttle) * math.min(dt * 12, 1)
	self.brake += ((if braking then 1 else 0) - self.brake) * math.min(dt * 12, 1)
	local shifted = car:GetAttribute("ShiftedAt")
	if shifted ~= self.shifted then
		self.shifted = shifted
		self:Do("shift")
	end

	---------------------------------------------------------------- what they want to do
	for name in SPEED do
		want[name] = 0
	end
	local wheelTurn = self.frame.RigJoint.C0:Inverse() * self.wheel.RigJoint.C0
	local axis = self.rig.Pivots.SteeringWheel.Axis.Unit
	local planeX = (Vector3.xAxis - axis * axis.X).Unit
	local planeY = axis:Cross(planeX)
	local turned = wheelTurn.Rotation * planeX
	local steer = math.atan2(turned:Dot(planeY), turned:Dot(planeX)) -- left = +

	want.lean = 3 * mood.relief - 5 * mood.focus - 2.5 * mood.fear - 7 * mood.defeat
	want.shrug = 0.3 * mood.focus + 0.5 * mood.fear - 0.3 * mood.relief - 0.35 * mood.defeat
	want.pitch = -2 * mood.focus - 24 * mood.defeat + 2 * mood.relief
	want.yaw = -math.deg(steer) * 0.13 -- into the bend, before the car is
	want.side = clamp(math.deg(steer) * 0.03, -3, 3)
	want.frown, want.press = 0.45 * mood.focus + 0.2 * mood.fear, 0.3 * mood.focus
	want.wide, want.brow, want.jaw = 0.75 * mood.fear, 0.5 * mood.fear, 0.18 * mood.fear + 0.1 * mood.relief
	want.sad, want.smile = 0.8 * mood.defeat, 0.3 * mood.relief + 0.12 * (1 - math.max(mood.fear, mood.focus, mood.defeat))
	-- Eyes: far down the road, and now and then to a mirror. The more pressure, the less they rest.
	self.dartAt = (self.dartAt or 1) - dt
	if self.dartAt < 0 then
		local spots = { { 0, 0 }, { 0.5, 0.3 }, { 0, 0 }, { -0.45, 0 }, { 0.2, 0 }, { 0, -0.2 } }
		self.dart = spots[math.random(#spots)]
		self.dartAt = (if self.dart[1] == 0 then 0.7 + 1.5 * (1 - nerve) else 0.22) + math.random() * (0.5 + 0.9 * (1 - nerve))
	end
	if self.dart then
		local k = 0.55 + 0.45 * nerve
		want.eyeX, want.eyeY = self.dart[1] * k, self.dart[2] * k
		want.yaw += self.dart[1] * 7 * k
	end
	local short = math.max(nerve - 0.55, 0) / 0.45 -- short of breath, only near the end
	want.jaw += short * (0.09 + 0.07 * sin(self.breathing or 0))
	want.stretch += 0.12 * short
	want.brow += 0.25 * nerve
	self.habitAt = (self.habitAt or 2.5) - dt * (1 + nerve)
	if self.habitAt < 0 then
		self.habitAt = 4 + math.random() * 5
		if #self.clips == 0 and mood.defeat < 0.3 and self.held < 0.5 then
			self:Do(if math.random() < 0.7 or nerve > 0.6 then "grip" else "settle", if math.random() < 0.5 then -1 else 1)
		end
	end
	if self.looking then
		local to = self.frame.CFrame:PointToObjectSpace(self.looking) - V3(D.Hip.X, D.HeadY, D.Hip.Z)
		local yaw, up = math.deg(math.atan2(to.X, -to.Z)), math.deg(math.atan2(to.Y, math.sqrt(to.X * to.X + to.Z * to.Z)))
		want.yaw, want.pitch = clamp(yaw, -75, 75) * 0.85, clamp(up, -35, 42) * 0.8 + want.pitch * 0.3
		want.eyeX, want.eyeY = clamp(yaw / 60, -1, 1), clamp(up / 40, -1, 1)
	end
	for i = #self.clips, 1, -1 do
		local c = self.clips[i]
		local clip = Clips[c.name]
		c.t += dt * c.pace
		if c.t > clip.length then
			table.remove(self.clips, i)
		else
			for name, value in clip.at(c.t, c.side, c.k, self) do
				if name == "left" or name == "right" or name == "shut" then
					want[name] = math.max(want[name], value)
				elseif name:find("^left") or name:find("^right") then
					want[name] = value
				elseif want[name] then
					want[name] += value
				end
			end
		end
	end
	-- Blinks: more of them when frightened, hardly any when concentrating.
	self.blinkAt -= dt
	if self.blinkAt < 0.13 then
		want.shut = 1
		if self.blinkAt < 0 then
			self.blinkAt = 0.6 + math.random() * 3.6 * (1 - 0.6 * mood.fear + 0.7 * mood.focus) * (1 - 0.45 * nerve)
		end
	end
	for name, speed in SPEED do
		now[name] += (want[name] - now[name]) * (1 - math.exp(-speed * dt))
	end

	---------------------------------------------------------------- the pose, in the car's own layout
	-- (the phase is added up, so a change of pace never jumps)
	self.breathing = (self.breathing or 0) + dt * (1.5 + 1.2 * mood.fear + 0.3 * mood.focus + 2 * nerve) * (1 - 0.75 * self.held)
	local breath = sin(self.breathing) * (0.55 + 0.35 * mood.fear + 0.3 * mood.relief + 0.55 * nerve)
	local alive = math.noise(t * 0.45, 3.1) * 1.6
	local buzz = math.noise(t * 11, 7.7) * (clamp(forward / 260, 0, 1) + 0.3 * nerve)
	local s = self.scale
	local hip = D.Hip + V3(-self.sway * 0.006, now.sink * -0.1, 0)
	local lean = rad(D.Recline + now.lean + self.push + breath * 0.5)
	local pelvis = CF(hip) * CFrame.Angles(rad(D.Recline * 0.5), 0, 0)
	local chest: CFrame
	if self.r15 then
		pelvis *= CF(0, -J.LeftUpperLeg.a.Y, 0)
		chest = pelvis * CF(J.UpperTorso.a) * CFrame.Angles(lean - rad(D.Recline * 0.5), rad(-now.twist), rad(now.side + self.sway * 0.55)) * CF(-J.UpperTorso.b)
	else
		chest = CF(hip) * CFrame.Angles(lean, rad(-now.twist), rad(now.side + self.sway * 0.55)) * CF(0, self.model.Torso.Size.Y / 2, 0)
	end
	local neckAt = chest * J.Head.a
	-- The head holds itself level while the body is thrown about.
	local head = CF(neckAt)
		* CFrame.Angles(0, rad(-now.yaw - alive), 0)
		* CFrame.Angles(rad(now.pitch + self.push * -0.35 + buzz * 0.5 + breath * 0.3), 0, 0)
		* CFrame.Angles(0, 0, rad(-now.roll - self.sway * 0.3))
		* CF(-J.Head.b)

	local pose: { [string]: CFrame } = { [self.torso] = chest, Head = head }
	if self.r15 then
		pose.LowerTorso = pelvis
	end
	local hub, rim = self.rig.Pivots.SteeringWheel.At, D.Wheel.Radius
	for _, name in { "Left", "Right" } do
		local sign = if name == "Left" then -1 else 1
		local key = if name == "Left" then "left" else "right"
		local arm = J[name .. self.armName]
		local shoulder = chest * (arm.a - V3(sign * self.squeeze, 0, 0) + V3(0, (now.shrug * 0.2 + breath * 0.012) * s, 0))
		-- On the wheel: a quarter to three, going round with it.
		-- Through their own eyes the hands stay low: nothing in front of the road.
		local angle = rad(if sign < 0 then 180 - D.Wheel.Grip else D.Wheel.Grip) + (if self.own then clamp(steer * 0.5, -0.42, 0.42) else clamp(steer, -1.6, 1.6))
		local loose = if sign < 0 then now.gripL else now.gripR
		angle -= rad(9 * loose) * sign -- slides a little along the rim and takes hold again
		local grip = hub + (planeX * math.cos(angle) + planeY * sin(angle)) * rim + axis * (0.06 + 0.07 * loose + 0.42 * now.strike)
		-- Somewhere else: the shifter, the N2O button (with the inside edge of the hand, so it stays in sight), up against the light, into the lap.
		local other: Vector3
		if sign > 0 then
			other = if now.rightY < -0.4 then D.Lap * V3(1, 1, 1) + V3(0.42, 0, 0) elseif now.rightX > 0.4 then wheelTurn * (D.Nitro - hub) + axis * (0.4 - 0.14 * now.rightZ) + V3(0.27 - 0.15 * now.rightZ, -0.1, 0) else D.Shifter
		else
			other = if now.leftY > 0.3 then head * V3(-0.12, 0.28, -0.78 * (if s < 0.6 then 0.8 else 1)) else D.Lap - V3(0.42, 0, 0)
		end
		local k = now[key]
		local hand = grip:Lerp(other, k) + V3(0, 0.1, 0.16) * sin(math.pi * clamp(k, 0, 1))
		local pole = V3(sign * 0.75, -1, 0.25)
		if self.r15 then
			local lower, tip = J[name .. "LowerArm"], J[name .. "Hand"]
			local a, b = (arm.b - lower.a).Y, (lower.b - tip.a).Y + tip.b.Y
			-- The arm hangs beside its joint, not under it: aim from there.
			local from = shoulder + chest:VectorToWorldSpace(V3(-arm.b.X * 0.9, 0, 0))
			local up, down, side = bend(from, hand, a, b, pole)
			local upper = limb(up, -side)
			pose[name .. "UpperArm"] = CF(from) * upper * CF(0, -arm.b.Y, 0)
			local elbow = pose[name .. "UpperArm"] * V3(0, lower.a.Y, 0)
			local fore = limb(down, -side)
			pose[name .. "LowerArm"] = CF(elbow) * fore * CF(0, -lower.b.Y, 0)
			local wrist = pose[name .. "LowerArm"] * V3(0, tip.a.Y, 0)
			pose[name .. "Hand"] = CF(wrist) * fore * CFrame.Angles(rad(12 * now.shrug + 10 * (1 - k) - 16 * loose - 30 * now.strike), 0, 0) * CF(0, -tip.b.Y, 0)
		else
			local from = shoulder + chest:VectorToWorldSpace(V3(-arm.b.X * 0.9, 0, 0))
			pose[name .. " Arm"] = CF(from) * limb((hand - from).Unit, Vector3.yAxis) * CF(0, -arm.b.Y, 0)
		end
		-- Feet: the right one on the throttle or over on the brake, the left one on its rest.
		local press = math.max(self.throttle, self.brake)
		local foot = if sign < 0 then D.Rest else D.Throttle:Lerp(D.Brake, clamp(self.brake * 1.4, 0, 1)) + V3(0, -0.07, -0.13) * press
		if self.r15 then
			local thigh, shin, sole = J[name .. "UpperLeg"], J[name .. "LowerLeg"], J[name .. "Foot"]
			local from = pelvis * (thigh.a * V3(0.8, 1, 1))
			local a, b = (thigh.b - shin.a).Y, (shin.b - sole.a).Y
			local up, down, side = bend(from, foot, a, b, V3(sign * 0.18, 1, 0))
			pose[name .. "UpperLeg"] = CF(from) * limb(up, side) * CF(0, -thigh.b.Y, 0)
			pose[name .. "LowerLeg"] = CF(pose[name .. "UpperLeg"] * V3(0, shin.a.Y, 0)) * limb(down, side) * CF(0, -shin.b.Y, 0)
			pose[name .. "Foot"] = CF(pose[name .. "LowerLeg"] * V3(0, sole.a.Y, 0)) * CFrame.Angles(rad(38 - (if sign > 0 then 16 * press else 0)), 0, 0) * CF(-sole.b)
		else
			local from = CF(hip) * V3(sign * 0.5 * s, 0, 0)
			pose[name .. " Leg"] = CF(from) * limb((foot - from).Unit, Vector3.yAxis) * CF(0, -self.model[name .. " Leg"].Size.Y / 2, 0)
		end
	end

	---------------------------------------------------------------- and onto the body
	local root = if self.r15 then pelvis else chest
	self.seat.C0 = root
	for name, joint in J do
		local p0 = joint.motor.Part0
		local base = if p0.Name == "HumanoidRootPart" then root else pose[p0.Name]
		local goal = pose[name]
		if base and goal then
			joint.motor.C0 = base:Inverse() * goal * CF(joint.b)
		end
	end
	local face = self.controls
	if face then
		for channel, names in self.face do
			local v = clamp(now[channel], 0, 1)
			for _, name in names do
				face[name] = v
			end
		end
		local x, y = clamp(now.eyeX, -1, 1), clamp(now.eyeY, -1, 1)
		face.EyesLookRight, face.EyesLookLeft, face.EyesLookUp, face.EyesLookDown = math.max(x, 0), math.max(-x, 0), math.max(y, 0), math.max(-y, 0)
	end

	-- Through their own eyes there is no head, but there are arms.
	local camera = workspace.CurrentCamera
	self.headAt = self.frame.CFrame * head.Position
	local own = camera ~= nil and (camera.CFrame.Position - self.headAt).Magnitude < (if self.playing then 2.4 else D.EyeClear or 0.85) -- (while somebody drives, a head thrown forward must never fill their view)
	self.own = own
	for _, p in self.headParts do
		p.LocalTransparencyModifier = if own or not self.visible then 1 else 0
	end
	for _, p in self.chest do -- (nor a neck and a chest right under them)
		p.LocalTransparencyModifier = if own then 1 else 0
	end
	for _, d in self.hidden do
		d.LocalTransparencyModifier = 1
	end
	if self.clear then -- seen from outside, through plain clear glass (CarCamera puts it back)
		for _, name in D.Glass or {} do
			local pane = car:FindFirstChild(name)
			if pane then
				pane.LocalTransparencyModifier, pane.Material = 0.9, Enum.Material.SmoothPlastic
			end
		end
	end
end

function RigDriver.Destroy(self: any)
	if self.name then
		RunService:UnbindFromRenderStep(self.name)
	end
	self.model:Destroy()
	for _, d in self.hidden do
		d.LocalTransparencyModifier = 0
	end
end

return RigDriver
