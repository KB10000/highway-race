--!strict
-- The player at the wheel of the hero car in the 3D loading scenes. The tutorial has a full actor for this
-- (Client/Rig/RigDriver), but it needs scripts that are still loading at this point; here the avatar only has to
-- sit, hold the wheel and lean with the car. Same seat data as the tutorial: rig.Driver.
local Players = game:GetService("Players")

local M = {}

local V3, clamp = Vector3.new, math.clamp

-- The player's own character if it is there, else a fresh one from Roblox. nil after `patience` seconds.
function M.Fetch(player: Player, patience: number): Model?
	local character = player.Character
	if character and character:FindFirstChild("Head") and character:FindFirstChildOfClass("Humanoid") and player:HasAppearanceLoaded() then
		local was = character.Archivable
		character.Archivable = true
		local copy = character:Clone()
		character.Archivable = was
		if copy then
			return copy
		end
	end
	local made: Model?, over = nil, false
	task.spawn(function()
		pcall(function()
			made = (Players :: any):CreateHumanoidModelFromUserId(player.UserId)
		end)
		over = true
	end)
	local began = os.clock()
	while not over and os.clock() - began < patience do
		task.wait(0.05)
	end
	return made
end

-- A limb from a to b: its own long axis is Y, its front keeps looking to `front`.
local function limb(a: Vector3, b: Vector3, front: Vector3): CFrame
	local up = (a - b).Unit
	local right = front:Cross(up)
	right = if right.Magnitude < 1e-3 then V3(1, 0, 0) else -right.Unit
	return CFrame.fromMatrix((a + b) / 2, right, up)
end

-- Where the elbow goes: two bones of length l1, l2 from a to b, bent towards `pole`.
local function bend(a: Vector3, b: Vector3, l1: number, l2: number, pole: Vector3): Vector3
	local d = b - a
	local long = clamp(d.Magnitude, 0.05, l1 + l2 - 0.01)
	local along = d.Unit
	local x = (l1 * l1 - l2 * l2 + long * long) / (2 * long)
	local out = pole - along * pole:Dot(along)
	return a + along * x + (if out.Magnitude > 1e-3 then out.Unit else V3(0, -1, 0)) * math.sqrt(math.max(l1 * l1 - x * x, 0))
end

-- Puts `who` into the seat. Returns { { p, at } } in the car's own frame, or nil if the avatar is incomplete.
function M.Seat(who: Model, rig: any): { any }?
	local D = rig.Driver
	local wheel: Vector3 = rig.Pivots.SteeringWheel.At
	local humanoid = who:FindFirstChildOfClass("Humanoid")
	local r15 = who:FindFirstChild("UpperTorso") ~= nil
	local function part(name: string): BasePart?
		local p = who:FindFirstChild(name)
		return if p and p:IsA("BasePart") then p else nil
	end
	local head, chest, hips = part("Head"), part(if r15 then "UpperTorso" else "Torso"), part(if r15 then "LowerTorso" else "Torso")
	if not humanoid or not head or not chest or not hips then
		return nil
	end
	for _, d in who:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("Sound") or d:IsA("ForceField") or d:IsA("BillboardGui") or d:IsA("Tool") or d:IsA("Animator") then
			d:Destroy()
		end
	end
	humanoid.DisplayDistanceType, humanoid.HealthDisplayType = Enum.HumanoidDisplayDistanceType.None, Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.EvaluateStateMachine, humanoid.RequiresNeck, humanoid.BreakJointsOnDeath = false, false, false
	-- hips to head as this seat wants it
	local tall = head.Position.Y - (hips.Position.Y - (if r15 then 0 else hips.Size.Y / 2))
	who:ScaleTo(who:GetScale() * clamp((D.HeadY - D.Hip.Y) / math.max(tall, 0.5), 0.3, 1.4))

	-- what is worn keeps its place on the part that wears it
	local worn = {}
	for _, item in who:GetChildren() do
		local handle = item:IsA("Accoutrement") and item:FindFirstChild("Handle")
		if handle and handle:IsA("BasePart") then
			local holder, near = nil :: BasePart?, math.huge
			for _, d in handle:GetDescendants() do
				if d:IsA("Weld") or d:IsA("WeldConstraint") then
					local other = if (d :: any).Part0 == handle then (d :: any).Part1 else (d :: any).Part0
					holder = other or holder
				end
			end
			if not holder then
				for _, p in { head, chest } do
					local d = (p.Position - handle.Position).Magnitude
					if d < near then
						holder, near = p, d
					end
				end
			end
			table.insert(worn, { p = handle, on = holder, at = (holder :: BasePart).CFrame:ToObjectSpace(handle.CFrame) })
		end
	end
	for _, d in who:GetDescendants() do
		if d:IsA("JointInstance") or d:IsA("WeldConstraint") or d:IsA("Constraint") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery, d.CastShadow = true, false, false, false, false
		end
	end

	local place: { [BasePart]: CFrame } = {}
	local lean = CFrame.Angles(math.rad(D.Recline or 6), 0, 0)
	local up = lean.UpVector
	local hip: Vector3 = D.Hip
	local headAt = V3(hip.X, D.HeadY, hip.Z + (D.HeadY - hip.Y) * 0.09)
	local neck = headAt - up * head.Size.Y * 0.5
	if r15 then
		place[hips] = CFrame.new(hip + V3(0, hips.Size.Y * 0.35, 0)) * lean
		place[chest] = CFrame.new(neck - up * chest.Size.Y * 0.5) * lean
	else
		place[chest] = CFrame.new(neck - up * chest.Size.Y * 0.5) * lean
	end
	place[head] = CFrame.new(headAt) * CFrame.Angles(math.rad(-4), 0, 0)
	-- arms to the wheel, a little under ten to two
	local rim = D.Wheel.Radius
	for _, s in { "Left", "Right" } do
		local sign = if s == "Left" then -1 else 1
		local shoulder = (place[chest] * CFrame.new(sign * chest.Size.X * 0.56, chest.Size.Y * 0.34, 0)).Position
		local a = math.rad(24)
		local grip = wheel + V3(sign * rim * math.cos(a), rim * math.sin(a) * 0.95, rim * math.sin(a) * 0.25 + 0.05)
		if r15 then
			local upper, lower, hand = part(s .. "UpperArm"), part(s .. "LowerArm"), part(s .. "Hand")
			if upper and lower and hand then
				local wrist = grip + (shoulder - grip).Unit * hand.Size.Y * 0.35
				local reach = (wrist - shoulder).Magnitude
				local bones = upper.Size.Y * 0.82 + lower.Size.Y * 0.82
				local k = clamp(reach * 1.06 / bones, 0.8, 1.6) -- short block arms grow until they reach
				upper.Size *= V3(1, k, 1)
				lower.Size *= V3(1, k, 1)
				local elbow = bend(shoulder, wrist, upper.Size.Y * 0.82, lower.Size.Y * 0.82, V3(sign * 0.45, -1, 0.1))
				place[upper], place[lower] = limb(shoulder, elbow, V3(0, 0, -1)), limb(elbow, wrist, V3(0, 0.3, -1))
				place[hand] = limb(grip + (shoulder - grip).Unit * hand.Size.Y * 0.4, grip - (shoulder - grip).Unit * hand.Size.Y * 0.4, V3(0, 1, 0))
			end
		else
			local arm = part(s .. " Arm")
			if arm then
				arm.Size = V3(arm.Size.X * 0.8, (grip - shoulder).Magnitude + 0.15, arm.Size.Z * 0.8)
				place[arm] = limb(shoulder, grip, V3(0, 0.3, -1))
			end
		end
		-- legs into the footwell
		local top = hip + V3(sign * 0.3, 0.1, 0)
		local foot: Vector3 = if s == "Left" then D.Rest else D.Throttle
		local knee = (top + foot) / 2 + V3(0, 0.45, 0)
		if r15 then
			local thigh, shin, shoe = part(s .. "UpperLeg"), part(s .. "LowerLeg"), part(s .. "Foot")
			if thigh and shin and shoe then
				thigh.Size = V3(thigh.Size.X, (knee - top).Magnitude + 0.1, thigh.Size.Z)
				shin.Size = V3(shin.Size.X, (foot - knee).Magnitude + 0.1, shin.Size.Z)
				place[thigh], place[shin], place[shoe] = limb(top, knee, V3(0, 1, 0)), limb(knee, foot, V3(0, 1, 0)), CFrame.new(foot)
			end
		else
			local leg = part(s .. " Leg")
			if leg then
				leg.Size = V3(leg.Size.X * 0.8, (foot - top).Magnitude, leg.Size.Z * 0.8)
				place[leg] = limb(top, foot, V3(0, 1, 0))
			end
		end
	end
	local bits = {}
	for p, at in place do
		table.insert(bits, { p = p, at = at, loose = true })
	end
	-- a hat higher than the roof shrinks until it fits, as in the tutorial
	for _, w in worn do
		local on = place[w.on]
		if on then
			local at = on * w.at
			local top = at.Position.Y + w.p.Size.Y / 2
			local k = if top > D.RoofY then clamp((D.RoofY - headAt.Y) / math.max(top - headAt.Y, 0.01), 0.5, 1) else 1
			if k < 1 then
				w.p.Size *= k
				local mesh = w.p:FindFirstChildOfClass("SpecialMesh")
				if mesh then
					mesh.Scale *= k
				end
				at = on * (CFrame.new(w.at.Position * k) * w.at.Rotation)
			end
			table.insert(bits, { p = w.p, at = at, loose = true })
		end
	end
	local root = part("HumanoidRootPart")
	if root then
		root.Transparency = 1
		table.insert(bits, { p = root, at = CFrame.new(hip) })
	end
	return bits
end

return M
