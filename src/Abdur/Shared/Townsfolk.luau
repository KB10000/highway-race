--!strict
-- The look of the city's "townsfolk" (pedestrians who are not your friends): free catalog
-- items made by Roblox (creator 1, price 0), checked with the catalog API and
-- MarketplaceService:GetProductInfo on 2026-11-19. Pure data + a pure picker so Lune can
-- test it; Nafis's Server/PedestrianTemplates turns a Look into a HumanoidDescription
-- and a rig with Players:CreateHumanoidModelFromDescription.

export type Rng = {
	NextInteger: (self: any, min: number, max: number) -> number,
	NextNumber: (self: any, min: number, max: number) -> number,
}

export type Look = {
	skin: { number },
	torso: { number },
	legs: { number },
	face: number?,
	hair: number?,
	hat: number?,
	faceAccessory: number?,
	neck: number?,
	shirt: number?,
	pants: number?,
	height: number,
	width: number,
	depth: number,
	head: number,
	proportion: number,
	bodyType: number,
}

local Townsfolk = {}

-- How many townsfolk rigs the server builds once at start (shared by every player).
Townsfolk.Count = 36
-- Rigs built per batch before yielding a frame.
Townsfolk.BatchSize = 3

Townsfolk.SkinTones = {
	{ 255, 224, 196 },
	{ 245, 205, 170 },
	{ 234, 184, 146 },
	{ 215, 160, 120 },
	{ 198, 134, 94 },
	{ 170, 110, 75 },
	{ 141, 85, 54 },
	{ 115, 70, 45 },
	{ 94, 60, 40 },
	{ 70, 45, 30 },
}

-- Plain body colours used when a rig gets no shirt / pants.
Townsfolk.ClothColours = {
	{ 30, 34, 45 },
	{ 110, 30, 35 },
	{ 60, 70, 60 },
	{ 200, 195, 185 },
	{ 40, 60, 110 },
	{ 150, 110, 70 },
	{ 90, 90, 95 },
	{ 180, 140, 60 },
}

Townsfolk.Faces = {
	144075659, -- Smile
	7699174, -- Silly Fun
	7074786, -- Check It
	86487700, -- Man Face
	209995366, -- Joyful Smile
	10907551, -- Dizzy Face
	7317773, -- :-o
	8329679, -- Stitchface
	25166274, -- Squiggle Mouth
}

Townsfolk.Hair = {
	63690008, -- Pal Hair
	62234425, -- Brown Hair
	376548738, -- Brown Charmer Hair
	376524487, -- Blonde Spiked Hair
	376526888, -- Straight Blonde Hair
	376527350, -- Black Ponytail
	451221329, -- True Blue Hair
	2956239660, -- Belle Of Belfast Long Red Hair
	1103003368, -- Orange Beanie with Black Hair
	7193454569, -- Braided Hair - Black
	7193455510, -- Braided Hair - Red
	9244148336, -- Braided Hair - Blonde
	9244150641, -- Braided Hair - Cool Brown
	9243992729, -- Short and Sleek - Black
	6993758617, -- Short and Sleek - Brown
	7193405096, -- Curly Fade - Black
	9244010432, -- Curly Fade - Brown
	7193450455, -- Curly Afro - Black
	7193451306, -- Curly Afro - Cool Brown
	9244111257, -- Wavy Middle Part - Black
	7193448258, -- Wavy Middle Part - Brown
	7193437847, -- Medium Middle Part - Brown
	9174353649, -- Surfer - Black
	6993754725, -- Straight Bangs - Black
	7193449810, -- Straight Bangs - Brown
	7193442167, -- Pony Tail - Black
	9244097555, -- Pony Tail - Brown
	9243976603, -- Short Fringe - Brown
	9244137452, -- Short Curls - Cool Brown
	9244060144, -- Top Knot - Brown
	9244070571, -- Sideswept Dreads - Brown
}

Townsfolk.Hats = {
	607702162, -- Roblox Baseball Cap
	417457461, -- ROBLOX 'R' Baseball Cap
	48474313, -- Red Roblox Cap
	2646473721, -- Roblox Visor
	3403874988, -- The Encierro Cap
	4047554959, -- International Fedora - Brazil
	3033910400, -- International Fedora - Germany
	4324158403, -- International Fedora - Japan
	4489239608, -- International Fedora - United Kingdom
	3409612660, -- International Fedora - USA
}

Townsfolk.FaceAccessories = {
	376527500, -- Orange Shades
	376526673, -- Stylish Aviators
}

Townsfolk.NeckAccessories = {
	376527115, -- Jade Necklace with Shell Pendant
}

Townsfolk.Shirts = {
	607785314, -- ROBLOX Jacket
	3670737444, -- Roblox Shirt - Simple Pattern
	398633584, -- Denim Jacket with White Hoodie
	144076358, -- Blue and Black Motorcycle Shirt
	382538059, -- Green Jersey
	398635081, -- Blue Plaid Shirt
	398634295, -- Pastel Starburst Top with Gray Jacket
	4047886060, -- Purple and Teal Top
	4047884939, -- My Favorite Pizza Shirt
	4047884046, -- Guitar Tee with Black Jacket
	144076436, -- Grey Striped Shirt with Denim Jacket
	382537702, -- Teal Shirt
	382537085, -- I <3 Pizza Shirt
}

Townsfolk.Pants = {
	398633812, -- Black Jeans with White Shoes
	398635338, -- Ripped Skater Pants
	398634487, -- Beautiful You Jeans
	144076760, -- Dark Green Jeans
	382538503, -- Black Jeans with Sneakers
	382537569, -- Black Jeans
	382537950, -- Jean Shorts with White Shoes
	382537806, -- Jean Shorts
}

-- Chances (0..1) of each optional piece.
Townsfolk.Chance = {
	hair = 0.9,
	hat = 0.25,
	faceAccessory = 0.15,
	neck = 0.08,
	shirt = 0.85,
	pants = 0.9,
}

local function pick<T>(rng: Rng, list: { T }): T
	return list[rng:NextInteger(1, #list)]
end

local function maybe(rng: Rng, chance: number, list: { number }): number?
	if #list > 0 and rng:NextNumber(0, 1) < chance then
		return pick(rng, list)
	end
	return nil
end

-- One random townsperson. Hats replace the hair less often than they sit on it.
function Townsfolk.Pick(rng: Rng): Look
	local chance = Townsfolk.Chance
	return {
		skin = pick(rng, Townsfolk.SkinTones),
		torso = pick(rng, Townsfolk.ClothColours),
		legs = pick(rng, Townsfolk.ClothColours),
		face = pick(rng, Townsfolk.Faces),
		hair = maybe(rng, chance.hair, Townsfolk.Hair),
		hat = maybe(rng, chance.hat, Townsfolk.Hats),
		faceAccessory = maybe(rng, chance.faceAccessory, Townsfolk.FaceAccessories),
		neck = maybe(rng, chance.neck, Townsfolk.NeckAccessories),
		shirt = maybe(rng, chance.shirt, Townsfolk.Shirts),
		pants = maybe(rng, chance.pants, Townsfolk.Pants),
		height = rng:NextNumber(0.9, 1.08),
		width = rng:NextNumber(0.82, 1.05),
		depth = rng:NextNumber(0.9, 1.02),
		head = rng:NextNumber(0.94, 1.04),
		proportion = rng:NextNumber(0, 1),
		bodyType = rng:NextNumber(0, 0.4),
	}
end

-- The same look minus catalog items, for when an asset fails to load.
function Townsfolk.Plain(look: Look): Look
	local plain = table.clone(look)
	plain.face, plain.hair, plain.hat, plain.faceAccessory, plain.neck = nil, nil, nil, nil, nil
	plain.shirt, plain.pants = nil, nil
	return plain
end

-- Every catalog id, for validation.
function Townsfolk.AllIds(): { number }
	local ids = {}
	for _, list in { Townsfolk.Faces, Townsfolk.Hair, Townsfolk.Hats, Townsfolk.FaceAccessories } do
		table.move(list, 1, #list, #ids + 1, ids)
	end
	for _, list in { Townsfolk.NeckAccessories, Townsfolk.Shirts, Townsfolk.Pants } do
		table.move(list, 1, #list, #ids + 1, ids)
	end
	return ids
end

return Townsfolk
