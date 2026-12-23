--!strict
-- Every car's own gearbox (Abdur 2026-12-22: "for every car have their rightful stats and
-- numbers correct and gears"). Read by Nafis/Transmission (driving) and Client/Speedo (dials).
--   Ratios: gear 1..n. Boxes with two final drives (RS3, R8, Hurricane) are written as one
--           set of effective ratios against Final.
--   Tyre:   rolling diameter of the driven wheels, inches.
-- Gear top speeds come out of these like on the real car, so the upper gears of an 8, 9 or
-- 10-speed are overdrives and the car reaches its top speed a gear or more below them.
-- Idle / redline match CarConfig.StockSounds, so the dial and the engine note agree.

export type Kind = "DCT" | "Auto" | "Manual"
export type Box = {
	Kind: Kind,
	Idle: number,
	Redline: number,
	Final: number,
	Tyre: number,
	Ratios: { number },
}

local Gearboxes = {}

local ZF8 = { 5.25, 3.36, 2.17, 1.72, 1.32, 1.0, 0.82, 0.64 }
local SUV8 = { 4.71, 3.14, 2.1, 1.67, 1.29, 1.0, 0.84, 0.67 }
local GT7 = { 3.08, 2.19, 1.63, 1.29, 1.03, 0.84, 0.69 }

local function box(kind: Kind, idle: number, redline: number, final: number, tyre: number, ratios: { number }): Box
	return { Kind = kind, Idle = idle, Redline = redline, Final = final, Tyre = tyre, Ratios = ratios }
end

Gearboxes.Default = box("Auto", 750, 7000, 3.15, 26.6, ZF8)

-- stylua: ignore
Gearboxes.Cars = {
	TLS = box("Auto", 750, 6800, 4.17, 27.3, { 5.25, 3.27, 2.19, 1.6, 1.3, 1.0, 0.78, 0.65, 0.58, 0.52 }),
	ElantisN = box("DCT", 750, 6750, 5.02, 26.1, { 3.07, 1.92, 1.33, 1.02, 0.83, 0.7, 0.58, 0.5 }),
	CivixR = box("Manual", 800, 7000, 3.84, 26.2, { 3.63, 2.12, 1.53, 1.13, 0.91, 0.73 }),
	MercC3 = box("Auto", 650, 6200, 3.07, 25.9, { 4.38, 2.86, 1.92, 1.37, 1.0, 0.82, 0.73 }),
	AvdiRS3 = box("DCT", 750, 7000, 4.06, 25.6, { 3.56, 2.15, 1.43, 1.02, 0.79, 0.65, 0.54 }),
	AvdiS5 = box("DCT", 700, 6800, 3.88, 26.7, { 3.69, 2.15, 1.41, 1.03, 0.79, 0.63, 0.52 }),
	BmvM44 = box("Auto", 650, 7000, 2.81, 26.6, ZF8),
	BmvM3 = box("Auto", 700, 7200, 3.15, 26.7, { 5.0, 3.2, 2.14, 1.72, 1.31, 1.0, 0.82, 0.64 }),
	Suprema = box("Manual", 700, 6800, 3.46, 26.6, { 4.11, 2.32, 1.54, 1.18, 1.0, 0.85 }),
	KamriTRS = box("Auto", 650, 6600, 2.56, 26.5, { 5.52, 3.18, 2.05, 1.49, 1.24, 1.0, 0.8, 0.67 }),
	NissonZed = box("Manual", 700, 7000, 3.69, 26.9, { 3.79, 2.32, 1.62, 1.27, 1.0, 0.79 }),
	NissonGTX = box("DCT", 700, 7100, 3.7, 28, { 4.06, 2.3, 1.6, 1.25, 1.0, 0.8 }),
	Stallion = box("Manual", 650, 7500, 3.55, 27.5, { 3.66, 2.43, 1.69, 1.32, 1.0, 0.65 }),
	MercK63Coupe = box("DCT", 700, 7200, 3.06, 26.7, { 5.35, 3.24, 2.25, 1.64, 1.21, 1.0, 0.87, 0.72, 0.6 }),
	CorvettZR1 = box("DCT", 800, 8600, 5.56, 27.8, { 2.91, 1.76, 1.22, 0.88, 0.65, 0.51, 0.4, 0.33 }),
	Porshe991 = box("DCT", 750, 7500, 3.02, 28.4, { 4.89, 3.17, 2.15, 1.56, 1.18, 0.94, 0.76, 0.61 }),
	AvdiR8 = box("DCT", 900, 8700, 4.89, 27.9, { 3.13, 2.08, 1.51, 1.14, 0.9, 0.71, 0.53 }),
	Hurricane = box("DCT", 900, 8500, 4.89, 27.9, { 3.13, 2.08, 1.58, 1.24, 0.98, 0.79, 0.68 }),
	Ferrara812 = box("DCT", 900, 8900, 4.67, 28, GT7),
	McLaronP1 = box("DCT", 950, 8500, 3.6, 28, { 3.98, 2.61, 1.91, 1.48, 1.16, 0.91, 0.69 }),
	Chyron = box("DCT", 800, 6700, 2.88, 28.9, { 3.18, 2.26, 1.68, 1.29, 1.03, 0.86, 0.69 }),
	Bastion = box("Auto", 650, 6200, 3.9, 33, SUV8),
	-- Project EXOTIC: made-up cars, made-up boxes.
	AetherX01 = box("DCT", 950, 9500, 4.6, 28, GT7),
	ChronosX04 = box("DCT", 900, 9000, 3.6, 28, { 4.89, 3.17, 2.15, 1.56, 1.18, 0.94, 0.76, 0.61 }),
	NullX03 = box("DCT", 1000, 10000, 4.4, 28, { 3.1, 2.3, 1.78, 1.42, 1.16, 0.96, 0.8, 0.66 }),
	HavocX02 = box("Auto", 650, 7000, 3.9, 33, SUV8),
} :: { [string]: Box }

function Gearboxes.Get(vehicleId: any): Box
	return Gearboxes.Cars[vehicleId] or Gearboxes.Default
end

-- Road speed (mph) at the redline in `gear`.
function Gearboxes.TopMph(b: Box, gear: number): number
	return b.Redline * b.Tyre / (336.13 * b.Ratios[math.clamp(gear, 1, #b.Ratios)] * b.Final)
end

return Gearboxes
