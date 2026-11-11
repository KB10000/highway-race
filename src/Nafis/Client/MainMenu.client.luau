--!strict
-- Interactive 3D main menu. After the loading screen (ReplicatedFirst/LoadingScreen sets
-- "Loaded"), while the server keeps the player "InMenu" (Server/Menu): your avatar stands
-- beside your selected car (its real paint) on the highway shoulder with traffic rushing
-- past, and the camera drifts around them. The menu's colours follow the time of day
-- (day / evening / night, Server/DayNight). PLAY hands over to the server, which spawns
-- the car; a first-time player gets the LocalPlayer attribute "TutorialRequested" for
-- Abdur's tutorial. Esc / the MENU button during a run (outside chases) comes back here.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local Garage = require(ReplicatedStorage.Shared.Garage)
local PlayerSettings = require(ReplicatedStorage.Shared.PlayerSettings)
local CarConfig = require(ReplicatedStorage.Nafis.CarConfig)
local Highway = Contract.Highway

local player = Players.LocalPlayer
local menuRemote = ReplicatedStorage.Nafis:WaitForChild("Remotes"):WaitForChild("Nafis_Menu") :: RemoteEvent

local SHOW_ALONG, SHOW_LATERAL = 170, 33 -- the shoulder, next to the traffic
local ORBIT_RADIUS, ORBIT_HEIGHT, ORBIT_SPEED = 19, 5.5, 0.08

type Theme = { accent: Color3, name: string }
local THEMES: { [string]: Theme } = {
	Day = { accent = Color3.fromRGB(70, 160, 255), name = "DAY" },
	Evening = { accent = Color3.fromRGB(255, 140, 50), name = "GOLDEN HOUR" },
	Night = { accent = Color3.fromRGB(255, 60, 170), name = "NIGHT" },
}

local function themeNow(): Theme
	local clock = Lighting.ClockTime
	if Lighting:GetAttribute("IsNight") then
		return THEMES.Night
	elseif clock >= 16.5 or clock < 7.5 then
		return THEMES.Evening
	end
	return THEMES.Day
end

local showcase: Model? = nil
local gui: ScreenGui? = nil
local renderBound = false
local angle = math.rad(200)

local function surface(along: number, lateral: number): Vector3
	return Highway.Origin
		+ Highway.Direction * along
		+ Highway.GetRight() * lateral
		+ Highway.Up * Highway.GetElevation(along)
end

local function carCFrame(): CFrame
	local base = surface(SHOW_ALONG, SHOW_LATERAL)
	-- Angled 35 degrees off the road so the camera sees its face and flank.
	local heading = (Highway.Direction * math.cos(math.rad(35)) - Highway.GetRight() * math.sin(math.rad(35))).Unit
	return CFrame.lookAt(base, base + heading)
end

-- A local, anchored copy of the selected car's model, painted like the real one.
local function buildShowcase(state: any)
	if showcase then
		showcase:Destroy()
		showcase = nil
	end
	local id = state and state.Selected or CarConfig.DefaultVehicle
	local vehicle = CarConfig.GetVehicle(id)
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local folder = assets and assets:FindFirstChild("Nafis")
	folder = folder and folder:FindFirstChild("Vehicles")
	local template = folder and folder:FindFirstChild(vehicle.Skin or id)
	if not template or not template:IsA("Model") then
		return
	end
	local color: Color3 = CarConfig.PlayerColors[(player.UserId % #CarConfig.PlayerColors) + 1]
	if state then
		for _, car in state.Cars do
			if car.Id == id and car.Paint > 0 and state.Paints[car.Paint] then
				color = state.Paints[car.Paint]
			end
		end
	end
	local model = template:Clone()
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
			if part.Name == "Body" or part.Name == "Roof" or part.Name == "Mirrors" then
				part.Color = color
			elseif part.Name == "Headlights" or part.Name == "Taillights" then
				part.Material = Enum.Material.Neon
			end
		end
	end
	local box, size = model:GetBoundingBox()
	local bottom = box * CFrame.new(0, -size.Y / 2, 0)
	model:PivotTo(carCFrame() * bottom:Inverse() * model:GetPivot())
	model.Name = "MenuShowcase"
	model.Parent = workspace
	showcase = model
end

-- The avatar leans on the car's side, anchored while the menu is up.
local function placeAvatar(on: boolean)
	local character = player.Character
	-- lihfolk-ignore: findfirstchild-chain (guarded by `character and` and checked below)
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or not character then
		return
	end
	if on then
		local spot = carCFrame() * CFrame.new(-6, 3, 1.5)
		character:PivotTo(CFrame.lookAt(spot.Position, spot.Position - carCFrame().RightVector))
		root.Anchored = true
	else
		root.Anchored = false
	end
end

local function button(parent: Instance, text: string, accent: Color3, size: UDim2, position: UDim2): TextButton
	local b = Instance.new("TextButton")
	b.Size = size
	b.Position = position
	b.BackgroundColor3 = accent
	b.AutoButtonColor = true
	b.Font = Enum.Font.GothamBlack
	b.Text = text
	b.TextColor3 = Color3.new(1, 1, 1)
	b.TextScaled = true
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.25, 0)
	corner.Parent = b
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0.18, 0)
	pad.PaddingBottom = UDim.new(0.18, 0)
	pad.Parent = b
	b.Parent = parent
	return b
end

local closeMenu: () -> ()
local teardown: () -> ()

local function buildUi(state: any)
	if gui then
		gui:Destroy()
	end
	local theme = themeNow()
	local screen = Instance.new("ScreenGui")
	screen.Name = "MainMenu"
	screen.IgnoreGuiInset = true
	screen.ResetOnSpawn = false
	screen.DisplayOrder = 40

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.BackgroundTransparency = 1
	panel.Size = UDim2.fromScale(0.36, 0.7)
	panel.Position = UDim2.fromScale(0.05, 0.15)
	panel.Parent = screen
	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.AspectRatio = 0.9
	ratio.DominantAxis = Enum.DominantAxis.Height
	ratio.Parent = panel

	local function text(t: string, y: number, h: number, font: Enum.Font, color: Color3)
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Size = UDim2.fromScale(1, h)
		l.Position = UDim2.fromScale(0, y)
		l.Font = font
		l.Text = t
		l.TextColor3 = color
		l.TextScaled = true
		l.TextXAlignment = Enum.TextXAlignment.Left
		local s = Instance.new("UIStroke")
		s.Transparency = 0.4
		s.Parent = l
		l.Parent = panel
		return l
	end

	text("HIGHWAY RACE", 0, 0.16, Enum.Font.GothamBlack, Color3.new(1, 1, 1))
	text(`NEW YORK  ·  {theme.name}`, 0.16, 0.05, Enum.Font.GothamBold, theme.accent)

	local carName, carLine = "Starter", ""
	if state then
		for _, car in state.Cars do
			if car.Id == state.Selected then
				carName = car.DisplayName
				carLine = `{car.Engine}  ·  {car.MaxSpeedMph} MPH`
			end
		end
		text(`$ {state.Cash}`, 0.24, 0.05, Enum.Font.GothamBold, Color3.fromRGB(120, 230, 140))
	end
	text(carName:upper(), 0.5, 0.09, Enum.Font.GothamBlack, Color3.new(1, 1, 1))
	text(carLine, 0.59, 0.045, Enum.Font.GothamMedium, Color3.fromRGB(210, 215, 225))

	local play = button(panel, "PLAY", theme.accent, UDim2.fromScale(0.75, 0.13), UDim2.fromScale(0, 0.68))
	play.MouseButton1Click:Connect(function()
		closeMenu()
	end)
	text("G  Garage    J  Career    P  Settings", 0.85, 0.035, Enum.Font.GothamMedium, Color3.fromRGB(170, 175, 190))

	-- Slide in.
	panel.Position = UDim2.fromScale(-0.4, 0.15)
	TweenService:Create(panel, TweenInfo.new(0.6, Enum.EasingStyle.Quint), { Position = UDim2.fromScale(0.05, 0.15) })
		:Play()
	screen.Parent = player:WaitForChild("PlayerGui")
	gui = screen
end

local function orbit(dt: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	camera.CameraType = Enum.CameraType.Scriptable
	angle += dt * ORBIT_SPEED
	local centre = carCFrame().Position + Vector3.new(0, 2, 0)
	-- Mouse parallax: a slight lean toward the pointer.
	local mouse = UserInputService:GetMouseLocation()
	local view = camera.ViewportSize
	local lean = if view.X > 0 then (mouse.X / view.X - 0.5) * 0.25 else 0
	local a = angle + lean
	local eye = centre
		+ Vector3.new(math.cos(a), 0, math.sin(a)) * ORBIT_RADIUS
		+ Vector3.new(0, ORBIT_HEIGHT + math.sin(os.clock() * 0.4) * 0.6, 0)
	-- Look a little left of the car so it sits right of the menu panel.
	local target = centre - camera.CFrame.RightVector * 7
	camera.CFrame = camera.CFrame:Lerp(CFrame.lookAt(eye, target), math.min(dt * 3, 1))
end

local function openMenu()
	local ok, state = pcall(Garage.Get)
	state = if ok then state else nil
	buildShowcase(state)
	buildUi(state)
	placeAvatar(true)
	if not renderBound then
		renderBound = true
		RunService:BindToRenderStep("NafisMainMenu", Enum.RenderPriority.Camera.Value + 10, orbit)
	end
end

closeMenu = function()
	if not player:GetAttribute("InMenu") then
		return
	end
	menuRemote:FireServer("Play")
	teardown()
	-- First time: Abdur's NPC tutorial picks this up.
	task.spawn(function()
		local settings = PlayerSettings.Get()
		if settings and not settings.SeenTutorial then
			player:SetAttribute("TutorialRequested", true)
		end
	end)
end

-- Removes the menu scene and UI (PLAY, or the server ending the menu itself).
teardown = function()
	if renderBound then
		renderBound = false
		RunService:UnbindFromRenderStep("NafisMainMenu")
	end
	local camera = workspace.CurrentCamera
	if camera then
		camera.CameraType = Enum.CameraType.Custom
	end
	placeAvatar(false)
	if gui then
		local current = gui
		gui = nil
		current:Destroy()
	end
	if showcase then
		showcase:Destroy()
		showcase = nil
	end
end

-- Garage changes while in the menu (new car, paint) refresh the showcase.
task.spawn(function()
	Garage.Changed:Connect(function(state)
		if player:GetAttribute("InMenu") and gui then
			buildShowcase(state)
			buildUi(state)
		end
	end)
end)

local function refresh()
	if not player:GetAttribute("InMenu") and gui then
		teardown()
	elseif player:GetAttribute("InMenu") and player:GetAttribute("Loaded") and not gui then
		openMenu()
	end
end
player:GetAttributeChangedSignal("InMenu"):Connect(refresh)
player:GetAttributeChangedSignal("Loaded"):Connect(refresh)
player.CharacterAdded:Connect(function(character)
	character:WaitForChild("HumanoidRootPart", 10)
	if player:GetAttribute("InMenu") and gui then
		placeAvatar(true)
	end
	refresh()
end)
-- The loading screen may have finished before this script started.
if player:GetAttribute("Loaded") == nil and not player:WaitForChild("PlayerGui"):FindFirstChild("LoadingScreen") then
	player:SetAttribute("Loaded", true)
end
refresh()
