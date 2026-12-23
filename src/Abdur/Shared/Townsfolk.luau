--!strict
-- The look of the city's "townsfolk" (pedestrians who are not your friends): free catalog
-- items made by Roblox (creator 1, price 0), checked with the catalog API and
-- MarketplaceService:GetProductInfo on 2026-11-19. The pure picker runs under Lune for
-- testing. Nafis's Server/PedestrianTemplates turns a Look into a HumanoidDescription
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

-- Pair outerwear with matching denim and shoes. Avoid piling a full hairstyle
-- or a second hat on top of caps, braids and hairstyles with a built-in beanie.
local bottoms: { [number]: { number } } = {
	[607785314] = { 398633812, 382537569 },
	[398633584] = { 398633812, 398635338 },
	[144076358] = { 382538503, 382537569 },
	[382538059] = { 382537950, 382537806, 144076760 },
	[398635081] = { 398634487, 398633812 },
	[4047886060] = { 382538503, 398635338 },
	[4047884046] = { 382537569, 398635338 },
	[144076436] = { 398634487, 382537569 },
}
function Townsfolk.Pick(rng: Rng): Look
	local chance = Townsfolk.Chance
	local look: Look = {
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
	if look.hat then
		look.hair = nil
	end
	local matches = look.shirt and bottoms[look.shirt]
	if matches and look.pants then
		look.pants = pick(rng, matches)
	end
	return look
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

-- The following details exist only on local clones of generated residents.
-- Never dress a player's friends. Each accessory follows its actual R15 part,
-- with no update loop, extra animation tracks, shadows or collision geometry.
function Townsfolk.Style(model: Model, low: boolean, seat: string?)
	if model:GetAttribute("Townsfolk") ~= true or model:GetAttribute("StreetLook") then
		return
	end
	local torso = model:FindFirstChild("UpperTorso")
	if not torso or not torso:IsA("BasePart") then
		return
	end
	local index = tonumber(model.Name:match("_(%d+)$")) or 1
	local profiles = { "Courier", "Sling", "Scarf", "Sport" }
	local look = profiles[(index - 1) % #profiles + 1]
	if seat == "Bouncer" then
		look = "Security"
	elseif seat == "Seat" and look == "Courier" then
		look = "Sling"
	end
	model:SetAttribute("StreetLook", look)
	local ink = Color3.fromRGB(28, 32, 44)
	local white = Color3.fromRGB(231, 239, 243)
	local palette = {
		Color3.fromRGB(243, 128, 55),
		Color3.fromRGB(69, 154, 166),
		Color3.fromRGB(181, 53, 71),
		Color3.fromRGB(224, 174, 65),
		Color3.fromRGB(104, 121, 210),
		Color3.fromRGB(78, 145, 109),
	}
	local tint = palette[(index + math.floor(index / 4)) % #palette + 1]
	local function trim(part: BasePart, name: string, size: Vector3, pose: CFrame, color: Color3)
		local a = Instance.new("Part")
		a.Name = name
		a.Size = size
		a.Color = color
		a.Material = Enum.Material.SmoothPlastic
		a.Anchored = false
		a.Massless = true
		a.CanCollide, a.CanQuery, a.CanTouch, a.CastShadow = false, false, false, false
		a.CFrame = part.CFrame * pose
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = part, a
		weld.Parent = a
		a.Parent = model
		return a
	end
	-- Keep a recognizable silhouette even when catalog accessories fail.
	local head = model:FindFirstChild("Head")
	local hair = false
	for _, item in model:GetChildren() do
		if
			item:IsA("Accessory")
			and (
				item.AccessoryType == Enum.AccessoryType.Hat
				or item.AccessoryType == Enum.AccessoryType.Hair
				or item:FindFirstChild("HairAttachment", true)
				or item:FindFirstChild("HatAttachment", true)
			)
		then
			hair = true
			break
		end
	end
	if head and head:IsA("BasePart") and not hair then
		local h = head.Size
		trim(head, "Knit", h * Vector3.new(1.06, 0.65, 1.06), CFrame.new(0, h.Y * 0.34, 0), tint).Shape =
			Enum.PartType.Ball
		trim(
			head,
			"KnitFold",
			h * Vector3.new(0.17, 1.055, 1.055),
			CFrame.new(0, h.Y * 0.286, 0) * CFrame.Angles(0, 0, math.pi / 2),
			tint:Lerp(ink, 0.3)
		).Shape =
			Enum.PartType.Cylinder
	end
	local s = torso.Size
	local function detail(
		name: string,
		x: number,
		y: number,
		z: number,
		w: number,
		h: number,
		d: number,
		color: Color3,
		degrees: number?
	)
		trim(
			torso,
			name,
			s * Vector3.new(w, h, d),
			CFrame.new(s.X * x, s.Y * y, s.Z * z) * CFrame.Angles(0, 0, math.rad(degrees or 0)),
			color
		)
	end
	if look == "Courier" then
		detail("Pack", 0, 0.02, 0.64, 0.67, 0.91, 0.36, ink)
		detail("CargoPocket", 0, -0.1, 0.85, 0.55, 0.42, 0.15, tint)
		for _, sign in { -1, 1 } do
			detail("Strap", 0.297 * sign, 0.03, -0.49, 0.075, 0.9, 0.1, ink, -sign * 4)
			if not low then
				detail("Reflector", 0.304 * sign, 0.16, -0.55, 0.071, 0.099, 0.035, tint, -sign * 4)
			end
		end
		if not low then
			detail("Zip", 0, 0.045, 0.93, 0.52, 0.04, 0.03, white)
		end
	elseif look == "Sling" then
		detail("Crossbody", 0, 0.05, -0.5, 0.076, 1.12, 0.09, ink, -40)
		detail("Pouch", -0.11, -0.1, -0.611, 0.49, 0.3, 0.21, ink, 11)
		detail("Zip", -0.11, -0.06, -0.72, 0.413, 0.034, 0.03, tint, 11)
		if not low then
			detail("Pull", 0.047, -0.05, -0.75, 0.025, 0.102, 0.02, white)
		end
	elseif look == "Scarf" then
		detail("Scarf", 0, 0.407, 0, 0.76, 0.206, 1.134, tint)
		detail("Drape", -0.19, 0.085, -0.563, 0.206, 0.65, 0.16, tint, -9)
		if not low then
			detail("Hem", -0.216, -0.15, -0.65, 0.207, 0.056, 0.02, white, -9)
		end
	else
		local upper = model:FindFirstChild("RightUpperArm")
		if upper and upper:IsA("BasePart") then
			local band = if look == "Security" then Color3.fromRGB(243, 210, 56) else tint
			trim(
				upper,
				"Band",
				upper.Size * Vector3.new(1.06, 0.24, 1.06),
				CFrame.new(0, -upper.Size.Y * 0.1, 0),
				band
			)
		end
		local arm = model:FindFirstChild("LeftLowerArm")
		if arm and arm:IsA("BasePart") then
			local y = -arm.Size.Y * 0.29
			trim(arm, "Watch", arm.Size * Vector3.new(1.05, 0.195, 1.05), CFrame.new(0, y, 0), ink)
			if not low then
				trim(arm, "Dial", Vector3.new(0.06, 0.24, 0.238), CFrame.new(-arm.Size.X * 0.53, y, 0), white)
			end
		end
	end
end

return Townsfolk
