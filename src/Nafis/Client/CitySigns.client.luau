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

type Screen = { gui: SurfaceGui, label: TextLabel, sub: TextLabel, frame: Frame, offset: number, ticker: boolean }
local screens: { [BasePart]: Screen } = {}
local AD_SECONDS = 12
local fade = TweenInfo.new(1.2, Enum.EasingStyle.Sine)

-- A tower, or both sides of a roadside board, cycle together. Using position keeps
-- the schedule stable when the same structure streams back into view.
local function phase(position: Vector3): number
	return (math.round(position.X) * 31 + math.round(position.Z) * 17) % 131
end

local function updateScreen(screen: Screen, now: number, initial: boolean)
	local slot = math.floor((now + screen.offset * 2.7) / AD_SECONDS)
	local ad = ADS[(slot + screen.offset) % #ADS + 1]
	local title = if screen.ticker then ad.line else ad.brand
	if not initial and screen.label.Text == title then
		return
	end
	screen.label.Text = title
	screen.sub.Text = ad.line
	if initial then
		-- Finish the first frame before the GUI is visible. Never fade from default white.
		screen.frame.BackgroundColor3 = ad.bg
		screen.label.TextColor3 = ad.fg
		screen.sub.TextColor3 = ad.fg
	else
		TweenService:Create(screen.frame, fade, { BackgroundColor3 = ad.bg }):Play()
		TweenService:Create(screen.label, fade, { TextColor3 = ad.fg }):Play()
		if screen.sub.Visible then
			TweenService:Create(screen.sub, fade, { TextColor3 = ad.fg }):Play()
		end
	end
end

local function setupScreen(part: BasePart, offset: number, outward: Vector3)
	local previous = screens[part]
	if previous and previous.gui.Parent == part then
		return
	end
	local old = part:FindFirstChild("CityAd")
	if old and old:IsA("SurfaceGui") then
		old:Destroy()
	end
	-- Use the broad, outward side even if the mesh was rotated on import.
	local face = Enum.NormalId.Front
	local best = -math.huge
	local size = part.Size
	for _, normal in Enum.NormalId:GetEnumItems() do
		local axis = Vector3.FromNormalId(normal)
		local world = part.CFrame:VectorToWorldSpace(axis)
		local score = world:Dot(outward) / math.abs(size:Dot(axis))
		if score > best then
			best, face = score, normal
		end
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "CityAd"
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
	local ticker = part.Name == "Ticker"
	if ticker or part.Name == "ScreenFront" then
		-- On the main display, the ticker directly below carries the slogan.
		sub.Visible = false
		label.Size = UDim2.fromScale(0.90, 0.75)
		label.Position = UDim2.fromScale(0.05, 0.125)
	end
	local screen = { gui = gui, label = label, sub = sub, frame = frame, offset = offset, ticker = ticker }
	updateScreen(screen, workspace:GetServerTimeNow(), true)
	screens[part] = screen
	gui.Parent = part
end

local function showAds()
	local now = workspace:GetServerTimeNow()
	for part, screen in screens do
		if not part:IsDescendantOf(workspace) or screen.gui.Parent ~= part then
			screens[part] = nil
			screen.gui:Destroy()
		else
			updateScreen(screen, now, false)
		end
	end
end

-- ScreenFrames is one backing mesh spanning several panels. Rendering an ad
-- across its bounding box covers the real displays and fights them at distance.
local panels = { ScreenFront = true, ScreenLeft = true, ScreenRight = true, Ticker = true }
local function setupBuilding(part: Instance)
	if not part:IsA("BasePart") or not panels[part.Name] then
		return
	end
	local tower = part:FindFirstAncestorOfClass("Model")
	if tower then
		local centre = tower:GetPivot().Position
		setupScreen(part, phase(centre), (part.Position - centre) * Vector3.new(1, 0, 1))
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
-- The front sheet and thick back plate are separate. Use their actual positions
-- to pick the two exposed surfaces instead of assuming mesh Front faces traffic.
local pending: { [Instance]: RBXScriptConnection } = {}
local function stopWaiting(model: Instance)
	local connection = pending[model]
	if connection then
		connection:Disconnect()
		pending[model] = nil
	end
end

local function setupBoard(model: Instance)
	local front = model:FindFirstChild("ScreenFace", true)
	-- The city uses Frame. The open highway model calls the same plate Back.
	local back = model:FindFirstChild("Back", true) or model:FindFirstChild("Frame", true)
	if front and front:IsA("BasePart") and back and back:IsA("BasePart") then
		local offset = phase(front.Position)
		local outward = front.Position - back.Position
		setupScreen(front, offset, outward)
		setupScreen(back, offset, -outward)
	end
	-- Child meshes can stream out independently while the tagged model remains.
	if not pending[model] then
		pending[model] = model.DescendantAdded:Connect(function(child)
			if child:IsA("BasePart") and (child.Name == "ScreenFace" or child.Name == "Back" or child.Name == "Frame") then
				setupBoard(model)
			end
		end)
	end
end
CollectionService:GetInstanceRemovedSignal("Billboard"):Connect(stopWaiting)
watch("Billboard", setupBoard)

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
