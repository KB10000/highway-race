-- Client-side city dressing (Workspace.Nafis.City, built by tools/roblox/BuildCity):
--   * traffic light lamps follow Shared.SignalBoard (lit Neon vs dark glass),
--   * green highway exit signs and route shields get their text (SurfaceGuis),
--   * Times Square-style screens cycle made-up ads.
-- Works with streaming: everything is set up as tagged models stream in.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local SignalBoard = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SignalBoard"))

local LAMPS = {
	RedLamp = { state = "Red", on = Color3.fromRGB(255, 40, 30) },
	YellowLamp = { state = "Yellow", on = Color3.fromRGB(255, 180, 20) },
	GreenLamp = { state = "Green", on = Color3.fromRGB(40, 255, 120) },
}
local OFF = Color3.fromRGB(35, 35, 32)
local SIGN_WHITE = Color3.fromRGB(245, 245, 240)
local SIGN_FONT = Font.new("rbxasset://fonts/families/Arimo.json", Enum.FontWeight.Bold)

-- ------------------------------------------------------------------ traffic lights

local function setupLight(model: Instance)
	local group = model:GetAttribute("SignalGroup")
	if type(group) ~= "string" then
		return
	end
	local function refresh()
		local state = SignalBoard.Get(group)
		for name, lamp in LAMPS do
			local part = model:FindFirstChild(name, true)
			if part and part:IsA("BasePart") then
				local lit = state == lamp.state
				part.Material = if lit then Enum.Material.Neon else Enum.Material.Glass
				part.Color = if lit then lamp.on else OFF
			end
		end
	end
	refresh()
	local disconnect = SignalBoard.Observe(group, refresh)
	model.AncestryChanged:Connect(function()
		if not model:IsDescendantOf(workspace) then
			disconnect()
		end
	end)
end

-- ------------------------------------------------------------------ signs

local function addText(part: BasePart, text: string, ppm: number?)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Name = "SignText"
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = ppm or 20
		gui.LightInfluence = 0.6
		gui.MaxDistance = 1500
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(0.92, 0.86)
		label.Position = UDim2.fromScale(0.04, 0.07)
		label.BackgroundTransparency = 1
		label.TextColor3 = SIGN_WHITE
		label.FontFace = SIGN_FONT
		label.TextScaled = true
		label.Text = text
		label.Parent = gui
		gui.Parent = part
	end
end

local function setupExitSign(model: Instance)
	local left = model:FindFirstChild("SignLeft", true)
	local right = model:FindFirstChild("SignRight", true)
	local tab = model:FindFirstChild("ExitTab", true)
	if left and left:IsA("BasePart") then
		addText(left, tostring(model:GetAttribute("LeftText") or ""))
	end
	if right and right:IsA("BasePart") then
		addText(right, tostring(model:GetAttribute("RightText") or ""))
	end
	if tab and tab:IsA("BasePart") then
		addText(tab, `EXIT {model:GetAttribute("ExitNumber") or ""}`)
	end
end

local function setupShield(model: Instance)
	local face = model:FindFirstChild("ShieldFace", true)
	if face and face:IsA("BasePart") then
		addText(face, tostring(model:GetAttribute("Route") or "495"), 40)
	end
end

local function setupStreetSign(model: Instance)
	local avenue = model:FindFirstChild("BladeAvenue", true)
	local street = model:FindFirstChild("BladeStreet", true)
	if avenue and avenue:IsA("BasePart") then
		-- The blade's long side is Z: put text on its two big faces (Left/Right).
		for _, face in { Enum.NormalId.Left, Enum.NormalId.Right } do
			local gui = Instance.new("SurfaceGui")
			gui.Face = face
			gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			gui.PixelsPerStud = 40
			gui.MaxDistance = 250
			local label = Instance.new("TextLabel")
			label.Size = UDim2.fromScale(0.94, 0.8)
			label.Position = UDim2.fromScale(0.03, 0.1)
			label.BackgroundTransparency = 1
			label.TextColor3 = SIGN_WHITE
			label.FontFace = SIGN_FONT
			label.TextScaled = true
			label.Text = tostring(model:GetAttribute("AvenueName") or "")
			label.Parent = gui
			gui.Parent = avenue
		end
	end
	if street and street:IsA("BasePart") then
		addText(street, tostring(model:GetAttribute("StreetName") or ""), 40)
	end
end

-- ------------------------------------------------------------------ screens (made-up ads)

local ADS = {
	{ brand = "NOVA COLA", line = "Taste the city.", bg = Color3.fromRGB(200, 20, 30), fg = Color3.new(1, 1, 1) },
	{
		brand = "SKYLINE AIR",
		line = "Fly above the traffic.",
		bg = Color3.fromRGB(20, 70, 160),
		fg = Color3.new(1, 1, 1),
	},
	{
		brand = "PULSE",
		line = "The phone that keeps up.",
		bg = Color3.fromRGB(15, 15, 18),
		fg = Color3.fromRGB(80, 255, 200),
	},
	{
		brand = "ORBIT BURGER",
		line = "Open all night.",
		bg = Color3.fromRGB(255, 190, 30),
		fg = Color3.fromRGB(60, 20, 10),
	},
	{
		brand = "VELO TIRES",
		line = "Grip the night.",
		bg = Color3.fromRGB(30, 30, 30),
		fg = Color3.fromRGB(255, 120, 20),
	},
	{
		brand = "LUMEN TV",
		line = "Season 4 streaming now.",
		bg = Color3.fromRGB(90, 20, 140),
		fg = Color3.new(1, 1, 1),
	},
	{
		brand = "HARBOR BANK",
		line = "Your money, in motion.",
		bg = Color3.fromRGB(0, 90, 70),
		fg = Color3.new(1, 1, 1),
	},
	{
		brand = "I-495 RACE",
		line = "Cut up. Don't get caught.",
		bg = Color3.fromRGB(10, 10, 10),
		fg = Color3.fromRGB(255, 220, 0),
	},
}

local screens: { { label: TextLabel, sub: TextLabel, frame: Frame, offset: number } } = {}

local function setupScreen(part: BasePart, offset: number, fixedFace: Enum.NormalId?)
	local face = fixedFace or Enum.NormalId.Front
	-- Pick the face pointing most away from the building's centre (the visible side).
	local model = part:FindFirstAncestorOfClass("Model")
	if model and not fixedFace then
		local centre = model:GetPivot().Position
		local best = -math.huge
		for _, normal in Enum.NormalId:GetEnumItems() do
			local world = part.CFrame:VectorToWorldSpace(Vector3.FromNormalId(normal))
			-- Horizontal only: the pivot is at street level, so the height difference would
			-- otherwise pick the screen's top face.
			local outward = (part.Position - centre) * Vector3.new(1, 0, 1)
			local score = if outward.Magnitude > 0.01 then world:Dot(outward.Unit) else 0
			if score > best then
				best, face = score, normal
			end
		end
	end
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 12
	gui.LightInfluence = 0
	-- Was 2.5: with the night bloom, screens (and their white text) blew out to a white smear
	-- (Nafis + Abdur screenshot 2026-11-24). Still bright, NYC-style, but readable.
	gui.Brightness = 1.25
	gui.MaxDistance = 2500
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BorderSizePixel = 0
	frame.Parent = gui
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(0.9, 0.5)
	label.Position = UDim2.fromScale(0.05, 0.12)
	label.BackgroundTransparency = 1
	label.FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Heavy)
	label.TextScaled = true
	label.Parent = frame
	local sub = Instance.new("TextLabel")
	sub.Size = UDim2.fromScale(0.9, 0.22)
	sub.Position = UDim2.fromScale(0.05, 0.66)
	sub.BackgroundTransparency = 1
	sub.FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Medium)
	sub.TextScaled = true
	sub.Parent = frame
	gui.Parent = part
	table.insert(screens, { label = label, sub = sub, frame = frame, offset = offset })
end

-- Each screen keeps an ad AD_SECONDS and switches on its own clock (offset by its index), so
-- the screens around you never all change at once; the switch is a slow fade, not a jump.
-- (2026-11-24: every screen flipping together every 7 s read as a wall of flashes.)
local AD_SECONDS = 12
local FADE_SECONDS = 1.2
local function showAds()
	local now = os.clock()
	for _, screen in screens do
		if not screen.frame.Parent or not screen.frame.Parent.Parent then
			continue
		end
		local slot = math.floor((now + screen.offset * 2.7) / AD_SECONDS)
		local ad = ADS[(slot + screen.offset) % #ADS + 1]
		if screen.label.Text ~= ad.brand then
			screen.label.Text = ad.brand
			screen.sub.Text = ad.line
			local fade = TweenInfo.new(FADE_SECONDS, Enum.EasingStyle.Sine)
			TweenService:Create(screen.frame, fade, { BackgroundColor3 = ad.bg }):Play()
			TweenService:Create(screen.label, fade, { TextColor3 = ad.fg }):Play()
			TweenService:Create(screen.sub, fade, { TextColor3 = ad.fg }):Play()
		end
	end
end

local screenCount = 0
local function setupBuilding(part: Instance)
	if part:IsA("BasePart") and (part.Name:sub(1, 6) == "Screen" or part.Name == "Ticker") then
		screenCount += 1
		setupScreen(part, screenCount)
	end
end

-- ------------------------------------------------------------------ wiring

local function watch(tag: string, setup: (Instance) -> ())
	CollectionService:GetInstanceAddedSignal(tag):Connect(setup)
	for _, instance in CollectionService:GetTagged(tag) do
		task.spawn(setup, instance)
	end
end

watch("TrafficLight", setupLight)
watch("HighwaySign", setupExitSign)
watch("RouteShield", setupShield)
watch("StreetSign", setupStreetSign)
-- Roadside billboards: one ad face looking at the approaching traffic (the part's Front).
watch("Billboard", function(model)
	local face = model:FindFirstChild("ScreenFace", true)
	if face and face:IsA("BasePart") then
		screenCount += 1
		setupScreen(face, screenCount, Enum.NormalId.Front)
	end
end)

-- Screens live inside BillboardTower models (Workspace.Nafis.City.Buildings).
task.spawn(function()
	local root = workspace:WaitForChild("Nafis", 30)
	local city = root and root:WaitForChild("City", 30)
	local buildings = city and city:WaitForChild("Buildings", 30)
	if not buildings then
		return
	end
	for _, d in buildings:GetDescendants() do
		setupBuilding(d)
	end
	buildings.DescendantAdded:Connect(setupBuilding)
end)

while true do
	showAds()
	task.wait(1)
end
