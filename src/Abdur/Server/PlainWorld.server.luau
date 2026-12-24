--!strict
-- No loud lettering in the world (Abdur 2026-12-24: "anything that looks out of place with big
-- bold texts must be removed ... highway signs, street signs, shop signs and buildings").
-- Runs once, after the map is built: the builders still place their signs, because the doors read
-- them to know which room is inside, and then this takes them away. To bring a kind back, set its
-- line in REMOVE to false.

local REMOVE = {
	ShopSigns = true, -- names and painted words on the district buildings
	TowerStrips = true, -- the headline strip under each Times Square screen
	StreetSigns = true, -- street names on poles
	HighwaySigns = true, -- green gantries and exit boards
	TunnelName = true,
	TuneShopExtras = true, -- TUNE, OPEN, DRIVE-IN; the shop's own name stays
}
local SHOP_WORDS = { TUNE = true, OPEN = true, ["DRIVE-IN"] = true, ["TUNE ZONE"] = true }

local count = 0
local function remove(item: Instance)
	count += 1
	item:Destroy()
end

-- Every item in `root` that `test` accepts, without holding the server up.
local function each(root: Instance?, test: (Instance) -> boolean, act: (Instance) -> ())
	if not root then
		return
	end
	local found = {}
	for i, d in root:GetDescendants() do
		if test(d) then
			table.insert(found, d)
		end
		if i % 8000 == 0 then
			task.wait()
		end
	end
	for i, d in found do
		if d.Parent then
			act(d)
		end
		if i % 300 == 0 then
			task.wait()
		end
	end
end

local function named(name: string): (Instance) -> boolean
	return function(d)
		return d.Name == name and d:IsA("Model")
	end
end

local function words(gui: Instance): string
	local label = gui:FindFirstChildWhichIsA("TextLabel", true)
	return if label then label.Text else ""
end

local function isSurfaceGui(d: Instance): boolean
	return d:IsA("SurfaceGui")
end

-- A tall pole that only held the sign up goes with it.
local function removeWithPole(board: BasePart)
	local lot = board.Parent
	for _, p in if lot then lot:GetChildren() else {} do
		if p:IsA("BasePart") and p ~= board and p.Size.Y > 15 and math.max(p.Size.X, p.Size.Z) <= 2 then
			local apart = (p.Position - board.Position) * Vector3.new(1, 0, 1)
			if apart.Magnitude < 3 then
				remove(p)
			end
		end
	end
	remove(board)
end

local function districtSign(gui: Instance)
	local board = gui.Parent
	local text = words(gui)
	if not board or not board:IsA("BasePart") or text == "" then
		return -- a neon bar without words is decoration
	end
	local shop: Instance? = board
	while shop and not string.find(shop.Name, "^TuneGarage") do
		shop = shop.Parent
	end
	if not shop then
		removeWithPole(board)
	elseif REMOVE.TuneShopExtras then
		local plain = string.gsub(text, "\n", "")
		if string.find(plain, "TYRES", 1, true) or SHOP_WORDS[plain] then
			-- the glass and the zone paint stay, only a plate made for the word goes
			if plain == "OPEN" or plain == "TUNE ZONE" then
				remove(gui)
			else
				remove(board)
			end
		end
	end
end

-- The strip sits in a black frame that is one mesh with the other frames, so a band of plain
-- wall covers it, a little proud of the frame.
local function stripToWall(tower: Instance)
	local strip = tower:FindFirstChild("Ticker")
	local wall = tower:FindFirstChild("Body")
	if not (strip and wall and strip:IsA("BasePart") and wall:IsA("BasePart")) then
		return
	end
	local at = wall.CFrame:PointToObjectSpace(strip.Position)
	local band = Instance.new("Part")
	band.Name = "WallBand"
	band.Anchored = true
	band.CanTouch = false
	band.CanCollide = strip.CanCollide
	band.CollisionGroup = strip.CollisionGroup
	band.Material = wall.Material
	band.MaterialVariant = wall.MaterialVariant
	band.Color = wall.Color
	local out = math.sign(at.Z)
	band.Size = Vector3.new(wall.Size.X + 0.2, strip.Size.Y * 1.36, 2)
	band.CFrame = wall.CFrame * CFrame.new(0, at.Y, at.Z - out * 0.55)
	band.Parent = tower
	remove(strip)
end

local function sweep()
	local abdur, nafis = workspace:FindFirstChild("Abdur"), workspace:FindFirstChild("Nafis")
	if not abdur or not nafis then
		return
	end
	local city = nafis:FindFirstChild("City")
	if REMOVE.ShopSigns then
		each(abdur:FindFirstChild("Districts"), isSurfaceGui, districtSign)
	end
	if REMOVE.StreetSigns then
		each(city, named("StreetSign"), remove)
		each(abdur:FindFirstChild("Streets"), function(d)
			return d.Name == "StreetSign" or d.Name == "SignPost"
		end, remove)
	end
	if REMOVE.HighwaySigns then
		each(nafis:FindFirstChild("Map"), named("SignGantry"), remove)
		each(nafis:FindFirstChild("Interchanges"), function(d)
			return string.find(d.Name, "^ExitSign") ~= nil
		end, remove)
	end
	if REMOVE.TowerStrips then
		each(city, named("BillboardTower"), stripToWall)
	end
	if REMOVE.TunnelName then
		each(nafis:FindFirstChild("Tunnel"), isSurfaceGui, remove)
	end
end

local abdur = workspace:WaitForChild("Abdur")
while not (abdur:GetAttribute("MapReady") and abdur:GetAttribute("DistrictsReady")) do
	task.wait(1)
end
task.wait(3)
sweep()
print(`[PlainWorld] took {count} signs out of the world`)
task.wait(30) -- anything a slow builder added since
sweep()
