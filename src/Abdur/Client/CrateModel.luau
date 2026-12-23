--!strict
-- The shop and the opening animation use the same cases. Thumbnails omit
-- interior pieces and fasteners that would be smaller than a pixel.
local CrateModel = {}
local rgb = Color3.fromRGB
local v = Vector3.new
local at = CFrame.new
local rot = CFrame.Angles
local ink = rgb(14, 17, 29)
local rail = rgb(42, 49, 70)
local steel = rgb(151, 167, 195)
local white = rgb(246, 252, 255)
local neon = Enum.Material.Neon
local metal = Enum.Material.Metal

type Style = {
	shell: Color3,
	accent: Color3,
	light: Color3,
	marks: number,
	family: string?,
	tier: number?,
	trim: Color3?,
}
local styles: { [string]: Style } = {
	Standard = { shell = rgb(88, 107, 133), accent = rgb(215, 229, 248), light = rgb(73, 221, 255), marks = 2 },
	Premium = { shell = rgb(43, 45, 106), accent = rgb(255, 184, 40), light = rgb(255, 235, 121), marks = 3 },
	SprayCrate = { shell = rgb(190, 33, 57), accent = rgb(255, 232, 212), light = rgb(255, 156, 69), marks = 1 },
	NeonCrate = { shell = rgb(205, 27, 119), accent = rgb(54, 243, 220), light = rgb(161, 255, 252), marks = 2 },
	VoidCrate = { shell = rgb(57, 22, 94), accent = rgb(178, 93, 255), light = rgb(237, 169, 255), marks = 3 },
	VaultCrate = { shell = rgb(7, 119, 119), accent = rgb(255, 184, 54), light = rgb(141, 255, 224), marks = 4 },
	NitroCan = { shell = rgb(24, 91, 230), accent = rgb(77, 193, 255), light = rgb(155, 251, 255), marks = 2 },
	OverdriveCan = { shell = rgb(54, 47, 61), accent = rgb(255, 114, 24), light = rgb(255, 215, 84), marks = 3 },
	-- Family chooses the profile. Tier adds the crown collars or the split Zenith shell.
	ApexBox = {
		family = "car",
		tier = 1,
		shell = rgb(147, 22, 42),
		accent = rgb(255, 72, 47),
		light = rgb(255, 216, 125),
		marks = 0,
	},
	CrownBox = {
		family = "car",
		tier = 2,
		shell = rgb(26, 42, 111),
		accent = rgb(255, 190, 54),
		light = rgb(255, 240, 142),
		trim = rgb(246, 171, 59),
		marks = 0,
	},
	ZenithBox = {
		family = "car",
		tier = 3,
		shell = rgb(213, 227, 242),
		accent = rgb(53, 191, 255),
		light = rgb(185, 248, 255),
		trim = rgb(250, 188, 78),
		marks = 0,
	},
	PrismCrate = {
		family = "paint",
		tier = 1,
		shell = rgb(38, 34, 104),
		accent = rgb(68, 241, 216),
		light = rgb(255, 104, 220),
		marks = 0,
	},
	CrownCrate = {
		family = "paint",
		tier = 2,
		shell = rgb(130, 18, 83),
		accent = rgb(255, 123, 175),
		light = rgb(255, 219, 106),
		trim = rgb(255, 193, 75),
		marks = 0,
	},
	ZenithCrate = {
		family = "paint",
		tier = 3,
		shell = rgb(214, 175, 249),
		accent = rgb(198, 94, 255),
		light = rgb(112, 245, 255),
		trim = rgb(255, 221, 139),
		marks = 0,
	},
	PulseCan = {
		family = "nitro",
		tier = 1,
		shell = rgb(23, 44, 93),
		accent = rgb(21, 213, 255),
		light = rgb(178, 247, 255),
		marks = 0,
	},
	CrownCan = {
		family = "nitro",
		tier = 2,
		shell = rgb(61, 31, 125),
		accent = rgb(196, 82, 255),
		light = rgb(255, 161, 239),
		trim = rgb(252, 172, 51),
		marks = 0,
	},
	NitroTier1 = {
		family = "nitro",
		tier = 1,
		shell = rgb(20, 62, 120),
		accent = rgb(64, 156, 255),
		light = rgb(168, 224, 255),
		marks = 0,
	},
	NitroTier2 = {
		family = "nitro",
		tier = 2,
		shell = rgb(70, 32, 128),
		accent = rgb(255, 190, 54),
		light = rgb(214, 150, 255),
		trim = rgb(255, 178, 48),
		marks = 0,
	},
	NitroTier3 = {
		family = "nitro",
		tier = 3,
		shell = rgb(58, 8, 22),
		accent = rgb(255, 58, 96),
		light = rgb(255, 170, 190),
		trim = rgb(255, 207, 82),
		marks = 0,
	},
	ZenithCan = {
		family = "nitro",
		tier = 3,
		shell = rgb(11, 84, 70),
		accent = rgb(22, 250, 162),
		light = rgb(194, 255, 222),
		trim = rgb(255, 207, 82),
		marks = 0,
	},
}

local spectrum = {
	rgb(247, 65, 100),
	rgb(255, 154, 50),
	rgb(250, 221, 62),
	rgb(51, 228, 157),
	rgb(48, 185, 255),
	rgb(153, 82, 255),
	rgb(255, 85, 228),
}

local function styleFor(boxId: string): Style
	return styles[boxId] or styles.Standard
end

function CrateModel.Accent(boxId: string): Color3
	return styleFor(boxId).accent
end

-- `inside` colours the light in the chest (the won rarity) instead of the box's own light.
function CrateModel.Build(boxId: string, thumbnail: boolean?, inside: Color3?): (Model, (number) -> ())
	local style = styleFor(boxId)
	local accent, shell, light = style.accent, style.shell, style.light
	local within = inside or light
	local family = style.family
	local tier = style.tier or 0
	local trim = style.trim or accent
	local can = boxId == "NitroCan" or boxId == "OverdriveCan" or family == "nitro"
	local latchColor = if tier >= 2 then trim else steel
	local charge: { Part } = {}
	local model = Instance.new("Model")
	model.Name = boxId
	local lid: { [Part]: CFrame } = {}
	local locks: { [Part]: CFrame } = {}
	local hinge = v(0, 2.17, -1.46)

	local function part(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = material or Enum.Material.SmoothPlastic
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Parent = model
		return p
	end

	local function disc(
		name: string,
		position: Vector3,
		axis: CFrame,
		depth: number,
		diameter: number,
		color: Color3,
		finish: Enum.Material?
	): Part
		local p = part(name, v(depth, diameter, diameter), at(position) * axis, color, finish)
		p.Shape = Enum.PartType.Cylinder
		return p
	end

	local function cover(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?)
		lid[part(name, size, cf, color, material)] = cf
	end

	model.PrimaryPart = part("Chassis", v(4.28, 0.3, 3.04), at(0, 0.19, 0), ink, metal)
	part("Case", v(4.12, 1.8, 2.9), at(0, 1.21, 0), shell, metal)
	part("Gasket", v(4.31, 0.2, 3.06), at(0, 2.05, 0), ink)
	part("Seam", v(4.33, 0.07, 3.08), at(0, 2.135, 0), light, neon)
	cover("Lid", v(4.34, 0.46, 3.1), at(0, 2.4, 0), shell, metal)
	cover("Cap", v(3.8, 0.11, 2.96), at(0, 2.67, 0), rail, metal)
	cover("Inset", v(2.23, 0.09, 2.4), at(0, 2.76, 0), ink)
	cover("Grip", v(1.48, 0.15, 0.33), at(0, 2.98, 0), steel, metal)
	part("Grille", v(2.29, 1.23, 0.1), at(0, 1.16, 1.49), ink)
	part("Badge", v(2.06, 0.99, 0.1), at(0, 1.16, 1.59), rail)
	-- Front symbols read at thumbnail size, without decal or texture assets.
	if family == "car" then
		local front = rot(0, math.pi / 2, 0)
		disc("Hub bezel", v(0, 1.16, 1.67), front, 0.12, 1.08, trim, metal)
		disc("Hub", v(0, 1.16, 1.76), front, 0.09, 0.80, ink)
		disc("Axle cap", v(0, 1.16, 1.83), front, 0.10, 0.36, light, neon)
		for _, s in { -1, 1 } do
			for k = 0, 1 do
				part(
					"Wing",
					v(0.66 - k * 0.1, 0.135, 0.11),
					at(s * 0.749, 1.34 - k * 0.235, 1.703) * rot(0, 0, s * 0.23),
					if k == 0 then light else accent,
					neon
				)
			end
		end
		if not thumbnail then
			for j = 1, 6 do
				part(
					"Spoke",
					v(0.22, 0.079, 0.06),
					at(0, 1.16, 1.83) * rot(0, 0, j * math.pi / 3) * at(0.268, 0, 0) * rot(0, 0, 0.32),
					steel,
					metal
				)
			end
		end
	elseif family == "paint" then
		-- An enamel prism over a band of swatches.
		for i, tint in spectrum do
			part("Swatch", v(0.25, 0.71, 0.1), at((i - 4) * 0.275, 1.16, 1.68) * rot(0, 0, -0.22), tint, neon)
		end
		for i, color in { ink, trim, light } do
			local r = ({ 0.81, 0.63, 0.43 })[i]
			part(
				"Prism",
				v(r, r, 0.069),
				at(0, 1.16, 1.72 + 0.061 * i) * rot(0, 0, math.pi * 0.25),
				color,
				if i == 3 then neon else metal
			)
		end
	elseif family == "nitro" then
		for i = -1, 1 do
			for _, s in { -1, 1 } do
				part(
					"Boost chevron",
					v(0.19, 0.584, 0.12),
					at(0.616 * i + 0.036, 1.16 + 0.193 * s, 1.69) * rot(0, 0, 0.617 * s),
					if i == 0 then light else accent,
					neon
				)
			end
		end
	end
	for i = 1, style.marks do
		local x = (i - (style.marks + 1) * 0.5) * 0.38
		local slant = if boxId == "VoidCrate" then math.rad(45) else math.rad(-25)
		part(
			"Slash",
			v(0.24, 0.77, 0.09),
			at(x, 1.16, 1.68) * rot(0, 0, slant),
			if i == style.marks then light else accent,
			neon
		)
	end
	for _, s in { -1, 1 } do
		local x = s * 1.49
		cover("Skid", v(0.35, 0.25, 3.14), at(x, 2.755, 0), trim, metal)
		cover("Bracket", v(0.19, 0.33, 0.39), at(s * 0.71, 2.94, 0), ink, metal)
		cover("Hasp", v(0.48, 0.42, 0.13), at(x, 2.42, 1.6), ink)
		part("Foot", v(0.52, 0.3, 3.14), at(x, 0.15, 0), trim, metal)
		part("Rail", v(0.49, 1.72, 0.12), at(x, 1.14, 1.49), ink)
		local base = at(x, 1.73, 1.65)
		locks[part("Latch", v(0.39, 0.95, 0.16), base, latchColor, metal)] = base
		local indicator = at(x, 1.56, 1.755)
		locks[part("Indicator", v(0.29, 0.13, 0.06), indicator, light, neon)] = indicator
		for _, z in { -1.33, 1.33 } do
			part("Guard", v(0.34, 1.82, 0.39), at(s * 1.99, 1.14, z), rail, metal)
			if not thumbnail then
				part("Bolt", v(0.09, 0.12, 0.12), at(s * 2.175, 1.65, z), steel, metal).Shape = Enum.PartType.Cylinder
			end
		end
		if tier > 0 then
			cover("Brow", v(1.12, 0.11, 0.07), at(s * 0.604, 2.375, 1.585), accent, neon)
			part("Strip", v(1.96, 0.11, 0.08), at(s * 1.055, 0.356, 1.494), accent, neon)
			if tier > 1 then
				cover("Collar", v(0.48, 0.22, 3.19), at(s * 1.965, 2.562, 0), trim, metal)
				for _, z in { -1.34, 1.34 } do
					part("Heel", v(0.422, 0.437, 0.462), at(s * 1.991, 0.368, z), trim, metal)
				end
			end
			if tier == 3 then
				-- Flared fins and inset strips give Zenith a wider silhouette.
				cover("Blade", v(0.315, 0.62, 2.48), at(s * 2.01, 2.699, 0.098) * rot(0, 0, -0.47 * s), ink, metal)
				cover(
					"Blade edge",
					v(0.341, 0.101, 2.51),
					at(s * 2.149, 2.967, 0.098) * rot(0, 0, -0.47 * s),
					light,
					neon
				)
				cover(
					"Blade tip",
					v(0.315, 0.34, 0.76),
					at(s * 2.18, 3.025, -0.876) * rot(-0.37, 0, -0.47 * s),
					trim,
					metal
				)
			end
			if not thumbnail then
				cover("Scuff plate", v(0.204, 0.06, 1.51), at(x, 2.899, 0.003), ink, metal)
				for j = -1, 1 do
					cover("Index", v(0.18, 0.052, 0.09), at(x, 2.942, j * 0.183), light, neon)
				end
				part("Lock seat", v(0.324, 0.332, 0.14), at(x, 0.785, 1.57), rail, metal)
			end
		end
		if family == "nitro" then
			-- Viewports do not render particles. Broad, translucent spill and two
			-- offset streaks make the stored energy visible even on a static card.
			local up = rot(0, 0, math.pi / 2)
			local bleed = part("Pressure bleed", v(0.50, 1.42, 1.91), at(s * 2.355, 1.264, 0), accent, neon)
			bleed.Transparency = 0.77
			table.insert(charge, bleed)
			for _, z in { -0.476, 0.476 } do
				local neck = s * 2.168
				disc("Cell", v(neck, 1.16, z), up, 1.35, 0.752, accent, neon)
				disc("Coupler", v(neck, 1.767, z), up, 0.205, 0.786, trim, metal)
				disc("Collar", v(neck, 0.541, z), up, 0.205, 0.786, ink, metal)
				disc("Cathode", v(neck, 1.152, z), up, 0.17, 0.794, light, neon)
				if not thumbnail then
					disc("Regulator", v(neck, 1.93, z), up, 0.16, 0.367, steel, metal)
					disc("Terminal", v(neck, 0.408, z), up, 0.104, 0.565, trim, metal)
				end
			end
			for j = 0, 1 do
				local h = 1.01 - 0.414 * j
				local wick = part(
					"Spill",
					v(0.138, h, 0.11),
					at(s * (2.202 + j * 0.176), 2.005 - h * 0.50, 1.47 - j * 0.35) * rot(-0.132, 0, s * 0.16),
					if j == 0 then light else accent,
					neon
				)
				wick.Transparency = 0.16
				table.insert(charge, wick)
			end
			if not thumbnail then
				-- A trail of small bright drops breaks away from the bottom of the seam.
				for j = 1, 3 do
					local drop = part(
						"Condensate",
						v(0.109, 0.183, 0.109),
						at(s * (2.331 + j * 0.075), 0.98 - j * 0.195, 1.586 - j * 0.081),
						if j == 2 then light else accent,
						neon
					)
					drop.Shape = Enum.PartType.Ball
					table.insert(charge, drop)
				end
			end
		elseif can then
			-- Pressure bottles in side cages differentiate the two nitro cases.
			for _, z in { -0.49, 0.49 } do
				local function bottle(h: number, diameter: number, y: number, c: Color3)
					local pose = at(s * 2.1, y, z) * rot(0, 0, math.pi / 2)
					part("Bottle", v(h, diameter, diameter), pose, c, metal).Shape = Enum.PartType.Cylinder
				end
				bottle(1.31, 0.75, 1.08, accent)
				bottle(0.26, 0.42, 1.78, steel)
				bottle(0.35, 0.79, 1.06, ink)
			end
		else
			part("Vent", v(0.11, 1.16, 1.96), at(s * 2.08, 1.14, 0), ink)
			if family == "paint" then
				for i, tint in spectrum do
					local h = 0.64 + 0.32 * math.sin(i * 1.04) ^ 2
					part("Pigment", v(0.084, h, 0.194), at(s * 2.16, 1.6 - 0.5 * h, (i - 4) * 0.258), tint, neon)
				end
			else
				for i = -1, 1 do
					local c = if i == 1 then accent elseif tier > 0 and i == 0 then light else rail
					part(
						"Louvre",
						v(0.11, 0.16, 1.54),
						at(s * 2.17, 1.14 + i * 0.31, 0),
						c,
						if tier > 0 and i == 0 then neon else metal
					)
				end
			end
		end
	end
	if tier >= 2 then
		-- A raised three-point crest on the forward edge of the lid.
		for i = -1, 1 do
			cover(
				"Crest",
				v(0.22, if i == 0 then 0.453 else 0.318, 0.092),
				at(i * 0.312, 2.556, 1.668) * rot(0, 0, -i * 0.41),
				if i == 0 then light else trim,
				if i == 0 then neon else metal
			)
		end
	end
	if thumbnail then
		return model, function(_amount: number) end
	end

	-- The core opens with the latches. All transforms are absolute, so even a
	-- skipped or restarted tween puts the lid and every attached piece in sync.
	cover("Lining", v(3.74, 0.07, 2.51), at(0, 2.143, 0), ink)
	cover("LidLight", v(2.96, 0.065, 0.13), at(0, 2.095, 0.85), within, neon)
	local cradle = part("Well", v(3.95, 0.05, 2.72), at(0, 2.17, 0), ink)
	local core = part("Core", v(3.65, 0.05, 2.49), at(0, 2.195, 0), within, neon)
	local glow = part("Radiance", v(3.92, 0.05, 2.69), at(0, 2.2, 0), inside or accent, neon)
	-- Release rays stay in the model. The same normalized lift as the lid
	-- controls every part, so rewinding or skipping never leaves loose VFX.
	local rays: { Part } = {}
	local motes: { Part } = {}
	local nRays = if tier == 0 then 0 elseif family == "paint" then 7 else 4 + tier * 2
	for i = 1, nRays do
		local color = if family == "paint" then spectrum[i] elseif i % 2 == 0 then light else accent
		local beam = part("Light fan", v(0.16, 1, 0.15), at(0, 2.31, 0), color, neon)
		beam.Transparency = 1
		rays[i] = beam
		local gem = part("Ember", v(0.127, 0.127, 0.127), at(0, 2.32, 0), color, neon)
		gem.Transparency = 1
		motes[i] = gem
	end
	local function spill(open: number, pulse: number)
		local energy = math.min(1, open * 3)
		for _, p in charge do
			if p.Name == "Pressure bleed" then
				p.Transparency = 0.77 - 0.21 * pulse
			else
				p.Transparency = 0.16 - 0.15 * pulse
				p.Color = accent:Lerp(light, 0.38 + 0.62 * pulse)
			end
		end
		for i, beam in rays do
			local u = 2 * (i - 1) / (nRays - 1) - 1
			local rise = (0.96 + 0.25 * tier) * (1.07 + 0.21 * math.sin(i * 3.66) - 0.23 * math.abs(u))
			local len = 0.08 + energy * rise * (0.82 + 0.54 * pulse)
			local pose = at(1.464 * u, 2.215, if i % 2 == 0 then 0.62 else -0.25) * rot(
				0.08 * math.sin(i * 3),
				0,
				-0.61 * u
			)
			local broad = if family == "nitro" then 0.272 else 0.162
			beam.Size = v(broad, len, broad * 0.77)
			beam.CFrame = pose * at(0, len * 0.5, 0)
			beam.Transparency = 1 - energy * (0.375 + 0.28 * pulse)
			local gem = motes[i]
			gem.CFrame = pose
				* at(0, len + 0.143 + 0.18 * math.sin(i * 1.63 + open * 5) ^ 2, 0)
				* rot(0.61 * open, open * 4, 0.81)
			gem.Transparency = 1 - energy * 0.92
		end
	end
	local function setOpen(amount: number)
		local t = math.clamp(amount, 0, 1)
		local release = math.clamp(t / 0.22, 0, 1)
		local open = math.clamp((t - 0.16) / 0.84, 0, 1)
		local pulse = math.sin(math.pi * open)
		local turn = at(hinge) * rot(math.rad(-104) * open, 0, 0) * at(-hinge)
		for piece, rest in lid do
			piece.CFrame = turn * rest
		end
		for piece, rest in locks do
			piece.CFrame = rest * at(0, -0.51 * release, 0.085 * release)
		end
		cradle.Transparency = if open > 0 then 0 else 1
		core.Transparency = 1 - math.min(1, open * 4)
		core.Color = within:Lerp(white, open * 0.6)
		local height = 0.05 + 0.66 * open + 0.6 * pulse
		glow.Size = v(3.65, height, 2.49)
		glow.CFrame = at(0, 2.21 + height / 2, 0)
		glow.Transparency = 1 - 0.22 * open - 0.3 * pulse
		if tier > 0 then
			spill(open, pulse)
		end
	end
	setOpen(0)
	return model, setOpen
end

return CrateModel
