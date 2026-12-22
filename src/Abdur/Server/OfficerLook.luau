--!strict
-- What the police / SWAT / army people look like (dressed onto NpcRigs' plain R15 rigs):
-- ten different people (skin, hair, facial hair, build) shared out so a group never repeats
-- until everyone has been used, plus each agency's hat, uniform gear and gun. All plain
-- welded parts, no catalog assets.
--   OfficerLook.Next(outfit)                    - the next person for that agency
--   OfficerLook.Dress(model, id, outfit, look, seated) - seated = behind the wheel: no legs
--     gear and no wide-brimmed hats
--   OfficerLook.Gun(model, long)                - pistol, or rifle when `long`

local OfficerLook = {}

export type Look = {
	skin: Color3,
	hair: Color3,
	style: string, -- "Short" | "Fade" | "Bun" | "Ponytail" | "Long"
	face: string?, -- "Moustache" | "Beard" | "Goatee"
	shades: boolean?,
	build: string, -- NpcRigs' body shapes: "Slim" | "Regular" | "Broad"
}

local BLACK, BROWN = Color3.fromRGB(28, 24, 24), Color3.fromRGB(74, 47, 30)
local BLONDE, GINGER, GREY = Color3.fromRGB(205, 162, 92), Color3.fromRGB(160, 74, 32), Color3.fromRGB(150, 150, 154)
local INK, STEEL = Color3.fromRGB(24, 26, 32), Color3.fromRGB(62, 66, 76)
local SILVER, GOLD = Color3.fromRGB(214, 222, 234), Color3.fromRGB(240, 186, 62)

local LOOKS: { Look } = {
	{ skin = Color3.fromRGB(241, 200, 165), hair = BROWN, style = "Short", face = "Moustache", build = "Broad" },
	{ skin = Color3.fromRGB(246, 212, 182), hair = BLONDE, style = "Bun", build = "Slim" },
	{ skin = Color3.fromRGB(112, 72, 48), hair = BLACK, style = "Fade", face = "Goatee", build = "Regular" },
	{ skin = Color3.fromRGB(220, 170, 128), hair = BLACK, style = "Short", shades = true, build = "Regular" },
	{ skin = Color3.fromRGB(176, 120, 82), hair = BLACK, style = "Ponytail", build = "Slim" },
	{ skin = Color3.fromRGB(250, 214, 188), hair = GINGER, style = "Short", face = "Beard", build = "Broad" },
	{ skin = Color3.fromRGB(230, 182, 142), hair = BROWN, style = "Long", build = "Slim" },
	{ skin = Color3.fromRGB(236, 192, 158), hair = GREY, style = "Fade", face = "Moustache", shades = true, build = "Broad" },
	{ skin = Color3.fromRGB(132, 86, 58), hair = BLACK, style = "Bun", build = "Slim" },
	{ skin = Color3.fromRGB(205, 152, 110), hair = BROWN, style = "Fade", face = "Beard", build = "Regular" },
}

local TURN = CFrame.Angles(0, 0, math.pi / 2) -- stands a cylinder (axis X) upright
local random = Random.new()
local bags: { [string]: { Look } } = {}

function OfficerLook.Next(outfit: string): Look
	local bag = bags[outfit]
	if not bag or #bag == 0 then
		bag = table.clone(LOOKS)
		random:Shuffle(bag)
		bags[outfit] = bag
	end
	return table.remove(bag) :: Look
end

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

type Shape = "Block" | "Tube" | "Ball" | "Disc"

-- One welded detail. `size` and `at` are in studs, relative to `on`. Disc = a flat cylinder
-- (size.Y thick), Tube = a cylinder along X, Ball = an ellipsoid.
local function add(on: BasePart, name: string, size: Vector3, at: CFrame, color: Color3, shape: Shape?, metal: boolean?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Color = color
	part.Material = if metal then Enum.Material.Metal else Enum.Material.SmoothPlastic
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.Massless = true
	part.CastShadow = false
	if shape == "Disc" then
		part.Shape = Enum.PartType.Cylinder
		size = Vector3.new(size.Y, size.X, size.Z)
		at *= TURN
	elseif shape == "Tube" then
		part.Shape = Enum.PartType.Cylinder
	elseif shape == "Ball" then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
	end
	part.Size = size
	part.CFrame = on.CFrame * at
	-- A Weld, not a WeldConstraint: the rig's limbs still settle after dressing.
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1 = on, part
	weld.C0 = at
	weld.Parent = part
	part.Parent = on.Parent
	return part
end

-- Printed on the fabric: hidden at road distance, never drawn through the model.
local function printPatch(plate: BasePart, text: string, face: Enum.NormalId, color: Color3)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "WovenPatch"
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(240, 60)
	gui.LightInfluence = 0.65
	gui.MaxDistance = 82
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(0.9, 0.86)
	label.Position = UDim2.fromScale(0.05, 0.07)
	label.Text = text
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = color
	label.TextScaled = true
	label.Parent = gui
	gui.Parent = plate
end

local function hairAndFace(head: BasePart, look: Look, covered: boolean, masked: boolean)
	local h = head.Size
	local function on(name: string, size: Vector3, x: number, y: number, z: number, tilt: number?, shape: Shape?, color: Color3?)
		local at = CFrame.new(h.X * x, h.Y * y, h.Z * z) * CFrame.Angles(0, 0, tilt or 0)
		return add(head, name, h * size, at, color or look.hair, shape)
	end
	for _, side in { -1, 1 } do
		on("Brow", Vector3.new(0.2, 0.045, 0.05), side * 0.19, 0.25, -0.5, side * -0.1)
	end
	if masked then
		-- Balaclava (the head itself is painted black): only a strip of face shows.
		on("EyeStrip", Vector3.new(0.72, 0.24, 0.04), 0, 0.14, -0.49, nil, nil, look.skin)
		for _, side in { -1, 1 } do
			on("Eye", Vector3.new(0.07, 0.13, 0.03), side * 0.17, 0.13, -0.51, nil, nil, INK)
		end
		return
	end
	local fade = look.style == "Fade"
	on("HairBack", Vector3.new(0.98, if fade then 0.34 else 0.5, 0.2), 0, if fade then 0.24 else 0.16, 0.44)
	for _, side in { -1, 1 } do
		on("HairSide", Vector3.new(0.09, if fade then 0.24 else 0.36, 0.66), side * 0.485, if fade then 0.29 else 0.23, 0.18)
		if look.style == "Long" then
			on("HairLock", Vector3.new(0.13, 0.86, 0.52), side * 0.5, -0.1, 0.2)
		end
	end
	if not covered then
		on("HairTop", Vector3.new(1.03, if fade then 0.18 else 0.3, 1.03), 0, 0.47, 0.02, nil, "Disc")
		if not fade then
			on("HairFringe", Vector3.new(0.78, 0.17, 0.22), -0.06, 0.43, -0.44, 0.1)
		end
	end
	if look.style == "Bun" then
		on("HairBun", Vector3.new(0.44, 0.44, 0.44), 0, 0.12, 0.66, nil, "Ball")
	elseif look.style == "Ponytail" then
		on("HairTie", Vector3.new(0.2, 0.2, 0.2), 0, 0.2, 0.6, nil, "Ball", INK)
		on("HairTail", Vector3.new(0.42, 0.95, 0.36), 0, -0.2, 0.7, nil, "Ball")
	elseif look.style == "Long" then
		on("HairLength", Vector3.new(1, 0.72, 0.22), 0, -0.2, 0.46)
	end
	if look.face == "Moustache" or look.face == "Beard" then
		for _, side in { -1, 1 } do
			on("Moustache", Vector3.new(0.2, 0.07, 0.06), side * 0.09, -0.1, -0.5, side * 0.22)
		end
	end
	if look.face == "Beard" then
		on("Beard", Vector3.new(0.7, 0.2, 0.14), 0, -0.4, -0.42)
		for _, side in { -1, 1 } do
			on("BeardSide", Vector3.new(0.08, 0.5, 0.42), side * 0.45, -0.2, -0.14)
		end
	elseif look.face == "Goatee" then
		on("Goatee", Vector3.new(0.26, 0.17, 0.08), 0, -0.36, -0.48)
	end
	if look.shades then
		for _, side in { -1, 1 } do
			local lens = on("Shades", Vector3.new(0.33, 0.2, 0.06), side * 0.2, 0.12, -0.52, nil, nil, INK)
			lens.Reflectance = 0.04
			on("ShadesArm", Vector3.new(0.03, 0.05, 0.5), side * 0.51, 0.16, -0.26, nil, nil, INK)
		end
		on("ShadesBridge", Vector3.new(0.12, 0.05, 0.05), 0, 0.17, -0.51, nil, nil, INK)
	end
end

local function peakedCap(head: BasePart, cloth: Color3, trim: Color3)
	local h = head.Size
	add(head, "CapBand", h * Vector3.new(1.08, 0.17, 1.08), CFrame.new(0, h.Y * 0.43, 0), INK, "Disc")
	add(head, "CapTrim", h * Vector3.new(1.1, 0.035, 1.1), CFrame.new(0, h.Y * 0.36, 0), trim, "Disc")
	add(head, "Cap", h * Vector3.new(1.3, 0.13, 1.3), CFrame.new(0, h.Y * 0.57, 0) * CFrame.Angles(0.1, 0, 0), cloth, "Disc")
	add(head, "CapTop", h * Vector3.new(1.18, 0.16, 1.18), CFrame.new(0, h.Y * 0.62, 0) * CFrame.Angles(0.1, 0, 0), cloth, "Ball")
	local peak = CFrame.new(0, h.Y * 0.36, -h.Z * 0.5) * CFrame.Angles(-0.22, 0, 0)
	add(head, "Peak", h * Vector3.new(0.86, 0.045, 0.56), peak, INK, "Disc")
	add(head, "Crest", h * Vector3.new(0.17, 0.17, 0.05), CFrame.new(0, h.Y * 0.53, -h.Z * 0.62) * CFrame.Angles(0, 0, math.pi / 4), trim, nil, true)
end

-- Sheriff's western hat (rolled brim, pinched crown) / state trooper's flat campaign hat.
local function brimHat(head: BasePart, cloth: Color3, trim: Color3, western: boolean)
	local h = head.Size
	local dark = cloth:Lerp(INK, 0.45)
	add(head, "Brim", h * Vector3.new(1.72, 0.05, 1.85), CFrame.new(0, h.Y * 0.4, 0), cloth, "Disc")
	add(head, "HatBand", h * Vector3.new(1.12, 0.12, 1.12), CFrame.new(0, h.Y * 0.47, 0), dark, "Disc")
	add(head, "Crown", h * Vector3.new(1.08, 0.36, 1.08), CFrame.new(0, h.Y * 0.62, 0), cloth, "Disc")
	add(head, "CrownTop", h * Vector3.new(1.04, 0.32, 1.04), CFrame.new(0, h.Y * 0.8, 0), cloth, "Ball")
	if western then
		for _, side in { -1, 1 } do
			local roll = CFrame.new(side * h.X * 0.87, h.Y * 0.47, 0) * CFrame.Angles(0, 0, side * 0.7)
			add(head, "BrimRoll", h * Vector3.new(0.26, 0.05, 0.9), roll, cloth)
		end
		add(head, "Crease", h * Vector3.new(0.2, 0.1, 0.8), CFrame.new(0, h.Y * 0.94, 0), dark, "Ball")
	end
	add(head, "Crest", h * Vector3.new(0.16, 0.16, 0.05), CFrame.new(0, h.Y * 0.55, -h.Z * 0.57) * CFrame.Angles(0, 0, math.pi / 4), trim, nil, true)
end

local function helmet(head: BasePart, id: string, cloth: Color3, look: Look)
	local h = head.Size
	add(head, "Helmet", h * Vector3.new(1.24, 0.92, 1.28), CFrame.new(0, h.Y * 0.34, h.Z * 0.03), cloth, "Ball")
	add(head, "HelmetRim", h * Vector3.new(1.2, 0.07, 1.24), CFrame.new(0, h.Y * 0.36, h.Z * 0.02), cloth:Lerp(INK, 0.5), "Disc")
	add(head, "Mount", h * Vector3.new(0.24, 0.18, 0.12), CFrame.new(0, h.Y * 0.56, -h.Z * 0.56), INK)
	for _, side in { -1, 1 } do
		add(head, "Comms", h * Vector3.new(0.14, 0.38, 0.36), CFrame.new(side * h.X * 0.53, h.Y * 0.08, h.Z * 0.04), STEEL, "Tube")
		add(head, "Strap", h * Vector3.new(0.04, 0.55, 0.09), CFrame.new(side * h.X * 0.5, -h.Y * 0.2, -h.Z * 0.18), INK)
	end
	-- Goggles: down over SWAT's eyes on some, pushed up on the helmet otherwise.
	local down = id == "Swat" and look.shades == true
	local at = if down
		then CFrame.new(0, h.Y * 0.13, -h.Z * 0.53)
		else CFrame.new(0, h.Y * 0.5, -h.Z * 0.6) * CFrame.Angles(0.35, 0, 0)
	add(head, "GoggleFrame", h * Vector3.new(0.86, 0.29, 0.1), at, INK)
	local glass = add(head, "Visor", h * Vector3.new(0.76, 0.2, 0.05), at * CFrame.new(0, 0, -h.Z * 0.045), Color3.fromRGB(70, 104, 132))
	if id == "Army" then
		for _, spot in { { -0.36, 0.57, -0.24 }, { 0.3, 0.63, 0.08 }, { -0.17, 0.65, 0.3 }, { 0.42, 0.47, -0.2 } } do
			add(
				head,
				"Camo",
				h * Vector3.new(0.34, 0.2, 0.36),
				CFrame.new(h.X * spot[1], h.Y * spot[2], h.Z * spot[3]),
				Color3.fromRGB(52, 56, 34),
				"Ball"
			)
		end
	end
end

local function shirt(torso: BasePart, id: string, cloth: Color3, dark: Color3, trim: Color3, label: string)
	local s = torso.Size
	local z = -s.Z * 0.5
	add(torso, "Placket", Vector3.new(0.09, s.Y * 0.9, 0.05), CFrame.new(0, 0, z), dark)
	for _, side in { -1, 1 } do
		add(torso, "Collar", Vector3.new(0.38, 0.16, 0.1), CFrame.new(side * 0.2, s.Y * 0.44, z - 0.02) * CFrame.Angles(0, 0, side * 0.5), dark)
		add(torso, "Pocket", Vector3.new(0.46, 0.4, 0.06), CFrame.new(side * s.X * 0.25, s.Y * 0.02, z), cloth:Lerp(INK, 0.16))
		add(torso, "PocketFlap", Vector3.new(0.5, 0.12, 0.09), CFrame.new(side * s.X * 0.25, s.Y * 0.02 + 0.2, z), dark)
		add(torso, "Epaulette", Vector3.new(0.42, 0.06, 0.3), CFrame.new(side * s.X * 0.36, s.Y * 0.5, 0), dark)
	end
	if id == "State" then
		add(torso, "TieKnot", Vector3.new(0.2, 0.16, 0.1), CFrame.new(0, s.Y * 0.4, z - 0.05), INK)
		add(torso, "Tie", Vector3.new(0.22, s.Y * 0.66, 0.06), CFrame.new(0, s.Y * 0.02, z - 0.04), INK)
		add(torso, "TieClip", Vector3.new(0.26, 0.04, 0.04), CFrame.new(0, -s.Y * 0.06, z - 0.08), trim, nil, true)
	end
	-- Badge on the wearer's left (+X is the wearer's right): an eight-pointed star.
	for turn = 0, 1 do
		local at = CFrame.new(-s.X * 0.25, s.Y * 0.31, z - 0.04) * CFrame.Angles(0, 0, turn * math.pi / 4)
		add(torso, "Badge", Vector3.new(0.2, 0.2, 0.05), at, trim, nil, true)
	end
	local plate = add(torso, "UnitBadge", Vector3.new(0.6, 0.17, 0.05), CFrame.new(s.X * 0.25, s.Y * 0.31, z - 0.02), INK)
	printPatch(plate, label, Enum.NormalId.Front, trim)
	local back = add(torso, "Agency", Vector3.new(s.X * 0.74, 0.36, 0.05), CFrame.new(0, s.Y * 0.16, -z + 0.01), INK)
	printPatch(back, label, Enum.NormalId.Back, SILVER)
	-- Shoulder radio on its cord.
	add(torso, "Radio", Vector3.new(0.16, 0.24, 0.14), CFrame.new(s.X * 0.41, s.Y * 0.36, z - 0.04), INK)
	add(torso, "RadioCord", Vector3.new(0.05, s.Y * 0.6, 0.05), CFrame.new(s.X * 0.44, -s.Y * 0.05, z), INK)
end

local function plateCarrier(torso: BasePart, id: string, cloth: Color3, look: Look, label: string)
	local s = torso.Size
	local z = -s.Z * 0.5
	local dark = cloth:Lerp(INK, 0.45)
	add(torso, "Vest", Vector3.new(s.X * 0.9, s.Y * 0.84, s.Z + 0.4), CFrame.new(0, -s.Y * 0.05, 0), cloth)
	add(torso, "Cummerbund", Vector3.new(s.X + 0.1, s.Y * 0.4, s.Z + 0.24), CFrame.new(0, -s.Y * 0.2, 0), dark)
	for _, side in { -1, 1 } do
		add(torso, "VestStrap", Vector3.new(0.3, 0.12, s.Z + 0.3), CFrame.new(side * s.X * 0.3, s.Y * 0.5, 0), dark)
	end
	for x = -1, 1 do
		local at = CFrame.new(x * 0.42, -s.Y * 0.24, z - 0.29)
		add(torso, "MagPouch", Vector3.new(0.34, 0.5, 0.2), at, dark)
		add(torso, "PouchFlap", Vector3.new(0.36, 0.14, 0.24), at * CFrame.new(0, 0.2, 0), cloth)
	end
	add(torso, "Radio", Vector3.new(0.2, 0.42, 0.18), CFrame.new(s.X * 0.34, s.Y * 0.22, z - 0.25), INK)
	add(torso, "Antenna", Vector3.new(0.04, 0.6, 0.04), CFrame.new(s.X * 0.39, s.Y * 0.5, z - 0.25), INK)
	local plate = add(torso, "UnitBadge", Vector3.new(0.86, 0.26, 0.06), CFrame.new(-0.12, s.Y * 0.2, z - 0.21), INK)
	printPatch(plate, label, Enum.NormalId.Front, SILVER)
	local packed = id == "Army" and look.build ~= "Slim"
	local rear = -z + 0.2
	if packed then
		add(torso, "Backpack", Vector3.new(s.X * 0.72, s.Y * 0.86, 0.6), CFrame.new(0, s.Y * 0.02, rear + 0.3), dark)
		add(torso, "Bedroll", Vector3.new(s.X * 0.8, 0.36, 0.36), CFrame.new(0, s.Y * 0.56, rear + 0.24), cloth, "Tube")
		rear += 0.6
	end
	local back = add(torso, "Agency", Vector3.new(s.X * 0.62, 0.34, 0.05), CFrame.new(0, s.Y * 0.16, rear + 0.02), INK)
	printPatch(back, label, Enum.NormalId.Back, SILVER)
end

local function belt(waist: BasePart, trim: Color3, tactical: boolean, cloth: Color3)
	local s = waist.Size
	add(waist, "Belt", Vector3.new(s.X + 0.08, 0.24, s.Z + 0.12), CFrame.new(), INK)
	add(waist, "Buckle", Vector3.new(0.3, 0.2, 0.06), CFrame.new(0, 0, -s.Z * 0.5 - 0.07), if tactical then STEEL else trim, nil, true)
	for _, x in { -0.34, 0.3 } do
		add(waist, "BeltPouch", Vector3.new(0.26, 0.3, 0.18), CFrame.new(s.X * x, -0.02, -s.Z * 0.5 - 0.1), if tactical then cloth else INK)
	end
	add(waist, "Cuffs", Vector3.new(0.3, 0.26, 0.16), CFrame.new(-s.X * 0.2, -0.02, s.Z * 0.5 + 0.1), STEEL)
end

local function limb(model: Model, name: string): BasePart?
	local part = model:FindFirstChild(name)
	return if part and part:IsA("BasePart") then part else nil
end

-- The visible limb: a slimmer copy of the rig's own mesh, over the hidden original. The engine
-- draws a humanoid's body as one merged mesh that ignores per-limb colours (skin forearms,
-- gloves, boots); copies under another name are drawn as normal parts.
local function visible(model: Model, name: string, color: Color3, slim: number, inward: number): BasePart?
	local bone = limb(model, name)
	if not bone then
		return nil
	end
	local copy = bone:Clone()
	copy:ClearAllChildren()
	copy.Name = name .. "Look"
	copy.Color = color
	copy.Material = Enum.Material.SmoothPlastic
	copy.Size = bone.Size * Vector3.new(slim, 1, slim)
	copy.CanCollide, copy.CanQuery, copy.CanTouch = false, false, false
	copy.Massless = true
	local at = CFrame.new(inward * (bone.Size.X * (1 - slim) / 2 + 0.03), 0, 0)
	copy.CFrame = bone.CFrame * at
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1, weld.C0 = bone, copy, at
	weld.Parent = copy
	copy.Parent = model
	bone.Transparency = 1
	bone.CastShadow = false
	return copy
end

function OfficerLook.Dress(model: Model, id: string, outfit: any, look: Look, seated: boolean)
	local cloth, legs, field = rgb(outfit.Shirt), rgb(outfit.Pants), rgb(outfit.Gear or outfit.Pants)
	local tactical = outfit.Vest == true
	if id == "Swat" then
		field = Color3.fromRGB(46, 52, 62) -- slate kit over the black uniform, or it all reads as one blob
	end
	local trim = if id == "State" then SILVER else GOLD
	local label = if id == "County" then "POLICE" else string.upper(id)
	local masked = id == "Swat" and look.style ~= "Bun" and look.style ~= "Ponytail"
	local sleeves = tactical or id == "State" -- the others wear short sleeves

	for _, side in { "Left", "Right" } do
		local out = if side == "Left" then -1 else 1
		visible(model, side .. "Hand", if tactical then INK else look.skin, 0.72, -out)
		local lower = visible(model, side .. "LowerArm", if sleeves then cloth else look.skin, 0.74, -out)
		local upper = visible(model, side .. "UpperArm", cloth, 0.8, -out)
		if lower then
			local s = lower.Size
			if tactical then
				add(lower, "ElbowPad", Vector3.new(s.X * 0.8, 0.4, 0.16), CFrame.new(0, s.Y * 0.36, s.Z * 0.5), INK)
			elseif side == "Left" then
				add(lower, "Watch", Vector3.new(s.X + 0.06, 0.14, s.Z + 0.06), CFrame.new(0, -s.Y * 0.3, 0), INK)
			end
		end
		if upper then
			local s = upper.Size
			local patch = add(upper, "ShoulderPatch", Vector3.new(0.06, 0.34, 0.32), CFrame.new(out * s.X * 0.5, s.Y * 0.16, 0), if tactical then field else trim)
			add(upper, "PatchField", Vector3.new(0.06, 0.24, 0.22), CFrame.new(out * (s.X * 0.5 + 0.02), s.Y * 0.16, 0), if tactical then STEEL else field)
			patch.Material = Enum.Material.Fabric
			if not sleeves then
				add(upper, "Cuff", Vector3.new(s.X + 0.08, 0.14, s.Z + 0.08), CFrame.new(0, -s.Y * 0.36, 0), cloth:Lerp(INK, 0.25))
			end
		end
		if not seated then
			local thigh = visible(model, side .. "UpperLeg", legs, 0.96, -out)
			local shin = visible(model, side .. "LowerLeg", legs, 0.9, -out)
			visible(model, side .. "Foot", INK, 0.98, -out)
			if shin then
				local s = shin.Size
				add(shin, "Boot", Vector3.new(s.X + 0.05, s.Y * 0.34, s.Z + 0.05), CFrame.new(0, -s.Y * 0.36, 0), INK)
				if tactical then
					add(shin, "KneePad", Vector3.new(s.X * 0.8, 0.44, 0.18), CFrame.new(0, s.Y * 0.36, -s.Z * 0.5), INK)
				end
			end
			if thigh then
				local s = thigh.Size
				if tactical then
					add(thigh, "CargoPocket", Vector3.new(0.12, 0.5, 0.5), CFrame.new(out * s.X * 0.5, -s.Y * 0.1, 0), legs:Lerp(INK, 0.3))
				elseif id ~= "County" then
					add(thigh, "Stripe", Vector3.new(0.05, s.Y * 0.86, 0.14), CFrame.new(out * s.X * 0.5, 0, 0), trim:Lerp(legs, 0.3))
				end
				if side == "Right" then
					add(thigh, "Holster", Vector3.new(0.18, 0.56, 0.3), CFrame.new(s.X * 0.5 + 0.1, s.Y * 0.16, 0), INK)
				end
			end
		end
	end

	local torso = visible(model, "UpperTorso", cloth, 1, 0)
	local waist, head = visible(model, "LowerTorso", legs, 0.97, 0), limb(model, "Head")
	if torso then
		if tactical then
			plateCarrier(torso, id, field, look, label)
		else
			shirt(torso, id, cloth, field, trim, label)
		end
	end
	if waist then
		belt(waist, trim, tactical, field)
	end
	if head then
		head.Color = if masked then INK else look.skin
		local own = (outfit.HatId or 0) > 0 -- a catalog hat from Config
		local bare = not own and id == "County" and not outfit.Helmet and look.style == "Short" and look.face == nil
		hairAndFace(head, look, not bare, masked)
		if own or bare then
			return
		elseif outfit.Helmet then
			helmet(head, id, field, look)
		elseif seated or id == "County" then
			peakedCap(head, field, trim)
		else
			brimHat(head, if id == "State" then field else cloth:Lerp(field, 0.35), trim, id == "Sheriff")
		end
	end
end

-- Held along the arm (down the arm = -Y of the hand), so it points ahead when the arm is raised.
-- "Gun" is the part NpcRigs.Muzzle reads: its -Z end is the muzzle.
function OfficerLook.Gun(model: Model, long: boolean)
	local hand = limb(model, "RightHandLook") or limb(model, "RightHand")
	if not hand then
		return
	end
	local length = if long then 2.5 else 0.95
	local along = CFrame.Angles(math.rad(-90), 0, 0) * CFrame.new(0, 0.12, -length / 2 + 0.25)
	if not long then
		local gun = add(hand, "Gun", Vector3.new(0.17, 0.2, length), along, INK, nil, true)
		add(gun, "GunFrame", Vector3.new(0.14, 0.12, length * 0.7), CFrame.new(0, -0.14, 0.1), STEEL)
		add(gun, "GunGrip", Vector3.new(0.15, 0.42, 0.24), CFrame.new(0, -0.3, length * 0.34) * CFrame.Angles(0.2, 0, 0), INK)
		return
	end
	local gun = add(hand, "Gun", Vector3.new(0.09, 0.09, length), along * CFrame.new(0, 0, -0.2), INK, nil, true)
	add(gun, "GunBody", Vector3.new(0.2, 0.3, 1.1), CFrame.new(0, -0.02, 0.65), STEEL)
	add(gun, "GunGuard", Vector3.new(0.19, 0.2, 0.75), CFrame.new(0, 0, -0.25), INK)
	add(gun, "GunMag", Vector3.new(0.13, 0.52, 0.26), CFrame.new(0, -0.38, 0.35) * CFrame.Angles(-0.2, 0, 0), INK)
	add(gun, "GunGrip", Vector3.new(0.13, 0.4, 0.2), CFrame.new(0, -0.3, 0.98) * CFrame.Angles(0.3, 0, 0), INK)
	add(gun, "GunStock", Vector3.new(0.14, 0.26, 0.6), CFrame.new(0, -0.07, 1.45), INK)
	add(gun, "GunSight", Vector3.new(0.1, 0.15, 0.32), CFrame.new(0, 0.2, 0.55), INK)
end

return OfficerLook
