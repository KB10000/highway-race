--!strict
-- Cosmetic shells only. The R15 rig still owns animation, hit tests and ragdolls.
local ServerStorage = game:GetService("ServerStorage")
local CrewSkins = {}

local v = Vector3.new
local rng = Random.new()
local profiles = { "Stern", "Focused", "Alert", "Resolute" }
local nextFace: { [string]: number } = {}
local nextSwat = { Driver = 0, Standing = 1 }
local uniforms: { [string]: string } = { County = "Patrol", Sheriff = "Patrol", State = "Patrol", Army = "Ranger" }
local fallbackTones = {
	Color3.fromRGB(112, 72, 48),
	Color3.fromRGB(176, 120, 82),
	Color3.fromRGB(205, 152, 110),
	Color3.fromRGB(220, 170, 128),
	Color3.fromRGB(241, 200, 165),
	Color3.fromRGB(250, 214, 188),
}

-- Regular R15 rest centres and sizes in studs. FitCenter and FitSize use the
-- same ground origin, including the offsets of detachable helmets and packs.
type Mount = { center: Vector3, size: Vector3, leg: boolean? }
local mounts: { [string]: Mount } = {
	Head = { center = v(0, 4.575, 0), size = v(1.17, 1.19, 1.17) },
	UpperTorso = { center = v(0, 3.20, 0), size = v(1.84, 1.70, 0.94) },
}
for side, sign in { Left = -1, Right = 1 } do
	local arm, leg = 1.50 * sign, 0.50 * sign
	mounts[side .. "UpperArm"] = { center = v(arm, 3.37, 0), size = v(0.94, 1.24, 0.94) }
	mounts[side .. "LowerArm"] = { center = v(arm, 2.78, 0), size = v(0.94, 1.12, 0.94) }
	mounts[side .. "Hand"] = { center = v(arm, 2.15, 0), size = v(0.93, 0.32, 0.96) }
	mounts[side .. "UpperLeg"] = { center = v(leg, 1.58, 0), size = v(0.94, 1.34, 0.92), leg = true }
	mounts[side .. "LowerLeg"] = { center = v(leg, 0.80, 0), size = v(0.94, 1.29, 0.92), leg = true }
	mounts[side .. "Foot"] = { center = v(leg, 0.155, 0), size = v(0.95, 0.31, 0.94), leg = true }
end

local function fit(part: BasePart, bone: BasePart, offset: CFrame, seated: boolean)
	part.Anchored, part.Massless = false, true
	part.CanCollide = false
	part.CanQuery, part.CanTouch = false, false
	part.CFrame = bone.CFrame * offset
	-- PoliceCarBuilder.attachVisual welds the seated pieces directly to the car.
	if not seated then
		local w = Instance.new("Weld")
		w.Part0, w.Part1, w.C0 = bone, part, offset
		w.Parent = part
	end
	part.Parent = bone.Parent
end

local function face(head: BasePart, expression: string, masked: boolean, seated: boolean)
	local h = head.Size
	local stern, alert = expression == "Stern", expression == "Alert"
	local raised = expression == "Resolute"
	-- Fit every mark tangent to the round head. The eye opening sits higher
	-- on the masked uniforms, between 0.10 and 0.30 head heights above centre.
	local function mark(name: string, x: number, y: number, width: number, height: number, roll: number, oval: boolean)
		local p = Instance.new("Part")
		p.Name = name
		p.Color = Color3.fromRGB(23, 18, 22)
		p.Material = Enum.Material.SmoothPlastic
		p.CastShadow = false
		p.Size = h * v(width, height, if oval then 0.032 else 0.023)
		if oval then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = p
		end
		local depth = math.sqrt(0.25 - x * x)
		local offset = CFrame.new(h * v(x, y, -depth)) * CFrame.Angles(0, -math.asin(2 * x), roll)
		fit(p, head, offset, seated)
	end
	local eyeY = if masked then 0.165 else 0.060
	local eyeH = if alert then 0.122 elseif stern then 0.076 else 0.10
	local tilt = if stern then 0.32 elseif alert then -0.19 elseif raised then 0.18 else 0
	for _, sign in { -1, 1 } do
		local lifted = raised and sign == 1
		mark("Eye", sign * 0.139, eyeY, 0.075, eyeH, 0, true)
		local browY = eyeY + (if alert or lifted then 0.10 else 0.081)
		mark("Brow", sign * 0.141, browY, 0.146, 0.030, sign * (if lifted then -0.21 else tilt), false)
	end
	if masked then
		return
	end
	if stern then
		for _, sign in { -1, 1 } do
			mark("Mouth", sign * 0.060, -0.173, 0.128, 0.032, -sign * 0.23, false)
		end
	elseif alert then
		mark("Mouth", 0, -0.165, 0.128, 0.104, 0, true)
	else
		mark("Mouth", 0, -0.17, 0.19, 0.032, if raised then 0.15 else 0, false)
	end
end

type Piece = { source: MeshPart, bone: BasePart, size: Vector3, offset: CFrame }

function CrewSkins.Dress(model: Model, id: string, seated: boolean, look: { skin: Color3 }?): boolean
	local pool = if seated then "Driver" else "Standing"
	local style = uniforms[id]
	if id == "Swat" then
		nextSwat[pool] = 1 - nextSwat[pool]
		style = if nextSwat[pool] == 1 then "Tactical" else "Elite"
	end
	local library = ServerStorage:FindFirstChild("HighwayCrew")
	local kit = library and style and library:FindFirstChild(style)
	if not kit then
		return false
	end

	-- Validate before modifying the rig, so incomplete imports still use OfficerLook.
	local pieces: { Piece } = {}
	local present: { [string]: boolean } = {}
	for _, src in kit:GetChildren() do
		if not src:IsA("MeshPart") then
			continue
		end
		local joint = src:GetAttribute("Joint")
		if typeof(joint) ~= "string" then
			return false
		end
		local ref = mounts[joint]
		if not ref then
			return false
		end
		if seated and (ref.leg or src.Name == "Backpack") then
			continue
		end
		local bone = model:FindFirstChild(joint)
		local center, span = src:GetAttribute("FitCenter"), src:GetAttribute("FitSize")
		if not bone or not bone:IsA("BasePart") or typeof(center) ~= "Vector3" or typeof(span) ~= "Vector3" then
			return false
		end
		if src.MeshId == "" or not src.Archivable or math.min(span.X, span.Y, span.Z) <= 0 then
			return false
		end
		if
			not src:GetAttribute("Skin")
			and src.Name ~= "Visor"
			and src.TextureID == ""
			and not src:FindFirstChildOfClass("SurfaceAppearance")
		then
			return false
		end
		local scale = bone.Size / ref.size
		present[src.Name] = true
		table.insert(
			pieces,
			{ source = src, bone = bone, size = span * scale, offset = CFrame.new((center - ref.center) * scale) }
		)
	end
	for joint, ref in mounts do
		if not (seated and ref.leg) and not present[joint] then
			return false
		end
	end
	if not present[if style == "Elite" then "Visor" else "Helmet"] then
		return false
	end
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.Transparency, item.CastShadow = 1, false
		elseif item:IsA("Decal") then
			item.Transparency = 1
		end
	end
	local tone = if look then look.skin else fallbackTones[rng:NextInteger(1, #fallbackTones)]
	local key = (style or id) .. pool
	local index = nextFace[key] or rng:NextInteger(1, #profiles)
	nextFace[key] = (index % #profiles) + 1
	local expression = profiles[index]
	for _, piece in pieces do
		local part = piece.source:Clone()
		part.Name = piece.source.Name .. "Look" -- RightHandLook is OfficerLook.Gun's mount.
		part.Size = piece.size
		part.Transparency = 0
		if piece.source:GetAttribute("Skin") then
			part.Color = tone
		end
		fit(part, piece.bone, piece.offset, seated)
		if part.Name == "HeadLook" and style ~= "Elite" then
			face(part, expression, style ~= "Patrol", seated)
		end
	end
	model:SetAttribute("CrewUniform", style)
	model:SetAttribute("CrewExpression", if style == "Elite" then "Visor" else expression)
	return true
end

return CrewSkins