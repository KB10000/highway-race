--!strict
-- What pours out of each box. One recipe per box: several kinds of particle, light ribbons, and
-- solid little things of its own (coins, stars, hearts, snowflakes...) that circle the shut chest
-- and are thrown out when it opens.
--   ChestFlow.World(hub, home, id, low) -> flow   on the opening stage (Client/BoxStage)
--   ChestFlow.Menu(view, camera, id, few) -> flow  over a chest in a ViewportFrame, which draws no
--                                                  particles: pictures placed by the same numbers
-- Only textures that ship with Roblox.
local CrateModel = require(script.Parent.CrateModel)
local Quality = require(game:GetService("ReplicatedStorage"):WaitForChild("Abdur").Quality)
local ChestFlow = {}
local rgb = Color3.fromRGB
local v = Vector3.new
local at = CFrame.new
local rot = CFrame.Angles
local PI = math.pi
local TAU = PI * 2
local neon = Enum.Material.Neon
local metal = Enum.Material.Metal
local plastic = Enum.Material.SmoothPlastic
local PATH = "rbxasset://textures/particles/"
local SOFT = PATH .. "explosion01_implosion_main.dds"
local GLINT = PATH .. "sparkles_main.dds"
local SMOKE = PATH .. "smoke_main.dds"
local FIRE = PATH .. "fire_main.dds"
local RING = PATH .. "explosion01_shockwave_main.dds"
local WHITE = rgb(255, 255, 255)
local GOLD = rgb(255, 178, 40)
local RAINBOW = {
	rgb(255, 60, 96),
	rgb(255, 146, 40),
	rgb(250, 216, 50),
	rgb(46, 226, 140),
	rgb(44, 176, 255),
	rgb(140, 80, 255),
	rgb(255, 80, 220),
}

type Kind = {
	picture: string,
	size: { number }, -- born, grown, gone
	see: number, -- transparency at its clearest
	life: { number },
	speed: { number },
	spread: number,
	pull: number, -- up or down
	drag: number,
	spin: number,
	glow: number,
	bright: number,
	rate: number,
	squash: number?, -- lies along its flight, this much longer than wide
	flat: boolean?, -- lies level, like a hoop
	rim: boolean?, -- comes over the edges of the box, not out of the middle
}
local KINDS: { [string]: Kind } = {
	mist = { picture = SMOKE, size = { 0.9, 2.6, 3.6 }, see = 0.6, life = { 1, 1.9 }, speed = { 3, 6.4 }, spread = 14, pull = -3.4, drag = 1.6, spin = 50, glow = 0.22, bright = 1, rate = 30, rim = true },
	smoke = { picture = SMOKE, size = { 1, 2.8, 4.6 }, see = 0.5, life = { 1, 1.8 }, speed = { 5, 10 }, spread = 20, pull = 1, drag = 1.2, spin = 70, glow = 0.05, bright = 1, rate = 22 },
	fire = { picture = FIRE, size = { 1.7, 1.5, 0.2 }, see = 0.15, life = { 0.4, 0.85 }, speed = { 7, 13 }, spread = 16, pull = 4, drag = 0.4, spin = 90, glow = 0.6, bright = 1.3, rate = 50 },
	ember = { picture = SOFT, size = { 0.26, 0.2, 0 }, see = 0, life = { 1, 2.2 }, speed = { 6, 15 }, spread = 38, pull = 1.5, drag = 1.6, spin = 0, glow = 0.8, bright = 1.8, rate = 60 },
	spark = { picture = SOFT, size = { 0.3, 0.22, 0.04 }, see = 0, life = { 0.5, 1.1 }, speed = { 14, 26 }, spread = 42, pull = -30, drag = 0.4, spin = 0, glow = 0.8, bright = 1.8, rate = 60, squash = -2.2 },
	star = { picture = GLINT, size = { 0.1, 0.72, 0 }, see = 0, life = { 0.9, 2 }, speed = { 5, 13 }, spread = 32, pull = -4, drag = 0.7, spin = 170, glow = 0.55, bright = 1.2, rate = 34 },
	snow = { picture = GLINT, size = { 0.1, 0.44, 0.1 }, see = 0.1, life = { 1.6, 3 }, speed = { 5, 10 }, spread = 60, pull = -5, drag = 1.7, spin = 90, glow = 0.55, bright = 1.2, rate = 44 },
	rod = { picture = SOFT, size = { 0.3, 0.62, 0.1 }, see = 0.35, life = { 0.45, 0.95 }, speed = { 16, 28 }, spread = 13, pull = 0, drag = 0.2, spin = 0, glow = 0.55, bright = 1.1, rate = 26, squash = -3 },
	ring = { picture = RING, size = { 1.4, 5.2, 8.5 }, see = 0.2, life = { 0.8, 1.1 }, speed = { 6, 8 }, spread = 0, pull = 0, drag = 0, spin = 0, glow = 0.7, bright = 1.3, rate = 5, flat = true },
	bubble = { picture = SOFT, size = { 0.3, 1, 0.1 }, see = 0.3, life = { 0.9, 1.8 }, speed = { 5, 11 }, spread = 34, pull = 2, drag = 1, spin = 0, glow = 0.5, bright = 1.1, rate = 26 },
}

-- Small solid things. `make` gives { size, offset, colour, material, shape? }.
type Bit = { size: Vector3, pose: CFrame, tint: Color3, material: Enum.Material, shape: string? }
local ID = CFrame.identity
local function bit(size: Vector3, pose: CFrame, tint: Color3, material: Enum.Material, shape: string?): Bit
	return { size = size, pose = pose, tint = tint, material = material, shape = shape }
end
local SHAPES: { [string]: (Color3, Color3) -> { Bit } } = {
	coin = function(a, b)
		return { bit(v(0.09, 0.56, 0.56), ID, a, metal, "Cylinder"), bit(v(0.11, 0.34, 0.34), ID, b, neon, "Cylinder") }
	end,
	bar = function(a, b)
		return { bit(v(0.7, 0.2, 0.32), ID, a, metal), bit(v(0.54, 0.03, 0.2), at(0, 0.105, 0), b, neon) }
	end,
	star = function(a) -- a cut stone with two long rays
		return {
			bit(v(0.3, 0.3, 0.14), rot(0, 0, PI / 4), a, neon),
			bit(v(0.1, 0.8, 0.1), ID, a, neon),
			bit(v(0.8, 0.1, 0.1), ID, a, neon),
		}
	end,
	petal = function(a, b)
		return { bit(v(0.3, 0.06, 0.56), rot(0.25, 0, 0), a, plastic, "Ball"), bit(v(0.06, 0.08, 0.36), rot(0.25, 0, 0), b, neon) }
	end,
	heart = function(a)
		return {
			bit(v(0.36, 0.36, 0.13), rot(0, 0, PI / 4), a, neon),
			bit(v(0.13, 0.36, 0.36), at(-0.127, 0.127, 0) * rot(0, PI / 2, 0), a, neon, "Cylinder"),
			bit(v(0.13, 0.36, 0.36), at(0.127, 0.127, 0) * rot(0, PI / 2, 0), a, neon, "Cylinder"),
		}
	end,
	flake = function(a)
		local bits = {}
		for i = 1, 3 do
			bits[i] = bit(v(0.08, 0.66, 0.07), rot(0, 0, i * PI / 3), a, neon)
		end
		return bits
	end,
	bolt = function(a)
		return {
			bit(v(0.12, 0.46, 0.1), at(0.09, 0.18, 0) * rot(0, 0, -0.42), a, neon),
			bit(v(0.12, 0.46, 0.1), at(-0.09, -0.18, 0) * rot(0, 0, -0.42), a, neon),
			bit(v(0.34, 0.1, 0.1), rot(0, 0, 0.2), a, neon),
		}
	end,
	shard = function(a, b)
		return { bit(v(0.2, 0.62, 0.24), ID, a, neon, "Wedge"), bit(v(0.2, 0.3, 0.24), at(0, -0.46, 0) * rot(PI, 0, 0), b, neon, "Wedge") }
	end,
	rock = function(a, b)
		return { bit(v(0.4, 0.34, 0.36), rot(0.4, 0.3, 0), a, Enum.Material.Slate), bit(v(0.45, 0.1, 0.38), rot(0.4, 0.3, 0), b, neon) }
	end,
	drop = function(a)
		return { bit(v(0.36, 0.36, 0.36), ID, a, plastic, "Ball"), bit(v(0.17, 0.42, 0.17), at(0, 0.18, 0), a, plastic, "Ball") }
	end,
	tube = function(a)
		return { bit(v(0.8, 0.11, 0.11), ID, a, neon, "Cylinder") }
	end,
	wheel = function(a, b)
		return { bit(v(0.22, 0.6, 0.6), ID, rgb(26, 27, 34), plastic, "Cylinder"), bit(v(0.24, 0.36, 0.36), ID, a, metal, "Cylinder"), bit(v(0.26, 0.14, 0.14), ID, b, neon, "Cylinder") }
	end,
	flag = function(a, b)
		return {
			bit(v(0.26, 0.26, 0.05), at(-0.13, 0.13, 0), a, plastic),
			bit(v(0.26, 0.26, 0.05), at(0.13, -0.13, 0), a, plastic),
			bit(v(0.26, 0.26, 0.05), at(0.13, 0.13, 0), b, plastic),
			bit(v(0.26, 0.26, 0.05), at(-0.13, -0.13, 0), b, plastic),
		}
	end,
	bottle = function(a, b)
		return { bit(v(0.56, 0.28, 0.28), ID, a, metal, "Cylinder"), bit(v(0.12, 0.3, 0.3), at(0.1, 0, 0), b, neon, "Cylinder"), bit(v(0.16, 0.12, 0.12), at(0.34, 0, 0), rgb(190, 200, 220), metal, "Cylinder") }
	end,
	orb = function(a, b)
		return { bit(v(0.34, 0.34, 0.34), ID, a, neon, "Ball"), bit(v(0.05, 0.62, 0.62), rot(0, 0, 0.4), b, metal, "Cylinder") }
	end,
}

type Layer = { any } -- kind, first colour, last colour, how much
type Recipe = {
	layers: { Layer },
	things: { { any } }, -- shape, colour, second colour
	ribbons: { Color3 },
}
local RECIPES: { [string]: Recipe } = {
	-- Cars
	Standard = { -- burnt rubber and grinder sparks; ribbons like head and tail lights
		layers = { { "mist", rgb(176, 178, 190), rgb(90, 92, 106), 1 }, { "smoke", rgb(120, 122, 134), rgb(50, 52, 62), 0.8 }, { "spark", rgb(255, 214, 96), rgb(255, 104, 20), 1.6 }, { "ember", rgb(255, 170, 40), rgb(255, 70, 20), 0.8 }, { "star", rgb(255, 212, 90), GOLD, 0.7 } },
		things = { { "wheel", GOLD, rgb(255, 150, 30) }, { "bolt", rgb(255, 200, 40) } },
		ribbons = { rgb(255, 40, 44), rgb(255, 40, 44), rgb(226, 236, 255), rgb(226, 236, 255) },
	},
	Premium = { -- a night sky
		layers = { { "mist", rgb(70, 86, 224), rgb(30, 28, 110), 1.2 }, { "star", rgb(190, 210, 255), rgb(110, 140, 255), 1.6 }, { "snow", rgb(255, 224, 150), rgb(255, 190, 80), 1 }, { "rod", rgb(120, 150, 255), rgb(70, 60, 220), 0.8 }, { "ember", rgb(170, 190, 255), rgb(90, 90, 255), 0.6 } },
		things = { { "star", rgb(255, 196, 80) }, { "star", rgb(110, 146, 255) } },
		ribbons = { rgb(140, 170, 255), rgb(255, 206, 110), rgb(90, 90, 240) },
	},
	ApexBox = { -- race fire
		layers = { { "mist", rgb(255, 92, 52), rgb(120, 10, 14), 0.9 }, { "fire", rgb(255, 170, 60), rgb(255, 30, 16), 1.2 }, { "ember", rgb(255, 150, 50), rgb(255, 36, 20), 1.2 }, { "spark", rgb(255, 226, 150), rgb(255, 90, 30), 1.2 }, { "smoke", rgb(60, 50, 56), rgb(24, 20, 26), 0.6 } },
		things = { { "flag", rgb(240, 242, 248), rgb(24, 24, 32) }, { "flag", rgb(230, 30, 40), rgb(240, 242, 248) } },
		ribbons = { rgb(255, 46, 36), rgb(255, 140, 40), rgb(255, 240, 230) },
	},
	CrownBox = { -- a royal treasure
		layers = { { "mist", rgb(66, 120, 255), rgb(20, 40, 160), 1.1 }, { "star", rgb(255, 214, 100), GOLD, 1.7 }, { "spark", rgb(255, 224, 120), rgb(255, 150, 20), 1 }, { "rod", rgb(255, 206, 90), rgb(255, 150, 30), 0.7 }, { "snow", rgb(150, 196, 255), rgb(80, 130, 255), 0.7 } },
		things = { { "coin", rgb(214, 134, 20), rgb(255, 146, 16) }, { "shard", rgb(70, 140, 255), rgb(130, 190, 255) }, { "coin", rgb(214, 134, 20), rgb(255, 146, 16) } },
		ribbons = { GOLD, rgb(90, 150, 255), GOLD },
	},
	ZenithBox = { -- morning light and feathers
		layers = { { "mist", rgb(150, 220, 255), rgb(80, 150, 230), 1.1 }, { "rod", rgb(170, 232, 255), rgb(50, 170, 255), 1.4 }, { "ring", rgb(90, 214, 255), rgb(40, 130, 255), 1 }, { "star", rgb(220, 244, 255), rgb(80, 200, 255), 1.2 }, { "snow", rgb(255, 224, 150), GOLD, 0.8 } },
		things = { { "petal", rgb(236, 244, 255), rgb(90, 206, 255) }, { "star", rgb(60, 190, 255) } },
		ribbons = { rgb(80, 206, 255), rgb(255, 206, 110), rgb(190, 236, 255) },
	},
	-- Paints
	SprayCrate = { -- clouds of every colour at once
		layers = { { "mist", RAINBOW[1], RAINBOW[2], 0.6 }, { "mist", RAINBOW[5], RAINBOW[6], 0.6 }, { "bubble", RAINBOW[4], RAINBOW[5], 1 }, { "bubble", RAINBOW[7], RAINBOW[1], 1 }, { "spark", RAINBOW[3], RAINBOW[2], 0.8 }, { "ember", RAINBOW[5], RAINBOW[4], 0.8 } },
		things = { { "drop", RAINBOW[1] }, { "drop", RAINBOW[3] }, { "drop", RAINBOW[4] }, { "drop", RAINBOW[5] }, { "drop", RAINBOW[7] } },
		ribbons = { RAINBOW[1], RAINBOW[3], RAINBOW[4], RAINBOW[5] },
	},
	NeonCrate = { -- a sign shop shorting out
		layers = { { "mist", rgb(255, 50, 170), rgb(90, 20, 160), 0.9 }, { "ring", rgb(255, 50, 170), rgb(170, 30, 255), 1 }, { "ring", rgb(30, 236, 226), rgb(30, 120, 255), 1 }, { "spark", rgb(120, 255, 250), rgb(30, 200, 255), 1.3 }, { "rod", rgb(255, 80, 190), rgb(255, 30, 140), 1 }, { "ember", rgb(40, 240, 230), rgb(30, 140, 255), 0.8 } },
		things = { { "tube", rgb(255, 40, 160) }, { "tube", rgb(24, 226, 220) }, { "bolt", rgb(255, 40, 160) } },
		ribbons = { rgb(255, 40, 160), rgb(24, 226, 220), rgb(255, 40, 160), rgb(24, 226, 220) },
	},
	VoidCrate = { -- the dark leaking out
		layers = { { "mist", rgb(150, 50, 240), rgb(30, 6, 70), 1.4 }, { "smoke", rgb(70, 20, 120), rgb(12, 4, 28), 1.2 }, { "ember", rgb(230, 90, 255), rgb(120, 30, 255), 1.4 }, { "ring", rgb(170, 60, 255), rgb(60, 10, 160), 1 }, { "star", rgb(236, 140, 255), rgb(150, 60, 255), 0.8 } },
		things = { { "shard", rgb(120, 40, 220), rgb(200, 90, 255) }, { "shard", rgb(190, 50, 240), rgb(90, 24, 190) } },
		ribbons = { rgb(170, 60, 255), rgb(90, 20, 210), rgb(230, 80, 255) },
	},
	VaultCrate = { -- the gold, and nothing but
		layers = { { "mist", rgb(60, 210, 176), rgb(10, 90, 90), 1 }, { "star", rgb(255, 220, 110), GOLD, 1.8 }, { "spark", rgb(255, 220, 120), rgb(255, 150, 20), 1.3 }, { "ember", rgb(255, 200, 70), rgb(255, 140, 20), 1 }, { "snow", rgb(120, 255, 220), rgb(40, 200, 170), 0.6 } },
		things = { { "coin", rgb(214, 134, 20), rgb(255, 146, 16) }, { "bar", rgb(214, 134, 20), rgb(255, 146, 16) }, { "coin", rgb(214, 134, 20), rgb(255, 146, 16) } },
		ribbons = { GOLD, rgb(70, 236, 196), GOLD },
	},
	PrismCrate = { -- white light split
		layers = { { "rod", RAINBOW[1], RAINBOW[1], 0.6 }, { "rod", RAINBOW[3], RAINBOW[3], 0.6 }, { "rod", RAINBOW[4], RAINBOW[4], 0.6 }, { "rod", RAINBOW[5], RAINBOW[5], 0.6 }, { "rod", RAINBOW[7], RAINBOW[7], 0.6 }, { "mist", rgb(110, 90, 255), rgb(40, 30, 140), 1 }, { "star", WHITE, rgb(150, 240, 255), 1.2 } },
		things = { { "shard", RAINBOW[5], RAINBOW[4] }, { "shard", RAINBOW[7], RAINBOW[6] }, { "shard", RAINBOW[2], RAINBOW[3] } },
		ribbons = { RAINBOW[1], RAINBOW[3], RAINBOW[4], RAINBOW[5], RAINBOW[7] },
	},
	CrownCrate = { -- a royal wedding
		layers = { { "mist", rgb(255, 90, 170), rgb(130, 16, 90), 1.1 }, { "star", rgb(255, 214, 110), GOLD, 1.3 }, { "bubble", rgb(255, 110, 180), rgb(255, 60, 140), 0.9 }, { "snow", rgb(255, 170, 212), rgb(255, 90, 160), 1.2 }, { "spark", rgb(255, 200, 100), rgb(255, 90, 120), 0.7 } },
		things = { { "heart", rgb(255, 60, 140) }, { "petal", rgb(255, 130, 186), rgb(255, 60, 140) }, { "coin", rgb(214, 134, 20), rgb(255, 146, 16) } },
		ribbons = { rgb(255, 80, 156), GOLD, rgb(255, 140, 196) },
	},
	ZenithCrate = { -- an aurora full of flowers
		layers = { { "mist", rgb(190, 130, 255), rgb(90, 60, 200), 1 }, { "rod", RAINBOW[4], RAINBOW[5], 0.9 }, { "rod", RAINBOW[7], RAINBOW[6], 0.9 }, { "bubble", rgb(120, 236, 255), RAINBOW[6], 0.9 }, { "ring", rgb(220, 130, 255), rgb(90, 220, 255), 0.9 }, { "star", rgb(255, 224, 150), RAINBOW[7], 1.1 } },
		things = { { "petal", RAINBOW[7], rgb(255, 190, 240) }, { "petal", RAINBOW[5], rgb(170, 230, 255) }, { "petal", RAINBOW[3], rgb(255, 240, 170) }, { "star", RAINBOW[4] } },
		ribbons = { RAINBOW[7], RAINBOW[5], RAINBOW[4], RAINBOW[3] },
	},
	-- Nitro
	NitroCan = { -- cold gas and a blue flame
		layers = { { "mist", rgb(170, 226, 255), rgb(60, 140, 240), 1.7 }, { "fire", rgb(90, 200, 255), rgb(20, 70, 255), 1.1 }, { "spark", rgb(180, 240, 255), rgb(40, 150, 255), 1 }, { "smoke", rgb(130, 180, 230), rgb(50, 80, 150), 0.6 }, { "ember", rgb(90, 220, 255), rgb(30, 110, 255), 0.8 } },
		things = { { "bottle", rgb(30, 100, 236), rgb(70, 220, 255) }, { "bolt", rgb(40, 180, 255) } },
		ribbons = { rgb(50, 190, 255), rgb(30, 90, 255), rgb(150, 236, 255) },
	},
	OverdriveCan = { -- an engine on fire
		layers = { { "fire", rgb(255, 200, 80), rgb(255, 60, 10), 2 }, { "mist", rgb(255, 120, 36), rgb(110, 26, 8), 0.9 }, { "ember", rgb(255, 180, 60), rgb(255, 60, 10), 1.6 }, { "spark", rgb(255, 230, 140), rgb(255, 110, 20), 1.3 }, { "smoke", rgb(70, 60, 64), rgb(26, 22, 26), 0.9 } },
		things = { { "rock", rgb(48, 42, 48), rgb(255, 110, 20) }, { "shard", rgb(255, 90, 16), rgb(255, 170, 40) } },
		ribbons = { rgb(255, 90, 16), rgb(255, 180, 50), rgb(255, 60, 20) },
	},
	PulseCan = { -- rings of current
		layers = { { "ring", rgb(50, 226, 255), rgb(20, 90, 255), 1.8 }, { "spark", rgb(170, 246, 255), rgb(30, 180, 255), 1.7 }, { "mist", rgb(40, 150, 255), rgb(14, 40, 140), 1 }, { "rod", rgb(80, 230, 255), rgb(20, 130, 255), 0.9 }, { "ember", rgb(120, 240, 255), rgb(30, 150, 255), 0.9 } },
		things = { { "bolt", rgb(30, 206, 255) }, { "bolt", rgb(150, 240, 255) } },
		ribbons = { rgb(30, 206, 255), rgb(40, 110, 255), rgb(30, 206, 255), rgb(150, 240, 255) },
	},
	CrownCan = { -- violet fire under gold
		layers = { { "fire", rgb(226, 120, 255), rgb(120, 20, 255), 1.6 }, { "mist", rgb(170, 70, 255), rgb(60, 16, 140), 1.1 }, { "star", rgb(255, 214, 100), GOLD, 1.3 }, { "ember", rgb(240, 130, 255), rgb(160, 40, 255), 1 }, { "spark", rgb(255, 220, 130), rgb(230, 90, 255), 0.8 } },
		things = { { "coin", rgb(214, 134, 20), rgb(255, 146, 16) }, { "star", rgb(190, 80, 255) }, { "bottle", rgb(110, 48, 206), rgb(232, 96, 255) } },
		ribbons = { rgb(190, 70, 255), GOLD, rgb(240, 120, 255) },
	},
	ZenithCan = { -- a jet at full power
		layers = { { "fire", rgb(140, 255, 200), rgb(10, 200, 110), 1.7 }, { "rod", rgb(110, 255, 190), rgb(20, 220, 130), 1.3 }, { "ring", rgb(60, 250, 160), rgb(20, 160, 120), 1.2 }, { "mist", rgb(50, 220, 150), rgb(10, 80, 70), 1 }, { "spark", rgb(255, 224, 130), rgb(60, 240, 150), 0.9 } },
		things = { { "shard", rgb(30, 220, 130), rgb(120, 255, 190) }, { "star", rgb(255, 196, 70) } },
		ribbons = { rgb(40, 240, 150), rgb(255, 204, 92), rgb(40, 240, 150), rgb(130, 255, 200) },
	},
	NitroTier1 = { -- a snowstorm
		layers = { { "mist", rgb(206, 236, 255), rgb(100, 170, 240), 1.8 }, { "snow", rgb(236, 248, 255), rgb(130, 206, 255), 2 }, { "star", rgb(190, 232, 255), rgb(80, 180, 255), 1 }, { "rod", rgb(150, 220, 255), rgb(60, 150, 255), 0.6 }, { "bubble", rgb(170, 226, 255), rgb(80, 160, 255), 0.6 } },
		things = { { "flake", rgb(150, 220, 255) }, { "flake", rgb(80, 180, 255) }, { "shard", rgb(110, 190, 250), rgb(190, 232, 255) } },
		ribbons = { rgb(140, 220, 255), rgb(70, 160, 255), rgb(210, 240, 255) },
	},
	NitroTier2 = { -- plasma
		layers = { { "bubble", rgb(226, 120, 255), rgb(130, 40, 255), 1.7 }, { "ring", rgb(220, 100, 255), rgb(110, 40, 255), 1.4 }, { "spark", rgb(255, 214, 110), rgb(255, 150, 30), 1.2 }, { "mist", rgb(160, 70, 255), rgb(50, 16, 130), 1.2 }, { "ember", rgb(255, 196, 80), rgb(226, 90, 255), 1 } },
		things = { { "orb", rgb(200, 70, 255), GOLD }, { "bolt", rgb(255, 190, 60) } },
		ribbons = { rgb(210, 90, 255), rgb(255, 190, 70), rgb(130, 50, 255), rgb(255, 190, 70) },
	},
	NitroTier3 = { -- a volcano
		layers = { { "fire", rgb(255, 130, 40), rgb(210, 10, 10), 2 }, { "smoke", rgb(66, 26, 30), rgb(14, 8, 12), 1.3 }, { "ember", rgb(255, 130, 40), rgb(255, 26, 16), 2 }, { "spark", rgb(255, 200, 90), rgb(255, 50, 20), 1.4 }, { "mist", rgb(210, 40, 26), rgb(60, 6, 12), 1.3 }, { "ring", rgb(255, 80, 30), rgb(150, 10, 20), 0.7 } },
		things = { { "rock", rgb(34, 22, 26), rgb(255, 70, 20) }, { "rock", rgb(48, 26, 30), rgb(255, 130, 30) }, { "shard", rgb(200, 20, 26), rgb(255, 90, 30) } },
		ribbons = { rgb(255, 50, 24), rgb(255, 140, 40), rgb(190, 10, 30) },
	},
}
local function recipeFor(id: string): Recipe
	return RECIPES[id] or RECIPES.Standard
end

-- The solid things ---------------------------------------------------------------------------
type Thing = { parts: { BasePart }, poses: { CFrame }, p: Vector3, v: Vector3, turn: CFrame, spin: Vector3, live: boolean, bounced: boolean, seed: number }
local AWAY = at(0, -900, 0)
local function makeThing(what: { any }, scale: number, parent: Instance): Thing
	local parts, poses = {}, {}
	for i, b in SHAPES[what[1]](what[2], what[3] or what[2]) do
		local p: BasePart
		if b.shape == "Wedge" then
			p = Instance.new("WedgePart")
		else
			local q = Instance.new("Part")
			if b.shape == "Cylinder" then
				q.Shape = Enum.PartType.Cylinder
			elseif b.shape == "Ball" and b.size.X == b.size.Y and b.size.Y == b.size.Z then
				q.Shape = Enum.PartType.Ball
			elseif b.shape == "Ball" then -- drawn out; a mesh takes no neon
				local round = Instance.new("SpecialMesh")
				round.MeshType = Enum.MeshType.Sphere
				round.Parent = q
			end
			p = q
		end
		p.Name = "Thing"
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Size = b.size * scale
		p.Color = b.tint
		p.Material = b.material
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.CFrame = AWAY
		p.Parent = parent
		parts[i], poses[i] = p, at(b.pose.Position * scale) * b.pose.Rotation
	end
	return { parts = parts, poses = poses, p = Vector3.zero, v = Vector3.zero, turn = ID, spin = Vector3.zero, live = false, bounced = false, seed = math.random() * TAU }
end
local function throw(t: Thing, strength: number)
	t.live, t.bounced = true, false
	t.p = v((math.random() - 0.5) * 2.4, 2.5, 0.2 + math.random() * 0.7)
	-- Up and towards the viewer: the lid stands open behind.
	t.v = v((math.random() - 0.5) * 9, 9 + math.random() * 7, 0.6 + math.random() * 4.6) * strength
	t.turn = rot(math.random() * TAU, math.random() * TAU, 0)
	t.spin = v(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 16
end

-- Light rays out of the open box: soft searchlights that sway and flash one after another, far past
-- the lid. The same numbers drive the beams on the stage and the pictures in the menu.
local function rayTints(id: string): { Color3 }
	local accent, light, _, extra = CrateModel.Colors(id)
	return extra or { light, accent }
end
local function rayAt(i: number, count: number, clock: number): (Vector3, Vector3, number, number)
	local u = if count > 1 then 2 * (i - 1) / (count - 1) - 1 else 0
	local lean = u * 0.95 + 0.12 * math.sin(clock * 0.9 + i * 2.4)
	local beat = (clock * (0.75 + 0.2 * math.sin(i * 5.1)) + i * 0.618) % 1
	local flash = math.exp(-beat * 5) -- strikes, then dies down
	local from = v(u * 1.35, 2.25, if i % 2 == 0 then 0.5 else -0.2)
	return from, v(math.sin(lean), math.cos(lean), 0.1 * math.sin(i * 3)), flash, beat
end

-- On the opening stage ---------------------------------------------------------------------------
local function curve(points: { { number } }): NumberSequence
	local keys = {}
	for i, p in points do
		keys[i] = NumberSequenceKeypoint.new(p[1], p[2])
	end
	return NumberSequence.new(keys)
end
local function unseen(name: string, size: Vector3, cf: CFrame, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Transparency = 1
	p.Size = size
	p.CFrame = cf
	p.Parent = parent
	return p
end

export type Flow = {
	Step: (dt: number, phase: string, leak: number, power: number) -> (),
	Burst: (power: number) -> (),
}
-- Dozens of pale puffs on top of each other end up pure white: out here every tint gets more colour.
local function rich(c: Color3): Color3
	local h, s, value = c:ToHSV()
	return if s < 0.06 then c else Color3.fromHSV(h, math.clamp(s * 1.25, 0.58, 1), value)
end
function ChestFlow.World(parent: Instance, home: CFrame, id: string, low: boolean): Flow
	local recipe = recipeFor(id)
	local many = if low then 0.35 else 1
	local mouth = unseen("Mouth", v(3.2, 0.1, 2.1), home * at(0, 2.35, 0), parent)
	local rim = unseen("Rim", v(4.9, 0.2, 3.7), home * at(0, 2.2, 0), parent)
	type Source = { e: ParticleEmitter, rate: number, rim: boolean, burst: number }
	local sources: { Source } = {}
	local function source(kind: Kind, a: Color3, b: Color3, amount: number, leaking: boolean)
		a, b = rich(a), rich(b)
		local e = Instance.new("ParticleEmitter")
		e.Texture = kind.picture
		e.Color = ColorSequence.new(a, b)
		e.Size = curve({ { 0, kind.size[1] }, { 0.35, kind.size[2] }, { 1, kind.size[3] } })
		e.Transparency = curve({ { 0, if kind.see > 0.3 then 1 else kind.see }, { 0.2, kind.see }, { 0.65, kind.see + (1 - kind.see) * 0.25 }, { 1, 1 } })
		e.Lifetime = NumberRange.new(kind.life[1], kind.life[2])
		e.LightEmission = kind.glow
		e.LightInfluence = 0
		e.Brightness = kind.bright
		e.Drag = kind.drag
		e.Rotation = if kind.spin > 0 then NumberRange.new(0, 360) else NumberRange.new(0)
		e.RotSpeed = NumberRange.new(-kind.spin, kind.spin)
		if kind.squash then
			e.Orientation = Enum.ParticleOrientation.VelocityParallel
			e.Squash = NumberSequence.new(kind.squash)
		elseif kind.flat then
			e.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
		end
		if leaking then -- out through the seam, all the way round, and down the sides
			e.Shape = Enum.ParticleEmitterShape.Disc
			e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
			e.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
			e.Speed = NumberRange.new(kind.speed[1] * 0.45, kind.speed[2] * 0.5)
			e.SpreadAngle = Vector2.new(12, 12)
			e.Acceleration = v(0, if kind.pull < 0 then math.max(kind.pull, -6) else 1.5, 0)
		else
			e.Speed = NumberRange.new(kind.speed[1], kind.speed[2])
			e.SpreadAngle = Vector2.new(kind.spread, kind.spread)
			e.Acceleration = v(0, kind.pull, 0)
			if kind.flat then
				e.Shape = Enum.ParticleEmitterShape.Disc
				e.ShapePartial = 0
			end
		end
		e.Rate = 0
		e.Parent = if leaking then rim else mouth
		table.insert(sources, { e = e, rate = kind.rate * amount * many, rim = leaking, burst = if kind.flat then 1 else 0.3 })
	end
	for i, layer in recipe.layers do
		local kind = KINDS[layer[1]]
		if kind.rim then
			source(kind, layer[2], layer[3], layer[4], true)
		else
			source(kind, layer[2], layer[3], layer[4], false)
			if not kind.flat and not kind.squash and i <= 4 then
				source(kind, layer[2], layer[3], layer[4] * 0.4, true)
			end
		end
	end

	local things: { Thing } = {}
	local COUNT = if low then 9 else 26
	local CIRCLE = if low then 5 else 9 -- how many go round the shut chest
	for i = 1, COUNT do
		things[i] = makeThing(recipe.things[(i - 1) % #recipe.things + 1], 1, parent)
	end
	local moving: { BasePart } = {}
	local places: { CFrame } = {}

	-- Ribbons wind up out of the chest, one after another.
	type Ribbon = { a: Attachment, b: Attachment, trail: Trail, u: number }
	local ribbons: { Ribbon } = {}
	local hub = unseen("Ribbons", v(1, 1, 1), home, parent)
	for i, tint in recipe.ribbons do
		if low and i > 2 then
			break
		end
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		a.Parent, b.Parent = hub, hub
		local trail = Instance.new("Trail")
		trail.Attachment0, trail.Attachment1 = a, b
		trail.Color = ColorSequence.new(tint)
		trail.Transparency = curve({ { 0, 0.05 }, { 0.5, 0.35 }, { 1, 1 } })
		trail.WidthScale = curve({ { 0, 1 }, { 1, 0.1 } })
		trail.Lifetime = 0.55
		trail.LightEmission = 0.8
		trail.LightInfluence = 0
		trail.Brightness = 2
		trail.FaceCamera = true
		trail.Enabled = false
		trail.Parent = hub
		ribbons[i] = { a = a, b = b, trail = trail, u = (i - 1) / #recipe.ribbons }
	end

	type Light = { a: Attachment, b: Attachment, wide: Beam, hot: Beam? }
	local lights: { Light } = {}
	local tints = rayTints(id)
	local LIGHTS = if low then 5 else 9
	for i = 1, LIGHTS do
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		a.Parent, b.Parent = hub, hub
		local function beam(tint: Color3, wide: number): Beam
			local e = Instance.new("Beam")
			e.Attachment0, e.Attachment1 = a, b
			e.Texture = SOFT
			e.TextureMode = Enum.TextureMode.Stretch
			e.TextureSpeed = 0
			e.FaceCamera = true
			e.Segments = 1
			e.LightEmission = 1
			e.LightInfluence = 0
			e.Color = ColorSequence.new(tint)
			e.Width0, e.Width1 = wide * 0.4, wide
			e.Enabled = false
			e.Parent = hub
			return e
		end
		local tint = tints[(i - 1) % #tints + 1]
		lights[i] = { a = a, b = b, wide = beam(tint, 2.6), hot = if low then nil else beam(tint:Lerp(WHITE, 0.55), 0.6) }
	end

	local clock, spin, owed, shine = 0, 0, 0, 0
	local flow = {}
	function flow.Step(dt: number, phase: string, leak: number, power: number)
		clock += dt
		local rushing = phase == "Rattle"
		local open = phase == "Burst"
		local over = phase == "Prize"
		local strength = if open then 0.85 + 0.5 * power else 0
		local seep = if open then 1.2 elseif rushing then 0.35 + 0.75 * leak elseif over then 0 else 0.3
		for _, s in sources do
			s.e.Rate = s.rate * (if s.rim then seep else strength)
		end
		table.clear(moving)
		table.clear(places)
		spin += dt * (if rushing then 1 + 5 * leak else 0.7)
		if open then
			owed += dt * #things * 1.15
		end
		for i, t in things do
			if t.live then
				t.v += v(0, -17 * dt, 0)
				t.p += t.v * dt
				t.turn *= rot(t.spin.X * dt, t.spin.Y * dt, t.spin.Z * dt)
				if t.p.Y < 0.3 and t.v.Y < 0 and v(t.p.X, 0, t.p.Z).Magnitude < 5.2 then
					if t.bounced then
						t.live = false
					else
						t.bounced = true
						t.v = v(t.v.X * 1.3, -t.v.Y * 0.4, t.v.Z * 1.3 + 1)
						t.p = v(t.p.X, 0.3, t.p.Z)
					end
				elseif t.p.Y < -5 then
					t.live = false
				end
			elseif open and owed >= 1 then
				owed -= 1
				throw(t, 0.9 + 0.35 * power)
			elseif not open and not over and i <= CIRCLE then
				local a = i / CIRCLE * TAU + spin
				t.p = v(math.cos(a) * 4.5, 2 + 0.9 * math.sin(clock * 1.7 + i * 2.1) + (if rushing then leak * 0.6 else 0), math.sin(a) * 4.5)
				t.turn = rot(0, clock * 1.6 + i, 0) * rot(0.35, 0, 0.2)
			else
				t.p = v(0, -900, 0)
			end
			local pose = home * at(t.p) * t.turn
			for j, p in t.parts do
				table.insert(moving, p)
				table.insert(places, pose * t.poses[j])
			end
		end
		workspace:BulkMoveTo(moving, places, Enum.BulkMoveMode.FireCFrameChanged)
		shine += ((if open then 1 else 0) - shine) * math.min(1, dt * 7)
		for i, l in lights do
			local from, way, flash = rayAt(i, LIGHTS, clock * 1.5)
			local far = (9 + 4 * power + 4 * flash) * (0.4 + 0.6 * shine)
			l.a.Position, l.b.Position = from - way * far * 0.25, from + way * far
			local on = shine > 0.02
			l.wide.Enabled = on
			l.wide.Transparency = NumberSequence.new(1 - shine * (0.16 + 0.5 * flash))
			if l.hot then
				l.hot.Enabled = on
				l.hot.Transparency = NumberSequence.new(1 - shine * (0.1 + 0.9 * flash))
			end
		end
		for i, r in ribbons do
			if open then
				r.u += dt * 1.05
				local fresh = r.u >= 1
				if fresh then
					r.u -= 1
					r.trail:Clear()
				end
				local a = r.u * 9 + i * TAU / #ribbons
				local wide = 0.7 + r.u * 3.4
				local p = v(math.cos(a) * wide, 2.6 + r.u * 13, 0.5 + math.sin(a) * wide * 0.7)
				r.a.Position, r.b.Position = p + v(0, 0.17, 0), p - v(0, 0.17, 0)
				r.trail.Enabled = not fresh
			else
				r.trail.Enabled = false
			end
		end
	end
	function flow.Burst(power: number)
		owed = #things * 0.55
		for _, s in sources do
			s.e:Emit(math.ceil(s.rate * s.burst * (0.5 + 0.7 * power)))
		end
	end
	return flow
end

-- In the menu -------------------------------------------------------------------------------------
-- A ViewportFrame draws no particles, so each is a picture put where the camera would see it.
local CLOUDS = { [SMOKE] = true, [FIRE] = true } -- big clouds, seen through
type Sprite = { image: ImageLabel, kind: Kind, a: Color3, b: Color3, p: Vector3, v: Vector3, age: number, life: number, turn: number, spin: number }
export type MenuFlow = { Step: (dt: number, open: number) -> (), Destroy: () -> () }
function ChestFlow.Menu(view: ViewportFrame, camera: Camera, id: string, few: boolean): MenuFlow
	local recipe = recipeFor(id)
	local low = Quality.Get().low
	local layer = Instance.new("Frame")
	layer.Name = "Flow"
	layer.BackgroundTransparency = 1
	layer.Size = UDim2.fromScale(1, 1)
	layer.ZIndex = view.ZIndex + 1
	layer.ClipsDescendants = true
	layer.Parent = view
	local usable: { Layer } = {}
	for _, l in recipe.layers do
		if not KINDS[l[1]].flat then
			table.insert(usable, l)
		end
	end
	local sprites: { Sprite } = {}
	local count = if few then (if low then 0 else 10) else (if low then 16 else 76)
	for i = 1, count do
		local l = usable[(i - 1) % #usable + 1]
		local kind = KINDS[l[1]]
		local image = Instance.new("ImageLabel")
		image.BackgroundTransparency = 1
		image.AnchorPoint = Vector2.new(0.5, 0.5)
		image.Image = kind.picture
		image.ImageTransparency = 1
		image.ZIndex = view.ZIndex + (if kind.size[2] > 1.2 then 1 else 2)
		image.Parent = layer
		sprites[i] = { image = image, kind = kind, a = l[2], b = l[3], p = Vector3.zero, v = Vector3.zero, age = 0, life = 0, turn = 0, spin = 0 }
	end
	local function picture(texture: string, tint: Color3, z: number): ImageLabel
		local image = Instance.new("ImageLabel")
		image.BackgroundTransparency = 1
		image.AnchorPoint = Vector2.new(0.5, 0.5)
		image.Image = texture
		image.ImageColor3 = tint
		image.ImageTransparency = 1
		image.ZIndex = view.ZIndex + z
		image.Parent = layer
		return image
	end
	type Light = { wide: ImageLabel, hot: ImageLabel, tip: ImageLabel }
	local lights: { Light } = {}
	local tints = rayTints(id)
	local LIGHTS = if few then 0 elseif low then 5 else 9
	for i = 1, LIGHTS do
		local tint = tints[(i - 1) % #tints + 1]
		lights[i] = { wide = picture(SOFT, tint, 1), hot = picture(SOFT, tint:Lerp(WHITE, 0.7), 1), tip = picture(GLINT, tint:Lerp(WHITE, 0.5), 2) }
	end
	local heart = if few then nil else picture(SOFT, tints[1]:Lerp(WHITE, 0.45), 1)
	local stuff = Instance.new("Model")
	stuff.Name = "FlowThings"
	stuff.Parent = view
	local things: { Thing } = {}
	local circling = if few then 0 else (if low then 4 else 7)
	for i = 1, if few then 0 else (if low then 6 else 17) do
		things[i] = makeThing(recipe.things[(i - 1) % #recipe.things + 1], 0.8, stuff)
	end
	local clock, owed = 0, 0
	local flow = {}
	function flow.Step(dt: number, open: number)
		clock += dt
		local size = view.AbsoluteSize
		local scale = view.AbsoluteSize.Y / (2 * math.tan(math.rad(camera.FieldOfView) / 2))
		-- UIScale: offsets are given in the frame's own units, so work in shares of the frame.
		if size.Y < 2 then
			return
		end
		local look = camera.CFrame
		local function seen(p: Vector3): (number, number, number) -- pixels from the middle, pixels per stud
			local q = look:PointToObjectSpace(p)
			local per = scale / math.max(1, -q.Z)
			return q.X * per, -q.Y * per, per
		end
		local function lay(image: ImageLabel, x: number, y: number, w: number, h: number)
			image.Position = UDim2.fromScale(0.5 + x / size.X, 0.5 + y / size.Y)
			image.Size = UDim2.fromScale(w / size.X, h / size.Y)
		end
		for i, l in lights do
			local from, way, flash, beat = rayAt(i, LIGHTS, clock)
			local far = (4.6 + 2.6 * flash) * (0.3 + 0.7 * open)
			local ax, ay, per = seen(from - way * far * 0.2)
			local bx, by = seen(from + way * far)
			local long = math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
			local turn = math.deg(math.atan2(bx - ax, ay - by))
			lay(l.wide, (ax + bx) / 2, (ay + by) / 2, per * (2 + 1.6 * flash), long)
			lay(l.hot, (ax + bx) / 2, (ay + by) / 2, per * (0.45 + 0.7 * flash), long * 0.92)
			l.wide.Rotation, l.hot.Rotation = turn, turn
			l.wide.ImageTransparency = 1 - open * (0.42 + 0.5 * flash)
			l.hot.ImageTransparency = 1 - open * (0.3 + 0.7 * flash)
			-- A glint runs up the ray as it strikes.
			local run = math.min(1, beat * 1.8)
			local tx, ty = seen(from + way * far * run)
			lay(l.tip, tx, ty, per * 0.7, per * 0.7)
			l.tip.Rotation = turn + beat * 90
			l.tip.ImageTransparency = 1 - open * math.sin(PI * run)
		end
		if heart then -- the glare in the mouth of the box
			local x, y, per = seen(v(0, 2.45, 0))
			lay(heart, x, y, per * 5.4, per * (1.7 + 0.25 * math.sin(clock * 6)))
			heart.ImageTransparency = 1 - open * (0.42 + 0.1 * math.sin(clock * 6))
		end
		for i, s in sprites do
			s.age += dt
			if s.age >= s.life then
				local k = s.kind
				local first = s.life == 0
				s.life = (k.life[1] + math.random() * (k.life[2] - k.life[1])) * 1.25
				s.age = if first then math.random() * s.life else 0
				s.turn, s.spin = math.random() * 360, (math.random() - 0.5) * 2 * k.spin
				local fast = (k.speed[1] + math.random() * (k.speed[2] - k.speed[1])) * (0.32 + 0.33 * open)
				-- From the near edges of the seam: whatever side faces the camera.
				local eye = look.Position
				local side = if i % 3 == 0 then v(math.sign(eye.X) * 2.2, 2.2, (math.random() - 0.5) * 2.6) else v((math.random() - 0.5) * 4, 2.2, 1.65)
				local out = if i % 3 == 0 then v(math.sign(eye.X), 0, 0) else v(0, 0, 1)
				s.p = side
				if k.rim then
					s.v = out * fast * 1.3 + v(0, 0.3, 0)
				else
					s.v = out * fast * 0.35 + v((math.random() - 0.5) * fast * 0.7, fast * 0.8, 0)
				end
			end
			local u = s.age / s.life
			local k = s.kind
			s.v = (s.v + v(0, k.pull * 0.22 * dt, 0)) * math.exp(-k.drag * 0.5 * dt)
			s.p += s.v * dt
			s.turn += s.spin * dt
			local q = look:PointToObjectSpace(s.p)
			local far = math.max(1, -q.Z)
			local grown = if u < 0.35 then k.size[1] + (k.size[2] - k.size[1]) * u / 0.35 else k.size[2] + (k.size[3] - k.size[2]) * (u - 0.35) / 0.65
			local tall = grown * (if few then 1.25 else 1.05) / far * scale / size.Y
			local image = s.image
			image.Position = UDim2.fromScale(0.5 + q.X / far * scale / size.X, 0.5 - q.Y / far * scale / size.Y)
			if k.squash then -- a streak lies along its flight
				local w = look:VectorToObjectSpace(s.v)
				image.Rotation = math.deg(math.atan2(w.X, w.Y))
				image.Size = UDim2.fromScale(tall * 0.35 * size.Y / size.X, tall * 2.6)
			else
				image.Rotation = s.turn
				image.Size = UDim2.fromScale(tall * size.Y / size.X, tall)
			end
			image.ImageColor3 = s.a:Lerp(s.b, u)
			local gone = if u < 0.15 then 1 - u / 0.15 else math.max(0, (u - 0.5) / 0.5)
			local clear = if CLOUDS[k.picture] then 0.32 else 0.05
			image.ImageTransparency = clear + (1 - clear) * gone
		end
		if open > 0.35 then
			owed += dt * 11
		end
		for i, t in things do
			if t.live then
				t.v += v(0, -12 * dt, 0)
				t.p += t.v * dt
				t.turn *= rot(t.spin.X * dt, t.spin.Y * dt, t.spin.Z * dt)
				if t.p.Y < 0.3 then
					t.live = false
				end
			elseif i <= circling then
				local a = i / circling * TAU + clock * 0.6
				t.p = v(math.cos(a) * 3.95, 1.7 + 0.7 * math.sin(clock * 1.4 + i * 2.1), math.sin(a) * 3.95)
				t.turn = rot(0, clock * 1.6 + i, 0) * rot(0.35, 0, 0.2)
			elseif owed >= 1 then
				owed -= 1
				throw(t, 0.62)
			else
				t.p = v(0, -900, 0)
			end
			local pose = at(t.p) * t.turn
			for j, p in t.parts do
				p.CFrame = pose * t.poses[j]
			end
		end
	end
	function flow.Destroy()
		layer:Destroy()
		stuff:Destroy()
	end
	return flow
end

-- A key ready to be placed: call with where its tip goes. `scale` 1 = CrateModel's own size.
function ChestFlow.Key(id: string, scale: number, parent: Instance): ((CFrame) -> (), { BasePart })
	local model = CrateModel.BuildKey(id)
	local parts: { BasePart } = {}
	local poses: { CFrame } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, d)
			table.insert(poses, at(d.Position * scale) * d.CFrame.Rotation)
			d.Size *= scale
		end
	end
	model.Parent = parent
	return function(tip: CFrame)
		for i, p in parts do
			p.CFrame = tip * poses[i]
		end
	end, parts
end

return ChestFlow
