--!strict
-- Every box's own chest and own key, built from parts (no meshes, no pictures), so the shop cards,
-- the big stage and the opening all show the same thing. A chest = one shared skeleton (case,
-- hinged lid, latches, glowing inside) + a theme that dresses it: lid shape, ornaments, emblem.
-- The emblem sits on the front round the keyhole and is also the head of that box's key.
--   CrateModel.Build(id, thumbnail?, inside?) -> model, setOpen(0..1)
--   CrateModel.BuildKey(id) -> model (head up, shaft down, facing +Z, origin at the shaft's tip)
--   CrateModel.Colors(id) -> accent, light, trim, extra colours (Client/ChestFlow)
local CrateModel = {}
local rgb = Color3.fromRGB
local v = Vector3.new
local at = CFrame.new
local rot = CFrame.Angles
local PI = math.pi
local TAU = PI * 2
local neon = Enum.Material.Neon
local metal = Enum.Material.Metal
local plastic = Enum.Material.SmoothPlastic
local ice = Enum.Material.Ice
local ink = rgb(15, 16, 26)
local steel = rgb(150, 164, 190)
local white = rgb(244, 248, 255)
local gold = rgb(255, 186, 58)
local SPECTRUM = {
	rgb(247, 65, 100),
	rgb(255, 148, 44),
	rgb(250, 221, 62),
	rgb(51, 228, 157),
	rgb(48, 185, 255),
	rgb(143, 82, 255),
	rgb(255, 85, 228),
}
-- Where a key goes in: the middle of the emblem on the front.
CrateModel.KeyHole = v(0, 1.17, 1.98)

type Emit = (name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, class: string?) -> BasePart
type Theme = {
	shell: Color3,
	shade: Color3, -- panels and the lower band
	trim: Color3, -- corners, ribs, feet
	accent: Color3, -- the box's name colour
	light: Color3, -- what glows
	lid: string, -- flat, gem, arch, round
	tall: number?, -- height of a shaped lid
	finish: Enum.Material?,
	key: number, -- sides of the key's bow (0 = no frame, the emblem stands alone)
	extra: { Color3 }?,
}

local themes: { [string]: Theme } = {
	-- Cars
	Standard = { shell = rgb(56, 61, 74), shade = rgb(33, 36, 46), trim = rgb(255, 188, 26), accent = rgb(255, 200, 60), light = rgb(255, 150, 30), lid = "flat", key = 8 },
	Premium = { shell = rgb(22, 30, 88), shade = rgb(12, 16, 52), trim = rgb(232, 190, 104), accent = rgb(122, 150, 255), light = rgb(150, 190, 255), lid = "round", tall = 1.05, key = 14 },
	ApexBox = { shell = rgb(196, 20, 36), shade = rgb(24, 24, 32), trim = rgb(214, 220, 232), accent = rgb(255, 72, 56), light = rgb(255, 122, 40), lid = "gem", tall = 0.62, key = 0 },
	CrownBox = { shell = rgb(24, 48, 150), shade = rgb(14, 26, 92), trim = gold, accent = rgb(255, 194, 62), light = rgb(90, 160, 255), lid = "arch", tall = 0.7, key = 0 },
	ZenithBox = { shell = rgb(222, 232, 246), shade = rgb(146, 176, 220), trim = rgb(250, 196, 92), accent = rgb(92, 206, 255), light = rgb(70, 196, 255), lid = "gem", tall = 0.6, key = 16 },
	-- Paints
	SprayCrate = { shell = rgb(232, 234, 240), shade = rgb(52, 54, 70), trim = rgb(44, 46, 60), accent = rgb(255, 96, 84), light = rgb(255, 120, 60), lid = "flat", key = 8, extra = SPECTRUM },
	NeonCrate = { shell = rgb(20, 18, 34), shade = rgb(12, 11, 22), trim = rgb(42, 38, 66), accent = rgb(255, 58, 176), light = rgb(38, 240, 230), lid = "flat", key = 3 },
	VoidCrate = { shell = rgb(38, 18, 66), shade = rgb(18, 9, 34), trim = rgb(84, 48, 140), accent = rgb(178, 100, 255), light = rgb(206, 70, 255), lid = "gem", tall = 0.72, key = 4 },
	VaultCrate = { shell = rgb(12, 112, 112), shade = rgb(8, 66, 72), trim = gold, accent = rgb(255, 190, 66), light = rgb(92, 246, 208), lid = "flat", key = 12 },
	PrismCrate = { shell = rgb(40, 36, 112), shade = rgb(24, 20, 70), trim = rgb(196, 206, 236), accent = rgb(82, 236, 220), light = rgb(255, 104, 220), lid = "gem", tall = 0.5, key = 0, extra = SPECTRUM },
	CrownCrate = { shell = rgb(172, 20, 98), shade = rgb(104, 10, 62), trim = gold, accent = rgb(255, 116, 176), light = rgb(255, 90, 160), lid = "arch", tall = 0.7, key = 0 },
	ZenithCrate = { shell = rgb(202, 172, 246), shade = rgb(140, 104, 208), trim = rgb(255, 214, 130), accent = rgb(206, 120, 255), light = rgb(104, 232, 255), lid = "round", tall = 0.9, key = 16, extra = SPECTRUM },
	-- Nitro
	NitroCan = { shell = rgb(26, 92, 224), shade = rgb(14, 40, 112), trim = rgb(176, 190, 214), accent = rgb(84, 190, 255), light = rgb(70, 220, 255), lid = "flat", key = 14 },
	OverdriveCan = { shell = rgb(46, 42, 54), shade = rgb(24, 22, 30), trim = rgb(255, 104, 22), accent = rgb(255, 122, 34), light = rgb(255, 176, 40), lid = "gem", tall = 0.55, key = 0 },
	PulseCan = { shell = rgb(20, 40, 86), shade = rgb(10, 18, 46), trim = rgb(96, 118, 166), accent = rgb(34, 212, 255), light = rgb(40, 232, 255), lid = "flat", key = 14 },
	CrownCan = { shell = rgb(78, 34, 158), shade = rgb(44, 18, 96), trim = gold, accent = rgb(198, 104, 255), light = rgb(232, 96, 255), lid = "arch", tall = 0.7, key = 0 },
	ZenithCan = { shell = rgb(12, 104, 82), shade = rgb(8, 56, 50), trim = rgb(255, 204, 92), accent = rgb(44, 244, 160), light = rgb(60, 255, 170), lid = "gem", tall = 0.55, key = 12 },
	NitroTier1 = { shell = rgb(112, 178, 236), shade = rgb(44, 98, 174), trim = rgb(214, 236, 255), accent = rgb(96, 180, 255), light = rgb(120, 220, 255), lid = "flat", finish = ice, key = 0 },
	NitroTier2 = { shell = rgb(84, 40, 156), shade = rgb(46, 20, 94), trim = gold, accent = rgb(255, 190, 70), light = rgb(214, 110, 255), lid = "round", tall = 0.8, key = 0 },
	NitroTier3 = { shell = rgb(54, 14, 24), shade = rgb(24, 8, 14), trim = rgb(122, 26, 36), accent = rgb(255, 70, 86), light = rgb(255, 70, 30), lid = "gem", tall = 0.7, key = 0 },
}

local function themeFor(boxId: string): Theme
	return themes[boxId] or themes.Standard
end

function CrateModel.Accent(boxId: string): Color3
	return themeFor(boxId).accent
end
function CrateModel.Colors(boxId: string): (Color3, Color3, Color3, { Color3 }?)
	local t = themeFor(boxId)
	return t.accent, t.light, t.trim, t.extra
end

-- A flat drawing board: x right, y up, z out of the surface; `s` scales the whole drawing.
type Point = { number }
local function canvas(emit: Emit, base: CFrame, s: number)
	local c = {}
	function c.box(x: number, y: number, z: number, w: number, h: number, d: number, angle: number, color: Color3, material: Enum.Material?): BasePart
		return emit("Emblem", v(w, h, d) * s, base * at(x * s, y * s, z * s) * rot(0, 0, angle), color, material)
	end
	function c.disc(x: number, y: number, z: number, r: number, d: number, color: Color3, material: Enum.Material?): BasePart
		local p = emit("Emblem", v(d, r * 2, r * 2) * s, base * at(x * s, y * s, z * s) * rot(0, PI / 2, 0), color, material);
		(p :: Part).Shape = Enum.PartType.Cylinder
		return p
	end
	function c.ball(x: number, y: number, z: number, r: number, color: Color3, material: Enum.Material?): BasePart
		local p = emit("Emblem", v(r, r, r) * 2 * s, base * at(x * s, y * s, z * s), color, material);
		(p :: Part).Shape = Enum.PartType.Ball
		return p
	end
	-- A polygon hoop; many sides = round. `pick` may colour each side.
	function c.ring(r: number, w: number, z: number, d: number, n: number, turn: number, color: Color3 | (number) -> Color3, material: Enum.Material?)
		for i = 1, n do
			local a = i / n * TAU + turn
			local tint = if typeof(color) == "function" then color(i) else color :: Color3
			c.box(math.cos(a) * r, math.sin(a) * r, z, w, 2 * (r + w / 2) * math.tan(PI / n), d, a, tint, material)
		end
	end
	-- A pointed blade standing on (x, y): two wedges back to back.
	function c.spike(x: number, y: number, z: number, w: number, h: number, d: number, angle: number, color: Color3, material: Enum.Material?)
		for _, side in { -1, 1 } do
			local cf = base * at(x * s, y * s, z * s) * rot(0, 0, angle) * at(side * w / 4 * s, h / 2 * s, 0) * rot(0, -side * PI / 2, 0)
			emit("Spike", v(d, h, w / 2) * s, cf, color, material, "WedgePart")
		end
	end
	function c.line(points: { Point }, w: number, z: number, d: number, color: Color3, material: Enum.Material?)
		for i = 1, #points - 1 do
			local a, b = points[i], points[i + 1]
			local dx, dy = b[1] - a[1], b[2] - a[2]
			c.box((a[1] + b[1]) / 2, (a[2] + b[2]) / 2, z, w, math.sqrt(dx * dx + dy * dy) + w * 0.6, d, math.atan2(dy, dx) - PI / 2, color, material)
		end
	end
	return c
end

local function flatCrown(c: any, y: number, w: number, color: Color3, gem: Color3)
	c.box(0, y, 0.2, w, w * 0.2, 0.16, 0, color, metal)
	for i = -1, 1 do
		local h = w * (if i == 0 then 0.62 else 0.5)
		c.spike(i * w * 0.34, y + w * 0.06, 0.2, w * 0.36, h, 0.14, -i * 0.2, color, metal)
		c.ball(i * w * 0.42, y + h + w * 0.06, 0.2, w * 0.075, gem, neon)
		c.box(i * w * 0.3, y, 0.3, w * 0.1, w * 0.1, 0.06, PI / 4, gem, neon)
	end
end
local function flame(c: any, outer: Color3, inner: Color3)
	c.spike(-0.34, -0.62, 0.12, 0.5, 0.95, 0.14, 0.3, outer, neon)
	c.spike(0.34, -0.62, 0.12, 0.5, 0.95, 0.14, -0.3, outer, neon)
	c.spike(0, -0.7, 0.2, 0.74, 1.6, 0.16, 0, outer, neon)
	c.spike(0, -0.6, 0.3, 0.4, 0.85, 0.12, 0, inner, neon)
end
local function star(c: any, x: number, y: number, z: number, r: number, points: number, color: Color3, material: Enum.Material?)
	for i = 1, points do
		c.spike(x, y, z, r * (if points > 4 then 0.62 else 0.42), r, 0.1, i / points * TAU, color, material)
	end
end

-- The emblems, drawn within a circle of radius 1.
local emblems: { [string]: (any, Theme) -> () } = {
	Standard = function(c, t) -- a wheel
		c.ring(0.82, 0.32, 0.1, 0.24, 12, 0, rgb(24, 25, 32), plastic)
		c.disc(0, 0, 0.04, 0.68, 0.1, rgb(70, 76, 90), metal)
		for i = 1, 5 do
			local a = i / 5 * TAU
			c.box(-math.sin(a) * 0.36, math.cos(a) * 0.36, 0.17, 0.17, 0.62, 0.14, a, t.trim, metal)
		end
		c.ring(0.63, 0.07, 0.16, 0.16, 12, 0, t.light, neon)
	end,
	Premium = function(c, t) -- a crescent moon and its star
		c.disc(0, 0, 0.04, 0.95, 0.1, t.shade, metal)
		c.disc(-0.05, 0, 0.13, 0.78, 0.1, t.trim, metal)
		c.disc(0.23, 0.1, 0.2, 0.63, 0.08, t.shade, metal)
		star(c, 0.36, 0.18, 0.28, 0.36, 5, t.light, neon)
	end,
	ApexBox = function(c, t) -- a steering wheel
		c.ring(0.84, 0.24, 0.12, 0.24, 14, PI / 14, function(i)
			return if i >= 3 and i <= 4 then t.light else rgb(26, 26, 34)
		end, plastic)
		c.box(0, 0.02, 0.12, 1.42, 0.24, 0.14, 0, t.trim, metal)
		c.box(0, -0.4, 0.12, 0.28, 0.66, 0.14, 0, t.trim, metal)
		c.disc(0, 0, 0.18, 0.34, 0.18, t.shell, metal)
		c.ring(0.84, 0.06, 0.26, 0.04, 14, PI / 14, t.accent, neon)
	end,
	CrownBox = function(c, t)
		c.disc(0, 0, 0.04, 0.95, 0.1, t.shade, metal)
		c.ring(0.9, 0.12, 0.1, 0.2, 14, 0, t.trim, metal)
		flatCrown(c, -0.38, 1.06, t.trim, t.light)
	end,
	ZenithBox = function(c, t) -- a north star
		c.disc(0, 0, 0.04, 0.8, 0.1, t.shade, metal)
		c.ring(0.76, 0.1, 0.12, 0.2, 16, 0, t.trim, metal)
		for i = 1, 4 do
			c.spike(0, 0, 0.17, 0.3, 0.62, 0.1, (i + 0.5) * PI / 2, t.trim, metal)
			c.spike(0, 0, 0.26, 0.36, 1.06, 0.12, i * PI / 2, t.light, neon)
		end
	end,
	SprayCrate = function(c, _t) -- a paint splat in seven colours
		for i, tint in SPECTRUM do
			local a = i / 7 * TAU
			c.disc(math.cos(a) * 0.56, math.sin(a) * 0.56, 0.06 + i * 0.014, 0.36, 0.1, tint, plastic)
			c.disc(math.cos(a + 0.35) * 0.93, math.sin(a + 0.35) * 0.93, 0.06, 0.1, 0.1, tint, plastic)
		end
		c.disc(0, 0, 0.2, 0.44, 0.1, white, plastic)
	end,
	NeonCrate = function(c, t) -- a bolt in a glowing triangle
		c.ring(0.46, 0.13, 0.1, 0.14, 3, PI / 6, t.light, neon)
		c.spike(0.05, -0.02, 0.24, 0.34, 0.86, 0.12, -0.32, t.accent, neon)
		c.spike(-0.05, 0.02, 0.24, 0.34, 0.86, 0.12, PI - 0.32, t.accent, neon)
	end,
	VoidCrate = function(c, t) -- a black hole
		c.disc(0, 0, 0.04, 0.86, 0.08, t.shade, plastic)
		for i = 1, 9 do
			local a = i / 9 * TAU
			c.spike(math.cos(a) * 0.66, math.sin(a) * 0.66, 0.14, 0.36, 0.72, 0.1, a + 0.35, if i % 2 == 0 then t.accent else t.light, neon)
		end
		c.disc(0, 0, 0.2, 0.5, 0.12, rgb(4, 2, 10), plastic)
		c.ring(0.5, 0.05, 0.27, 0.05, 14, 0, t.accent, neon)
	end,
	VaultCrate = function(c, t) -- the vault's wheel
		c.disc(0, 0, 0.05, 0.96, 0.12, t.trim, metal)
		c.disc(0, 0, 0.13, 0.8, 0.08, t.shade, metal)
		for i = 1, 12 do
			local a = i / 12 * TAU
			c.box(math.cos(a) * 0.7, math.sin(a) * 0.7, 0.19, 0.14, 0.05, 0.05, a, t.light, neon)
		end
		for i = 0, 1 do
			c.box(0, 0, 0.27 + i * 0.01, 0.15, 1.24, 0.13, PI / 4 + i * PI / 2, t.trim, metal)
		end
		for i = 1, 4 do
			local a = (i + 0.5) * PI / 2
			c.ball(math.cos(a) * 0.64, math.sin(a) * 0.64, 0.3, 0.14, t.trim, metal)
		end
	end,
	PrismCrate = function(c, _t) -- white light in, a rainbow out
		c.ring(0.42, 0.12, 0.14, 0.18, 3, PI / 6, white, neon)
		c.spike(0, -0.34, 0.1, 1.0, 0.86, 0.08, 0, rgb(30, 28, 70), plastic)
		c.line({ { -1, -0.16 }, { -0.32, 0.04 } }, 0.07, 0.1, 0.08, white, neon)
		for i = 1, 6 do
			local a = 0.34 - i * 0.16
			c.line({ { 0.36, 0.05 - i * 0.025 }, { 1.02, 0.05 + math.sin(a) * 0.95 } }, 0.075, 0.08 + i * 0.012, 0.06, SPECTRUM[i], neon)
		end
	end,
	CrownCrate = function(c, t) -- a crowned heart
		c.box(0, -0.2, 0.14, 0.74, 0.74, 0.2, PI / 4, t.light, neon)
		c.disc(-0.26, 0.06, 0.15, 0.37, 0.2, t.light, neon)
		c.disc(0.26, 0.06, 0.15, 0.37, 0.2, t.light, neon)
		flatCrown(c, 0.46, 0.7, t.trim, t.accent)
	end,
	ZenithCrate = function(c, t) -- a flower of light
		c.ring(0.86, 0.08, 0.06, 0.14, 16, 0, t.trim, metal)
		for i = 1, 7 do
			c.spike(0, 0, 0.12 + i * 0.012, 0.46, 0.96, 0.08, i / 7 * TAU, SPECTRUM[i], neon)
		end
		c.disc(0, 0, 0.27, 0.26, 0.1, t.trim, metal)
	end,
	NitroCan = function(c, t) -- a pressure gauge
		c.disc(0, 0, 0.05, 0.95, 0.12, t.trim, metal)
		c.disc(0, 0, 0.13, 0.8, 0.08, rgb(14, 18, 34), plastic)
		for i = 0, 8 do
			local a = PI * 1.2 - i / 8 * PI * 1.4
			c.box(math.cos(a) * 0.62, math.sin(a) * 0.62, 0.19, 0.2, 0.09, 0.05, a, if i > 6 then rgb(255, 60, 70) else t.light, neon)
		end
		c.line({ { 0, 0 }, { 0.36, 0.42 } }, 0.09, 0.22, 0.06, white, neon)
	end,
	OverdriveCan = function(c, _t)
		flame(c, rgb(255, 92, 16), rgb(255, 200, 40))
	end,
	PulseCan = function(c, t) -- a heartbeat
		c.disc(0, 0, 0.04, 0.9, 0.1, rgb(8, 14, 34), plastic)
		c.ring(0.88, 0.1, 0.1, 0.18, 14, 0, t.light, neon)
		c.line({ { -0.8, 0 }, { -0.36, 0 }, { -0.18, 0.5 }, { 0.1, -0.52 }, { 0.3, 0.18 }, { 0.42, 0 }, { 0.8, 0 } }, 0.1, 0.17, 0.1, t.accent, neon)
	end,
	CrownCan = function(c, t) -- a crowned flame
		flame(c, rgb(178, 62, 255), rgb(255, 150, 240))
		flatCrown(c, -0.74, 0.9, t.trim, t.light)
	end,
	ZenithCan = function(c, t) -- a turbine
		c.disc(0, 0, 0.04, 0.86, 0.1, t.shade, metal)
		c.ring(0.88, 0.13, 0.1, 0.24, 12, 0, t.trim, metal)
		for i = 1, 9 do
			local a = i / 9 * TAU
			c.box(math.cos(a) * 0.5, math.sin(a) * 0.5, 0.15, 0.52, 0.17, 0.08, a + 0.4, if i % 3 == 0 then t.light else rgb(190, 214, 206), if i % 3 == 0 then neon else metal)
		end
	end,
	NitroTier1 = function(c, t) -- a snowflake
		for i = 1, 6 do
			local a = i / 6 * TAU
			local x, y = -math.sin(a), math.cos(a)
			c.box(x * 0.5, y * 0.5, 0.14, 0.13, 0.86, 0.14, a, t.light, neon)
			c.box(x * 0.66 - y * 0.13, y * 0.66 + x * 0.13, 0.14, 0.09, 0.34, 0.1, a + 0.9, white, plastic)
			c.box(x * 0.66 + y * 0.13, y * 0.66 - x * 0.13, 0.14, 0.09, 0.34, 0.1, a - 0.9, white, plastic)
		end
	end,
	NitroTier2 = function(c, t) -- plasma held in orbit
		for orbit = 0, 1 do
			local points = {}
			for i = 0, 14 do
				local a = i / 14 * TAU
				local x, y = math.cos(a) * 0.98, math.sin(a) * 0.36
				local lean = if orbit == 0 then 0.75 else -0.75
				points[i + 1] = { x * math.cos(lean) - y * math.sin(lean), x * math.sin(lean) + y * math.cos(lean) }
			end
			c.line(points, 0.09, 0.12 + orbit * 0.1, 0.09, if orbit == 0 then t.trim else t.light, if orbit == 0 then metal else neon)
		end
		c.disc(0, 0, 0.16, 0.36, 0.24, t.light, neon)
	end,
	NitroTier3 = function(c, t) -- a dragon's eye
		for i = 1, 10 do
			c.spike(0, 0, 0.08, 0.42, 1.06, 0.12, (i + 0.5) / 10 * TAU, if i % 2 == 0 then t.trim else t.shade, metal)
		end
		c.disc(0, 0, 0.16, 0.64, 0.14, rgb(255, 62, 24), neon)
		c.ring(0.62, 0.11, 0.2, 0.16, 12, 0, t.shade, metal)
		c.spike(0, 0, 0.27, 0.24, 0.56, 0.08, 0, ink, plastic)
		c.spike(0, 0, 0.27, 0.24, 0.56, 0.08, PI, ink, plastic)
	end,
}

-- `inside` colours the light in the chest (the won rarity) instead of the box's own light.
function CrateModel.Build(boxId: string, thumbnail: boolean?, inside: Color3?): (Model, (number) -> ())
	local id = if themes[boxId] then boxId else "Standard"
	local t = themes[id]
	local accent, light, trim, shell, shade = t.accent, t.light, t.trim, t.shell, t.shade
	local finish = t.finish or metal
	local within = inside or light
	local model = Instance.new("Model")
	model.Name = boxId
	local lid: { [BasePart]: CFrame } = {}
	local locks: { [BasePart]: CFrame } = {}
	local hinge = v(0, 2.17, -1.46)

	local function part(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, class: string?): BasePart
		local p = Instance.new((class or "Part") :: any) :: BasePart
		p.Name = name
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = material or plastic
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = model
		return p
	end
	local function cover(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, class: string?): BasePart
		local p = part(name, size, cf, color, material, class)
		lid[p] = cf
		return p
	end
	local function round(emit: Emit, name: string, position: Vector3, high: number, across: number, color: Color3, material: Enum.Material?): BasePart
		local p = emit(name, v(high, across, across), at(position) * rot(0, 0, PI / 2), color, material);
		(p :: Part).Shape = Enum.PartType.Cylinder
		return p
	end
	local function ball(emit: Emit, name: string, position: Vector3, across: number, color: Color3, material: Enum.Material?): BasePart
		local p = emit(name, v(across, across, across), at(position), color, material);
		(p :: Part).Shape = Enum.PartType.Ball
		return p
	end

	-- The case --------------------------------------------------------------------------
	model.PrimaryPart = part("Chassis", v(4.24, 0.3, 3.0), at(0, 0.19, 0), shade, metal)
	part("Case", v(4.1, 1.72, 2.88), at(0, 1.2, 0), shell, finish)
	part("Gasket", v(4.3, 0.14, 3.06), at(0, 2.02, 0), ink)
	part("Seam", v(4.32, 0.07, 3.08), at(0, 2.125, 0), light, neon)
	part("Panel", v(2.52, 1.5, 0.08), at(0, 1.17, 1.47), shade, metal)
	for _, s in { -1, 1 } do
		for _, z in { -1.33, 1.33 } do
			part("Corner", v(0.36, 1.66, 0.4), at(s * 1.98, 1.1, z), trim, metal)
			part("Foot", v(0.52, 0.26, 0.56), at(s * 1.96, 0.14, z), if t.lid == "flat" then ink else trim, metal)
		end
		part("Side", v(0.06, 1.3, 2.0), at(s * 2.07, 1.15, 0), shade, metal)
		local base = at(s * 1.52, 1.86, 1.64)
		locks[part("Latch", v(0.36, 0.74, 0.16), base, trim, metal)] = base
		local lamp = at(s * 1.52, 1.72, 1.74)
		locks[part("Indicator", v(0.22, 0.2, 0.05), lamp, light, neon)] = lamp
	end

	-- The lid: a slab, or slabs laid round a curve (3 = cut like a gem, 5 = arch, 7 = barrel).
	local topY = 2.73
	local high = t.tall or 0
	local steps = if t.lid == "gem" then 3 elseif t.lid == "arch" then 5 elseif t.lid == "round" then 7 else 0
	local REACH, BED = 1.52, 2.36
	local function curve(u: number): Vector3 -- 0 = front edge, 1 = back edge
		return v(0, BED + math.sin(u * PI) * high, math.cos(u * PI) * REACH)
	end
	-- A drawing board lying on the lid: slab `k` of a shaped one, else the flat top.
	local function onLid(x: number, k: number?): CFrame
		if steps == 0 then
			return at(x, topY, 0) * rot(-PI / 2, 0, 0)
		end
		local n = k or (steps + 1) / 2
		local a, b = curve((n - 1) / steps), curve(n / steps)
		return CFrame.lookAt((a + b) / 2, b) * rot(-PI / 2, 0, 0) * at(x, 0, 0)
	end
	if steps == 0 then
		cover("Lid", v(4.34, 0.5, 3.1), at(0, 2.42, 0), shell, finish)
		cover("Cap", v(3.9, 0.08, 2.7), at(0, 2.7, 0), shade, metal)
		for _, s in { -1, 1 } do
			cover("Collar", v(0.42, 0.62, 3.16), at(s * 1.98, 2.43, 0), trim, metal)
		end
	else
		cover("Lid", v(4.34, 0.22, 3.1), at(0, 2.28, 0), trim, metal)
		local function half(y: number): number -- how deep the curve still is at this height
			for k = 1, math.ceil(steps / 2) do
				local a, b = curve((k - 1) / steps), curve(k / steps)
				if y <= b.Y + 0.001 then
					return if b.Y - a.Y < 0.001 then b.Z else a.Z + (b.Z - a.Z) * (y - a.Y) / (b.Y - a.Y)
				end
			end
			return 0
		end
		local crest = curve(math.floor(steps / 2) / steps).Y - BED
		for k = 1, steps do
			local a, b = curve((k - 1) / steps), curve(k / steps)
			local way = CFrame.lookAt((a + b) / 2, b)
			local long = (b - a).Magnitude
			cover("Slab", v(3.98, 0.14, long + 0.03), way * at(0, -0.07, 0), if k % 2 == 0 then shell else shell:Lerp(shade, 0.22), finish)
			for _, s in { -1, 1 } do
				cover("Rib", v(0.36, 0.2, long + 0.07), way * at(s * 1.84, 0, 0), trim, metal)
			end
		end
		for j = 1, 4 do -- fills the ends
			local y = BED + crest * j / 4
			cover("End", v(3.86, crest / 4 + 0.01, math.max(0.2, half(y - 0.08) * 2 - 0.12)), at(0, y - crest / 8 - 0.07, 0), shade, metal)
		end
		topY = BED + crest
	end

	-- Ornaments several themes share ------------------------------------------------------
	local front = canvas(part, at(0, 1.17, 1.51), 0.8)
	local function side(s: number, scale: number)
		return canvas(part, at(s * 2.1, 1.15, 0) * rot(0, s * PI / 2, 0), scale)
	end
	local function top(scale: number, z: number?)
		return canvas(cover, at(0, topY, z or 0) * rot(-PI / 2, 0, 0), scale)
	end
	-- A cut crystal standing on `foot`.
	local function crystal(emit: Emit, foot: CFrame, wide: number, tall: number, dark: Color3, bright: Color3)
		emit("Crystal", v(wide, tall * 0.68, wide), foot * at(0, tall * 0.34, 0), dark, neon)
		for q = 0, 3 do
			emit("CrystalTip", v(wide / 2, tall * 0.32, wide / 2), foot * at(0, tall * 0.84, 0) * rot(0, q * PI / 2, 0) * at(-wide / 4, 0, wide / 4), dark:Lerp(bright, 0.4 + q * 0.2), neon, "CornerWedgePart")
		end
	end
	local function crown(r: number)
		local y = topY + 0.12
		round(cover, "Cushion", v(0, y + 0.02, 0), 0.24, r * 1.7, accent:Lerp(shell, 0.35), plastic)
		for i = 1, 10 do
			local a = i / 10 * TAU
			cover("Crown", v(2 * r * math.tan(PI / 10) + 0.05, 0.3, 0.13), at(0, y, 0) * rot(0, a, 0) * at(0, 0, r), trim, metal)
			if i % 2 == 0 then
				local c = canvas(cover, at(0, y, 0) * rot(0, a, 0) * at(0, 0.12, r - 0.12), 1)
				c.spike(0, 0, 0.12, r * 0.62, 0.62, 0.11, 0, trim, metal)
				c.ball(0, 0.66, 0.12, 0.1, light, neon)
				c.box(0, -0.1, 0.21, 0.16, 0.16, 0.06, PI / 4, light, neon)
			end
		end
	end
	local function halo(r: number, up: number, color: Color3)
		canvas(cover, at(0, topY + up, -0.1) * rot(-PI / 2 + 0.16, 0, 0), 1).ring(r, 0.13, 0, 0.13, 18, 0, color, neon)
		for _, s in { -1, 1 } do -- it stands on two thin stems
			cover("Stem", v(0.07, up, 0.07), at(s * (r - 0.03), topY + up / 2, -0.1), trim, metal)
		end
	end
	local function wings(bright: Color3, edge: Color3, rainbow: boolean?)
		for _, s in { -1, 1 } do
			local c = canvas(part, at(s * 2.26, 1.05, -0.3), 1)
			for i = 1, 4 do
				local lean = -s * (0.12 + i * 0.3)
				c.spike(0, 0.12, i * 0.09, 0.4, 1.75 - i * 0.2, 0.07, lean, if rainbow then SPECTRUM[i + 2] else (if i % 2 == 0 then edge else bright), if rainbow or i % 2 == 0 then neon else metal)
			end
			c.disc(0, 0.12, 0.45, 0.2, 0.1, trim, metal)
		end
	end
	local function bottles(color: Color3, cap: Color3)
		for _, s in { -1, 1 } do
			for _, z in { -0.5, 0.5 } do
				local x = s * 2.44
				round(part, "Bottle", v(x, 1.1, z), 1.3, 0.72, color, metal)
				round(part, "Band", v(x, 1.36, z), 0.12, 0.76, light, neon)
				round(part, "Band", v(x, 0.72, z), 0.16, 0.76, ink, metal)
				round(part, "Shoulder", v(x, 1.83, z), 0.16, 0.52, color, metal)
				round(part, "Valve", v(x, 1.99, z), 0.18, 0.22, cap, metal)
				part("Tap", v(0.42, 0.08, 0.1), at(x, 2.1, z), cap, metal)
			end
			part("Strap", v(0.1, 0.18, 1.9), at(s * 2.86, 1.02, 0), trim, metal)
		end
	end
	local function studs(emit: Emit, y: number, z: number, count: number, color: Color3)
		for i = 1, count do
			ball(emit, "Stud", v((i - (count + 1) / 2) * 3.0 / count, y, z), 0.15, color, metal)
		end
	end
	local function chevrons(count: number) -- the tier, counted out on the lid's front lip
		for i = 1, count do
			local x = (i - (count + 1) / 2) * 0.62
			for _, s in { -1, 1 } do
				cover("Mark", v(0.12, 0.36, 0.08), at(x + s * 0.115, 2.36, 1.6) * rot(0, 0, s * 0.75), accent, neon)
			end
		end
	end

	-- What makes each box itself ------------------------------------------------------------
	local dress: { [string]: () -> () } = {
		Standard = function() -- a piece of street: a road over the lid, headlights, tyres
			local road = top(1)
			road.box(0, 0, 0.03, 1.9, 2.66, 0.06, 0, rgb(40, 42, 50), plastic)
			for _, s in { -1, 1 } do
				road.box(s * 0.82, 0, 0.08, 0.09, 2.66, 0.04, 0, white, plastic)
				canvas(part, at(s * 1.62, 0.72, 1.46), 1).disc(0, 0, 0.06, 0.25, 0.14, trim, metal)
				canvas(part, at(s * 1.62, 0.72, 1.46), 1).disc(0, 0, 0.14, 0.18, 0.08, rgb(255, 224, 150), neon)
				emblems.Standard(side(s, 0.66), t)
				for i = 0, 3 do
					part("Hazard", v(0.37, 0.15, 0.03), at(s * 1.98, 0.5 + i * 0.4, 1.54) * rot(0, 0, s * 0.5), ink, plastic)
				end
			end
			for i = -1, 1 do
				road.box(0, i * 0.92, 0.08, 0.13, 0.52, 0.04, 0, light, neon)
			end
		end,
		Premium = function() -- a night sky chest
			for i = 1, 11 do
				local k = 2 + i % 3
				local c = canvas(cover, onLid(((i * 0.618) % 1 - 0.5) * 2.9, k), 1)
				star(c, 0, ((i * 0.37) % 1 - 0.5) * 0.3, 0.03, 0.1 + i % 3 * 0.05, 4, if i % 2 == 0 then light else trim, neon)
			end
			for _, s in { -1, 1 } do
				emblems.Premium(side(s, 0.56), t)
			end
			studs(part, 0.44, 1.5, 9, trim)
		end,
		ApexBox = function() -- a race car's nose and wing
			for _, s in { -1, 1 } do
				for k = 1, 3 do
					canvas(cover, onLid(s * 0.32, k), 1).box(0, 0, 0.02, 0.3, 1.0, 0.04, 0, white, plastic)
				end
				cover("Strut", v(0.12, 0.62, 0.36), at(s * 1.1, topY + 0.28, -0.72) * rot(-0.16, 0, 0), ink, metal)
				cover("Endplate", v(0.08, 0.5, 0.86), at(s * 2.12, topY + 0.62, -0.78), accent, plastic)
				for i = 1, 3 do
					part("Louvre", v(0.1, 0.13, 1.5), at(s * 2.13, 0.72 + i * 0.32, 0) * rot(0.18, 0, 0), if i == 2 then light else trim, if i == 2 then neon else metal)
				end
			end
			cover("Wing", v(4.16, 0.09, 0.72), at(0, topY + 0.62, -0.78) * rot(-0.14, 0, 0), ink, metal)
			cover("Wing edge", v(4.16, 0.07, 0.1), at(0, topY + 0.72, -1.15), light, neon)
			part("Splitter", v(4.7, 0.09, 0.5), at(0, 0.1, 1.72), ink, metal)
			part("Splitter edge", v(4.7, 0.04, 0.06), at(0, 0.12, 1.99), accent, neon)
			for i = 1, 14 do
				for row = 0, 1 do
					part("Check", v(0.2, 0.1, 0.03), at((i - 7.5) * 0.2, 0.29 + row * 0.1, 1.53), if (i + row) % 2 == 0 then white else ink, plastic)
				end
			end
		end,
		CrownBox = function()
			crown(0.86)
			studs(part, 0.43, 1.5, 9, trim)
			for _, s in { -1, 1 } do
				local c = side(s, 0.62)
				c.ring(0.74, 0.12, 0.08, 0.14, 4, 0, trim, metal)
				c.box(0, 0, 0.1, 0.72, 0.72, 0.16, PI / 4, light, neon)
			end
		end,
		ZenithBox = function()
			wings(white, light)
			halo(0.95, 0.62, trim)
			star(top(0.8), 0, 0, 0.08, 0.9, 8, light, neon)
			for _, s in { -1, 1 } do
				part("Vein", v(0.09, 0.09, 2.2), at(s * 2.12, 0.55, 0), light, neon)
			end
		end,
		SprayCrate = function() -- cans on the lid, paint running down
			for i, tint in SPECTRUM do
				local x = (i - 4) * 0.52
				if i ~= 4 then
					round(cover, "Can", v(x, topY + 0.42, 0.1), 0.78, 0.42, tint, plastic)
					round(cover, "Can band", v(x, topY + 0.36, 0.1), 0.24, 0.44, white, plastic)
					round(cover, "Can collar", v(x, topY + 0.85, 0.1), 0.1, 0.32, steel, metal)
					round(cover, "Can cap", v(x, topY + 0.97, 0.1), 0.16, 0.18, ink, plastic)
				end
				local long = 0.35 + (i * 0.618 % 1) * 0.85
				local run = (i - 4) * 0.56
				if math.abs(run) > 1.2 then
					part("Drip", v(0.26, long, 0.07), at(run, 1.98 - long / 2, 1.48), tint, plastic)
					ball(part, "Drop", v(run, 1.98 - long, 1.49), 0.3, tint, plastic)
				end
				for _, s in { -1, 1 } do
					part("Drip", v(0.07, long, 0.22), at(s * 2.12, 1.9 - long / 2, (i - 4) * 0.27), tint, plastic)
					ball(part, "Drop", v(s * 2.12, 1.9 - long, (i - 4) * 0.27), 0.23, tint, plastic)
				end
			end
		end,
		NeonCrate = function() -- light tubes on every edge
			for _, s in { -1, 1 } do
				local tint = if s == 1 then accent else light
				for _, z in { -1.55, 1.55 } do
					part("Tube", v(0.09, 1.66, 0.09), at(s * 2.19, 1.1, z), tint, neon)
				end
				part("Tube", v(0.09, 0.09, 3.0), at(s * 2.19, 0.3, 0), tint, neon)
				cover("Tube", v(0.09, 0.09, 2.7), at(s * 1.72, topY + 0.03, 0), tint, neon)
				local c = side(s, 0.62)
				c.ring(0.66, 0.1, 0.05, 0.1, 6, 0, if s == 1 then light else accent, neon)
				c.ring(0.36, 0.09, 0.05, 0.1, 6, 0, tint, neon)
				part("Tube", v(1.5, 0.09, 0.09), at(s * 0.98, 0.3, 1.54), tint, neon)
			end
			local c = top(1)
			for i = -1, 1 do
				for _, s in { -1, 1 } do
					c.box(s * 0.32, i * 0.62, 0.06, 0.12, 0.92, 0.08, s * 0.85, if i == 0 then light else accent, neon)
				end
			end
		end,
		VoidCrate = function() -- crystals break out of it
			for i, spot in { { -1.35, 0.35, 0.9 }, { -0.75, -0.45, 1.25 }, { 0.1, 0.2, 0.75 }, { 0.8, -0.4, 1.35 }, { 1.4, 0.3, 0.95 } } do
				crystal(cover, at(spot[1], topY - 0.16, spot[2]) * rot(-spot[2] * -0.4, i, -spot[1] * 0.26), 0.34 + i % 2 * 0.1, spot[3], accent:Lerp(shade, 0.5), light)
			end
			for _, s in { -1, 1 } do
				for i = -1, 1 do
					crystal(part, at(s * 2.1, 0.62 + (i + 1) * 0.1, i * 0.72) * rot(0, 0, -s * (1.05 - i * 0.12)), 0.3, 0.75 + i % 2 * 0.25, accent:Lerp(shade, 0.5), light)
				end
			end
		end,
		VaultCrate = function() -- a safe with the gold on top
			for _, s in { -1, 1 } do
				for _, z in { -0.9, 0.9 } do
					for _, y in { 0.62, 1.68 } do
						ball(part, "Rivet", v(s * 2.11, y, z), 0.22, trim, metal)
					end
				end
				local c = side(s, 0.6)
				c.ring(0.72, 0.16, 0.08, 0.18, 12, 0, trim, metal)
				c.disc(0, 0, 0.08, 0.36, 0.14, light, neon)
				for _, y in { 0.6, 1.74 } do
					canvas(part, at(s * 1.05, y, 1.51), 1).disc(0, 0, 0.04, 0.1, 0.1, trim, metal)
				end
			end
			for i, spot in { { -0.62, 0, 0 }, { 0.1, 0, 0.12 }, { 0.82, 0, -0.08 }, { -0.26, 0.31, 0.06 }, { 0.46, 0.31, 0 }, { 0.1, 0.62, 0.04 } } do
				local bar = at(spot[1], topY + 0.17 + spot[2], spot[3])
				cover("Ingot", v(0.62, 0.3, 1.5), bar, trim, metal)
				cover("Ingot top", v(0.44, 0.02, 1.3), bar * at(0, 0.155, 0), rgb(255, 226, 130), if i > 5 then neon else metal)
			end
		end,
		PrismCrate = function() -- one great cut stone
			for q = 0, 3 do
				cover("Prism", v(0.86, 1.35, 0.86), at(0, topY + 0.7, 0) * rot(0, q * PI / 2 + PI / 4, 0) * at(-0.43, 0, 0.43), SPECTRUM[({ 5, 7, 4, 6 })[q + 1]], neon, "CornerWedgePart")
			end
			canvas(cover, at(0, topY + 0.02, 0) * rot(-PI / 2, 0, 0), 1).ring(0.98, 0.14, 0.03, 0.12, 4, 0, trim, metal)
			for i, tint in SPECTRUM do
				for _, s in { -1, 1 } do
					part("Band", v(0.07, 1.22, 0.23), at(s * 2.12, 1.15, (i - 4) * 0.265), tint, neon)
				end
				part("Band", v(0.5, 0.09, 0.06), at((i - 4) * 0.5, 0.33, 1.49), tint, neon)
			end
		end,
		CrownCrate = function()
			crown(0.86)
			studs(part, 0.43, 1.5, 9, trim)
			for _, s in { -1, 1 } do
				local c = side(s, 0.72)
				c.box(0, -0.16, 0.06, 0.62, 0.62, 0.12, PI / 4, light, neon)
				c.disc(-0.22, 0.06, 0.06, 0.31, 0.12, light, neon)
				c.disc(0.22, 0.06, 0.06, 0.31, 0.12, light, neon)
			end
		end,
		ZenithCrate = function()
			wings(white, light, true)
			halo(0.8, 0.5, trim)
			for i = 1, 5 do
				canvas(cover, onLid(0, i + 1), 1).box(0, 0, 0.03, 0.34, 0.34, 0.08, PI / 4, SPECTRUM[i], neon)
			end
		end,
		NitroCan = function()
			bottles(shell, trim)
			local c = top(1)
			c.box(0, 0, 0.06, 2.3, 0.7, 0.14, 0, ink, metal)
			for i = -2, 2 do
				c.box(i * 0.42, 0, 0.15, 0.2, 0.44, 0.06, 0, light:Lerp(accent, math.abs(i) / 2), neon)
			end
		end,
		OverdriveCan = function() -- side pipes and a bonnet scoop
			for _, s in { -1, 1 } do
				for i = -1, 1 do
					local pipe = at(s * 2.34, 1.25, i * 0.62) * rot(0, 0, -s * 0.34)
					local a = part("Pipe", v(1.9, 0.4, 0.4), pipe * rot(0, 0, PI / 2), steel, metal);
					(a :: Part).Shape = Enum.PartType.Cylinder
					local b = part("Pipe lip", v(0.16, 0.48, 0.48), pipe * at(0, 0.93, 0) * rot(0, 0, PI / 2), trim, metal);
					(b :: Part).Shape = Enum.PartType.Cylinder
					local g = part("Pipe glow", v(0.05, 0.36, 0.36), pipe * at(0, 1.03, 0) * rot(0, 0, PI / 2), light, neon);
					(g :: Part).Shape = Enum.PartType.Cylinder
				end
				for i = 0, 2 do
					part("Heat slot", v(0.5, 0.11, 0.05), at(s * 1.56, 0.52 + i * 0.26, 1.47) * rot(0, 0, s * 0.3), light, neon)
				end
			end
			cover("Scoop", v(1.7, 0.42, 1.3), at(0, topY + 0.2, -0.1), shade, metal)
			cover("Scoop mouth", v(1.44, 0.26, 0.05), at(0, topY + 0.2, 0.56), light, neon)
			for i = -1, 1 do
				cover("Scoop bar", v(0.07, 0.3, 0.05), at(i * 0.42, topY + 0.2, 0.6), ink, metal)
			end
		end,
		PulseCan = function() -- a pair of coils and rings of current
			for _, s in { -1, 1 } do
				for i = 0, 5 do
					round(part, "Coil", v(s * 2.5, 0.42 + i * 0.28, 0), 0.15, 0.94 - i * 0.07, if i % 2 == 0 then trim else light, if i % 2 == 0 then metal else neon)
				end
				round(part, "Coil core", v(s * 2.5, 1.05, 0), 1.66, 0.36, ink, metal)
				ball(part, "Coil ball", v(s * 2.5, 2.18, 0), 0.62, accent, neon)
			end
			local c = top(1)
			for i = 1, 3 do
				c.ring(i * 0.36, 0.1, 0.05, 0.08, 14, 0, if i == 2 then accent else light, neon)
			end
			ball(cover, "Node", v(0, topY + 0.12, 0), 0.34, light, neon)
		end,
		CrownCan = function()
			crown(0.86)
			bottles(rgb(110, 48, 206), trim)
		end,
		ZenithCan = function() -- a jet engine lying on its lid
			wings(trim, light)
			round(cover, "Intake", v(0, topY + 0.16, 0), 0.34, 2.2, shade, metal)
			local c = canvas(cover, at(0, topY + 0.36, 0) * rot(-PI / 2, 0, 0), 1)
			c.ring(1.06, 0.16, 0, 0.3, 14, 0, trim, metal)
			for i = 1, 9 do
				local a = i / 9 * TAU
				c.box(math.cos(a) * 0.6, math.sin(a) * 0.6, 0.02, 0.76, 0.24, 0.07, a + 0.35, if i % 3 == 0 then light else rgb(180, 210, 200), if i % 3 == 0 then neon else metal)
			end
			ball(cover, "Hub", v(0, topY + 0.4, 0), 0.52, trim, metal)
		end,
		NitroTier1 = function() -- frozen shut
			for i = 1, 9 do
				local c = canvas(cover, at((i - 5) * 0.42, 2.22, 1.6), 1)
				c.spike(0, 0, 0, 0.3, 0.22 + (i * 0.618 % 1) * 0.42, 0.12, PI, rgb(206, 238, 255), ice)
			end
			for i, spot in { { -1.45, 0.5, 0.75 }, { -1.05, -0.5, 1.15 }, { 1.05, -0.45, 1.25 }, { 1.5, 0.45, 0.8 } } do
				crystal(cover, at(spot[1], topY - 0.1, spot[2]) * rot(0, i, -spot[1] * 0.2), 0.36, spot[3], rgb(84, 170, 240), white)
			end
			emblems.NitroTier1(top(0.62), t)
			for _, s in { -1, 1 } do
				emblems.NitroTier1(side(s, 0.62), t)
			end
		end,
		NitroTier2 = function() -- plasma in a claw
			ball(cover, "Orb", v(0, topY + 0.62, 0), 1.0, light, neon)
			for q = 0, 3 do
				local c = canvas(cover, at(0, topY, 0) * rot(0, q * PI / 2 + PI / 4, 0) * at(0, 0, 0.62), 1)
				c.spike(0, -0.02, 0, 0.3, 0.86, 0.12, 0, trim, metal)
			end
			round(cover, "Seat", v(0, topY + 0.05, 0), 0.16, 1.5, trim, metal)
			bottles(rgb(120, 56, 214), trim)
		end,
		NitroTier3 = function() -- horns, spines and lava
			for _, s in { -1, 1 } do
				local pose = at(s * 1.86, topY - 0.02, 0.35) * rot(-0.2, 0, -s * 0.75)
				for i = 1, 5 do
					local w = 0.52 - i * 0.075
					cover("Horn", v(w, 0.42, w), pose * at(0, 0.18, 0), shade:Lerp(rgb(226, 206, 180), i / 7), metal)
					pose *= at(0, 0.34, 0) * rot(-0.06, 0, s * 0.3)
				end
				canvas(cover, pose * at(0, -0.02, 0), 1).spike(0, 0, 0, 0.17, 0.36, 0.13, 0, rgb(236, 220, 196), metal)
				side(s, 1).line({ { -0.9, 0.4 }, { -0.5, 0.05 }, { -0.12, 0.3 }, { 0.25, -0.2 }, { 0.6, 0.02 }, { 0.92, -0.42 } }, 0.09, 0.02, 0.05, light, neon)
				side(s, 1).line({ { -0.5, 0.05 }, { -0.62, -0.42 } }, 0.07, 0.02, 0.05, accent, neon)
				canvas(part, at(s * 1.6, 0.9, 1.45), 1).line({ { 0.16, 0.36 }, { -0.1, 0.1 }, { 0.12, -0.16 }, { -0.06, -0.46 } }, 0.08, 0.02, 0.05, light, neon)
				for _, z in { -1.33, 1.33 } do
					canvas(part, at(s * 1.96, 0.14, z + 0.3), 1).spike(0, -0.12, 0.06, 0.4, 0.42, 0.12, 0, rgb(226, 206, 180), metal)
				end
			end
			for i = -2, 2 do
				canvas(cover, at(0, topY - 0.02, i * 0.32) * rot(0, PI / 2, 0), 1).spike(0, 0, 0, 0.34, 0.74 - math.abs(i) * 0.13, 0.16, 0, trim, metal)
			end
		end,
	}
	dress[id]()
	emblems[id](front, t)
	front.disc(0, 0, 0.36, 0.2, 0.1, trim, metal)
	front.disc(0, 0.04, 0.42, 0.09, 0.04, ink, plastic)
	front.box(0, -0.06, 0.42, 0.07, 0.17, 0.04, 0, ink, plastic)
	local tier = tonumber(string.match(id, "^NitroTier(%d)$") or "")
	if tier then
		chevrons(tier)
	end
	if thumbnail then
		return model, function(_amount: number) end
	end

	-- The core opens with the latches. All transforms are absolute, so even a skipped or restarted
	-- tween puts the lid and every attached piece in sync.
	cover("Lining", v(3.74, 0.05, 2.51), at(0, 2.15, 0), ink)
	cover("LidLight", v(2.96, 0.03, 0.13), at(0, 2.115, 0.85), within, neon)
	local cradle = part("Well", v(3.95, 0.05, 2.72), at(0, 2.17, 0), ink)
	local core = part("Core", v(3.65, 0.05, 2.49), at(0, 2.195, 0), within, neon)
	-- The light rays above the open box are ChestFlow's.
	local glow = part("Radiance", v(3.92, 0.05, 2.69), at(0, 2.2, 0), inside or accent, neon)

	local function setOpen(amount: number)
		local a = math.clamp(amount, 0, 1)
		local release = math.clamp(a / 0.22, 0, 1)
		local open = math.clamp((a - 0.16) / 0.84, 0, 1)
		local pulse = math.sin(PI * open)
		local turn = at(hinge) * rot(math.rad(-104) * open, 0, 0) * at(-hinge)
		for piece, rest in lid do
			piece.CFrame = turn * rest
		end
		for piece, rest in locks do
			piece.CFrame = rest * at(0, -0.42 * release, 0.05 * release)
		end
		cradle.Transparency = if open > 0 then 0 else 1
		core.Transparency = 1 - math.min(1, open * 4)
		core.Color = within:Lerp(white, open * 0.15)
		local height = 0.05 + 0.66 * open + 0.6 * pulse
		glow.Size = v(3.65, height, 2.49)
		glow.CFrame = at(0, 2.21 + height / 2, 0)
		glow.Transparency = 1 - 0.14 * open - 0.16 * pulse

	end
	setOpen(0)
	return model, setOpen
end

-- The key to a box: its emblem as the bow, on both faces, and teeth cut its own way.
function CrateModel.BuildKey(boxId: string): Model
	local id = if themes[boxId] then boxId else "Standard"
	local t = themes[id]
	local model = Instance.new("Model")
	model.Name = "Key"
	local function part(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?, class: string?): BasePart
		local p = Instance.new((class or "Part") :: any) :: BasePart
		p.Name = name
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = material or plastic
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = model
		return p
	end
	local BOW = 2.95 -- height of the bow's middle above the tip
	local body = if t.trim.R + t.trim.G + t.trim.B < 1.1 then steel else t.trim
	local function round(y: number, high: number, across: number, color: Color3, material: Enum.Material?)
		local p = part("Shaft", v(high, across, across), at(0, y, 0) * rot(0, 0, PI / 2), color, material);
		(p :: Part).Shape = Enum.PartType.Cylinder
	end
	model.PrimaryPart = part("Tip", v(0.16, 0.12, 0.16), at(0, 0.06, 0), body, metal)
	round(1.12, 2.0, 0.27, body, metal)
	for i, y in { 1.78, 1.98, 2.1 } do
		round(y, if i == 2 then 0.1 else 0.13, 0.56 - i % 2 * 0.1, if i == 2 then t.light else body, if i == 2 then neon else metal)
	end
	round(1.4, 0.1, 0.36, t.accent, neon)
	local seed = 0
	for i = 1, #id do
		seed = (seed * 31 + string.byte(id, i)) % 9973
	end
	for i = 0, 3 do
		local long = 0.24 + (math.floor(seed / 3 ^ i) % 3) * 0.13
		part("Tooth", v(long, 0.17, 0.15), at(0.1 + long / 2, 0.2 + i * 0.25, 0), if i == 2 then t.accent else body, if i == 2 then neon else metal)
	end
	local plain = canvas(part, at(0, BOW, 0), 0.86)
	if t.key >= 8 then
		plain.disc(0, 0, 0, 0.98, 0.1, t.shade, metal)
	end
	if t.key > 0 then
		local r = if t.key == 3 then 0.72 elseif t.key == 4 then 0.86 else 1.04
		plain.ring(r, 0.17, 0, 0.3, t.key, if t.key == 3 then PI / 6 else 0, body, metal)
	else
		plain.box(0, -0.62, 0, 0.3, 0.8, 0.14, 0, body, metal)
	end
	for _, turn in { 0, PI } do
		emblems[id](canvas(part, at(0, BOW, 0) * rot(0, turn, 0) * at(0, 0, 0.04), if t.key == 3 then 0.72 elseif t.key == 4 then 0.66 else 0.8), t)
	end
	return model
end

return CrateModel
