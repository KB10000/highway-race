--!strict
-- The five tuning shop models (Abdur 2026-11-26, from his tier reference sheet), built in code:
--   1 Drive-In Shed       rusty corrugated shed, "DRIVE-IN" board, tyres, workbench, green TUNE ZONE
--   2 Street Tune Shop    white block shop, red + blue stripes, two bays, a two-post lift
--   3 Tuner Shop          dark shop, orange trim, neon "TUNER SHOP" sign, two bays, flush dyno rollers
--   4 Pro Tuning Studio   white / black studio, entry arch, glass showroom + lounge, alignment pad,
--                         telemetry screens
--   5 Elite Aero Lab      rounded dark hall, cyan neon bands, huge portal entry, showcase turntable,
--                         laser aero-scanning arch
-- Players see the names in TuneShops.Names (Abdur 2026-12-24); the private bays you tune in are
-- built by Server/TuneBays, one look per tier.
-- Each is a Model "TierN_ShopName" (PrimaryPart Floor) with folders TuneZone, GarageDoor
-- (DoorHinge + Panel parts carrying their open / closed poses), Structure (Walls, Roof, Glass,
-- Trim), Props and Lighting. The same builder makes the street shop (door works, TuneZone inside
-- it) and a player's private bay (door shut, a "Spot" to park on). Server/TuneGarages places them;
-- Client/TuneBay opens the doors and animates the props.

local CollectionService = game:GetService("CollectionService")

local TuneShops = {}

local M = Enum.Material

export type Door = { x: number, w: number, h: number }
export type Info = {
	model: Model,
	size: Vector3, -- W across the front, H tall, L deep
	doors: { Door },
	spot: CFrame, -- where the car parks in a bay: floor level, facing into the shop
	zone: BasePart?, -- street shop only
}

TuneShops.Names = {
	"Barak Tunes",
	"Manny & Sons Auto",
	"Redline Motorworks",
	"VANTABLACK",
	"EVENT HORIZON",
}
local MODEL_NAMES =
	{ "Tier1_DriveInShed", "Tier2_StreetTuneShop", "Tier3_TunerShop", "Tier4_ProStudio", "Tier5_AeroLab" }

-- W (across the door side), H, L (deep) per tier.
TuneShops.Sizes = {
	Vector3.new(36, 16, 40),
	Vector3.new(48, 18, 46),
	Vector3.new(64, 20, 52),
	Vector3.new(84, 24, 60),
	Vector3.new(100, 28, 80),
} :: { Vector3 }

local DOORS: { { Door } } = {
	{ { x = 0, w = 18, h = 12 } },
	{ { x = -11, w = 16, h = 13 }, { x = 11, w = 16, h = 13 } },
	{ { x = -15, w = 20, h = 14 }, { x = 15, w = 20, h = 14 } },
	{ { x = -22, w = 24, h = 16 } },
	{ { x = 0, w = 29, h = 20 } },
}
-- Where the car parks in a private bay (x, z), facing +Z (into the shop).
local SPOTS = { { 0, 2 }, { -11, 2 }, { 15, 2 }, { -22, 4 }, { 0, 6 } }

TuneShops.Doors = DOORS

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local function folder(parent: Instance, name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

-- Builds tier `tier` with its ground-level centre at `cf` (local -Z = out of the door).
-- `bay` = a private bay (door shut, no TuneZone) instead of the street shop.
function TuneShops.Build(tier: number, cf: CFrame, bay: boolean): Info
	local size = TuneShops.Sizes[tier]
	local W, H, L = size.X, size.Y, size.Z
	local doors = DOORS[tier]
	local model = Instance.new("Model")
	model.Name = MODEL_NAMES[tier]
	model:SetAttribute("Tier", tier)
	local structure = folder(model, "Structure")
	local walls, roof, glass, trim =
		folder(structure, "Walls"), folder(structure, "Roof"), folder(structure, "Glass"), folder(structure, "Trim")
	local props = folder(model, "Props")
	local lighting = folder(model, "Lighting")
	local doorFolder = folder(model, "GarageDoor")
	local zoneFolder = folder(model, "TuneZone")

	local function at(x: number, y: number, z: number): CFrame
		return cf * CFrame.new(x, y, z)
	end
	local function box(
		parent: Instance,
		s: Vector3,
		c: CFrame,
		colour: Color3,
		mat: Enum.Material,
		solid: boolean?
	): Part
		local p = Instance.new("Part")
		p.Anchored = true
		p.Size = s
		p.CFrame = c
		p.Color = colour
		p.Material = mat
		p.CanCollide = solid == true
		p.CanQuery = solid == true
		p.CanTouch = false
		p.CastShadow = solid == true
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = parent
		return p
	end
	-- cylinder along its local X (rotate the CFrame for other axes)
	local function cyl(parent: Instance, length: number, d: number, c: CFrame, colour: Color3, mat: Enum.Material): Part
		local p = box(parent, Vector3.new(length, d, d), c, colour, mat)
		p.Shape = Enum.PartType.Cylinder
		return p
	end
	local function upright(x: number, y: number, z: number): CFrame
		return at(x, y, z) * CFrame.Angles(0, 0, math.pi / 2)
	end
	local function wedge(parent: Instance, s: Vector3, c: CFrame, colour: Color3, mat: Enum.Material): WedgePart
		local p = Instance.new("WedgePart")
		p.Anchored = true
		p.Size = s
		p.CFrame = c
		p.Color = colour
		p.Material = mat
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Parent = parent
		return p
	end
	local function text(
		p: BasePart,
		face: Enum.NormalId,
		words: string,
		fg: Color3,
		font: Enum.Font,
		glow: boolean
	): TextLabel
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 20
		gui.LightInfluence = if glow then 0 else 1
		gui.Brightness = if glow then 1.4 else 1
		local label = Instance.new("TextLabel")
		label.Name = "Text"
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Text = words
		label.TextScaled = true
		label.Font = font
		label.TextColor3 = fg
		label.Parent = gui
		gui.Parent = p
		return label
	end
	-- a board facing out of the shop (its Front face = local -Z)
	local function sign(
		parent: Instance,
		s: Vector3,
		c: CFrame,
		words: string,
		bg: Color3,
		fg: Color3,
		mat: Enum.Material,
		font: Enum.Font,
		glow: boolean
	): Part
		local p = box(parent, s, c, bg, mat)
		text(p, Enum.NormalId.Front, words, fg, font, glow)
		if glow then
			CollectionService:AddTag(p, "NeonSign")
		end
		return p
	end
	local function lamp(p: BasePart, range: number, brightness: number, colour: Color3)
		local l = Instance.new("PointLight")
		l.Range = range + 16 -- lit enough to see the car at night (play-test 2026-11-26)
		l.Brightness = brightness * 1.2
		l.Color = colour
		l.Shadows = false
		l.Parent = p
	end
	-- a screen on a wall, facing `c`'s -Z; its label is driven by Client/TuneBay
	local function screen(c: CFrame, s: Vector2, name: string, words: string, colour: Color3): Part
		local p = box(props, Vector3.new(s.X, s.Y, 0.3), c, rgb(10, 12, 16), M.SmoothPlastic)
		p.Name = name
		local label = text(p, Enum.NormalId.Front, words, colour, Enum.Font.Code, true)
		label.TextScaled = true
		return p
	end

	-- Logos and name boards (2027-01-01): flat pieces laid out on a sign face. `c` is the middle of the
	-- face, -Z out of it; u runs to the right as you look at the sign, v up; `lift` is how far the
	-- front of the piece stands off the face. Pieces over each other differ by 0.15 or more.
	local function bar(c: CFrame, u1: number, v1: number, u2: number, v2: number, thick: number, lift: number, colour: Color3, mat: Enum.Material): Part
		local du, dv = u2 - u1, v2 - v1
		local back = if lift > 0.4 then 0.26 else 0 -- its own plane behind too (roof signs show their backs)
		return box(
			trim,
			Vector3.new(math.sqrt(du * du + dv * dv), thick, lift - back),
			c * CFrame.new(-(u1 + u2) / 2, (v1 + v2) / 2, -(lift + back) / 2) * CFrame.Angles(0, 0, math.atan2(dv, -du)),
			colour,
			mat
		)
	end
	local function disc(c: CFrame, u: number, v: number, d: number, lift: number, colour: Color3, mat: Enum.Material): Part
		return cyl(trim, lift, d, c * CFrame.new(-u, v, -lift / 2) * CFrame.Angles(0, math.pi / 2, 0), colour, mat)
	end
	-- part of a ring, from angle a0 to a1 (degrees, 0 = right, anticlockwise)
	local function arc(c: CFrame, u: number, v: number, r: number, a0: number, a1: number, n: number, thick: number, lift: number, colour: Color3, mat: Enum.Material)
		for i = 1, n do
			local p, q = math.rad(a0 + (a1 - a0) * (i - 1) / n), math.rad(a0 + (a1 - a0) * i / n)
			bar(c, u + math.cos(p) * r, v + math.sin(p) * r, u + math.cos(q) * r, v + math.sin(q) * r, thick, lift, colour, mat)
		end
	end
	-- a name: an invisible plate just over the board with the words on it, outlined
	local function name(c: CFrame, u: number, v: number, w: number, h: number, lift: number, words: string, fg: Color3, edge: Color3, font: Font): TextLabel
		local p = box(trim, Vector3.new(w, h * 1.35, 0.1), c * CFrame.new(-u, v, -lift), edge, M.SmoothPlastic)
		p.Transparency = 1
		local label = text(p, Enum.NormalId.Front, words, fg, Enum.Font.GothamBlack, true)
		label.FontFace = font
		local stroke = Instance.new("UIStroke")
		stroke.Color = edge
		stroke.Thickness = 4
		stroke.LineJoinMode = Enum.LineJoinMode.Miter
		stroke.Parent = label
		return label
	end
	local function family(file: string, slant: boolean?): Font
		return Font.new(`rbxasset://fonts/families/{file}.json`, Enum.FontWeight.Heavy, if slant then Enum.FontStyle.Italic else Enum.FontStyle.Normal)
	end
	local function glowSign(p: Part)
		CollectionService:AddTag(p, "NeonSign")
	end

	-- Floor (the PrimaryPart): its top at y = 0.2.
	local floorColour = ({
		rgb(112, 102, 88),
		rgb(150, 150, 152),
		rgb(66, 68, 74),
		rgb(196, 198, 204),
		rgb(20, 21, 26),
	})[tier]
	local floorMat = ({ M.Concrete, M.Concrete, M.Concrete, M.SmoothPlastic, M.SmoothPlastic })[tier]
	local floor = box(model, Vector3.new(W - 0.4, 0.4, L - 0.4), at(0, 0, 0), floorColour, floorMat, true)
	floor.Name = "Floor"
	if tier == 5 then
		floor.Reflectance = 0.28 -- obsidian, reflective
	end
	model.PrimaryPart = floor

	-- Walls: sides and back full, the front with the door openings.
	local wallColour = ({
		rgb(128, 76, 52),
		rgb(196, 196, 192),
		rgb(52, 55, 62),
		rgb(214, 216, 220),
		rgb(72, 76, 86),
	})[tier]
	local wallMat = ({ M.CorrodedMetal, M.Concrete, M.SmoothPlastic, M.SmoothPlastic, M.Metal })[tier]
	local inset = if tier == 5 then 10 else 0 -- tier 5's rounded corners
	local function wall(s: Vector3, c: CFrame): Part
		return box(walls, s, c, wallColour, wallMat, true)
	end
	wall(Vector3.new(1, H, L - 2 * inset), at(-W / 2 + 0.5, H / 2, 0))
	wall(Vector3.new(1, H, L - 2 * inset), at(W / 2 - 0.5, H / 2, 0))
	wall(Vector3.new(W - 2 * inset, H, 1), at(0, H / 2, L / 2 - 0.5))
	local frontZ = -L / 2 + 0.5
	-- openings in the front: the doors, and tier 4's showroom glass
	local openings: { Door } = table.clone(doors)
	if tier == 4 then
		table.insert(openings, { x = W / 4, w = W / 2 - 4, h = H - 2 })
	end
	table.sort(openings, function(a, b)
		return a.x < b.x
	end)
	local edges = { -W / 2 + inset }
	for _, d in openings do
		table.insert(edges, d.x - d.w / 2)
		table.insert(edges, d.x + d.w / 2)
		wall(Vector3.new(d.w, H - d.h, 1), at(d.x, d.h + (H - d.h) / 2, frontZ))
	end
	table.insert(edges, W / 2 - inset)
	for i = 1, #edges, 2 do
		local a, b = edges[i], edges[i + 1]
		if b - a > 0.05 then
			wall(Vector3.new(b - a, H, 1), at((a + b) / 2, H / 2, frontZ))
		end
	end
	if tier == 5 then
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local c = cyl(
					walls,
					H,
					inset * 2,
					upright(sx * (W / 2 - inset), H / 2, sz * (L / 2 - inset)),
					wallColour,
					wallMat
				)
				c.CanCollide, c.CanQuery, c.CastShadow = true, true, true
			end
		end
	end

	-- Bands round the outside at height y (h tall), skipping the door openings.
	local function band(y: number, h: number, colour: Color3, mat: Enum.Material, out: number?)
		local o = out or 0.15
		local parent: Instance = trim
		box(parent, Vector3.new(0.3, h, L - 2 * inset), at(-W / 2 - o, y, 0), colour, mat)
		box(parent, Vector3.new(0.3, h, L - 2 * inset), at(W / 2 + o, y, 0), colour, mat)
		box(parent, Vector3.new(W - 2 * inset, h, 0.3), at(0, y, L / 2 + o), colour, mat)
		local from = -W / 2 + inset
		local pieces: { { number } } = {}
		for _, d in openings do
			if y - h / 2 < d.h then
				table.insert(pieces, { from, d.x - d.w / 2 })
				from = d.x + d.w / 2
			end
		end
		table.insert(pieces, { from, W / 2 - inset })
		for _, piece in pieces do
			if piece[2] - piece[1] > 0.1 then
				box(
					parent,
					Vector3.new(piece[2] - piece[1], h, 0.3),
					at((piece[1] + piece[2]) / 2, y, -L / 2 - o),
					colour,
					mat
				)
			end
		end
		if inset > 0 then -- round the corners: a thin disc whose rim shows past the corner column
			for _, sx in { -1, 1 } do
				for _, sz in { -1, 1 } do
					cyl(
						parent,
						h,
						inset * 2 + o * 2,
						upright(sx * (W / 2 - inset), y, sz * (L / 2 - inset)),
						colour,
						mat
					)
				end
			end
		end
	end

	-- Roof
	if tier == 1 then
		local rh = 7
		for _, s in { -1, 1 } do
			-- two wedges meeting at the ridge (along Z), corrugated and rusty
			local w = wedge(
				roof,
				Vector3.new(L + 2, rh, W / 2 + 1.5),
				at(s * (W / 4 + 0.25), H + rh / 2, 0) * CFrame.Angles(0, -s * math.pi / 2, 0),
				rgb(116, 70, 50),
				M.CorrodedMetal
			)
			w.CastShadow = true
		end
		for _, z in { -L / 2 + 0.5, L / 2 - 0.5 } do -- gable ends
			for _, s in { -1, 1 } do
				wedge(
					walls,
					Vector3.new(1, rh, W / 2),
					at(s * W / 4, H + rh / 2, z) * CFrame.Angles(0, -s * math.pi / 2, 0),
					wallColour,
					wallMat
				)
			end
		end
	else
		local r = box(
			roof,
			Vector3.new(W - 2 * inset + 0.6, 1, L + 0.6),
			at(0, H + 0.5, 0),
			rgb(150, 152, 156),
			M.Concrete,
			true
		)
		r.CastShadow = true
		if inset > 0 then
			box(roof, Vector3.new(W + 0.6, 1, L - 2 * inset), at(0, H + 0.5, 0), rgb(150, 152, 156), M.Concrete)
			for _, sx in { -1, 1 } do
				for _, sz in { -1, 1 } do
					cyl(
						roof,
						1,
						inset * 2,
						upright(sx * (W / 2 - inset), H + 0.5, sz * (L / 2 - inset)),
						rgb(150, 152, 156),
						M.Concrete
					)
				end
			end
		end
	end

	-- Door panels: roll-up metal (1-3), sliding glass + steel (4), an energy field (5).
	local spanA, spanB = math.huge, -math.huge
	for _, d in doors do
		spanA, spanB = math.min(spanA, d.x - d.w / 2), math.max(spanB, d.x + d.w / 2)
	end
	doorFolder:SetAttribute("HalfSpan", (spanB - spanA) / 2)
	doorFolder:SetAttribute("Tier", tier)
	local hinge =
		box(doorFolder, Vector3.new(1, 1, 1), at((spanA + spanB) / 2, doors[1].h / 2, -L / 2 + 1), rgb(0, 0, 0), M.SmoothPlastic)
	hinge.Name = "DoorHinge"
	hinge.Transparency = 1
	doorFolder:SetAttribute("Style", if tier <= 3 then "Roll" elseif tier == 4 then "Slide" else "Field")
	if not bay then -- Client/TuneBay opens it as you come near (doors start shut)
		CollectionService:AddTag(doorFolder, "AbdurTuneDoor")
	end
	local doorColour = ({ rgb(150, 98, 70), rgb(196, 198, 200), rgb(70, 74, 82) })[tier]
	for _, d in doors do
		local z = -L / 2 + 1.25
		if tier <= 3 then
			local closed = at(d.x, d.h / 2, z)
			local open = at(d.x, d.h - 0.4, z)
			local panel = box(doorFolder, Vector3.new(d.w, d.h, 0.3), closed, doorColour, M.Metal)
			panel.Name = "Panel"
			panel:SetAttribute("ClosedCFrame", closed)
			panel:SetAttribute("OpenCFrame", open)
			panel:SetAttribute("ClosedSize", Vector3.new(d.w, d.h, 0.3))
			panel:SetAttribute("OpenSize", Vector3.new(d.w, 0.8, 0.6))
		elseif tier == 4 then
			for _, s in { -1, 1 } do
				local closed = at(d.x + s * d.w / 4, d.h / 2, z)
				local open = at(d.x + s * (d.w * 0.75 - 0.7), d.h / 2, z)
				local panel = box(doorFolder, Vector3.new(d.w / 2, d.h, 0.3), closed, rgb(40, 60, 70), M.Glass)
				panel.Name = "Panel"
				panel.Transparency = 0.45
				panel:SetAttribute("ClosedCFrame", closed)
				panel:SetAttribute("OpenCFrame", open)
			end
		else
			local panel =
				box(doorFolder, Vector3.new(d.w, d.h, 0.2), at(d.x, d.h / 2, z), rgb(80, 230, 255), M.ForceField)
			panel.Name = "Panel"
			panel.Transparency = 0.2
			panel:SetAttribute("ClosedTransparency", 0.2)
			panel:SetAttribute("OpenTransparency", 1)
		end
	end

	for _, panel in doorFolder:GetChildren() do
		if panel.Name == "Panel" and panel:IsA("BasePart") then
			panel.CanCollide = true
		end
	end

	-- TuneZone: from just inside the door(s) to the back wall (deep, so a fast car can't pass
	-- through it between two checks); Server/TuneGarages checks for cars in it.
	local zone: BasePart? = nil
	if not bay then
		local x0, x1 = math.huge, -math.huge
		for _, d in doors do
			x0, x1 = math.min(x0, d.x - d.w / 2), math.max(x1, d.x + d.w / 2)
		end
		local z = box(
			zoneFolder,
			Vector3.new(x1 - x0, 12, L - 4),
			at((x0 + x1) / 2, 6, -1),
			rgb(80, 255, 120),
			M.SmoothPlastic
		)
		z.Name = "TuneZone"
		z.Transparency = 1
		zone = z
		-- the green floor marker over it
		for _, sx in { -1, 1 } do
			box(
				zoneFolder,
				Vector3.new(0.5, 0.2, 10),
				at((x0 + x1) / 2 + sx * ((x1 - x0) / 2 - 1), 0.23, -L / 2 + 6),
				rgb(60, 255, 110),
				M.Neon
			)
		end
		local mark = box(
			zoneFolder,
			Vector3.new(math.min(x1 - x0 - 4, 14), 0.2, 3),
			at((x0 + x1) / 2, 0.23, -L / 2 + 6),
			rgb(20, 40, 24),
			M.SmoothPlastic
		)
		mark.Transparency = 1
		text(mark, Enum.NormalId.Top, "TUNE ZONE", rgb(80, 255, 130), Enum.Font.GothamBlack, true)
	end

	local spotXZ = SPOTS[tier]
	-- facing +Z, into the shop; on top of tier 5's turntable
	local spot = at(spotXZ[1], if tier == 5 then 0.7 else 0.2, spotXZ[2]) * CFrame.Angles(0, math.pi, 0)
	-- the parking mark in a bay (glowing outline), tier 1's green TUNE ZONE
	local function parkMark(colour: Color3, w: number, l: number)
		for _, sx in { -1, 1 } do
			box(props, Vector3.new(0.5, 0.2, l), at(spotXZ[1] + sx * w / 2, 0.23, spotXZ[2]), colour, M.Neon)
		end
		for _, sz in { -1, 1 } do
			box(props, Vector3.new(w + 0.5, 0.2, 0.5), at(spotXZ[1], 0.23, spotXZ[2] + sz * l / 2), colour, M.Neon)
		end
	end
	local ceiling = ({
		rgb(255, 226, 170),
		rgb(240, 248, 255),
		rgb(255, 236, 214),
		rgb(230, 248, 255),
		rgb(170, 240, 255),
	})[tier]

	if tier == 1 then
		-- Rusty patches, a wood skirt, the DRIVE-IN board.
		band(2.5, 5, rgb(112, 84, 58), M.WoodPlanks, 0.2)
		for i, p in { { -1, 5 }, { 1, -8 }, { -1, -12 } } do
			box(
				trim,
				Vector3.new(0.3, 5, 7),
				at(p[1] * (W / 2 + 0.35), 9 - i, p[2]) * CFrame.Angles(math.rad(4 * i), 0, 0),
				rgb(120 + i * 12, 70, 44),
				M.CorrodedMetal
			)
		end
		do
			local teal, cream, rust = rgb(18, 84, 92), rgb(255, 236, 196), rgb(206, 74, 36)
			local back = at(0, 16.7, -L / 2 - 1.4)
			bar(back, -12.4, 0, 12.4, 0, 4.8, 0.3, rust, M.SmoothPlastic)
			glowSign(bar(back, -12, 0, 12, 0, 4, 0.5, teal, M.SmoothPlastic))
			name(back, 0, 0, 22, 3, 0.6, "BARAK TUNES", cream, rgb(10, 40, 46), family("LuckiestGuy"))
			for i = -8, 8 do
				for _, v in { -2.2, 2.2 } do
					disc(back, i * 1.5, v, 0.34, 0.65, rgb(255, 206, 110), M.Neon)
				end
			end
			for _, s in { -1, 1 } do
				box(trim, Vector3.new(0.4, 0.4, 1.4), at(s * 8, 15, -L / 2 - 0.7), rgb(46, 42, 38), M.Metal)
			end
			disc(back, 0, 5.9, 7.6, 0.8, rgb(28, 28, 30), M.Rubber)
			arc(back, 0, 5.9, 3.55, 0, 360, 24, 0.3, 1, rgb(60, 60, 64), M.Rubber)
			disc(back, 0, 5.9, 5.8, 1, cream, M.SmoothPlastic)
			disc(back, 0, 5.9, 5.2, 1.2, teal, M.SmoothPlastic)
			for _, s in { -1, 1 } do -- crossed wrenches
				local lift = if s < 0 then 1.4 else 1.6
				bar(back, -1.2 * s, 4.7, 1.2 * s, 7.1, 0.5, lift, cream, M.SmoothPlastic)
				for _, e in { -1, 1 } do
					disc(back, 1.35 * s * e, 5.9 + 1.35 * e, 1.3, lift + 0.15, cream, M.SmoothPlastic)
					bar(back, 1.35 * s * e, 5.9 + 1.35 * e, 1.95 * s * e, 5.9 + 1.95 * e, 0.5, lift + 0.3, teal, M.SmoothPlastic)
				end
			end
		end
		-- Tyres, workbench, drums, a red toolbox.
		for i = 0, 2 do
			for _, z in { 12, 16.5 } do
				cyl(props, 1.6, 4, upright(-W / 2 + 4, 1 + i * 1.6, z), rgb(24, 24, 26), M.Rubber)
			end
		end
		box(props, Vector3.new(4, 0.5, 10), at(W / 2 - 3, 3.4, 12), rgb(120, 92, 60), M.WoodPlanks, true)
		for _, z in { 8, 16 } do
			box(props, Vector3.new(3.4, 3.2, 0.5), at(W / 2 - 3, 1.7, z), rgb(70, 60, 50), M.Metal)
		end
		box(props, Vector3.new(2.5, 3, 4), at(W / 2 - 3, 5.2, 14), rgb(190, 30, 30), M.SmoothPlastic)
		for _, z in { -6, -2.5 } do
			cyl(props, 4, 3, upright(W / 2 - 2.5, 2.2, z), rgb(160, 40, 30), M.Metal)
		end
		parkMark(rgb(60, 255, 110), 12, 20)
		if bay then
			local mark = box(
				props,
				Vector3.new(10, 0.2, 2.6),
				at(spotXZ[1], 0.24, spotXZ[2] + 12),
				rgb(0, 0, 0),
				M.SmoothPlastic
			)
			mark.Transparency = 1
			text(mark, Enum.NormalId.Top, "TUNE ZONE", rgb(80, 255, 130), Enum.Font.GothamBlack, true)
		end
		local bulb = box(lighting, Vector3.new(1.4, 1, 1.4), at(0, H - 1, 4), ceiling, M.Neon)
		lamp(bulb, 34, 1.6, ceiling)
		-- Detail pass (2026-12-20): corrugation ribs, a timber door frame, two gooseneck lamps,
		-- a ridge cap and fascia boards. Everything sits face to face, nothing overlaps.
		local rib, wood = rgb(100, 58, 40), rgb(96, 70, 46)
		for z = -L / 2 + 2, L / 2 - 2, 2 do
			for _, s in { -1, 1 } do
				box(trim, Vector3.new(0.2, H - 5, 0.4), at(s * (W / 2 + 0.1), 5 + (H - 5) / 2, z), rib, M.CorrodedMetal)
			end
		end
		for x = -W / 2 + 2, W / 2 - 2, 2 do
			box(trim, Vector3.new(0.4, H - 5, 0.2), at(x, 5 + (H - 5) / 2, L / 2 + 0.1), rib, M.CorrodedMetal)
		end
		for _, x in { 11, 13, 15, 17 } do
			for _, s in { -1, 1 } do
				box(trim, Vector3.new(0.4, H - 5, 0.2), at(s * x, 5 + (H - 5) / 2, -L / 2 - 0.1), rib, M.CorrodedMetal)
			end
		end
		local door = doors[1]
		for _, s in { -1, 1 } do
			box(
				trim,
				Vector3.new(1, door.h + 0.1, 0.5),
				at(s * (door.w / 2 + 0.5), (door.h + 0.1) / 2 + 0.1, -L / 2 - 0.6),
				wood,
				M.WoodPlanks
			)
		end
		box(trim, Vector3.new(door.w + 2, 0.7, 0.5), at(0, door.h + 0.55, -L / 2 - 0.6), wood, M.WoodPlanks)
		for _, s in { -1, 1 } do
			local x = s * 13.6
			box(trim, Vector3.new(0.3, 0.3, 1.6), at(x, 14.8, -L / 2 - 0.8), rgb(34, 38, 34), M.Metal)
			box(trim, Vector3.new(1.4, 0.5, 1), at(x, 14.4, -L / 2 - 1.9), rgb(46, 74, 54), M.Metal)
			local glow = box(lighting, Vector3.new(1, 0.1, 0.6), at(x, 14.1, -L / 2 - 1.9), rgb(255, 214, 150), M.Neon)
			local downlight = Instance.new("SpotLight")
			downlight.Face = Enum.NormalId.Bottom
			downlight.Angle = 90
			downlight.Range = 20
			downlight.Brightness = 2
			downlight.Color = rgb(255, 214, 150)
			downlight.Parent = glow
		end
		box(roof, Vector3.new(1.6, 0.5, L + 2.4), at(0, H + 7.25, 0), rgb(84, 52, 38), M.Metal)
		for _, s in { -1, 1 } do
			box(trim, Vector3.new(0.4, 0.8, L + 2), at(s * (W / 2 + 1.2), H + 0.2, 0), wood, M.WoodPlanks)
		end
	elseif tier == 2 then
		band(H - 3.4, 2.4, rgb(204, 32, 38), M.SmoothPlastic)
		band(1.2, 2.4, rgb(30, 74, 186), M.SmoothPlastic)
		box(trim, Vector3.new(W + 1, 0.8, L + 1), at(0, H + 1.2, 0), rgb(120, 122, 126), M.Concrete)
		for _, d in doors do
			for _, s in { -1, 1 } do
				box(
					trim,
					Vector3.new(1.2, d.h, 1.5),
					at(d.x + s * (d.w / 2 + 0.4), d.h / 2, -L / 2 + 0.1),
					rgb(30, 74, 186),
					M.Metal
				)
			end
		end
		sign(
			trim,
			Vector3.new(22, 2.6, 0.4),
			at(0, H - 0.8, -L / 2 - 0.4),
			"TYRES  ·  WHEELS  ·  TUNING",
			rgb(30, 74, 186),
			rgb(250, 250, 250),
			M.SmoothPlastic,
			Enum.Font.GothamBlack,
			false
		)
		-- Two-post lift at the left bay; the arms (LiftArm) rise with the car (Client/TuneBay).
		for _, sx in { -1, 1 } do
			box(
				props,
				Vector3.new(1.4, 12, 1.4),
				at(spotXZ[1] + sx * 6.5, 6.2, spotXZ[2]),
				rgb(30, 74, 186),
				M.Metal,
				true
			)
			for _, sz in { -1, 1 } do
				local arm = box(
					props,
					Vector3.new(4.5, 0.4, 0.8),
					at(spotXZ[1] + sx * 4.4, 0.5, spotXZ[2] + sz * 3),
					rgb(200, 200, 200),
					M.Metal
				)
				arm.Name = "LiftArm"
			end
		end
		box(props, Vector3.new(14.4, 0.8, 1), at(spotXZ[1], 12.6, spotXZ[2]), rgb(30, 74, 186), M.Metal)
		parkMark(rgb(60, 255, 110), 11, 20)
		-- Red tool chests along the back wall, tyres on the right.
		for i = 0, 2 do
			box(
				props,
				Vector3.new(4, 4.5, 2.4),
				at(-W / 2 + 4 + i * 5, 2.5, L / 2 - 2),
				rgb(196, 28, 30),
				M.SmoothPlastic,
				true
			)
		end
		for i = 0, 3 do
			cyl(props, 1.6, 4.2, upright(W / 2 - 4, 1 + i * 1.6, L / 2 - 5), rgb(24, 24, 26), M.Rubber)
		end
		box(props, Vector3.new(3, 3.4, 10), at(W / 2 - 2.5, 1.9, 6), rgb(80, 82, 88), M.Metal, true)
		for _, z in { -L / 4, L / 4 } do
			local strip = box(lighting, Vector3.new(W * 0.55, 0.3, 1), at(0, H - 0.4, z), ceiling, M.Neon)
			lamp(strip, 32, 1.4, ceiling)
		end
		-- Detail pass (2026-12-20): a stepped parapet carrying a lit sign box, striped awnings
		-- over the bays, framed side windows, an OPEN plaque and corner downpipes.
		local red, white, steel = rgb(204, 32, 38), rgb(244, 244, 240), rgb(120, 124, 130)
		local py = H + 1.6 -- top of the roof cap
		local pz = (L + 1) / 2 - 0.4
		for _, s in { -1, 1 } do
			box(walls, Vector3.new(W + 1, 3, 0.8), at(0, py + 1.5, s * pz), white, M.Concrete)
			box(walls, Vector3.new(0.8, 3, L - 0.6), at(s * ((W + 1) / 2 - 0.4), py + 1.5, 0), white, M.Concrete)
			box(
				trim,
				Vector3.new((W + 1) / 2 - 13, 0.4, 0.8),
				at(s * ((W + 1) / 4 + 6.5), py + 3.2, -pz),
				red,
				M.SmoothPlastic
			)
		end
		box(walls, Vector3.new(26, 4, 0.8), at(0, py + 5, -pz), white, M.Concrete)
		box(trim, Vector3.new(26.4, 0.4, 1), at(0, py + 7.2, -pz), red, M.SmoothPlastic)
		do
			local navy, chrome = rgb(18, 34, 84), rgb(214, 218, 224)
			local face = at(0, py + 5, -pz - 0.4)
			bar(face, -13.6, 0, 13.6, 0, 5, 0.3, navy, M.SmoothPlastic)
			glowSign(bar(face, -13.2, 0, 13.2, 0, 4.2, 0.5, red, M.SmoothPlastic))
			for _, v in { -1.75, 1.75 } do
				bar(face, -12.8, v, 12.8, v, 0.18, 0.65, rgb(255, 244, 220), M.Neon)
			end
			local wu = -10.4
			name(face, 2.7, 0.1, 20, 2.9, 0.6, "MANNY & SONS", white, navy, family("Montserrat", true))
			for i = 0, 2 do -- wings
				for _, s in { -1, 1 } do
					bar(face, wu + s * 2.4, 4.2 - i * 0.9, wu + s * (7.4 - i * 1.3), 5.8 - i * 1.15, 0.55, 0.8, if i == 1 then red else chrome, M.SmoothPlastic)
				end
			end
			local wv = 2.4
			disc(face, wu, wv, 6.8, 1, rgb(24, 24, 27), M.Rubber)
			disc(face, wu, wv, 5.2, 1.2, chrome, M.Metal)
			disc(face, wu, wv, 4.6, 1.35, rgb(40, 42, 48), M.SmoothPlastic)
			for i = 0, 4 do
				local a = math.rad(90 + i * 72)
				bar(face, wu, wv, wu + math.cos(a) * 2.35, wv + math.sin(a) * 2.35, 0.7, 1.55, chrome, M.Metal)
			end
			disc(face, wu, wv, 1.5, 1.75, red, M.SmoothPlastic)
		end
		for _, d in doors do
			local n = 6
			local sw = (d.w + 2) / n
			for i = 0, n - 1 do
				local pivot = at(d.x - (d.w + 2) / 2 + sw * (i + 0.5), 14.6, -L / 2 - 0.4)
					* CFrame.Angles(math.rad(-22), 0, 0)
				local c = if i % 2 == 0 then red else white
				box(trim, Vector3.new(sw, 0.2, 4), pivot * CFrame.new(0, -0.1, -2), c, M.Fabric)
				local lip = (pivot * CFrame.new(0, -0.2, -4)).Position
				box(
					trim,
					Vector3.new(sw, 0.9, 0.1),
					CFrame.new(lip) * cf.Rotation * CFrame.new(0, -0.47, -0.06),
					c,
					M.Fabric
				)
			end
		end
		for _, s in { -1, 1 } do
			for _, z in { -12, 0, 12 } do
				local x = s * (W / 2 + 0.1)
				local g = box(glass, Vector3.new(0.2, 3, 8), at(x, 9.5, z), rgb(44, 62, 80), M.Glass)
				g.Transparency, g.Reflectance = 0.15, 0.25
				local fx = s * (W / 2 + 0.15)
				for _, y in { 7.8, 11.2 } do
					box(trim, Vector3.new(0.3, 0.4, 8.8), at(fx, y, z), steel, M.Metal)
				end
				for _, dz in { -4.2, 4.2 } do
					box(trim, Vector3.new(0.3, 3, 0.4), at(fx, 9.5, z + dz), steel, M.Metal)
				end
			end
			cyl(trim, H + 0.7, 0.5, upright(s * (W / 2 + 0.6), (H + 0.7) / 2 + 0.1, -L / 2 - 0.6), steel, M.Metal)
		end
		sign(
			trim,
			Vector3.new(3.6, 1.4, 0.3),
			at(0, 8, -L / 2 - 0.15),
			"OPEN",
			rgb(20, 22, 26),
			rgb(255, 70, 60),
			M.SmoothPlastic,
			Enum.Font.GothamBlack,
			true
		)
	elseif tier == 3 then
		local orange = rgb(255, 128, 24)
		band(H - 0.6, 1.2, orange, M.Metal)
		band(0.5, 1, rgb(30, 32, 36), M.SmoothPlastic)
		for i = 1, 5 do -- panel seams
			local x = -W / 2 + i * W / 6
			box(trim, Vector3.new(0.3, H - 2.2, 0.3), at(x, 1 + (H - 2.2) / 2, L / 2 + 0.15), rgb(36, 38, 44), M.SmoothPlastic)
		end
		for _, d in doors do
			for _, s in { -1, 1 } do
				box(
					trim,
					Vector3.new(1, d.h, 1.5),
					at(d.x + s * (d.w / 2 + 0.3), d.h / 2, -L / 2 + 0.1),
					orange,
					M.Metal
				)
			end
			box(trim, Vector3.new(d.w + 1.6, 1, 1.5), at(d.x, d.h + 0.3, -L / 2 + 0.1), orange, M.Metal)
			sign(
				trim,
				Vector3.new(8, 1.4, 0.3),
				at(d.x, d.h + 1.8, -L / 2 - 0.2),
				"DRIVE-IN",
				rgb(30, 32, 36),
				rgb(255, 255, 255),
				M.SmoothPlastic,
				Enum.Font.GothamBold,
				false
			)
		end
		do
			local hot, ink, white = rgb(255, 36, 40), rgb(14, 15, 18), rgb(245, 246, 250)
			local face = at(0, H + 4.9, -L / 2 + 0.6)
			bar(face, -17.4, 0, 19.4, 0, 7, 0.4, rgb(70, 73, 80), M.Metal)
			glowSign(bar(face, -17, 0, 19, 0, 6.4, 0.6, ink, M.SmoothPlastic))
			name(face, 5.6, 0.95, 25, 3.7, 0.7, "REDLINE", white, rgb(150, 10, 16), family("Montserrat", true))
			name(face, 5.6, -2.05, 17, 1.3, 0.7, "MOTORWORKS", hot, ink, family("Montserrat", true))
			bar(face, -6.6, -1.15, 18.2, -1.15, 0.22, 0.8, hot, M.Neon)
			local gu, gv = -12.6, 0.6
			disc(face, gu, gv, 10.4, 0.8, rgb(150, 153, 160), M.Metal)
			disc(face, gu, gv, 9.8, 1, ink, M.SmoothPlastic)
			arc(face, gu, gv, 4.3, 225, 45, 9, 0.42, 1.2, white, M.Neon)
			arc(face, gu, gv, 4.3, 45, -45, 5, 0.75, 1.25, hot, M.Neon)
			for i = 0, 8 do
				local a = math.rad(225 - i * 33.75)
				local u, v = math.cos(a), math.sin(a)
				bar(face, gu + u * 3.1, gv + v * 3.1, gu + u * 3.8, gv + v * 3.8, 0.26, 1.2, if i >= 6 then hot else white, M.SmoothPlastic)
			end
			bar(face, gu - 0.9, gv - 0.35, gu + 3.5, gv + 1.35, 0.42, 1.45, hot, M.Neon)
			disc(face, gu, gv, 1.5, 1.65, rgb(190, 193, 200), M.Metal)
			name(face, gu, gv - 2.5, 3.4, 1, 1.15, "RPM", white, ink, family("Montserrat", true))
		end
		-- Bays: yellow outlines; dyno rollers flush in the right bay, a lift in the left one.
		for _, d in doors do
			for _, sx in { -1, 1 } do
				box(props, Vector3.new(0.5, 0.2, 26), at(d.x + sx * 8, 0.23, 2), rgb(255, 210, 30), M.SmoothPlastic)
			end
			box(props, Vector3.new(16.5, 0.2, 0.5), at(d.x, 0.23, 15), rgb(255, 210, 30), M.SmoothPlastic)
		end
		box(props, Vector3.new(9, 0.2, 14), at(spotXZ[1], 0.21, spotXZ[2]), rgb(28, 28, 32), M.DiamondPlate)
		for _, dz in { -4.6, 4.6 } do
			for _, dx in { -0.9, 0.9 } do
				local roller =
					cyl(props, 8, 1.4, at(spotXZ[1], -0.25, spotXZ[2] + dz + dx), rgb(150, 154, 160), M.DiamondPlate)
				roller.Name = "Roller"
			end
		end
		screen(at(spotXZ[1], 9, L / 2 - 1.2), Vector2.new(12, 5), "DynoScreen", "DYNO\n--- HP", rgb(255, 150, 40))
		for _, sx in { -1, 1 } do -- left-bay lift
			box(props, Vector3.new(1.4, 12, 1.4), at(-15 + sx * 7, 6.2, 2), rgb(30, 90, 200), M.Metal, true)
		end
		-- Shelves with parts on the right wall.
		for i = 0, 2 do
			box(props, Vector3.new(2.4, 0.3, 14), at(W / 2 - 2, 2 + i * 3, 14), rgb(90, 92, 98), M.Metal)
			for k = 0, 2 do
				box(
					props,
					Vector3.new(1.6, 1.4, 2),
					at(W / 2 - 2, 2.9 + i * 3, 9 + k * 5),
					({ rgb(200, 60, 30), rgb(40, 120, 220), rgb(230, 200, 40) })[k + 1],
					M.SmoothPlastic
				)
			end
		end
		for _, z in { -L / 4, L / 4 } do
			local strip = box(lighting, Vector3.new(W * 0.6, 0.3, 1), at(0, H - 0.4, z), ceiling, M.Neon)
			lamp(strip, 36, 1.4, ceiling)
		end
		-- Detail pass (2026-12-20): cladding seams round the sides and front, a framed office
		-- window, a neon blade sign, legs under the roof sign and two rooftop AC units.
		local seam = rgb(36, 38, 44)
		for i = 1, 6 do
			for _, s in { -1, 1 } do
				box(
					trim,
					Vector3.new(0.3, H - 2.2, 0.3),
					at(s * (W / 2 + 0.15), 1 + (H - 2.2) / 2, -L / 2 + i * L / 7),
					seam,
					M.SmoothPlastic
				)
			end
		end
		for _, s in { -1, 1 } do
			box(
				trim,
				Vector3.new(0.3, H - 2.2, 0.3),
				at(s * 30, 1 + (H - 2.2) / 2, -L / 2 - 0.15),
				seam,
				M.SmoothPlastic
			)
		end
		local win = box(glass, Vector3.new(7.2, 8, 0.3), at(0, 7, -L / 2 - 0.15), rgb(30, 40, 52), M.Glass)
		win.Transparency, win.Reflectance = 0.1, 0.3
		local open = text(win, Enum.NormalId.Front, "OPEN", orange, Enum.Font.GothamBlack, true)
		open.Size, open.Position = UDim2.fromScale(0.7, 0.2), UDim2.fromScale(0.15, 0.12)
		CollectionService:AddTag(win, "NeonSign")
		for _, y in { 2.7, 11.3 } do
			box(trim, Vector3.new(8.4, 0.6, 0.4), at(0, y, -L / 2 - 0.2), orange, M.Metal)
		end
		for _, s in { -1, 1 } do
			box(trim, Vector3.new(0.6, 8, 0.4), at(s * 3.9, 7, -L / 2 - 0.2), orange, M.Metal)
		end
		local hot = rgb(255, 36, 40)
		local bz = -L / 2 - 2.1
		local blade = box(trim, Vector3.new(0.6, 10, 3.2), at(-29, 12.6, bz), rgb(14, 15, 18), M.SmoothPlastic)
		for _, face in { Enum.NormalId.Left, Enum.NormalId.Right } do
			text(blade, face, "T\nU\nN\nE", rgb(245, 246, 250), Enum.Font.GothamBlack, true)
		end
		CollectionService:AddTag(blade, "NeonSign")
		box(trim, Vector3.new(0.3, 10.6, 0.25), at(-29, 12.6, bz - 1.725), hot, M.Neon)
		for _, y in { 7.45, 17.75 } do
			box(trim, Vector3.new(0.3, 0.3, 3.2), at(-29, y, bz), hot, M.Neon)
		end
		for _, y in { 9, 16 } do
			box(trim, Vector3.new(0.3, 0.3, 0.5), at(-29, y, -L / 2 - 0.25), rgb(60, 62, 68), M.Metal)
		end
		for _, s in { -12, -1, 1, 14 } do
			box(trim, Vector3.new(0.6, 5, 0.6), at(-s, H + 3.5, -L / 2 + 0.95), rgb(60, 62, 68), M.Metal)
		end
		for _, p in { { -18, 12 }, { 16, 14 } } do
			box(roof, Vector3.new(6, 2.4, 5), at(p[1], H + 2.2, p[2]), rgb(170, 172, 176), M.Metal)
			cyl(roof, 0.3, 3.4, upright(p[1], H + 3.55, p[2]), rgb(40, 42, 46), M.Metal)
		end
	elseif tier == 4 then
		local black, cyan = rgb(20, 22, 26), rgb(0, 220, 255)
		band(H / 2, 3, black, M.SmoothPlastic)
		band(H - 0.8, 1.6, black, M.SmoothPlastic)
		band(H / 2 + 1.9, 0.25, cyan, M.Neon)
		-- Glass showroom: the right of the front is glass between black mullions.
		local g0, g1 = 2, W / 2 - 2
		for _, x in { g0, g0 + (g1 - g0) / 3, g0 + 2 * (g1 - g0) / 3, g1 } do
			box(glass, Vector3.new(1, H - 2, 2), at(x, (H - 2) / 2, frontZ), black, M.SmoothPlastic, true)
		end
		local pane = box(
			glass,
			Vector3.new(g1 - g0, H - 2, 0.3),
			at((g0 + g1) / 2, (H - 2) / 2, frontZ),
			rgb(70, 100, 120),
			M.Glass,
			true
		)
		pane.Transparency = 0.35
		pane.Reflectance = 0.15
		-- Entry arch round the door: black frame, cyan inner line, name over it.
		local d = doors[1]
		for _, s in { -1, 1 } do
			box(
				trim,
				Vector3.new(3.2, d.h + 4, 4),
				at(d.x + s * (d.w / 2 + 1.4), (d.h + 4) / 2, -L / 2 - 1.5),
				black,
				M.SmoothPlastic,
				true
			)
			box(trim, Vector3.new(0.3, d.h, 0.3), at(d.x + s * (d.w / 2 + 0.05), d.h / 2, -L / 2 - 3.6), cyan, M.Neon)
		end
		box(trim, Vector3.new(d.w + 5.6, 4.2, 3.7), at(d.x, d.h + 2, -L / 2 - 1.5), black, M.SmoothPlastic, true)
		box(trim, Vector3.new(d.w, 0.3, 0.3), at(d.x, d.h - 0.1, -L / 2 - 3.6), cyan, M.Neon)
		do
			local ink, ice = rgb(6, 7, 9), rgb(226, 250, 255)
			local face = at(d.x, d.h + 2.1, -L / 2 - 3.35)
			glowSign(bar(face, -13.4, 0, 13.4, 0, 3.4, 0.45, ink, M.SmoothPlastic))
			name(face, 0, 0, 25, 2, 0.55, "VANTABLACK", ice, rgb(0, 90, 110), family("Michroma"))
			bar(face, -13.4, -1.9, 13.4, -1.9, 0.16, 0.6, cyan, M.Neon)
			-- the V: two heavy black strokes edged in light, on a six-sided plate over the arch
			local top = at(d.x, d.h + 8.6, -L / 2 - 2.4)
			bar(top, -4.6, 0, 4.6, 0, 8.6, 0.8, ink, M.SmoothPlastic)
			for _, s in { -1, 1 } do
				bar(top, s * 4.7, -4.3, s * 4.7, 4.3, 0.18, 1, cyan, M.Neon)
				bar(top, s * 3.5, 3.1, 0, -3.2, 1.3, if s < 0 then 1 else 1.15, rgb(38, 42, 50), M.Metal)
				bar(top, s * 3.5, 3.1, 0, -3.2, 0.34, if s < 0 then 1.3 else 1.45, ice, M.Neon)
				bar(top, s * 1.5, 3.1, 0, 0.4, 0.2, if s < 0 then 1 else 1.15, cyan, M.Neon)
				bar(top, s * 4.79, 4.4, 0, 4.4, 0.18, 1, cyan, M.Neon)
			end
		end
		-- Alignment pad: a black plate with cyan guides and four wheel plates.
		box(props, Vector3.new(12, 0.2, 22), at(spotXZ[1], 0.25, spotXZ[2]), black, M.SmoothPlastic)
		for _, sx in { -1, 1 } do
			box(props, Vector3.new(0.3, 0.2, 22), at(spotXZ[1] + sx * 6, 0.37, spotXZ[2]), cyan, M.Neon)
			for _, sz in { -1, 1 } do
				box(
					props,
					Vector3.new(2.6, 0.24, 3),
					at(spotXZ[1] + sx * 3, 0.38, spotXZ[2] + sz * 4.6),
					rgb(150, 154, 160),
					M.DiamondPlate
				)
			end
		end
		-- Telemetry screens on the back wall over a desk.
		for i = -1, 1 do
			screen(at(spotXZ[1] + i * 7.4, 10, L / 2 - 1.2), Vector2.new(7, 4.4), "TelemetryScreen", "TELEMETRY", cyan)
		end
		box(props, Vector3.new(16, 0.4, 3), at(spotXZ[1], 3.2, L / 2 - 3), black, M.SmoothPlastic, true)
		-- Showroom: podium, lounge sofa, table, plant (behind the glass).
		cyl(props, 0.6, 16, upright(W / 4 + 2, 0.5, -L / 2 + 14), rgb(200, 204, 210), M.SmoothPlastic)
		box(props, Vector3.new(10, 2, 3), at(W / 2 - 8, 1.2, 4), black, M.Fabric, true)
		box(props, Vector3.new(10, 2.6, 1), at(W / 2 - 8, 2.4, 5.6), black, M.Fabric)
		box(props, Vector3.new(4, 1.4, 3), at(W / 2 - 8, 0.9, 0), rgb(240, 240, 240), M.Marble)
		cyl(props, 3, 2.6, upright(W / 2 - 3, 1.7, -2), rgb(240, 240, 240), M.SmoothPlastic)
		box(props, Vector3.new(2.6, 3, 2.6), at(W / 2 - 3, 4.6, -2), rgb(60, 140, 70), M.Grass)
		box(props, Vector3.new(0.3, 10, 0.3), at(0, 5, 0), rgb(20, 22, 26), M.SmoothPlastic) -- divider post
		for _, z in { -L / 4, L / 4 } do
			local strip = box(lighting, Vector3.new(W * 0.7, 0.3, 1.2), at(0, H - 0.4, z), ceiling, M.Neon)
			lamp(strip, 40, 1.5, ceiling)
		end
		box(lighting, Vector3.new(0.4, 0.4, L - 4), at(-W / 2 + 1.4, H - 2, 0), cyan, M.Neon)
	else
		local cyan = rgb(60, 230, 255)
		for _, y in { 4, 11, 18, H - 2 } do
			band(y, 0.5, cyan, M.Neon, 0.25)
		end
		-- Portal: a huge rounded frame round the door with a cyan rim.
		local d = doors[1]
		local frame = rgb(46, 50, 58)
		for _, s in { -1, 1 } do
			box(
				trim,
				Vector3.new(5.2, d.h + 2, 5.8),
				at(s * (d.w / 2 + 2.4), (d.h + 2) / 2, -L / 2 - 2.1),
				frame,
				M.Metal,
				true
			)
			box(trim, Vector3.new(0.4, d.h, 0.4), at(s * (d.w / 2 + 0.2), d.h / 2, -L / 2 - 5.2), cyan, M.Neon)
		end
		box(trim, Vector3.new(d.w + 5, 4.2, 5.5), at(0, d.h + 2, -L / 2 - 2.1), frame, M.Metal, true)
		for _, s in { -1, 1 } do -- rounded top corners
			cyl(
				trim,
				5.8,
				5,
				at(s * (d.w / 2 + 2.5), d.h + 1.5, -L / 2 - 2.1) * CFrame.Angles(0, math.pi / 2, 0),
				frame,
				M.Metal
			)
		end
		box(trim, Vector3.new(d.w, 0.4, 0.4), at(0, d.h - 0.3, -L / 2 - 5), cyan, M.Neon)
		do
			local gold, white = rgb(255, 156, 52), rgb(255, 240, 214)
			local face = at(0, d.h + 2, -L / 2 - 4.85)
			glowSign(bar(face, -14, 0, 14, 0, 3.4, 0.5, rgb(8, 9, 13), M.SmoothPlastic))
			name(face, 0, 0, 26.4, 2.1, 0.6, "EVENT HORIZON", white, rgb(150, 66, 10), family("Michroma"))
			for _, v in { -1.85, 1.85 } do
				bar(face, -14, v, 14, v, 0.16, 0.65, gold, M.Neon)
			end
			local hole = at(0, 33, -L / 2 - 2)
			cyl(trim, 5.6, 1.6, upright(0, d.h + 6.6, -L / 2 - 2), frame, M.Metal)
			local ball = box(trim, Vector3.new(8, 8, 8), hole, rgb(0, 0, 0), M.SmoothPlastic)
			ball.Shape = Enum.PartType.Ball
			arc(hole, 0, 0, 4.5, 0, 360, 32, 0.35, 0.35, white, M.Neon)
			local tilt = hole * CFrame.Angles(math.rad(-14), 0, math.rad(12)) * CFrame.Angles(math.pi / 2, 0, 0)
			arc(tilt, 0, 0, 5.6, 0, 360, 32, 0.5, 0.16, white, M.Neon)
			arc(tilt, 0, 0, 6.5, 0, 360, 36, 0.9, 0.2, gold, M.Neon)
			arc(tilt, 0, 0, 7.6, 0, 360, 40, 0.5, 0.14, rgb(214, 84, 30), M.Neon)
		end
		-- Glowing skylight disc on the roof.
		cyl(roof, 0.6, 30, upright(0, H + 1.2, 6), cyan, M.Neon)
		-- Showcase turntable, its glowing rim, and the laser aero-scanning arch over it.
		local table_ = cyl(props, 0.6, 30, upright(spotXZ[1], 0.4, spotXZ[2]), rgb(40, 44, 52), M.Metal)
		table_.Name = "Turntable"
		table_.CanCollide, table_.CanQuery = true, true
		cyl(props, 0.3, 31, upright(spotXZ[1], 0.3, spotXZ[2]), cyan, M.Neon)
		local arch = Instance.new("Model")
		arch.Name = "LaserArch"
		arch.Parent = props
		for _, s in { -1, 1 } do
			box(arch, Vector3.new(1.4, 13, 1.4), at(spotXZ[1] + s * 13, 6.7, spotXZ[2]), frame, M.Metal)
			box(arch, Vector3.new(0.3, 12, 0.3), at(spotXZ[1] + s * 12.2, 6.7, spotXZ[2]), rgb(255, 60, 90), M.Neon)
		end
		box(arch, Vector3.new(27.4, 1.4, 1.4), at(spotXZ[1], 13.2, spotXZ[2]), frame, M.Metal)
		local beam = box(arch, Vector3.new(24, 11.5, 0.1), at(spotXZ[1], 6.7, spotXZ[2]), rgb(255, 60, 90), M.Neon)
		beam.Name = "LaserBeam"
		beam.Transparency = 0.9
		arch.PrimaryPart = beam
		-- Terminals: glass consoles with screens on the right.
		for i = 0, 1 do
			local z = 4 + i * 14
			box(props, Vector3.new(4, 3, 8), at(W / 2 - 8, 1.7, z), rgb(30, 60, 80), M.Glass, true).Transparency = 0.3
			screen(
				at(W / 2 - 8, 6.4, z) * CFrame.Angles(0, math.pi / 2, 0) * CFrame.Angles(math.rad(-12), 0, 0),
				Vector2.new(8, 4.4),
				"TelemetryScreen",
				"AERO SCAN",
				cyan
			)
		end
		for _, z in { -L / 4, L / 4 } do
			local ring = cyl(lighting, 0.3, 14, upright(0, H - 0.4, z), ceiling, M.Neon)
			lamp(ring, 44, 1.4, ceiling)
		end
	end

	model:SetAttribute("Spot", spot)
	return { model = model, size = size, doors = doors, spot = spot, zone = zone }
end

return TuneShops
