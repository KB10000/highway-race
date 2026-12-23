--!strict
-- More building types for DistrictBuilder (Abdur 2026-11-19: "the buildings should not all look
-- the same ... add different types of buildings, a lot of them, randomly scattered"). Each kind
-- builds itself from DistrictBuilder's part kit (K: box, wedge, sign, lit windows, trees ...)
-- and varies within itself: footprint, height, facade pattern (window bands, vertical strips,
-- grid with piers, punched slots, glass skin), wall material and tint, roof (water tank, AC
-- units, billboard, roof garden, antenna, helipad), shopfronts, awnings, balconies and signs.
-- Same contract as DistrictBuilder's own kinds: `c.cf` is the ground at the lot centre with
-- LookVector to the street, `c.lot` the short side, `c.frontage` the street width of the lot,
-- `c.depth` the lot depth, and
-- `c.front(d, setback)` the local z of a building of depth d set back from the street.
-- Kinds stay inside their lot; DistrictBuilder still drops any that spill out of the block.

local DistrictKinds = {}

local M = Enum.Material

function DistrictKinds.Register(Kinds: { [string]: (Instance, any) -> () }, K: any)
	local random: Random = K.random
	local rgb = K.rgb
	local box, shaped, wedge, sign, lit, tree, gable = K.box, K.shaped, K.wedge, K.sign, K.lit, K.tree, K.gable
	local pick = K.pick
	local BRICK, GLASS, PASTEL, NEON = K.BRICK, K.GLASS, K.PASTEL, K.NEON
	local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
	local CYL = Enum.PartType.Cylinder
	local UP = CFrame.Angles(0, 0, math.pi / 2) -- a cylinder standing upright

	-- Colour jitter so two buildings of a kind never share a tint.
	local function vary(c: Color3, amount: number?): Color3
		local t = random:NextNumber(-(amount or 0.12), amount or 0.12)
		return if t > 0 then c:Lerp(WHITE, t) else c:Lerp(BLACK, -t)
	end
	local function num(a: number, b: number): number
		return random:NextNumber(a, b)
	end
	local function solid(m: Instance, size: Vector3, cf: CFrame, colour: Color3, mat: Enum.Material): Part
		return box(m, size, cf, colour, mat, true)
	end

	local STONE = { rgb(215, 205, 185), rgb(200, 195, 185), rgb(185, 175, 160), rgb(225, 220, 210), rgb(170, 165, 158) }
	local RENDER = {
		rgb(240, 236, 228),
		rgb(225, 210, 185),
		rgb(205, 215, 220),
		rgb(235, 205, 180),
		rgb(190, 200, 180),
		rgb(215, 190, 200),
	}
	local ROOF =
		{ rgb(70, 60, 55), rgb(90, 50, 45), rgb(60, 70, 80), rgb(110, 105, 100), rgb(45, 50, 45), rgb(120, 70, 50) }
	local AWNING =
		{ rgb(200, 40, 40), rgb(30, 120, 60), rgb(240, 180, 30), rgb(30, 80, 170), rgb(120, 40, 120), rgb(20, 20, 24) }
	local SHOPS = {
		"CAFE",
		"PIZZA",
		"NAILS",
		"VAPE",
		"TACOS",
		"PHONES",
		"BARBER",
		"DELI",
		"KEBAB",
		"RAMEN",
		"BOOKS",
		"VINYL",
		"FLOWERS",
		"BAKERY",
		"GYM",
		"LAUNDRY",
		"DONUTS",
		"PHARMACY",
		"TATTOO",
		"ARCADE",
	}
	local ADS = { "DRINK FIZZ", "TURBO OIL", "SKYNET 5G", "MEGA BURGER", "RACE FM", "NITRO TYRES", "LUXE WATCHES" }

	-- Facade patterns over a core of w x d x h whose base is `cf`. Glass blocks run through the
	-- core, so one part shows on both opposite faces.
	local function bands(
		m: Instance,
		cf: CFrame,
		w: number,
		d: number,
		h: number,
		floors: number,
		glass: Color3,
		frac: number
	)
		floors = math.min(floors, 16)
		local fh = h / floors
		for f = 0, floors - 1 do
			local y = fh * f + fh * 0.55
			lit(box(m, Vector3.new(w + 0.28, fh * frac, d + 0.28), cf * CFrame.new(0, y, 0), glass, M.Glass))
			random:NextNumber() -- retain the previous seed sequence
		end
	end
	local function strips(m: Instance, cf: CFrame, w: number, d: number, h: number, glass: Color3)
		local n = math.clamp(math.floor(w / 11), 2, 7)
		for i = 1, n do
			local x = -w / 2 + w * (i - 0.5) / n
			lit(
				box(m, Vector3.new(w / n * 0.45, h - 8, d + 0.3), cf * CFrame.new(x, h / 2 + 2, 0), glass, M.Glass),
				0.75
			)
		end
		local k = math.clamp(math.floor(d / 11), 2, 6)
		for i = 1, k do
			local z = -d / 2 + d * (i - 0.5) / k
			lit(
				box(m, Vector3.new(w + 0.3, h - 8, d / k * 0.45), cf * CFrame.new(0, h / 2 + 2, z), glass, M.Glass),
				0.75
			)
		end
	end
	local function piers(m: Instance, cf: CFrame, w: number, d: number, h: number, colour: Color3, mat: Enum.Material)
		local n = math.clamp(math.floor(w / 10), 3, 8)
		for i = 0, n do
			local x = -w / 2 + w * i / n
			box(m, Vector3.new(1.4, h, d + 1.2), cf * CFrame.new(x, h / 2, 0), colour, mat)
		end
	end
	local function skin(m: Instance, cf: CFrame, w: number, d: number, h: number, glass: Color3, trim: Color3)
		box(m, Vector3.new(w - 3, h - 6, d + 0.3), cf * CFrame.new(0, h / 2, 0), glass, M.Glass)
		box(m, Vector3.new(w + 0.3, h - 6, d - 3), cf * CFrame.new(0, h / 2, 0), glass, M.Glass)
		local nb = math.min(10, math.floor(h / 36))
		for b = 1, nb do
			box(m, Vector3.new(w + 0.8, 1.2, d + 0.8), cf * CFrame.new(0, h * b / (nb + 1), 0), trim, M.Concrete)
		end
	end
	local PATTERNS = { "bands", "strips", "grid", "slots", "skin" }
	local function facade(
		m: Instance,
		cf: CFrame,
		w: number,
		d: number,
		h: number,
		floors: number,
		glass: Color3,
		trim: Color3,
		pattern: string?
	)
		local p = pattern or pick(PATTERNS)
		if p == "strips" then
			strips(m, cf, w, d, h, glass)
		elseif p == "grid" then
			bands(m, cf, w, d, h, floors, glass, 0.5)
			piers(m, cf, w, d, h, trim, M.Concrete)
		elseif p == "slots" then
			bands(m, cf, w, d, h, floors, glass, 0.28)
		elseif p == "skin" then
			skin(m, cf, w, d, h, glass, trim)
		else
			bands(m, cf, w, d, h, floors, glass, 0.42)
		end
	end
	-- Core block + facade + cornice; returns the core.
	local function block(
		m: Instance,
		cf: CFrame,
		w: number,
		d: number,
		h: number,
		floors: number,
		wall: Color3,
		mat: Enum.Material,
		glass: Color3,
		trim: Color3,
		pattern: string?
	): Part
		local core = solid(m, Vector3.new(w, h, d), cf * CFrame.new(0, h / 2, 0), wall, mat)
		facade(m, cf, w, d, h, floors, glass, trim, pattern)
		box(m, Vector3.new(w + 1.2, 1.6, d + 1.2), cf * CFrame.new(0, h + 0.8, 0), trim, M.Concrete)
		return core
	end

	-- Roof clutter on a flat roof at `cf` (roof level, building centre).
	local function roof(m: Instance, cf: CFrame, w: number, d: number, allow: { string }?)
		local style = pick(allow or { "units", "units", "tank", "billboard", "garden", "antenna", "none" })
		if style == "units" then
			for _ = 1, random:NextInteger(2, 4) do
				box(
					m,
					Vector3.new(num(4, 8), num(3, 5), num(4, 7)),
					cf * CFrame.new(num(-w / 3, w / 3), 2.5, num(-d / 3, d / 3)),
					vary(rgb(165, 165, 170)),
					M.Metal
				)
			end
		elseif style == "tank" and w > 20 then
			local p = cf * CFrame.new(num(-w / 4, w / 4), 0, num(0, d / 4))
			box(m, Vector3.new(8, 6, 8), p * CFrame.new(0, 3, 0), rgb(50, 45, 40), M.Metal)
			shaped(m, CYL, Vector3.new(10, 10, 10), p * CFrame.new(0, 11, 0) * UP, vary(rgb(120, 85, 60)), M.WoodPlanks)
			wedge(m, Vector3.new(10, 3, 5), p * CFrame.new(0, 17.5, -2.5), rgb(70, 60, 55), M.Slate)
			wedge(
				m,
				Vector3.new(10, 3, 5),
				p * CFrame.new(0, 17.5, 2.5) * CFrame.Angles(0, math.pi, 0),
				rgb(70, 60, 55),
				M.Slate
			)
		elseif style == "billboard" and w > 26 then
			local bw = math.min(w - 6, 30)
			for _, x in { -bw / 3, bw / 3 } do
				box(m, Vector3.new(1, 10, 1), cf * CFrame.new(x, 5, 0), rgb(60, 60, 64), M.Metal)
			end
			sign(
				m,
				Vector3.new(bw, 9, 0.8),
				cf * CFrame.new(0, 13, 0),
				pick(ADS),
				pick(NEON):Lerp(WHITE, 0.5),
				rgb(20, 20, 30),
				false
			)
		elseif style == "garden" and w > 24 and d > 24 then
			box(m, Vector3.new(w - 6, 1, d - 6), cf * CFrame.new(0, 0.5, 0), rgb(85, 135, 65), M.Grass)
			tree(m, (cf * CFrame.new(-w / 4, 1, 0)).Position, 0.55)
			tree(m, (cf * CFrame.new(w / 4, 1, d / 5)).Position, 0.45)
		elseif style == "antenna" then
			local hh = num(20, 45)
			box(m, Vector3.new(1, hh, 1), cf * CFrame.new(w / 5, hh / 2, 0), rgb(190, 190, 195), M.Metal)
			box(m, Vector3.new(1.6, 1.6, 1.6), cf * CFrame.new(w / 5, hh, 0), rgb(255, 30, 30), M.Neon)
		elseif style == "helipad" and w > 34 and d > 34 then
			shaped(m, CYL, Vector3.new(0.6, 28, 28), cf * CFrame.new(0, 0.6, 0) * UP, rgb(60, 62, 66), M.Concrete)
			shaped(m, CYL, Vector3.new(0.4, 29, 29), cf * CFrame.new(0, 0.5, 0) * UP, rgb(255, 200, 40), M.Neon)
		elseif style == "crown" then
			box(m, Vector3.new(w + 1.4, 2, d + 1.4), cf * CFrame.new(0, 3, 0), pick(NEON), M.Neon)
		end
	end

	-- Ground-floor shop: lit window, awning, sign. `cf` is the building base; front at -d/2.
	local function shopfront(m: Instance, cf: CFrame, w: number, d: number, text: string?, neon: boolean?)
		lit(box(m, Vector3.new(w - 6, 7.5, 0.4), cf * CFrame.new(0, 4.5, -d / 2 - 0.3), rgb(255, 232, 190), M.Glass), 1)
		local style = random:NextInteger(1, 3)
		if style == 1 then
			box(
				m,
				Vector3.new(w - 2, 0.6, 5),
				cf * CFrame.new(0, 9.5, -d / 2 - 2.5) * CFrame.Angles(math.rad(-14), 0, 0),
				pick(AWNING),
				M.Fabric
			)
		elseif style == 2 then
			box(m, Vector3.new(w, 1, 4), cf * CFrame.new(0, 9.3, -d / 2 - 2), vary(rgb(60, 60, 64)), M.Metal)
		end
		sign(
			m,
			Vector3.new(math.min(w * 0.7, 26), 3.6, 0.8),
			cf * CFrame.new(0, 11.6, -d / 2 - 0.7),
			text or pick(SHOPS),
			if neon then rgb(14, 14, 18) else vary(rgb(240, 235, 220)),
			if neon then pick(NEON) else rgb(30, 30, 40),
			neon == true,
			pick({ Enum.Font.GothamBlack, Enum.Font.FredokaOne, Enum.Font.Oswald, Enum.Font.Bangers, Enum.Font.Arcade })
		)
	end

	local function fit(c: any, want: number, setback: number): number
		return math.min(want, c.depth - setback - 4)
	end

	---------------------------------------------------------------------------------------------
	-- Downtown (one per block; c.lot = the block's short side)

	function Kinds.DowntownStepped(m, c)
		local w = math.min(c.lot - 14, num(70, 96))
		local d = math.min(c.lot - 14, w * num(0.75, 1))
		local wall, mat = vary(pick(STONE)), pick({ M.Limestone, M.Concrete, M.Sandstone, M.Marble })
		local glass, trim = pick(GLASS), vary(rgb(225, 220, 205))
		local pattern = pick({ "strips", "grid", "bands" })
		local y = 0
		for t = 1, random:NextInteger(3, 4) do
			local h = num(55, 100) * (if t == 1 then 1.4 else 1)
			block(m, c.cf * CFrame.new(0, y, 0), w, d, h, math.floor(h / 12), wall, mat, glass, trim, pattern)
			y += h + 1.6
			w *= num(0.68, 0.8)
			d *= num(0.68, 0.8)
		end
		if random:NextNumber() < 0.6 then
			local hh = num(40, 90)
			box(m, Vector3.new(2, hh, 2), c.cf * CFrame.new(0, y + hh / 2, 0), rgb(210, 210, 215), M.Metal)
			box(m, Vector3.new(3, 3, 3), c.cf * CFrame.new(0, y + hh, 0), rgb(255, 40, 40), M.Neon)
		else
			box(m, Vector3.new(w + 1, 3, d + 1), c.cf * CFrame.new(0, y + 1.5, 0), pick(NEON), M.Neon)
		end
	end

	function Kinds.DowntownTwin(m, c)
		local tw = math.min((c.lot - 30) / 2, num(32, 44))
		local gap = math.min(c.lot - 14 - tw * 2, num(14, 26))
		local glass, trim = pick(GLASS), vary(rgb(220, 222, 226))
		local podW = tw * 2 + gap + 8
		solid(m, Vector3.new(podW, 20, tw + 10), c.cf * CFrame.new(0, 10, 0), vary(rgb(190, 188, 182)), M.Concrete)
		lit(box(m, Vector3.new(podW + 0.4, 10, tw + 4), c.cf * CFrame.new(0, 8, 0), rgb(160, 185, 200), M.Glass), 1)
		local h = num(220, 420)
		local mid = 20 + h * num(0.45, 0.65)
		for _, s in { -1, 1 } do
			local x = s * (gap / 2 + tw / 2)
			local hh = h * (if s > 0 then num(0.8, 1) else 1)
			block(
				m,
				c.cf * CFrame.new(x, 20, 0),
				tw,
				tw,
				hh,
				math.floor(hh / 12),
				glass,
				M.Glass,
				glass:Lerp(BLACK, 0.2),
				trim,
				"skin"
			)
			box(m, Vector3.new(tw + 1, 2, tw + 1), c.cf * CFrame.new(x, 20 + hh + 3, 0), pick(NEON), M.Neon)
		end
		lit(box(m, Vector3.new(gap + 2, 10, 12), c.cf * CFrame.new(0, mid, 0), rgb(170, 200, 220), M.Glass), 1)
	end

	function Kinds.DowntownRound(m, c)
		local dia = math.min(c.lot - 20, num(50, 72))
		local h = num(200, 460)
		local glass = pick(GLASS)
		solid(m, Vector3.new(dia + 16, 14, dia + 16), c.cf * CFrame.new(0, 7, 0), vary(rgb(200, 196, 188)), M.Concrete)
		local core = shaped(m, CYL, Vector3.new(h, dia, dia), c.cf * CFrame.new(0, 14 + h / 2, 0) * UP, glass, M.Glass)
		core.CanCollide, core.CanQuery, core.CastShadow = true, true, true
		-- (the core stays dark glass at night: a fully lit cylinder reads as a solid slab)
		local rings = math.min(10, math.floor(h / 40))
		local trim = vary(rgb(225, 225, 230))
		for r = 1, rings do
			shaped(
				m,
				CYL,
				Vector3.new(1.4, dia + 1, dia + 1),
				c.cf * CFrame.new(0, 14 + h * r / (rings + 1), 0) * UP,
				trim,
				M.Concrete
			)
		end
		shaped(
			m,
			CYL,
			Vector3.new(3, dia + 1.5, dia + 1.5),
			c.cf * CFrame.new(0, 14 + h + 1.5, 0) * UP,
			pick(NEON),
			M.Neon
		)
		box(m, Vector3.new(1.5, 50, 1.5), c.cf * CFrame.new(0, 14 + h + 26, 0), rgb(200, 200, 205), M.Metal)
	end

	function Kinds.DowntownHotel(m, c)
		local w, d = math.min(c.lot - 14, num(60, 85)), math.min(c.lot - 14, num(40, 55))
		local floors = random:NextInteger(10, 18)
		local h = floors * 11
		local cf = c.cf * CFrame.new(0, 0, c.front(d, 8))
		local wall = vary(pick({ rgb(235, 230, 220), rgb(200, 180, 160), rgb(160, 70, 60), rgb(90, 95, 110) }))
		block(
			m,
			cf,
			w,
			d,
			h,
			floors,
			wall,
			pick({ M.Plaster, M.Concrete, M.Brick }),
			pick(GLASS),
			vary(rgb(240, 236, 228)),
			"bands"
		)
		for f = 2, floors - 1, 2 do
			local b = box(
				m,
				Vector3.new(w * 0.8, 3, 4),
				cf * CFrame.new(0, f * 11 + 1.5, -d / 2 - 2),
				rgb(170, 200, 215),
				M.Glass
			)
			b.Transparency = 0.35
		end
		-- canopy, vertical blade sign and a rooftop pool
		box(m, Vector3.new(20, 1, 10), cf * CFrame.new(0, 10, -d / 2 - 5), rgb(30, 30, 34), M.Metal)
		local col = pick(NEON)
		sign(
			m,
			Vector3.new(1, math.min(h * 0.4, 40), 8),
			cf * CFrame.new(w / 2 + 0.6, h * 0.55, -d / 2 + 5),
			"",
			col,
			col,
			true
		)
		sign(
			m,
			Vector3.new(w * 0.6, 7, 1),
			cf * CFrame.new(0, h + 6, -d / 2 + 2),
			pick({ "GRAND HOTEL", "HOTEL NOVA", "THE REGENT", "HOTEL APEX", "STARLIGHT" }),
			rgb(12, 12, 16),
			col,
			true
		)
		box(m, Vector3.new(w * 0.5, 0.6, d * 0.4), cf * CFrame.new(0, h + 1.8, d * 0.15), rgb(70, 170, 220), M.Glass)
	end

	function Kinds.DowntownOffice(m, c)
		local w, d = math.min(c.lot - 14, num(60, 92)), math.min(c.lot - 14, num(55, 85))
		local floors = random:NextInteger(14, 30)
		local h = floors * 12
		local cf = c.cf * CFrame.new(0, 0, c.front(d, 6))
		local wall = vary(pick({ rgb(70, 72, 78), rgb(200, 196, 188), rgb(40, 44, 52), rgb(150, 140, 125) }))
		block(
			m,
			cf,
			w,
			d,
			h,
			floors,
			wall,
			pick({ M.Concrete, M.Granite, M.Basalt }),
			pick(GLASS),
			vary(wall:Lerp(WHITE, 0.4)),
			pick({ "grid", "strips" })
		)
		roof(m, cf * CFrame.new(0, h + 1.6, 0), w, d, { "units", "helipad", "antenna", "crown" })
		lit(box(m, Vector3.new(w - 6, 12, 0.4), cf * CFrame.new(0, 6, -d / 2 - 0.3), rgb(255, 238, 200), M.Glass), 1)
	end

	function Kinds.DowntownPrewar(m, c)
		local w, d = math.min(c.lot - 14, num(55, 80)), math.min(c.lot - 14, num(45, 70))
		local floors = random:NextInteger(8, 14)
		local h = floors * 11
		local cf = c.cf * CFrame.new(0, 0, c.front(d, 4))
		local wall = vary(pick(BRICK))
		block(m, cf, w, d, h, floors, wall, M.Brick, rgb(60, 70, 80), vary(rgb(220, 210, 190)), "slots")
		box(m, Vector3.new(w + 3, 3, d + 3), cf * CFrame.new(0, h + 2, 0), rgb(200, 190, 170), M.Limestone)
		box(m, Vector3.new(w + 1.4, 12, d + 1.4), cf * CFrame.new(0, 6, 0), vary(rgb(200, 190, 170)), M.Limestone)
		shopfront(m, cf, w, d, nil, true)
		roof(m, cf * CFrame.new(0, h + 3.5, 0), w, d, { "tank", "tank", "billboard", "units" })
	end

	function Kinds.DowntownLShape(m, c)
		local s = math.min(c.lot - 14, num(70, 96))
		local arm = s * num(0.38, 0.5)
		local cf = c.cf
		local wall = vary(pick({ rgb(215, 212, 205), rgb(120, 125, 135), rgb(185, 160, 130) }))
		local glass, trim = pick(GLASS), vary(rgb(235, 235, 235))
		local h1 = num(90, 180)
		local h2 = h1 * num(0.5, 0.85)
		local pat = pick(PATTERNS)
		block(
			m,
			cf * CFrame.new(0, 0, -s / 2 + arm / 2),
			s,
			arm,
			h1,
			math.floor(h1 / 12),
			wall,
			M.Concrete,
			glass,
			trim,
			pat
		)
		block(
			m,
			cf * CFrame.new(-s / 2 + arm / 2, 0, arm / 2),
			arm,
			s - arm,
			h2,
			math.floor(h2 / 12),
			wall,
			M.Concrete,
			glass,
			trim,
			pat
		)
		lit(
			box(
				m,
				Vector3.new(arm * 0.9, h2 * 0.5, arm * 0.9),
				cf * CFrame.new(-s / 2 + arm / 2 + arm * 0.6, h2 * 0.25, -s / 2 + arm * 1.4),
				rgb(160, 200, 220),
				M.Glass
			),
			1
		)
		roof(m, cf * CFrame.new(0, h1 + 1.6, -s / 2 + arm / 2), s, arm)
		tree(m, (cf * CFrame.new(s / 4, 0, s / 4)).Position, 1.1)
	end

	---------------------------------------------------------------------------------------------
	-- Industrial (lots ~150 wide)

	function Kinds.IndustrialSawtooth(m, c)
		local w, d = math.min(c.lot - 12, num(80, 120)), fit(c, num(55, 80), 14)
		local h = num(18, 26)
		local cf = c.cf * CFrame.new(0, 0, c.front(d, 14))
		local wall = vary(pick({ rgb(160, 90, 70), rgb(140, 145, 150), rgb(190, 180, 160) }))
		solid(
			m,
			Vector3.new(w, h, d),
			cf * CFrame.new(0, h / 2, 0),
			wall,
			pick({ M.Brick, M.CorrodedMetal, M.Concrete })
		)
		local teeth = math.clamp(math.floor(d / 12), 3, 7)
		local roofCol = vary(rgb(110, 115, 120))
		for k = 0, teeth - 1 do
			local z = -d / 2 + d / teeth * (k + 0.5)
			wedge(m, Vector3.new(w, 8, d / teeth), cf * CFrame.new(0, h + 4, z), roofCol, M.Metal)
			lit(
				box(
					m,
					Vector3.new(w - 2, 6, 0.4),
					cf * CFrame.new(0, h + 3.2, z + d / teeth / 2 - 0.3),
					rgb(150, 175, 185),
					M.Glass
				),
				0.4
			)
		end
		for i = -1, 1, 2 do
			box(
				m,
				Vector3.new(14, 14, 0.5),
				cf * CFrame.new(i * w * 0.25, 7, -d / 2 - 0.3),
				rgb(70, 72, 76),
				M.DiamondPlate
			)
		end
		sign(
			m,
			Vector3.new(30, 5, 1),
			cf * CFrame.new(0, h - 4, -d / 2 - 1),
			pick({ "MACHINE WORKS", "PRESS & DIE", "BOLT CO", "FOUNDRY" }),
			rgb(235, 235, 230),
			rgb(140, 30, 30),
			false,
			Enum.Font.Oswald
		)
	end

	function Kinds.IndustrialTanks(m, c)
		local cf = c.cf * CFrame.new(0, 0, c.front(60, 12))
		box(m, Vector3.new(c.lot - 12, 0.5, fit(c, 70, 10)), cf * CFrame.new(0, 0.3, 0), rgb(120, 120, 115), M.Concrete)
		local n = random:NextInteger(3, 5)
		local span = c.lot - 40
		local colour = vary(pick({ rgb(225, 225, 225), rgb(200, 190, 160), rgb(160, 175, 185) }), 0.05)
		for i = 1, n do
			local dia = num(18, 26)
			local h = num(22, 40)
			local x = -span / 2 + span * (i - 0.5) / n
			local t =
				shaped(m, CYL, Vector3.new(h, dia, dia), cf * CFrame.new(x, h / 2, num(-6, 6)) * UP, colour, M.Metal)
			t.CanCollide, t.CanQuery, t.CastShadow = true, true, true
			shaped(
				m,
				CYL,
				Vector3.new(1, dia + 0.6, dia + 0.6),
				cf * CFrame.new(x, h * 0.7, 0) * UP,
				rgb(200, 60, 40),
				M.SmoothPlastic
			)
		end
		box(m, Vector3.new(span, 2, 2), cf * CFrame.new(0, 26, -18), rgb(150, 150, 150), M.Metal)
		solid(m, Vector3.new(18, 12, 12), cf * CFrame.new(span / 2 + 6, 6, 18), vary(rgb(200, 200, 195)), M.Concrete)
		K.chainLink(m, cf * CFrame.new(0, 0, -32), c.lot - 14, 9)
	end

	function Kinds.IndustrialHangar(m, c)
		local w, d = math.min(c.lot - 16, num(70, 100)), fit(c, num(60, 85), 14)
		local cf = c.cf * CFrame.new(0, 0, c.front(d, 14))
		local colour = vary(pick({ rgb(150, 155, 160), rgb(120, 140, 120), rgb(190, 180, 150) }))
		solid(m, Vector3.new(w, 12, d), cf * CFrame.new(0, 6, 0), colour, M.CorrodedMetal)
		-- the curved roof: a cylinder lying along the depth, its lower half inside the walls
		shaped(
			m,
			CYL,
			Vector3.new(d, w, w),
			cf * CFrame.new(0, 12 - w * 0.3, 0) * CFrame.Angles(0, math.pi / 2, 0),
			colour:Lerp(BLACK, 0.08),
			M.CorrodedMetal
		)
		box(m, Vector3.new(w * 0.5, 14, 0.5), cf * CFrame.new(0, 7, -d / 2 - 0.3), rgb(70, 72, 76), M.DiamondPlate)
		sign(
			m,
			Vector3.new(26, 4, 0.8),
			cf * CFrame.new(0, 16, -d / 2 - 0.6),
			pick({ "AIR FREIGHT", "HANGAR 3", "AERO PARTS" }),
			rgb(240, 240, 235),
			rgb(30, 50, 120),
			false
		)
	end

	function Kinds.IndustrialScrap(m, c)
		local s = c.lot - 16
		local cf = c.cf
		box(m, Vector3.new(s, 0.5, fit(c, s, 6)), cf * CFrame.new(0, 0.3, 0), rgb(110, 95, 75), M.Ground)
		K.chainLink(m, cf * CFrame.new(0, 0, -math.min(s, c.depth - 10) / 2), s, 10)
		local colours = { rgb(140, 60, 40), rgb(60, 80, 110), rgb(90, 90, 90), rgb(150, 130, 60) }
		for _ = 1, 5 do
			local p = cf * CFrame.new(num(-s / 3, s / 3), 0, num(-6, s / 4)) * CFrame.Angles(0, num(0, 3), 0)
			for k = 0, random:NextInteger(1, 3) - 1 do
				box(m, Vector3.new(7, 3, 12), p * CFrame.new(0, 1.5 + k * 3, 0), pick(colours), M.CorrodedMetal, k == 0)
			end
		end
		-- crane: mast, jib, hook
		local base = cf * CFrame.new(s / 3, 0, s / 5)
		box(m, Vector3.new(3, 38, 3), base * CFrame.new(0, 19, 0), rgb(230, 180, 30), M.Metal, true)
		box(m, Vector3.new(36, 2, 2), base * CFrame.new(-14, 38, 0), rgb(230, 180, 30), M.Metal)
		box(m, Vector3.new(0.4, 14, 0.4), base * CFrame.new(-28, 31, 0), rgb(40, 40, 40), M.Metal)
		wedge(m, Vector3.new(14, 6, 20), cf * CFrame.new(-s / 4, 3, s / 6), rgb(80, 75, 70), M.CorrodedMetal)
	end

	function Kinds.IndustrialCold(m, c)
		local w, d = math.min(c.lot - 12, num(80, 115)), fit(c, num(50, 70), 16)
		local h = num(22, 30)
		local cf = c.cf * CFrame.new(0, 0, c.front(d, 16))
		local wall = vary(rgb(235, 238, 240), 0.05)
		solid(m, Vector3.new(w, h, d), cf * CFrame.new(0, h / 2, 0), wall, M.SmoothPlastic)
		box(
			m,
			Vector3.new(w + 0.6, 3, d + 0.6),
			cf * CFrame.new(0, h - 2, 0),
			pick({ rgb(30, 90, 170), rgb(20, 140, 120), rgb(200, 50, 50) }),
			M.SmoothPlastic
		)
		local docks = math.clamp(math.floor(w / 20), 3, 5)
		for i = 1, docks do
			local x = -w / 2 + w * (i - 0.5) / docks
			box(m, Vector3.new(10, 11, 0.5), cf * CFrame.new(x, 6.5, -d / 2 - 0.3), rgb(80, 85, 95), M.DiamondPlate)
			if random:NextNumber() < 0.45 then
				box(
					m,
					Vector3.new(9, 11, 30),
					cf * CFrame.new(x, 6.5, -d / 2 - 16),
					vary(rgb(225, 225, 225)),
					M.SmoothPlastic,
					true
				)
			end
		end
		box(m, Vector3.new(w, 1.2, 4), cf * CFrame.new(0, 1, -d / 2 - 2), rgb(130, 130, 125), M.Concrete)
		sign(
			m,
			Vector3.new(30, 5, 1),
			cf * CFrame.new(0, h - 6, -d / 2 - 1),
			pick({ "ARCTIC COLD STORE", "FROSTLINE", "POLAR FOODS" }),
			rgb(250, 250, 255),
			rgb(30, 70, 150),
			false
		)
	end

	function Kinds.IndustrialAuto(m, c)
		local w, d = math.min(c.frontage - 20, num(73, 97)), fit(c, num(35, 50), 12)
		local h = num(16, 22)
		local cf = c.cf * CFrame.new(0, 0, c.front(d, 12))
		local wall = vary(pick({ rgb(60, 62, 70), rgb(170, 60, 50), rgb(230, 225, 210), rgb(40, 90, 140) }))
		solid(m, Vector3.new(w, h, d), cf * CFrame.new(0, h / 2, 0), wall, pick({ M.Concrete, M.Metal, M.Brick }))
		box(m, Vector3.new(w + 1, 1.5, d + 1), cf * CFrame.new(0, h + 0.75, 0), wall:Lerp(WHITE, 0.3), M.Concrete)
		local bays = math.clamp(math.floor(w / 16), 2, 4)
		for i = 1, bays do
			local x = -w / 2 + w * (i - 0.5) / bays
			lit(box(m, Vector3.new(11, 11, 0.4), cf * CFrame.new(x, 6, -d / 2 - 0.3), rgb(200, 205, 210), M.Glass), 0.7)
		end
		sign(
			m,
			Vector3.new(w * 0.7, 5, 1),
			cf * CFrame.new(0, h - 1, -d / 2 - 0.9),
			pick({ "AUTO BODY", "TUNING", "TYRES & EXHAUSTS", "QUICK LUBE", "SPEED SHOP" }),
			rgb(15, 15, 20),
			pick(NEON),
			true,
			Enum.Font.Bangers
		)
		for _ = 1, 3 do
			shaped(
				m,
				CYL,
				Vector3.new(2.5, 5, 5),
				cf * CFrame.new(w / 2 + 4, 1.25 + random:NextInteger(0, 2) * 2.5, num(-d / 3, d / 3)) * UP,
				rgb(25, 25, 25),
				M.Rubber
			)
		end
	end

	function Kinds.IndustrialOffice(m, c)
		local w, d = math.min(c.frontage - 20, num(70, 95)), fit(c, num(30, 40), 20)
		local floors = random:NextInteger(3, 5)
		local h = floors * 12
		local cf = c.cf * CFrame.new(0, 0, c.front(d, 20))
		block(
			m,
			cf,
			w,
			d,
			h,
			floors,
			vary(rgb(210, 212, 215)),
			M.Concrete,
			pick(GLASS),
			vary(rgb(60, 62, 68)),
			pick({ "bands", "skin", "strips" })
		)
		roof(m, cf * CFrame.new(0, h + 1.6, 0), w, d, { "units", "antenna" })
		box(
			m,
			Vector3.new(w, 0.4, 18),
			c.cf * CFrame.new(0, 0.3, c.front(d, 20) - d / 2 - 10),
			rgb(60, 62, 66),
			M.Asphalt
		)
		sign(
			m,
			Vector3.new(16, 6, 3),
			c.cf * CFrame.new(-w / 3, 3, c.front(d, 20) - d / 2 - 14),
			pick({ "LOGISTEX", "ACME", "UNITRANS", "NORTHGATE" }),
			vary(rgb(240, 240, 240)),
			rgb(30, 60, 120),
			false
		)
	end

	---------------------------------------------------------------------------------------------
	-- The depth of a shallow block should not also shrink its street frontage.
	-- Leave side clearances for the projecting cornices, trees and service paths.
	local function streetWidth(c: any, fraction: number, cap: number): number
		local frontage = c.frontage or c.lot
		return math.min(frontage - 6, frontage * fraction, cap)
	end

	function Kinds.HoodBrownstones(m, c)
		local n = random:NextInteger(2, 3)
		local rowWidth = streetWidth(c, 0.93, n * 44)
		local uw = rowWidth / n
		local lobby = math.ceil(n / 2)
		local d = fit(c, num(34, 44), 8)
		for i = 1, n do
			local x = -rowWidth / 2 + uw * (i - 0.5)
			local floors = random:NextInteger(3, 5)
			local h = floors * 10.5
			-- Give FrontDoor one unambiguous outer face and keep the raised stoops
			-- on adjoining units out of the interactive ground-level entrance.
			local entrance = i == lobby
			local cf = c.cf * CFrame.new(x, 0, c.front(d, if entrance then 7.6 else 8))
			local wall = vary(
				pick({ rgb(120, 70, 55), rgb(150, 95, 70), rgb(95, 60, 50), rgb(175, 140, 110), rgb(110, 100, 95) })
			)
			local finish = pick({ M.Brick, M.Sandstone })
			solid(m, Vector3.new(uw - 0.4, h, d), cf * CFrame.new(0, h / 2, 0), wall, finish)
			-- Set a single narrow stairwell window into each exposed end wall.
			for f = 0, floors - 1 do
				local y = (f + 0.55) * 10.5
				lit(box(m, Vector3.new(uw - 5, 5.1, d + 0.3), cf * CFrame.new(0, y, 0), rgb(54, 68, 79), M.Glass))
				random:NextNumber()
			end
			if i == 1 or i == n then
				local side = if i == 1 then -1 else 1
				box(
					m,
					Vector3.new(0.32, h - 14, 6.4),
					cf * CFrame.new(side * (uw / 2 - 0.2), h * 0.5 + 4, 0),
					rgb(62, 77, 86),
					M.Glass
				)
			end
			local divider = math.min(2.4, uw * 0.085)
			box(m, Vector3.new(divider, h - 10, d + 0.52), cf * CFrame.new(0, h / 2 + 5, 0), wall, finish)
			box(m, Vector3.new(uw - 0.12, 1.6, d + 1), cf * CFrame.new(0, h + 0.8, 0), vary(rgb(78, 70, 65)), M.Wood)
			local stone = vary(rgb(164, 154, 141))
			local paint = pick({ rgb(60, 40, 30), rgb(30, 50, 40), rgb(110, 30, 30) })
			if entrance then
				box(m, Vector3.new(uw - 0.5, 0.68, 3.2), cf * CFrame.new(0, 10.25, -d / 2 - 1.5), stone, M.Limestone)
			else
				-- High end of the slope meets the sill, low end faces the sidewalk.
				wedge(m, Vector3.new(5, 4, 7), cf * CFrame.new(uw / 4, 2, -d / 2 - 3.5), stone, M.Concrete)
				box(m, Vector3.new(4, 7.5, 0.4), cf * CFrame.new(uw / 4, 7.75, -d / 2 - 0.3), paint, M.Wood)
			end
		end
	end

	function Kinds.HoodChurch(m, c)
		local w, d = math.min(c.lot - 16, num(34, 46)), fit(c, num(50, 64), 10)
		local h = num(26, 34)
		local cf = c.cf * CFrame.new(0, 0, c.front(d, 10))
		local wall = vary(pick({ rgb(200, 190, 170), rgb(150, 80, 65), rgb(235, 235, 230) }))
		-- nave runs from the street back (gable along the depth)
		local rcf = cf * CFrame.Angles(0, math.pi / 2, 0)
		solid(m, Vector3.new(w, h, d), cf * CFrame.new(0, h / 2, 0), wall, pick({ M.Brick, M.Limestone, M.Plaster }))
		gable(m, rcf, d, w, h, 14, vary(pick(ROOF)))
		for i = -1, 1 do
			lit(
				box(
					m,
					Vector3.new(w + 0.3, 14, 3),
					cf * CFrame.new(0, 12, i * d / 4),
					rgb(180, 60, 120):Lerp(rgb(60, 120, 200), (i + 1) / 2),
					M.Glass
				),
				1
			)
		end
		local tw = 12
		local th = h + num(24, 40)
		solid(
			m,
			Vector3.new(tw, th, tw),
			cf * CFrame.new(0, th / 2, -d / 2 + tw / 2),
			wall:Lerp(WHITE, 0.08),
			M.Limestone
		)
		wedge(m, Vector3.new(tw, 18, tw / 2), cf * CFrame.new(0, th + 9, -d / 2 + tw / 4), vary(pick(ROOF)), M.Slate)
		wedge(
			m,
			Vector3.new(tw, 18, tw / 2),
			cf * CFrame.new(0, th + 9, -d / 2 + tw * 0.75) * CFrame.Angles(0, math.pi, 0),
			vary(pick(ROOF)),
			M.Slate
		)
		box(m, Vector3.new(6, 10, 0.4), cf * CFrame.new(0, 5, -d / 2 - 0.3), rgb(80, 45, 30), M.Wood)
		shaped(
			m,
			CYL,
			Vector3.new(0.4, 6, 6),
			cf * CFrame.new(0, th - 8, -d / 2 - 0.2) * CFrame.Angles(0, math.pi / 2, 0),
			rgb(240, 235, 210),
			M.SmoothPlastic
		)
	end

	function Kinds.HoodMixed(m, c)
		local w, d = streetWidth(c, num(0.83, 0.93), 88), fit(c, num(34, 46), 5)
		local floors = random:NextInteger(3, 6)
		local fh = 10.5
		local h = 13 + (floors - 1) * fh
		local cf = c.cf * CFrame.new(0, 0, c.front(d, 5))
		local upper = vary(pick({ rgb(220, 205, 180), rgb(170, 190, 200), rgb(90, 110, 90), table.unpack(BRICK) }))
		solid(m, Vector3.new(w, h, d), cf * CFrame.new(0, h / 2, 0), upper, pick({ M.Brick, M.Plaster, M.Concrete }))
		box(m, Vector3.new(w + 0.6, 13, d + 0.6), cf * CFrame.new(0, 6.5, 0), vary(rgb(60, 60, 66)), M.Concrete)
		bands(m, cf * CFrame.new(0, 13, 0), w, d, h - 13, floors - 1, rgb(70, 80, 90), 0.42)
		box(m, Vector3.new(w + 1.2, 1.6, d + 1.2), cf * CFrame.new(0, h + 0.8, 0), vary(rgb(210, 200, 185)), M.Concrete)
		shopfront(m, cf, w, d, nil, random:NextNumber() < 0.5)
		-- Recessed storefront bays flank the usable central door.
		for _, side in { -1, 1 } do
			box(
				m,
				Vector3.new(1.1, 8.8, 0.85),
				cf * CFrame.new(side * w / 4, 4.4, -d / 2 - 0.36),
				rgb(52, 57, 61),
				M.Metal
			)
		end
		-- bay windows up the front
		if random:NextNumber() < 0.6 then
			for _, x in { -w / 4, w / 4 } do
				lit(
					box(
						m,
						Vector3.new(math.min(12, w * 0.16), h - 16, 3),
						cf * CFrame.new(x, 13 + (h - 16) / 2, -d / 2 - 1.5),
						rgb(80, 95, 110),
						M.Glass
					),
					0.6
				)
			end
		end
		roof(m, cf * CFrame.new(0, h + 1.6, 0), w, d, { "tank", "units", "billboard", "none", "garden" })
	end

	function Kinds.HoodBar(m, c)
		local w, d = streetWidth(c, num(0.70, 0.85), 68), fit(c, num(30, 40), 5)
		local h = num(20, 24)
		local cf = c.cf * CFrame.new(0, 0, c.front(d, 5))
		local wall = vary(pick({ rgb(40, 40, 46), rgb(120, 40, 40), rgb(30, 60, 50), table.unpack(BRICK) }))
		solid(m, Vector3.new(w, h, d), cf * CFrame.new(0, h / 2, 0), wall, pick({ M.Brick, M.Wood, M.Concrete }))
		bands(m, cf * CFrame.new(0, 11, 0), w, d, h - 11, 1, rgb(60, 50, 70), 0.45)
		box(m, Vector3.new(w + 1, 1.4, d + 1), cf * CFrame.new(0, h + 0.7, 0), wall:Lerp(BLACK, 0.3), M.Concrete)
		local col = pick(NEON)
		lit(
			box(
				m,
				Vector3.new(w * 0.5, 5, 0.4),
				cf * CFrame.new(-w / 6, 4.5, -d / 2 - 0.3),
				col:Lerp(rgb(255, 220, 160), 0.6),
				M.Glass
			),
			1
		)
		box(m, Vector3.new(4.5, 8, 0.4), cf * CFrame.new(w / 3, 4, -d / 2 - 0.3), rgb(40, 25, 20), M.Wood)
		box(m, Vector3.new(0.8, 12, 3.8), cf * CFrame.new(w / 2 - 3, 13, -d / 2 - 1.9), col, M.Neon)
		sign(
			m,
			Vector3.new(w * 0.7, 4, 0.8),
			cf * CFrame.new(0, 10, -d / 2 - 0.7),
			pick({ "LOUNGE", "JAZZ", "TAVERN", "THE PIT", "BAR", "KARAOKE", "SPORTS BAR" }),
			rgb(10, 10, 14),
			col,
			true,
			pick({ Enum.Font.Bangers, Enum.Font.FredokaOne, Enum.Font.Oswald })
		)
	end

	function Kinds.HoodGarden(m, c)
		local s = streetWidth(c, 0.81, 82)
		local ds = fit(c, s, 8)
		local cf = c.cf
		box(m, Vector3.new(s, 0.5, ds), cf * CFrame.new(0, 0.3, 0), rgb(110, 95, 70), M.Ground)
		K.chainLink(m, cf * CFrame.new(0, 0, -ds / 2), s, 6)
		for i = -1, 1 do
			for j = -1, 1, 2 do
				box(
					m,
					Vector3.new(s / 4, 1.6, 6),
					cf * CFrame.new(i * s / 3, 0.9, j * ds / 6),
					rgb(120, 85, 55),
					M.WoodPlanks
				)
				box(
					m,
					Vector3.new(s / 4 - 1, 0.4, 5),
					cf * CFrame.new(i * s / 3, 1.9, j * ds / 6),
					pick({ rgb(70, 130, 60), rgb(110, 150, 60), rgb(160, 120, 60) }),
					M.Grass
				)
			end
		end
		solid(
			m,
			Vector3.new(10, 8, 8),
			cf * CFrame.new(s / 2 - 8, 4, ds / 2 - 6),
			vary(rgb(150, 110, 80)),
			M.WoodPlanks
		)
		tree(m, (cf * CFrame.new(-s / 2 + 8, 0, ds / 2 - 8)).Position, 1)
	end

	function Kinds.GhettoMotel(m, c)
		local w = streetWidth(c, 0.90, 115)
		local d = fit(c, num(30, 40), 22)
		local h = 21
		local cf = c.cf * CFrame.new(0, 0, c.front(d, 22))
		local wall = vary(pick({ rgb(220, 200, 160), rgb(200, 170, 170), rgb(170, 200, 190), rgb(230, 225, 210) }))
		solid(m, Vector3.new(w, h, d), cf * CFrame.new(0, h / 2, 0), wall, M.Plaster)
		box(m, Vector3.new(w + 1, 1.2, d + 1), cf * CFrame.new(0, h + 0.6, 0), wall:Lerp(BLACK, 0.3), M.Concrete)
		box(m, Vector3.new(w, 0.8, 5), cf * CFrame.new(0, 10.5, -d / 2 - 2.5), rgb(150, 145, 140), M.Concrete)
		box(m, Vector3.new(w, 3, 0.3), cf * CFrame.new(0, 12.4, -d / 2 - 4.9), rgb(60, 60, 64), M.DiamondPlate)
		local rooms = math.clamp(math.floor(w / 10), 4, 7)
		local doorCol = pick(AWNING)
		for floor = 0, 1 do
			for i = 1, rooms do
				local x = -w / 2 + w * (i - 0.5) / rooms
				if floor > 0 or math.abs(x) >= 5 then
					box(
						m,
						Vector3.new(3.5, 7, 0.3),
						cf * CFrame.new(x, floor * 10.5 + 4.6, -d / 2 - 0.34),
						doorCol,
						M.Wood
					)
				end
			end
			lit(
				box(
					m,
					Vector3.new(w - 4, 3, 0.3),
					cf * CFrame.new(0, floor * 10.5 + 6, -d / 2 - 0.25),
					rgb(200, 190, 140),
					M.Glass
				),
				0.5
			)
		end
		box(
			m,
			Vector3.new(w, 0.3, 16),
			c.cf * CFrame.new(0, 0.3, c.front(d, 22) - d / 2 - 10),
			rgb(55, 56, 60),
			M.Asphalt
		)
		local col = pick(NEON)
		box(m, Vector3.new(1.2, 24, 1.2), c.cf * CFrame.new(-w / 2 + 4, 12, -c.depth / 2 + 8), rgb(60, 60, 64), M.Metal)
		sign(
			m,
			Vector3.new(14, 6, 1),
			c.cf * CFrame.new(-w / 2 + 9, 24, -c.depth / 2 + 8),
			"MOTEL",
			rgb(15, 15, 20),
			col,
			true,
			Enum.Font.FredokaOne
		)
		sign(
			m,
			Vector3.new(10, 2.5, 1),
			c.cf * CFrame.new(-w / 2 + 8, 19.5, -c.depth / 2 + 8),
			pick({ "VACANCY", "NO VACANCY", "TV  A/C" }),
			rgb(15, 15, 20),
			rgb(255, 60, 60),
			true
		)
	end

	function Kinds.GhettoLiquor(m, c)
		local w, d = streetWidth(c, num(0.67, 0.79), 82), fit(c, num(26, 36), 5)
		local floors = random:NextInteger(1, 3)
		local h = 12 + (floors - 1) * 10
		local cf = c.cf * CFrame.new(0, 0, c.front(d, 5))
		local wall = vary(pick(BRICK):Lerp(rgb(90, 85, 80), 0.3))
		solid(m, Vector3.new(w, h, d), cf * CFrame.new(0, h / 2, 0), wall, M.Brick)
		if floors > 1 then
			bands(m, cf * CFrame.new(0, 12, 0), w, d, h - 12, floors - 1, rgb(50, 55, 60), 0.4)
		end
		box(m, Vector3.new(w + 1, 1.4, d + 1), cf * CFrame.new(0, h + 0.7, 0), rgb(110, 105, 100), M.Concrete)
		lit(box(m, Vector3.new(w - 8, 6, 0.4), cf * CFrame.new(0, 4.5, -d / 2 - 0.3), rgb(255, 240, 200), M.Glass), 1)
		-- A shallow canopy shades the shop without covering the entrance.
		box(m, Vector3.new(w - 6, 0.34, 3.5), cf * CFrame.new(0, 9.95, -d / 2 - 1.8), rgb(43, 54, 60), M.Metal)
		sign(
			m,
			Vector3.new(math.min(w * 0.7, 30), 2.85, 0.8),
			cf * CFrame.new(0, 11.6, -d / 2 - 0.7),
			pick({ "PRODUCE", "BAKERY", "BARBER", "RECORDS", "BOOKS", "MINI MART" }),
			rgb(15, 15, 20),
			pick({ rgb(255, 50, 50), rgb(255, 220, 40), rgb(60, 220, 255) }),
			true
		)
		if random:NextNumber() < 0.6 then
			K.graffiti(m, cf * CFrame.new(w / 2 + 0.3, 6, 0) * CFrame.Angles(0, -math.pi / 2, 0), d)
		end
	end

	function Kinds.GhettoTenement(m, c)
		local w, d = streetWidth(c, num(0.84, 0.93), 123), fit(c, num(34, 46), 6)
		local floors = random:NextInteger(4, 7)
		local h = floors * 10
		local cf = c.cf * CFrame.new(0, 0, c.front(d, 6))
		local wall = vary(pick(BRICK):Lerp(rgb(80, 75, 70), 0.35))
		solid(m, Vector3.new(w, h, d), cf * CFrame.new(0, h / 2, 0), wall, M.Brick)
		-- Stagger the lit floors across the block.
		for f = 0, floors - 1 do
			local y = f * 10 + 5.5
			local g = box(m, Vector3.new(w - 4, 4, d + 0.3), cf * CFrame.new(0, y, 0), rgb(45, 50, 55), M.Glass)
			if random:NextNumber() < 0.7 then
				lit(g, 0.5)
			end
		end
		box(m, Vector3.new(w + 1, 1.5, d + 1), cf * CFrame.new(0, h + 0.75, 0), rgb(120, 115, 108), M.Concrete)
		local esc = box(
			m,
			Vector3.new(math.min(w * 0.23, 12), h - 10, 2.3),
			cf * CFrame.new(-w * 0.25, h / 2 + 4, -d / 2 - 1.6),
			rgb(35, 35, 38),
			M.DiamondPlate
		)
		esc.Transparency = 0.25
		for _, side in { -1, 1 } do
			box(m, Vector3.new(2.8, h - 1, d + 0.65), cf * CFrame.new(side * w / 6, (h - 1) / 2, 0), wall, M.Brick)
		end
		K.graffiti(m, cf * CFrame.new(w * 0.32, 4.5, -d / 2 - 0.5), w * 0.34)
		roof(m, cf * CFrame.new(0, h + 1.5, 0), w, d, { "tank", "tank", "antenna", "none" })
	end

	function Kinds.GhettoBurnt(m, c)
		local w, d = streetWidth(c, num(0.66, 0.82), 93), fit(c, num(30, 40), 6)
		local h = num(18, 30)
		local cf = c.cf * CFrame.new(0, 0, c.front(d, 6))
		local wall = rgb(55, 48, 44)
		-- three standing walls, no roof, rubble inside
		solid(m, Vector3.new(w, h, 2), cf * CFrame.new(0, h / 2, -d / 2 + 1), wall, M.Brick)
		solid(m, Vector3.new(2, h * 0.8, d), cf * CFrame.new(-w / 2 + 1, h * 0.4, 0), wall, M.Brick)
		solid(m, Vector3.new(2, h * 0.55, d), cf * CFrame.new(w / 2 - 1, h * 0.275, 0), wall, M.Brick)
		box(m, Vector3.new(w - 6, 6, 0.3), cf * CFrame.new(0, h * 0.6, -d / 2 - 0.1), rgb(10, 10, 10), M.SmoothPlastic)
		for _ = 1, 3 do
			wedge(
				m,
				Vector3.new(num(8, 14), num(2, 5), num(6, 10)),
				cf * CFrame.new(num(-w / 4, w / 4), 1.5, num(-d / 6, d / 4)) * CFrame.Angles(0, num(0, 3), 0),
				rgb(70, 62, 58),
				M.Brick
			)
		end
		K.chainLink(m, cf * CFrame.new(0, 0, -d / 2 - 4), w, 8)
	end

	---------------------------------------------------------------------------------------------
	-- Suburbs (lots ~76)

	local function porchDoor(m: Instance, cf: CFrame, d: number, x: number)
		box(
			m,
			Vector3.new(4, 7.5, 0.4),
			cf * CFrame.new(x, 3.75, -d / 2 - 0.3),
			pick({ rgb(150, 40, 40), rgb(40, 70, 120), rgb(60, 50, 40), rgb(40, 90, 70), rgb(230, 230, 225) }),
			M.Wood
		)
	end
	local function yard(m: Instance, c: any)
		if random:NextNumber() < 0.6 then
			local fz = -(c.depth / 2 - 10)
			local half = c.lot / 2 - 2
			box(
				m,
				Vector3.new(half - 12, 3, 0.5),
				c.cf * CFrame.new(-half / 2 - 6, 1.5, fz),
				vary(rgb(245, 245, 240), 0.05),
				M.Wood
			)
		end
		if random:NextNumber() < 0.7 then
			tree(m, (c.cf * CFrame.new(-(c.lot / 2 - 10), 0, -(c.lot / 2 - 24))).Position)
		end
		if random:NextNumber() < 0.4 then
			tree(m, (c.cf * CFrame.new(c.lot / 2 - 8, 0, c.depth / 2 - 10)).Position)
		end
	end

	function Kinds.SuburbRanch(m, c)
		local w, d = math.min(c.lot - 12, num(46, 60)), fit(c, num(24, 30), 22)
		local cf = c.cf * CFrame.new(0, 0, c.front(d, 22))
		local wall = vary(pick(RENDER))
		block(
			m,
			cf,
			w,
			d,
			10,
			1,
			wall,
			pick({ M.WoodPlanks, M.Brick, M.Plaster }),
			rgb(120, 150, 170),
			rgb(250, 250, 250),
			"bands"
		)
		gable(m, cf, w, d, 10, 5, vary(pick(ROOF)))
		porchDoor(m, cf, d, -w / 5)
		box(
			m,
			Vector3.new(12, 8, 0.4),
			cf * CFrame.new(w / 2 - 8, 4, -d / 2 - 0.3),
			rgb(235, 235, 235),
			M.SmoothPlastic
		)
		yard(m, c)
	end

	function Kinds.SuburbColonial(m, c)
		local w, d = math.min(c.lot - 16, num(36, 46)), fit(c, num(26, 32), 22)
		local cf = c.cf * CFrame.new(0, 0, c.front(d, 22))
		local wall = vary(pick({ rgb(245, 245, 240), rgb(230, 220, 200), rgb(170, 70, 55), rgb(200, 215, 225) }))
		block(
			m,
			cf,
			w,
			d,
			21,
			2,
			wall,
			pick({ M.WoodPlanks, M.Brick }),
			rgb(100, 125, 145),
			rgb(250, 250, 250),
			"slots"
		)
		gable(m, cf, w, d, 21, 9, vary(pick(ROOF)))
		porchDoor(m, cf, d, 0)
		-- portico: two columns and a little pediment
		for _, x in { -5, 5 } do
			shaped(
				m,
				CYL,
				Vector3.new(10, 1.6, 1.6),
				cf * CFrame.new(x, 5, -d / 2 - 4) * UP,
				rgb(250, 250, 250),
				M.Marble
			)
		end
		box(m, Vector3.new(13, 1, 6), cf * CFrame.new(0, 10.5, -d / 2 - 3), rgb(250, 250, 250), M.Plaster)
		box(m, Vector3.new(4, 34, 4), cf * CFrame.new(w / 2 - 4, 17, d / 4), vary(rgb(140, 70, 55)), M.Brick)
		yard(m, c)
	end

	function Kinds.SuburbModern(m, c)
		local w, d = math.min(c.lot - 14, num(36, 50)), fit(c, num(24, 32), 20)
		local cf = c.cf * CFrame.new(0, 0, c.front(d, 20))
		local wall = vary(pick({ rgb(245, 245, 242), rgb(60, 62, 66), rgb(200, 190, 175), rgb(150, 120, 90) }), 0.06)
		solid(
			m,
			Vector3.new(w, 11, d),
			cf * CFrame.new(0, 5.5, 0),
			wall,
			pick({ M.SmoothPlastic, M.Concrete, M.Plaster })
		)
		lit(
			box(m, Vector3.new(w * 0.6, 8, d + 0.3), cf * CFrame.new(-w * 0.15, 5, 0), rgb(150, 180, 195), M.Glass),
			0.9
		)
		-- cantilevered upper box, offset
		local uw = w * num(0.55, 0.75)
		local off = num(-w * 0.15, w * 0.15)
		local upCol = vary(pick({ rgb(240, 240, 238), rgb(120, 85, 60), rgb(40, 42, 46) }))
		solid(
			m,
			Vector3.new(uw, 10, d + 4),
			cf * CFrame.new(off, 16, -2),
			upCol,
			pick({ M.WoodPlanks, M.SmoothPlastic, M.Concrete })
		)
		lit(box(m, Vector3.new(uw - 3, 6, d + 4.3), cf * CFrame.new(off, 16, -2), rgb(150, 180, 195), M.Glass), 0.8)
		box(m, Vector3.new(4, 8, 0.4), cf * CFrame.new(w / 2 - 6, 4, -d / 2 - 0.3), rgb(30, 30, 32), M.Wood)
		if random:NextNumber() < 0.5 then
			box(
				m,
				Vector3.new(14, 0.4, 8),
				c.cf * CFrame.new(0, 0.5, c.front(d, 20) + d / 2 + 8),
				rgb(70, 170, 220),
				M.Glass
			)
		end
		yard(m, c)
	end

	function Kinds.SuburbBungalow(m, c)
		local w, d = math.min(c.lot - 20, num(24, 30)), fit(c, num(30, 38), 24)
		local cf = c.cf * CFrame.new(num(-6, 6), 0, c.front(d, 24))
		local wall = vary(pick(PASTEL))
		block(m, cf, w, d, 10, 1, wall, M.WoodPlanks, rgb(110, 140, 160), rgb(250, 250, 250), "bands")
		-- gable faces the street (ridge along the depth)
		gable(m, cf * CFrame.Angles(0, math.pi / 2, 0), d, w, 10, 8, vary(pick(ROOF)))
		box(m, Vector3.new(w, 0.8, 7), cf * CFrame.new(0, 1, -d / 2 - 3.5), vary(rgb(150, 120, 90)), M.WoodPlanks)
		box(m, Vector3.new(w + 1, 0.6, 7.5), cf * CFrame.new(0, 9.5, -d / 2 - 3.5), wall:Lerp(WHITE, 0.2), M.WoodPlanks)
		porchDoor(m, cf, d, w / 5)
		yard(m, c)
	end

	function Kinds.SuburbTownhouses(m, c)
		local n = 3
		local uw = (c.lot - 10) / n
		local d = fit(c, num(28, 34), 16)
		local h = 21
		local roofCol = vary(pick(ROOF))
		for i = 1, n do
			local x = -(c.lot - 10) / 2 + uw * (i - 0.5)
			local cf = c.cf * CFrame.new(x, 0, c.front(d, 16) + (if i % 2 == 0 then 2 else 0))
			local wall = vary(pick({ rgb(150, 90, 70), rgb(120, 140, 160), table.unpack(PASTEL) }))
			block(
				m,
				cf,
				uw - 0.3,
				d,
				h,
				2,
				wall,
				pick({ M.Brick, M.WoodPlanks, M.Plaster }),
				rgb(100, 125, 145),
				rgb(245, 245, 245),
				"bands"
			)
			gable(m, cf, uw - 0.3, d, h, 7, roofCol)
			porchDoor(m, cf, d, 0)
		end
		tree(m, (c.cf * CFrame.new(0, 0, -(c.lot / 2 - 10))).Position, 0.9)
	end

	function Kinds.SuburbCottage(m, c)
		local w, d = math.min(c.lot - 24, num(22, 28)), fit(c, num(26, 32), 24)
		local cf = c.cf * CFrame.new(num(-8, 8), 0, c.front(d, 24))
		local wall = vary(pick({ rgb(120, 85, 60), rgb(150, 120, 90), rgb(90, 75, 60) }))
		solid(m, Vector3.new(w, 4, d), cf * CFrame.new(0, 2, 0), wall, M.WoodPlanks)
		local roofCol = vary(pick(ROOF))
		-- A-frame: two tall wedges, the ridge along the depth
		local rcf = cf * CFrame.Angles(0, math.pi / 2, 0)
		wedge(m, Vector3.new(d + 2, 20, w / 2 + 1), rcf * CFrame.new(0, 14, -w / 4 - 0.5), roofCol, M.Slate)
		wedge(
			m,
			Vector3.new(d + 2, 20, w / 2 + 1),
			rcf * CFrame.new(0, 14, w / 4 + 0.5) * CFrame.Angles(0, math.pi, 0),
			roofCol,
			M.Slate
		)
		lit(
			box(m, Vector3.new(w * 0.5, 12, 0.4), cf * CFrame.new(0, 8, -d / 2 - 0.2), rgb(255, 220, 160), M.Glass),
			0.9
		)
		-- The cottage's four-stud base is too short for a door. Give the A-frame
		-- a central timber entry so the prompt mounts here, clear of the roof.
		solid(m, Vector3.new(8.6, 10.2, 5.5), cf * CFrame.new(0, 5.1, -d / 2 + 1.5), wall, M.WoodPlanks)
		box(m, Vector3.new(9.6, 0.42, 2), cf * CFrame.new(0, 10.35, -d / 2 - 1.1), roofCol, M.Slate)
		porchDoor(m, cf, d, 0)
		tree(m, (cf * CFrame.new(w, 0, 0)).Position, 1.2)
		tree(m, (cf * CFrame.new(-w, 0, d / 3)).Position, 1)
	end

	function Kinds.SuburbChurch(m, c)
		Kinds.HoodChurch(m, c)
		yard(m, c)
	end

	function Kinds.SuburbDiner(m, c)
		local w, d = math.min(c.lot - 12, num(40, 54)), fit(c, num(20, 26), 18)
		local cf = c.cf * CFrame.new(0, 0, c.front(d, 18))
		local col = pick(NEON)
		-- A horizontal cylinder left empty space behind the flat glass and door.
		-- Keep the neon wrap and give the diner a continuous facade and a roof cap.
		box(m, Vector3.new(w, 13, d), cf * CFrame.new(0, 6.5, 0), rgb(200, 205, 210), M.Foil, true)
		box(m, Vector3.new(w + 0.7, 0.55, d + 0.7), cf * CFrame.new(0, 13, 0), rgb(92, 104, 114), M.Metal)
		box(m, Vector3.new(w + 0.45, 0.2, d + 0.45), cf * CFrame.new(0, 12.55, 0), col, M.Neon)
		lit(box(m, Vector3.new(w - 6, 4, d + 0.4), cf * CFrame.new(0, 7, 0), rgb(255, 240, 210), M.Glass), 1)
		box(m, Vector3.new(w + 0.4, 0.8, d + 0.4), cf * CFrame.new(0, 3.5, 0), col, M.Neon)
		box(
			m,
			Vector3.new(w, 0.3, 18),
			c.cf * CFrame.new(0, 0.3, c.front(d, 18) - d / 2 - 10),
			rgb(55, 56, 60),
			M.Asphalt
		)
		sign(
			m,
			Vector3.new(w * 0.6, 5, 1),
			cf * CFrame.new(0, 15.5, 0),
			pick({ "DINER", "EAT", "BURGERS 24H", "STARLITE DINER", "MOM'S" }),
			rgb(15, 15, 20),
			col,
			true,
			Enum.Font.FredokaOne
		)
	end
end

return DistrictKinds