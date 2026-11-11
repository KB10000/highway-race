--!strict
-- Open-highway dressing from the Blender roadside kit (Assets/Nafis/Roadside):
--   * SignGantry: overhead green signs over each carriageway, every ~2.2k studs, with
--     real distances to what's ahead ("HUDSON TUNNEL  1.4 mi" / "MANHATTAN  3 mi").
--     Tagged "HighwaySign" with LeftText / RightText, so Client/CitySigns writes them.
--   * Billboard: roadside ad boards on alternating sides; tagged "Billboard" with a
--     "ScreenFace" part, so Client/CitySigns cycles the made-up ads on them.
--   * Overpass: road bridges across the whole highway.
-- Skips the city, the tunnel, slopes/viaduct, ramps and fuel stations. Runtime only;
-- nothing is built until the kit is imported. Everything is non-colliding except the
-- overpass supports outside the road (they stand beyond the barriers anyway).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CityLayout = require(ReplicatedStorage.Shared.CityLayout)
local Contract = require(ReplicatedStorage.Shared.Contract)
local Highway = Contract.Highway
local Units = Contract.Units

local STUDS_PER_MILE = 1609.344 / Units.METERS_PER_STUD
local TUNNEL_START, TUNNEL_END = 15000, 16200 -- Server/Tunnel
local FUEL = { 12500, 21500, 30500 } -- Server/FuelStations
local RAMP_FIRST, RAMP_SPACING = 1400, 2600 -- Server/JumpRamps

local function template(name: string): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local node = assets and assets:FindFirstChild("Nafis")
	node = node and node:FindFirstChild("Roadside")
	node = node and node:FindFirstChild(name)
	return if node and node:IsA("Model") then node else nil
end

local gantryT, billboardT, overpassT = template("SignGantry"), template("Billboard"), template("Overpass")
if not (gantryT and billboardT and overpassT) then
	return -- not imported yet
end

local root = workspace:WaitForChild("Nafis")
local folder = Instance.new("Folder")
folder.Name = "Roadside"
folder:SetAttribute("Owner", "Nafis")
folder.Parent = root

local LOOKS: { [string]: { color: Color3, material: Enum.Material } } = {
	Frame = { color = Color3.fromRGB(140, 145, 150), material = Enum.Material.Metal },
	SignLeft = { color = Color3.fromRGB(10, 92, 48), material = Enum.Material.SmoothPlastic },
	SignRight = { color = Color3.fromRGB(10, 92, 48), material = Enum.Material.SmoothPlastic },
	SignLeftBorder = { color = Color3.fromRGB(240, 240, 240), material = Enum.Material.SmoothPlastic },
	SignRightBorder = { color = Color3.fromRGB(240, 240, 240), material = Enum.Material.SmoothPlastic },
	Lamps = { color = Color3.fromRGB(255, 244, 220), material = Enum.Material.Neon },
	Pole = { color = Color3.fromRGB(120, 124, 130), material = Enum.Material.Metal },
	Back = { color = Color3.fromRGB(25, 25, 28), material = Enum.Material.SmoothPlastic },
	Face = { color = Color3.fromRGB(230, 230, 230), material = Enum.Material.SmoothPlastic },
	Catwalk = { color = Color3.fromRGB(160, 164, 170), material = Enum.Material.DiamondPlate },
	LampArms = { color = Color3.fromRGB(120, 124, 130), material = Enum.Material.Metal },
	Deck = { color = Color3.fromRGB(128, 127, 122), material = Enum.Material.Concrete },
	Supports = { color = Color3.fromRGB(122, 121, 116), material = Enum.Material.Concrete },
	Parapets = { color = Color3.fromRGB(135, 134, 128), material = Enum.Material.Concrete },
	Railing = { color = Color3.fromRGB(170, 174, 180), material = Enum.Material.Metal },
}

local function finish(model: Model, collide: boolean)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = collide
			part.CanQuery = collide
			local look = LOOKS[part.Name]
			if look then
				part.Color = look.color
				part.Material = look.material
			end
		end
	end
end

local function at(along: number, lateral: number): Vector3
	return Highway.Origin
		+ Highway.Direction * along
		+ Highway.GetRight() * lateral
		+ Highway.Up * Highway.GetElevation(along)
end

local function clearAt(along: number): boolean
	if along > CityLayout.Start - 700 and along < CityLayout.End + 700 then
		return false
	end
	if along > TUNNEL_START - 350 and along < TUNNEL_END + 350 then
		return false
	end
	for _, a in FUEL do
		if math.abs(along - a) < 450 then
			return false
		end
	end
	local k = math.floor((along - RAMP_FIRST) / RAMP_SPACING + 0.5)
	if math.abs(along - (RAMP_FIRST + k * RAMP_SPACING)) < 300 then
		return false
	end
	return Highway.GetElevation(along - 60) == 0 and Highway.GetElevation(along + 60) == 0
end

-- Remove scenery standing where a model goes.
local function clearScenery(along: number, fromLateral: number, toLateral: number, halfLength: number)
	for _, model in root:GetDescendants() do
		if
			model:IsA("Model")
			and (model.Name == "PineTree" or model.Name == "OakTree" or model.Name == "LightPole")
			and model.Parent ~= folder
		then
			local position = model:GetPivot().Position
			local lateral = Highway.GetLateralOffset(position)
			if
				math.abs(Highway.GetDistanceAlong(position) - along) < halfLength
				and lateral > fromLateral
				and lateral < toLateral
			then
				model.Parent = nil
			end
		end
	end
end

local function miles(studs: number): string
	local m = studs / STUDS_PER_MILE
	return if m < 0.95 then string.format("%.1f mi", m) else `{math.floor(m + 0.5)} mi`
end

-- What a driver heading `dir` (+1 north / -1 south) at `along` sees ahead.
local function signText(along: number, dir: number): (string, string)
	if dir > 0 then
		if along < CityLayout.Start then
			return "MANHATTAN", `CITY EXITS  {miles(CityLayout.Start - along)}`
		elseif along < TUNNEL_START then
			return "HUDSON TUNNEL", miles(TUNNEL_START - along)
		elseif along < 21500 then
			return "FUEL  " .. miles(21500 - along), "UPSTATE  ↑"
		end
		return "UPSTATE", "KEEP RIGHT FOR FUEL"
	end
	if along > TUNNEL_END then
		return "HUDSON TUNNEL", miles(along - TUNNEL_END)
	elseif along > CityLayout.End then
		return "MANHATTAN", miles(along - CityLayout.End)
	end
	return "DOWNTOWN", "ALL LANES ↓"
end

local function face(model: Model, along: number, lateral: number, toward: Vector3)
	local position = at(along, lateral)
	model:PivotTo(CFrame.lookAt(position, position + toward))
end

local gantries, boards, bridges = 0, 0, 0

-- Sign gantries: each carriageway, staggered.
for along = 1000, Highway.WrapDistance - 600, 2200 do
	for _, south in { false, true } do
		local a = along + (if south then 1100 else 0)
		if a < Highway.WrapDistance - 600 and clearAt(a) then
			local dir = if south then -1 else 1
			local centre = if south then Highway.GetSouthboundOffset() else 0
			local gantry = gantryT:Clone()
			gantry.Name = "HighwaySignGantry"
			finish(gantry, false)
			-- Signs face oncoming drivers: against the direction of travel.
			face(gantry, a, centre, -Highway.Direction * dir)
			local left, right = signText(a, dir)
			gantry:SetAttribute("LeftText", left)
			gantry:SetAttribute("RightText", right)
			gantry.Parent = folder
			CollectionService:AddTag(gantry, "HighwaySign")
			gantries += 1
		end
	end
end

-- Billboards beyond the verge, alternating sides (outside the carriageways).
local side = 1
for along = 1700, Highway.WrapDistance - 600, 1900 do
	if clearAt(along) then
		local outer = Highway.GetRoadWidth() / 2 + Highway.ShoulderWidth + 34
		local lateral = if side > 0 then outer else Highway.GetSouthboundOffset() - outer
		clearScenery(along, lateral - 25, lateral + 25, 30)
		local board = billboardT:Clone()
		board.Name = "RoadsideBillboard"
		finish(board, false)
		-- Northbound-side boards face northbound drivers, southbound-side the other way.
		face(board, along, lateral, if side > 0 then -Highway.Direction else Highway.Direction)
		local screen = board:FindFirstChild("Face", true)
		if screen and screen:IsA("BasePart") then
			screen.Name = "ScreenFace"
		end
		board.Parent = folder
		CollectionService:AddTag(board, "Billboard")
		boards += 1
		side = -side
	end
end

-- Overpasses across both carriageways.
for _, along in { 19000, 26000, 34500 } do
	if clearAt(along) then
		local median = Highway.GetSouthboundOffset() / 2
		clearScenery(along, median - 100, median + 100, 25)
		local bridge = overpassT:Clone()
		bridge.Name = "Overpass"
		finish(bridge, false)
		face(bridge, along, median, Highway.Direction)
		bridge.Parent = folder
		bridges += 1
	end
end

folder:SetAttribute("Gantries", gantries)
folder:SetAttribute("Billboards", boards)
folder:SetAttribute("Overpasses", bridges)
