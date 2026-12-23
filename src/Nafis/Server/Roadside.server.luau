--!strict
-- Open-highway dressing from the Blender roadside kit (Assets/Nafis/Roadside):
--   * live distance text ("HUDSON TUNNEL  1.4 mi") on the map's existing sign gantries,
--   * Billboard: roadside ad boards on alternating sides; tagged "Billboard" with a
--     "ScreenFace" part, so Client/CitySigns cycles the made-up ads on them.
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
local MapPlan = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("MapPlan"))
local TUNNEL_START, TUNNEL_END = MapPlan.Tunnel[1], MapPlan.Tunnel[2] -- Server/Tunnel
local FUEL = MapPlan.FuelAlongs -- Server/FuelStations
local RAMP_FIRST, RAMP_SPACING = 1400, 2600 -- Server/JumpRamps

local function template(name: string): Model?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local node = assets and assets:FindFirstChild("Nafis")
	node = node and node:FindFirstChild("Roadside")
	node = node and node:FindFirstChild(name)
	return if node and node:IsA("Model") then node else nil
end

local billboardT = template("Billboard")
if not billboardT then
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
	return Highway.Point(along, lateral)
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
	if MapPlan.NearExit(along, 1100) then
		return false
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
		elseif along < FUEL[2] then
			return "FUEL  " .. miles(FUEL[2] - along), "UPSTATE  ↑"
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

local gantries, boards = 0, 0

-- Sign gantries: the highway map already has a Blender gantry over each carriageway
-- every ~2k studs (Workspace.Nafis.Map, blank "Sign" boards), so instead of adding more,
-- write live distances onto those boards ("HUDSON TUNNEL  1.4 mi").
local map = root:FindFirstChild("Map")
for _, gantry in if map then map:GetDescendants() else {} do
	if not gantry:IsA("Model") or gantry.Name ~= "SignGantry" then
		continue
	end
	local board = gantry:FindFirstChild("Sign", true)
	if not board or not board:IsA("BasePart") then
		continue
	end
	local position = gantry:GetPivot().Position
	local along = Highway.GetDistanceAlong(position)
	local south = Highway.GetLateralOffset(position) < Highway.GetSouthboundOffset() / 2
	local top, bottom = signText(along, if south then -1 else 1)
	-- Text on both faces (2026-12-16: Abdur saw the boards blank from the driver's side; the
	-- single-face pick chose the far side on some boards). Either way you drive under it, it reads.
	for _, side in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Name = "DistanceText"
		gui.Face = side
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 24
		gui.LightInfluence = 0.3
		gui.MaxDistance = 1250
		-- One 52-stud mesh contains TWO separate 24-stud signs, with open air
		-- between them. Keep each label completely inside its own board.
		local function line(copy: string, x: number, y: number, h: number, color: Color3)
			local label = Instance.new("TextLabel")
			label.BackgroundTransparency = 1
			label.Position = UDim2.fromScale(x, y)
			label.Size = UDim2.fromScale(0.405, h)
			label.FontFace = Font.new("rbxasset://fonts/families/Arimo.json", Enum.FontWeight.Bold)
			label.Text = copy
			label.TextColor3 = color
			label.TextScaled = true
			label.Parent = gui
		end
		local white = Color3.fromRGB(247,250,244)
		local yellow = Color3.fromRGB(255,224,125)
		line(top, 0.028, 0.085, 0.385, white)
		line(bottom, 0.028, 0.545, 0.32, white)
		local tunnel = top == "HUDSON TUNNEL"
		local city = top=="MANHATTAN" or top=="DOWNTOWN"
		line(if tunnel then "SAFETY" elseif city then "CITY ROUTE" else "UPSTATE", 0.567, 0.085, 0.358, yellow)
		line(if tunnel then "LIGHTS ON" elseif city then "ALL LANES" else "KEEP RIGHT", 0.567, 0.545, 0.32, white)
		gui.Parent = board
	end
	gantries += 1
end

-- Billboards beyond the verge, alternating sides (outside the carriageways).
local side = 1
for along = 1700, Highway.LoopLength - 600, 1900 do
	if clearAt(along) then
		local outer = Highway.GetRoadWidth() / 2 + Highway.ShoulderWidth + 34
		local lateral = if side > 0 then outer else Highway.GetSouthboundOffset() - outer
		clearScenery(along, lateral - 25, lateral + 25, 30)
		local board = billboardT:Clone()
		board.Name = "RoadsideBillboard"
		finish(board, false)
		-- Northbound-side boards face northbound drivers, southbound-side the other way.
		face(board, along, lateral, if side > 0 then -Highway.DirectionAt(along) else Highway.DirectionAt(along))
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

-- Overpasses: the map already has seven (Workspace.Nafis.Map), so none are added here.

folder:SetAttribute("GantriesLabelled", gantries)
folder:SetAttribute("Billboards", boards)
