--!strict
-- How each car's speedometer looks (Client/Speedo draws it). Six looks, and every car has its own
-- colours inside its look. Numbers (gears, redline, top speed) are not here: see Shared/Gearboxes.
--   Street  gear ring with a rev line along the top      German  two classic dials with needles
--   Muscle  a wide rev bar over big numbers              Super   one big rev dial with a coloured face
--   Hyper   the whole outline lights up as the revs rise Exotic  an arch of light blocks, two diamonds
-- Positions are on a 400 x 150 sheet. Angles: degrees, clockwise on screen (90 = bottom, 270 = top).

export type Piece =
	{ Kind: "Arc", X: number, Y: number, R: number, From: number, To: number }
	| { Kind: "Line", X: number, Y: number, ToX: number, ToY: number }
export type Box = { X: number, Y: number, W: number, H: number }
export type Plate = {
	X: number,
	Y: number,
	W: number,
	H: number,
	Round: number, -- corner, share of the short side (0.5 = pill)
	Clear: number, -- transparency
	Turn: number?,
	Face: boolean?, -- painted in the car's face colour
	Edge: boolean?, -- outlined in the car's colour
}
export type Needle = { W: number, H: number, In: number } -- In: how far inside the line its middle stands
export type Marks = { Length: number, In: number, Numbers: number?, Size: number? } -- Numbers: how far inside
export type Dial = { Track: { Piece }, Width: number, Fill: boolean, Needle: Needle?, Marks: Marks?, Blocks: number? }
export type Look = {
	Font: Font,
	Plates: { Plate },
	Rev: Dial,
	Speed: Dial,
	Damage: { Piece },
	Gear: Box,
	Rpm: Box,
	RpmUnit: Box,
	Value: Box,
	Unit: Box,
	Modes: { X: number, Y: number, Step: number },
	Lights: { X: number, Y: number, Step: number, W: number, H: number },
	Centred: boolean?, -- RPM text in the middle of its box instead of at the left
	Dots: boolean?, -- the fading dots of the Street gear ring
}
export type Colours = { Look: string, Rev: Color3, Speed: Color3, Face: Color3?, OnFace: Color3? }

local function arc(x: number, y: number, r: number, from: number, to: number): Piece
	return { Kind = "Arc", X = x, Y = y, R = r, From = from, To = to }
end
local function line(x: number, y: number, toX: number, toY: number): Piece
	return { Kind = "Line", X = x, Y = y, ToX = toX, ToY = toY }
end
local function box(x: number, y: number, w: number, h: number): Box
	return { X = x, Y = y, W = w, H = h }
end
local function font(name: string, weight: Enum.FontWeight?, italic: boolean?): Font
	return Font.new(
		`rbxasset://fonts/families/{name}.json`,
		weight or Enum.FontWeight.Regular,
		if italic then Enum.FontStyle.Italic else Enum.FontStyle.Normal
	)
end

local GaugeStyles = {}

GaugeStyles.Looks = {
	Street = {
		Font = font("Michroma"),
		Plates = {
			{ X = 6, Y = 5, W = 382, H = 118, Round = 0.5, Clear = 0.2 },
			{ X = 106, Y = 126, W = 178, H = 21, Round = 0.5, Clear = 0.2 },
		},
		Rev = {
			Track = { arc(66, 64, 48, 100, 270), line(66, 16, 268, 16) },
			Width = 5,
			Fill = true,
			Needle = { W = 3, H = 16, In = 0 },
		},
		Speed = { Track = { arc(326, 66, 45, 130, 410) }, Width = 5, Fill = true },
		Damage = { arc(66, 64, 40, 100, 420) },
		Gear = box(34, 37, 64, 54),
		RpmUnit = box(128, 41, 60, 10),
		Rpm = box(128, 51, 130, 32),
		Value = box(292, 52, 68, 32),
		Unit = box(304, 40, 44, 11),
		Modes = { X = 128, Y = 91, Step = 26 },
		Lights = { X = 134, Y = 32, Step = 13.4, W = 6.4, H = 6.4 },
		Dots = true,
	},
	German = {
		Font = font("Montserrat", Enum.FontWeight.SemiBold),
		Plates = {
			{ X = 104, Y = 16, W = 192, H = 98, Round = 0.12, Clear = 0.25 },
			{ X = 6, Y = 2, W = 122, H = 122, Round = 0.5, Clear = 0.05 },
			{ X = 272, Y = 2, W = 122, H = 122, Round = 0.5, Clear = 0.05 },
			{ X = 106, Y = 126, W = 188, H = 21, Round = 0.5, Clear = 0.2 },
		},
		Rev = {
			Track = { arc(67, 63, 55, 135, 405) },
			Width = 2,
			Fill = false,
			Needle = { W = 3.4, H = 30, In = 14 },
			Marks = { Length = 7, In = 4, Numbers = 15, Size = 11 },
		},
		Speed = {
			Track = { arc(333, 63, 55, 135, 405) },
			Width = 2,
			Fill = false,
			Needle = { W = 3.4, H = 24, In = 11 },
			Marks = { Length = 7, In = 4 },
		},
		Damage = { line(150, 109, 250, 109) },
		Gear = box(47, 46, 40, 36),
		RpmUnit = box(150, 44, 100, 10),
		Rpm = box(140, 54, 120, 25),
		Value = box(300, 46, 66, 32),
		Unit = box(311, 80, 44, 11),
		Modes = { X = 163.5, Y = 84, Step = 26 },
		Lights = { X = 148, Y = 31, Step = 11.6, W = 7, H = 7 },
		Centred = true,
	},
	Muscle = {
		Font = font("Oswald", Enum.FontWeight.Bold),
		Plates = {
			{ X = 8, Y = 4, W = 384, H = 119, Round = 0.08, Clear = 0.16 },
			{ X = 110, Y = 126, W = 180, H = 21, Round = 0.18, Clear = 0.16 },
		},
		Rev = {
			Track = { line(26, 28, 374, 28) },
			Width = 13,
			Fill = true,
			Needle = { W = 3, H = 20, In = 0 },
			Marks = { Length = 5, In = 11, Numbers = 20, Size = 13 },
		},
		Speed = { Track = { line(262, 112, 374, 112) }, Width = 4, Fill = true },
		Damage = { line(26, 112, 96, 112) },
		Gear = box(26, 56, 70, 50),
		RpmUnit = box(116, 84, 40, 13),
		Rpm = box(116, 56, 92, 27),
		Value = box(262, 55, 86, 52),
		Unit = box(350, 90, 26, 14),
		Modes = { X = 160, Y = 82, Step = 26 },
		Lights = { X = 119, Y = 112, Step = 13.2, W = 10, H = 5 },
	},
	Super = {
		Font = font("TitilliumWeb", Enum.FontWeight.Bold, true),
		Plates = {
			{ X = 10, Y = 26, W = 380, H = 76, Round = 0.3, Clear = 0.18 },
			{ X = 106, Y = 126, W = 188, H = 21, Round = 0.5, Clear = 0.2 },
			{ X = 135, Y = -1, W = 130, H = 130, Round = 0.5, Clear = 0 },
			{ X = 141, Y = 5, W = 118, H = 118, Round = 0.5, Clear = 0, Face = true },
		},
		Rev = {
			Track = { arc(200, 64, 56, 135, 405) },
			Width = 3,
			Fill = false,
			Needle = { W = 4, H = 28, In = 13 },
			Marks = { Length = 7, In = 5, Numbers = 16, Size = 12 },
		},
		Speed = { Track = { line(274, 36, 376, 36) }, Width = 4, Fill = true },
		Damage = { line(26, 36, 126, 36) },
		Gear = box(174, 42, 52, 46),
		RpmUnit = box(24, 44, 40, 11),
		Rpm = box(24, 52, 104, 26),
		Value = box(272, 41, 78, 46),
		Unit = box(350, 70, 30, 13),
		Modes = { X = 24, Y = 78, Step = 26 },
		Lights = { X = 277, Y = 93, Step = 10.8, W = 7.5, H = 5 },
	},
	Hyper = {
		Font = font("Michroma"),
		Plates = {
			{ X = 10, Y = 8, W = 380, H = 112, Round = 0.5, Clear = 0.12 },
			{ X = 106, Y = 126, W = 188, H = 21, Round = 0.5, Clear = 0.2 },
		},
		Rev = {
			Track = {
				arc(66, 64, 50, 90, 270),
				line(66, 14, 334, 14),
				arc(334, 64, 50, 270, 450),
			},
			Width = 5,
			Fill = true,
		},
		Speed = { Track = { line(124, 108, 276, 108) }, Width = 4, Fill = true },
		Damage = { arc(66, 64, 38, 100, 420) },
		Gear = box(40, 42, 52, 44),
		RpmUnit = box(294, 34, 68, 9),
		Rpm = box(288, 45, 80, 20),
		Value = box(118, 36, 164, 52),
		Unit = box(170, 91, 60, 11),
		Modes = { X = 291.5, Y = 72, Step = 26 },
		Lights = { X = 140, Y = 27, Step = 13.4, W = 9, H = 4 },
		Centred = true,
	},
	Exotic = {
		Font = font("Sarpanch", Enum.FontWeight.Bold),
		Plates = {
			{ X = 94, Y = 38, W = 212, H = 84, Round = 0.3, Clear = 0.3 },
			{ X = 26, Y = 56, W = 54, H = 54, Round = 0.14, Clear = 0.12, Turn = 45, Edge = true },
			{ X = 320, Y = 56, W = 54, H = 54, Round = 0.14, Clear = 0.12, Turn = 45, Edge = true },
			{ X = 106, Y = 126, W = 188, H = 21, Round = 0.3, Clear = 0.2 },
		},
		Rev = { Track = { arc(200, 316, 290, 245, 295) }, Width = 3, Fill = false, Blocks = 30 },
		Speed = { Track = { line(124, 115, 276, 115) }, Width = 4, Fill = true },
		Damage = { line(100, 62, 100, 110) },
		Gear = box(31, 62, 44, 42),
		RpmUnit = box(322, 66, 50, 9),
		Rpm = box(319, 76, 56, 18),
		Value = box(122, 48, 112, 48),
		Unit = box(240, 48, 50, 13),
		Modes = { X = 236, Y = 70, Step = 22 },
		Lights = { X = 139.5, Y = 104, Step = 13.4, W = 9, H = 5 },
		Centred = true,
	},
} :: { [string]: Look }

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end
local INK = rgb(12, 13, 18)
local WHITE = rgb(255, 255, 255)

GaugeStyles.Default = { Look = "Street", Rev = rgb(255, 72, 112), Speed = rgb(184, 108, 255) } :: Colours

-- stylua: ignore
GaugeStyles.Cars = {
	TLS = { Look = "Street", Rev = rgb(255, 138, 56), Speed = rgb(255, 206, 92) },
	ElantisN = { Look = "Street", Rev = rgb(96, 190, 255), Speed = rgb(255, 96, 84) },
	CivixR = { Look = "Street", Rev = rgb(255, 66, 66), Speed = rgb(236, 240, 250) },
	KamriTRS = { Look = "Street", Rev = rgb(255, 72, 112), Speed = rgb(184, 108, 255) },
	NissonZed = { Look = "Street", Rev = rgb(255, 200, 50), Speed = rgb(72, 206, 255) },
	Suprema = { Look = "Street", Rev = rgb(80, 232, 186), Speed = rgb(150, 160, 255) },
	NissonGTX = { Look = "Street", Rev = rgb(150, 120, 255), Speed = rgb(84, 220, 255) },
	MercC3 = { Look = "German", Rev = rgb(255, 150, 70), Speed = rgb(255, 150, 70) },
	MercK63Coupe = { Look = "German", Rev = rgb(255, 214, 64), Speed = rgb(255, 214, 64) },
	AvdiS5 = { Look = "German", Rev = rgb(255, 70, 70), Speed = rgb(255, 70, 70) },
	AvdiRS3 = { Look = "German", Rev = rgb(120, 226, 80), Speed = rgb(120, 226, 80) },
	BmvM44 = { Look = "German", Rev = rgb(255, 128, 40), Speed = rgb(90, 180, 255) },
	BmvM3 = { Look = "German", Rev = rgb(255, 70, 84), Speed = rgb(70, 160, 255) },
	Porshe991 = { Look = "German", Rev = rgb(255, 235, 200), Speed = rgb(255, 235, 200) },
	Stallion = { Look = "Muscle", Rev = rgb(255, 120, 30), Speed = rgb(255, 190, 90) },
	Bastion = { Look = "Muscle", Rev = rgb(178, 204, 110), Speed = rgb(178, 204, 110) },
	CorvettZR1 = { Look = "Super", Rev = rgb(255, 72, 60), Speed = rgb(255, 72, 60), Face = rgb(236, 238, 242), OnFace = INK },
	AvdiR8 = { Look = "Super", Rev = rgb(255, 72, 72), Speed = rgb(226, 232, 244), Face = rgb(28, 31, 40), OnFace = WHITE },
	Hurricane = { Look = "Super", Rev = rgb(255, 140, 40), Speed = rgb(84, 196, 255), Face = rgb(24, 60, 92), OnFace = WHITE },
	Ferrara812 = { Look = "Super", Rev = rgb(224, 24, 32), Speed = rgb(255, 208, 40), Face = rgb(248, 200, 36), OnFace = INK },
	McLaronP1 = { Look = "Hyper", Rev = rgb(255, 140, 32), Speed = rgb(255, 196, 90) },
	Chyron = { Look = "Hyper", Rev = rgb(72, 168, 255), Speed = rgb(232, 240, 255) },
	AetherX01 = { Look = "Exotic", Rev = rgb(110, 236, 255), Speed = rgb(232, 246, 255) },
	HavocX02 = { Look = "Exotic", Rev = rgb(255, 106, 40), Speed = rgb(255, 190, 70) },
	NullX03 = { Look = "Exotic", Rev = rgb(176, 96, 255), Speed = rgb(255, 92, 214) },
	ChronosX04 = { Look = "Exotic", Rev = rgb(255, 204, 96), Speed = rgb(120, 240, 200) },
} :: { [string]: Colours }

function GaugeStyles.Get(vehicleId: any): (Look, Colours)
	local colours = GaugeStyles.Cars[vehicleId] or GaugeStyles.Default
	return GaugeStyles.Looks[colours.Look], colours
end

return GaugeStyles
