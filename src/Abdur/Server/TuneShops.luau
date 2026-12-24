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

	-- Floor (the PrimaryPart): its top at y = 0.2.
	local floorColour = ({
		rgb(112, 102, 88),
		rgb(150, 150, 152),
		rgb(66, 68, 74),
		rgb(196, 198, 204),
		rgb(20, 21, 26),
	})[tier]
	local floorMat = ({ M.Concrete, M.Concrete, M.Concrete, M.SmoothPlastic, M.SmoothPlastic })[tier]
	local floor = box(model, Vector3.new(W, 0.4, L), at(0, 0, 0), floorColour, floorMat, true)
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
	local hinge =
		box(doorFolder, Vector3.new(1, 1, 1), at(doors[1].x, doors[1].h / 2, -L / 2), rgb(0, 0, 0), M.SmoothPlastic)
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
				local open = at(d.x + s * (d.w * 0.75 + 0.5), d.h / 2, z)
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
				Vector3.new(0.5, 0.06, 10),
				at((x0 + x1) / 2 + sx * ((x1 - x0) / 2 - 1), 0.23, -L / 2 + 6),
				rgb(60, 255, 110),
				M.Neon
			)
		end
		local mark = box(
			zoneFolder,
			Vector3.new(math.min(x1 - x0 - 4, 14), 0.06, 3),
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
			box(props, Vector3.new(0.5, 0.06, l), at(spotXZ[1] + sx * w / 2, 0.23, spotXZ[2]), colour, M.Neon)
		end
		for _, sz in { -1, 1 } do
			box(props, Vector3.new(w + 0.5, 0.06, 0.5), at(spotXZ[1], 0.23, spotXZ[2] + sz * l / 2), colour, M.Neon)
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
		sign(
			trim,
			Vector3.new(16, 3, 0.5),
			at(0, 14.45, -L / 2 - 0.3),
			"BARAK TUNES",
			rgb(122, 74, 44),
			rgb(240, 214, 160),
			M.WoodPlanks,
			Enum.Font.Fantasy,
			false
		)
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
				Vector3.new(10, 0.06, 2.6),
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
					Vector3.new(1, d.h, 1.3),
					at(d.x + s * (d.w / 2 + 0.5), d.h / 2, -L / 2 + 0.4),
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
		sign(
			trim,
			Vector3.new(23, 3, 0.4),
			at(0, py + 5, -pz - 0.6),
			"MANNY & SONS AUTO",
			red,
			white,
			M.SmoothPlastic,
			Enum.Font.GothamBlack,
			true
		)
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
			box(trim, Vector3.new(0.3, H - 2, 0.3), at(x, H / 2, L / 2 + 0.2), rgb(36, 38, 44), M.SmoothPlastic)
		end
		for _, d in doors do
			for _, s in { -1, 1 } do
				box(
					trim,
					Vector3.new(0.8, d.h, 1.3),
					at(d.x + s * (d.w / 2 + 0.4), d.h / 2, -L / 2 + 0.4),
					orange,
					M.Metal
				)
			end
			box(trim, Vector3.new(d.w + 1.6, 0.8, 1.3), at(d.x, d.h + 0.4, -L / 2 + 0.4), orange, M.Metal)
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
		local neon = sign(
			trim,
			Vector3.new(26, 3.6, 0.8),
			at(0, H + 2.4, -L / 2 + 1),
			"REDLINE MOTORWORKS",
			rgb(20, 22, 26),
			rgb(60, 220, 255),
			M.SmoothPlastic,
			Enum.Font.GothamBlack,
			true
		)
		box(trim, Vector3.new(27, 0.3, 1), neon.CFrame * CFrame.new(0, -1.95, 0), rgb(60, 220, 255), M.Neon)
		-- Bays: yellow outlines; dyno rollers flush in the right bay, a lift in the left one.
		for _, d in doors do
			for _, sx in { -1, 1 } do
				box(props, Vector3.new(0.5, 0.06, 26), at(d.x + sx * 8, 0.23, 2), rgb(255, 210, 30), M.SmoothPlastic)
			end
			box(props, Vector3.new(16.5, 0.06, 0.5), at(d.x, 0.23, 15), rgb(255, 210, 30), M.SmoothPlastic)
		end
		box(props, Vector3.new(9, 0.06, 14), at(spotXZ[1], 0.21, spotXZ[2]), rgb(28, 28, 32), M.DiamondPlate)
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
		local bz = -L / 2 - 1.9
		local blade = box(trim, Vector3.new(0.6, 10, 3.2), at(-29, 12, bz), rgb(20, 22, 26), M.SmoothPlastic)
		for _, face in { Enum.NormalId.Left, Enum.NormalId.Right } do
			text(blade, face, "T\nU\nN\nE", rgb(60, 220, 255), Enum.Font.GothamBlack, true)
		end
		CollectionService:AddTag(blade, "NeonSign")
		box(trim, Vector3.new(0.6, 10, 0.2), at(-29, 12, bz - 1.7), rgb(60, 220, 255), M.Neon)
		for _, y in { 6.9, 17.1 } do
			box(trim, Vector3.new(0.6, 0.2, 3.4), at(-29, y, bz - 0.1), orange, M.Neon)
		end
		for _, y in { 8, 16 } do
			box(trim, Vector3.new(0.3, 0.3, 0.3), at(-29, y, -L / 2 - 0.15), rgb(60, 62, 68), M.Metal)
		end
		for _, s in { -1, 1 } do
			box(trim, Vector3.new(0.6, 3, 0.6), at(s * 9, H + 2.5, -L / 2 + 1.7), rgb(60, 62, 68), M.Metal)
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
			box(glass, Vector3.new(1, H - 2, 1.6), at(x, (H - 2) / 2, frontZ), black, M.SmoothPlastic, true)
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
				Vector3.new(3, d.h + 4, 4),
				at(d.x + s * (d.w / 2 + 1.5), (d.h + 4) / 2, -L / 2 - 1.5),
				black,
				M.SmoothPlastic,
				true
			)
			box(trim, Vector3.new(0.3, d.h, 0.3), at(d.x + s * (d.w / 2 + 0.1), d.h / 2, -L / 2 - 3.4), cyan, M.Neon)
		end
		box(trim, Vector3.new(d.w + 6, 4, 4), at(d.x, d.h + 2, -L / 2 - 1.5), black, M.SmoothPlastic, true)
		box(trim, Vector3.new(d.w, 0.3, 0.3), at(d.x, d.h - 0.1, -L / 2 - 3.4), cyan, M.Neon)
		sign(
			trim,
			Vector3.new(d.w, 2.4, 0.3),
			at(d.x, d.h + 2, -L / 2 - 3.6),
			"VANTABLACK",
			black,
			cyan,
			M.SmoothPlastic,
			Enum.Font.GothamBold,
			true
		)
		-- Alignment pad: a black plate with cyan guides and four wheel plates.
		box(props, Vector3.new(12, 0.2, 22), at(spotXZ[1], 0.25, spotXZ[2]), black, M.SmoothPlastic)
		for _, sx in { -1, 1 } do
			box(props, Vector3.new(0.3, 0.06, 22), at(spotXZ[1] + sx * 6, 0.37, spotXZ[2]), cyan, M.Neon)
			for _, sz in { -1, 1 } do
				box(
					props,
					Vector3.new(2.6, 0.08, 3),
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
				Vector3.new(5, d.h + 2, 6),
				at(s * (d.w / 2 + 2.5), (d.h + 2) / 2, -L / 2 - 2),
				frame,
				M.Metal,
				true
			)
			box(trim, Vector3.new(0.4, d.h, 0.4), at(s * (d.w / 2 + 0.2), d.h / 2, -L / 2 - 5.1), cyan, M.Neon)
		end
		box(trim, Vector3.new(d.w + 10, 4, 6), at(0, d.h + 2, -L / 2 - 2), frame, M.Metal, true)
		for _, s in { -1, 1 } do -- rounded top corners
			cyl(
				trim,
				6,
				5,
				at(s * (d.w / 2 + 2.5), d.h + 2, -L / 2 - 2) * CFrame.Angles(0, math.pi / 2, 0),
				frame,
				M.Metal
			)
		end
		box(trim, Vector3.new(d.w, 0.4, 0.4), at(0, d.h - 0.2, -L / 2 - 5.1), cyan, M.Neon)
		sign(
			trim,
			Vector3.new(d.w - 4, 2.6, 0.3),
			at(0, d.h + 3.2, -L / 2 - 5.2),
			"EVENT HORIZON",
			frame,
			cyan,
			M.SmoothPlastic,
			Enum.Font.Michroma,
			true
		)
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
