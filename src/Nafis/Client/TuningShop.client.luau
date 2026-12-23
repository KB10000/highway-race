--!strict
-- Tuning shop / 3D garage (Nafis spec 2026-11-12 + task 4, 2026-11-15).
-- Opens from the garage's TUNE button while your car is stopped. The camera orbits the car (drag to
-- turn, scroll to zoom); hotspots on the car (ENGINE, DRIVETRAIN, WHEELS, LOOKS, EXHAUST) jump
-- to their tab. Tabs:
--   ENGINE       induction kits (supercharger / single turbo / twin turbo, stages 1-4) + engine parts
--   DRIVETRAIN   gearing (short / long / close-ratio) + clutch, gearbox, final drive, diff
--   CHASSIS      tyres, suspension, brakes, weight, nitrous
--   LOOKS        underglow and headlight LEDs, rim colour, window tint, interior colour
--   EXHAUST      3D view of your car's real exhaust layout: a highlight box on every downpipe /
--                header, cat, resonator and muffler. Pick one, preview each option's sound
--                (REV IT), buy it. V10 / V12 cars get the one full-system package.
--   DYNO         stock vs tuned hp curve; RUN DYNO revs the car to redline on the spot.
--   SOUND        loudness + pops sliders (need an exhaust mod for headroom), dB and how far it carries.
-- Everything is asked of the server (Server/TuningShop, remote Nafis_Tuning); this only shows it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local CarConfig = require(ReplicatedStorage.Nafis.CarConfig)
local Tuning = require(ReplicatedStorage.Nafis.Tuning)

local player = Players.LocalPlayer
local remote = ReplicatedStorage.Nafis:WaitForChild("Remotes"):WaitForChild("Nafis_Tuning") :: RemoteFunction

local C = {
	Panel = Color3.fromRGB(18, 20, 24),
	Row = Color3.fromRGB(30, 33, 39),
	RowHot = Color3.fromRGB(44, 48, 56),
	Text = Color3.fromRGB(236, 238, 240),
	Muted = Color3.fromRGB(150, 156, 165),
	Accent = Color3.fromRGB(255, 106, 51),
	Fitted = Color3.fromRGB(95, 211, 154),
	Bad = Color3.fromRGB(255, 90, 90),
	Stock = Color3.fromRGB(120, 125, 135),
}
local FONT = Enum.Font.GothamMedium
local FONT_BOLD = Enum.Font.GothamBold

-- Where each component sits along the car (fraction of length, + = rear) and its box size,
-- for front-engined and mid / rear-engined cars.
local MID_ENGINE =
	{ Porshe991 = true, CorvettZR1 = true, AvdiR8 = true, Hurricane = true, McLaronP1 = true, Chyron = true }
local SPOTS = {
	front = {
		Downpipe = -0.3,
		Headers = -0.32,
		PrimaryCat = -0.2,
		SecondaryCat = -0.05,
		MidPipe = 0.08,
		Resonator = 0.22,
		Muffler = 0.42,
		System = 0.05,
	},
	mid = {
		Downpipe = 0.08,
		Headers = 0.06,
		PrimaryCat = 0.15,
		SecondaryCat = 0.24,
		MidPipe = 0.3,
		Resonator = 0.34,
		Muffler = 0.43,
		System = 0.25,
	},
}
local BOX = {
	Downpipe = Vector3.new(0.6, 0.6, 1.6),
	Headers = Vector3.new(0.7, 0.5, 1.4),
	PrimaryCat = Vector3.new(0.9, 0.6, 1.2),
	SecondaryCat = Vector3.new(1.0, 0.6, 1.5),
	MidPipe = Vector3.new(1.6, 0.4, 1.2),
	Resonator = Vector3.new(0.7, 0.7, 1.7),
	Muffler = Vector3.new(1.5, 0.8, 2.0),
	System = Vector3.new(3, 0.7, 6),
}

------------------------------------------------------------------------------------------------
-- UI helpers

local function make(className: string, props: { [string]: any }): any
	local inst = Instance.new(className)
	for k, v in props do
		if k ~= "Parent" then
			(inst :: any)[k] = v
		end
	end
	inst.Parent = props.Parent
	return inst
end

local function label(parent: Instance, text: string, size: number, color: Color3?, bold: boolean?): TextLabel
	return make("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, size + 6),
		Font = if bold then FONT_BOLD else FONT,
		TextSize = size,
		TextColor3 = color or C.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = true,
		AutomaticSize = Enum.AutomaticSize.Y,
		Text = text,
		Parent = parent,
	})
end

local function button(parent: Instance, text: string, color: Color3, width: number?): TextButton
	local b = make("TextButton", {
		BackgroundColor3 = color,
		Size = UDim2.fromOffset(width or 120, 32),
		Font = FONT_BOLD,
		TextSize = 14,
		TextColor3 = Color3.new(1, 1, 1),
		Text = text,
		AutoButtonColor = true,
		Parent = parent,
	})
	make("UICorner", { CornerRadius = UDim.new(0, 6), Parent = b })
	-- Lit from above: a light-to-dark bevel over whatever colour the button has.
	make("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(180, 180, 194)),
		Parent = b,
	})
	return b
end

local function vlist(parent: Instance, pad: number)
	make("UIListLayout", { Padding = UDim.new(0, pad), SortOrder = Enum.SortOrder.LayoutOrder, Parent = parent })
end

local function money(n: number): string
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return "$" .. out:gsub("^,", "")
end

local function bar(parent: Instance, name: string, value: number, color: Color3)
	local row = make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 12), Parent = parent })
	make("TextLabel", {
		BackgroundTransparency = 1,
		Size = UDim2.new(0, 46, 1, 0),
		Font = FONT,
		TextSize = 11,
		TextColor3 = C.Muted,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = name,
		Parent = row,
	})
	local back = make("Frame", {
		BackgroundColor3 = Color3.fromRGB(12, 13, 16),
		BorderSizePixel = 0,
		Position = UDim2.new(0, 50, 0.5, -3),
		Size = UDim2.new(1, -50, 0, 6),
		Parent = row,
	})
	make("Frame", {
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(math.clamp(value / 0.45, 0, 1), 1),
		Parent = back,
	})
end

------------------------------------------------------------------------------------------------
-- Screen

local gui = make("ScreenGui", {
	Name = "TuningShop",
	ResetOnSpawn = false,
	Enabled = false,
	IgnoreGuiInset = true,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	Parent = player:WaitForChild("PlayerGui"),
})
local panel = make("Frame", {
	BackgroundColor3 = C.Panel,
	BackgroundTransparency = 0.05,
	BorderSizePixel = 0,
	Position = UDim2.fromOffset(16, 60),
	Size = UDim2.new(0, 430, 1, -120),
	Parent = gui,
})
make("UICorner", { CornerRadius = UDim.new(0, 10), Parent = panel })
-- Phones in landscape are short (~360-430 px): pull the panel up, use the height, keep the
-- right side free for the car view.
local function fitPanel()
	local camera = workspace.CurrentCamera
	local viewport = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	-- A not-yet-shown window reports a tiny viewport; ignore it.
	local small = viewport.X >= 200 and viewport.Y >= 200 and viewport.Y < 520
	panel.Position = if small then UDim2.fromOffset(8, 40) else UDim2.fromOffset(16, 60)
	panel.Size = if small
		then UDim2.new(0, math.min(380, math.floor(viewport.X * 0.5)), 1, -48)
		else UDim2.new(0, 430, 1, -120)
end
fitPanel()
if workspace.CurrentCamera then
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fitPanel)
end
make("UIPadding", {
	PaddingLeft = UDim.new(0, 18),
	PaddingRight = UDim.new(0, 18),
	PaddingTop = UDim.new(0, 16),
	PaddingBottom = UDim.new(0, 16),
	Parent = panel,
})
local title = make("TextLabel", {
	BackgroundTransparency = 1,
	Size = UDim2.new(1, -90, 0, 26),
	Font = FONT_BOLD,
	TextSize = 22,
	TextColor3 = C.Text,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "TUNING",
	Parent = panel,
})
local cashLabel = make("TextLabel", {
	BackgroundTransparency = 1,
	Position = UDim2.fromOffset(0, 26),
	Size = UDim2.new(1, 0, 0, 18),
	Font = FONT,
	TextSize = 14,
	TextColor3 = C.Fitted,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "",
	Parent = panel,
})
local closeButton = button(panel, "CLOSE", C.RowHot, 80)
closeButton.Position = UDim2.new(1, -80, 0, 0)

local tabsRow = make("Frame", {
	BackgroundTransparency = 1,
	Position = UDim2.fromOffset(0, 58),
	Size = UDim2.new(1, 0, 0, 80),
	Parent = panel,
})
make("UIGridLayout", {
	CellSize = UDim2.new(0.25, -6, 0, 36),
	CellPadding = UDim2.fromOffset(8, 8),
	SortOrder = Enum.SortOrder.LayoutOrder,
	Parent = tabsRow,
})
local content = make("ScrollingFrame", {
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Position = UDim2.fromOffset(0, 154),
	Size = UDim2.new(1, 0, 1, -154),
	CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollBarThickness = 4,
	Parent = panel,
})
vlist(content, 10)

local toast = make("TextLabel", {
	BackgroundColor3 = C.Panel,
	BackgroundTransparency = 0.1,
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -24),
	Size = UDim2.new(0.9, 0, 0, 36),
	Font = FONT_BOLD,
	TextSize = 15,
	TextWrapped = true,
	TextColor3 = C.Text,
	Visible = false,
	Parent = gui,
})
make("UICorner", { CornerRadius = UDim.new(0, 8), Parent = toast })
make("UISizeConstraint", { MaxSize = Vector2.new(420, 36), Parent = toast })
local toastToken = 0
local function showToast(text: string, good: boolean)
	toastToken += 1
	local token = toastToken
	toast.Text = text
	toast.TextColor3 = if good then C.Fitted else C.Bad
	toast.Visible = true
	task.delay(2.5, function()
		if toastToken == token then
			toast.Visible = false
		end
	end)
end

-- Tuning happens only inside a tuning garage (Abdur 2026-11-24): Abdur's Server/TuneGarages sets
-- the player attributes "GarageTier" / "GarageName" while the car is in a garage's bay (the
-- highway warehouse sets "TuningShop"). Only then does the TUNE button (menu bar, T key) show; the
-- garage panel's TUNE button fires "OpenTuning". A garage tunes cars of its tier and below; the
-- server checks the same (Server/TuningShop garageBlocked).
local UiKit = require(player:WaitForChild("PlayerScripts"):WaitForChild("Abdur"):WaitForChild("UiKit")) :: any
UiKit.Polish(panel, 10) -- shading, lit rim and the passing glint (Abdur's UiKit)
local tuneButton: TextButton = UiKit.MenuButton("TuneButton", "TUNE", "T", 8)
tuneButton.BackgroundColor3 = C.Accent
tuneButton.BackgroundTransparency = 0
tuneButton.Visible = false

-- Banner at the top of the screen while you're in a garage (and why you can't tune, if so).
local hintGui = make("ScreenGui", {
	Name = "TuneGarageHint",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	Parent = player:WaitForChild("PlayerGui"),
})
local hint = make("TextLabel", {
	BackgroundColor3 = C.Panel,
	BackgroundTransparency = 0.15,
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 64),
	Size = UDim2.new(0.9, 0, 0, 30),
	Font = FONT_BOLD,
	TextSize = 14,
	TextWrapped = true,
	TextColor3 = C.Text,
	Visible = false,
	Parent = hintGui,
})
make("UICorner", { CornerRadius = UDim.new(0, 8), Parent = hint })
make("UISizeConstraint", { MaxSize = Vector2.new(560, 30), Parent = hint })
make("UIStroke", {
	Color = C.Accent,
	Thickness = 1.5,
	ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	Parent = hint,
})
local hintFlash = 0 -- os.clock() until which a refusal message replaces the banner

------------------------------------------------------------------------------------------------
-- State

local state: any = nil
local carId: string? = nil
local car: Model? = nil
local tab = "EXHAUST"
local selected: string? = nil -- exhaust component id
local markers: { Instance } = {}
local hidden: { [BasePart]: number } = {}
local busy = false
local render: () -> ()

local function myCar(): Model?
	return Contract.GetPlayerCar(player)
end

local function call(action: string, ...: any)
	if busy or not carId then
		return
	end
	busy = true
	local ok, res = pcall(function(...)
		return remote:InvokeServer(action, carId, ...)
	end, ...)
	busy = false
	if not ok or type(res) ~= "table" then
		showToast("Couldn't reach the shop, try again", false)
		return
	end
	if res.State then
		state = res.State
	elseif res.Slots then
		state = res
	end
	if res.Message then
		showToast(res.Message, res.Ok == true)
	end
	render()
end

-- Sound the car would make with `exhaust` (live preview, set locally on the car).
local function previewSound(exhaust: { [string]: string })
	if not car or not carId or not state then
		return
	end
	local stages = {}
	for _, slot in state.Slots do
		stages[slot.Id] = slot.Stage
	end
	stages.Induction = 0
	for _, kit in state.Kits or {} do
		if kit.Fitted then
			stages.Induction = kit.Stage
		end
	end
	local mod = Tuning.SoundMod(carId, exhaust, stages, state.Kit)
	car:SetAttribute("SndLoud", mod.Loud * state.Sound.Loudness)
	car:SetAttribute("SndRaw", mod.Raw)
	car:SetAttribute("SndPops", mod.PopsMax * state.Sound.Pops)
end

local function fittedExhaust(): { [string]: string }
	local map = {}
	if state then
		for _, comp in state.Exhaust.Components do
			if comp.Fitted ~= "Stock" then
				map[comp.Id] = comp.Fitted
			end
		end
	end
	return map
end

-- Live look preview (Abdur 2026-11-24): tapping a LOOKS option shows it on your car right away,
-- locally (nothing replicates), until you FIT it or CANCEL / switch tab / close, which puts the
-- car back exactly as it was. Part names are the car contract's (Shared/Tuning.ApplyCosmetics).
local PREVIEW_PARTS: { [string]: string } =
	{ Headlights = "Headlights", Rims = "Rims", Tint = "Glass", Interior = "Interior" }
local preview: { group: string, option: any }? = nil
local previewColours: { [BasePart]: Color3 } = {} -- part -> colour before the preview
local previewLight: PointLight? = nil
local dimmedGlow: PointLight? = nil -- the car's own underglow, switched off locally while previewing

local function carRoot(): BasePart?
	if not car then
		return nil
	end
	local root = (car :: any).PrimaryPart or car:FindFirstChild("Chassis", true)
	return if root and root:IsA("BasePart") then root else nil
end

local function clearPreview(restore: boolean)
	if restore then
		for part, colour in previewColours do
			if part.Parent then
				part.Color = colour
			end
		end
	end
	table.clear(previewColours)
	if previewLight then
		previewLight:Destroy()
		previewLight = nil
	end
	if dimmedGlow then
		if dimmedGlow.Parent then
			dimmedGlow.Enabled = true
		end
		dimmedGlow = nil
	end
	preview = nil
end

local function showPreview(groupId: string, option: any)
	clearPreview(true)
	if not car then
		return
	end
	preview = { group = groupId, option = option }
	if groupId == "Underglow" then
		local root = carRoot()
		if not root then
			return
		end
		local own = root:FindFirstChild("CosUnderglow")
		if own and own:IsA("PointLight") then
			own.Enabled = false
			dimmedGlow = own
		end
		if option.Color then
			local light = Instance.new("PointLight")
			light.Name = "PreviewUnderglow"
			light.Range = 16
			light.Brightness = 3
			light.Shadows = false
			light.Color = option.Color
			light.Parent = root
			previewLight = light
		end
		return
	end
	local partName = PREVIEW_PARTS[groupId]
	if not partName then
		return
	end
	-- What CANCEL puts back: the fitted option's colour, else the part's stock colour (not just
	-- the current colour: at night NightLights has the headlight lens glowing white).
	local fittedColour: Color3? = nil
	for _, g in state and state.Cosmetics or {} do
		if g.Id == groupId then
			for _, o in g.Options do
				if o.Fitted then
					fittedColour = o.Color
				end
			end
		end
	end
	for _, d in car:GetDescendants() do
		if d.Name == partName and d:IsA("BasePart") then
			local stock = d:GetAttribute("StockColor")
			local stockColour = if typeof(stock) == "Color3" then stock else d.Color
			previewColours[d] = fittedColour or stockColour
			d.Color = option.Color or stockColour
		end
	end
end

-- Rev sweep for previews and the dyno: drives PreviewRpm (CarController -> CarSounds).
local revToken = 0
local function rev(duration: number, onStep: ((number) -> ())?)
	revToken += 1
	local token = revToken
	task.spawn(function()
		local t0 = os.clock()
		while revToken == token do
			local x = (os.clock() - t0) / duration
			if x >= 1 then
				break
			end
			local up = x < 0.7
			local rpm = if up then 0.12 + 0.86 * (x / 0.7) else 0.98 - 0.86 * ((x - 0.7) / 0.3)
			player:SetAttribute("PreviewRpm", rpm)
			player:SetAttribute("PreviewThrottle", if up then 1 else 0)
			if onStep then
				onStep(if up then x / 0.7 else 1)
			end
			RunService.RenderStepped:Wait()
		end
		if revToken == token then
			player:SetAttribute("PreviewRpm", 0.12)
			player:SetAttribute("PreviewThrottle", 0)
		end
	end)
end

------------------------------------------------------------------------------------------------
-- 3D exhaust markers

local function clearMarkers()
	for _, m in markers do
		m:Destroy()
	end
	table.clear(markers)
end

-- Clickable hotspots on the car (3D garage): each jumps to its tab. x / y / z are fractions of
-- the car's size from its centre (+z = rear); zMid is used on mid / rear-engined cars.
local HOTSPOTS = {
	{ tab = "ENGINE", label = "ENGINE", x = 0, y = 0.4, z = -0.3, zMid = 0.28 },
	{ tab = "DRIVETRAIN", label = "DRIVETRAIN", x = 0.15, y = -0.15, z = 0.02 },
	{ tab = "CHASSIS", label = "WHEELS", x = -0.5, y = -0.15, z = -0.3 },
	{ tab = "LOOKS", label = "LOOKS", x = 0, y = 0.6, z = 0.05 },
	{ tab = "EXHAUST", label = "EXHAUST", x = 0.3, y = -0.3, z = 0.5 },
}
local orbit = { yaw = 0, pitch = 0, zoom = 1, dragging = false }

local function buildHotspots()
	if not car or not carId then
		return
	end
	local cf, size = car:GetBoundingBox()
	for _, spot in HOTSPOTS do
		if spot.tab ~= tab then
			local z = if spot.zMid and MID_ENGINE[carId] then spot.zMid else spot.z
			local anchor = make("Part", {
				Name = "GarageHotspot",
				Anchored = true,
				CanCollide = false,
				CanQuery = false,
				CanTouch = false,
				Transparency = 1,
				Size = Vector3.new(0.2, 0.2, 0.2),
				CFrame = cf * CFrame.new(spot.x * size.X, spot.y * size.Y, z * size.Z),
				Parent = workspace,
			})
			local bb = make("BillboardGui", {
				Adornee = anchor,
				AlwaysOnTop = true,
				Size = UDim2.fromOffset(112, 28),
				Active = true,
				Parent = gui,
			})
			local b = make("TextButton", {
				BackgroundColor3 = C.Panel,
				BackgroundTransparency = 0.15,
				Size = UDim2.fromScale(1, 1),
				Font = FONT_BOLD,
				TextSize = 12,
				TextColor3 = C.Text,
				Text = "+ " .. spot.label,
				Parent = bb,
			})
			make("UICorner", { CornerRadius = UDim.new(0, 14), Parent = b })
			make("UIStroke", { Color = C.Accent, Thickness = 1.5, Parent = b })
			b.Activated:Connect(function()
				clearPreview(true)
				tab = spot.tab
				selected = nil
				orbit.yaw, orbit.pitch, orbit.zoom = 0, 0, 1
				render()
			end)
			table.insert(markers, bb)
			table.insert(markers, anchor)
		end
	end
end

local function buildMarkers()
	clearMarkers()
	if not car or not carId or not state then
		return
	end
	buildHotspots()
	if tab ~= "EXHAUST" then
		return
	end

	local cf, size = car:GetBoundingBox()
	local spots = if MID_ENGINE[carId] then SPOTS.mid else SPOTS.front
	for _, comp in state.Exhaust.Components do
		local z = (spots[comp.Id] or 0) * size.Z
		local n = comp.Count
		for i = 1, n do
			local x = if n == 1 then 0 else (i - (n + 1) / 2) / (n - 1) * size.X * (if n > 2 then 0.6 else 0.45)
			local part = make("Part", {
				Name = "ExhaustMarker",
				Anchored = true,
				CanCollide = false,
				CanQuery = false,
				CanTouch = false,
				Transparency = 1,
				Size = BOX[comp.Id] or Vector3.new(1, 1, 1),
				CFrame = cf * CFrame.new(x, -size.Y / 2 + 0.6, z),
				Parent = workspace,
			})
			local isSel = selected == comp.Id
			make("SelectionBox", {
				Adornee = part,
				LineThickness = if isSel then 0.08 else 0.04,
				Color3 = if isSel then C.Accent elseif comp.Fitted ~= "Stock" then C.Fitted else C.Stock,
				SurfaceTransparency = if isSel then 0.75 else 1,
				SurfaceColor3 = C.Accent,
				Parent = part,
			})
			if i == 1 then
				local bb = make("BillboardGui", {
					Adornee = part,
					AlwaysOnTop = true,
					Size = UDim2.fromOffset(150, 30),
					StudsOffset = Vector3.new(0, -1.4, 0),
					Active = true,
					Parent = gui,
				})
				local tag = make("TextButton", {
					BackgroundColor3 = if isSel then C.Accent else C.Panel,
					BackgroundTransparency = 0.1,
					Size = UDim2.fromScale(1, 1),
					Font = FONT_BOLD,
					TextSize = 12,
					TextColor3 = C.Text,
					Text = string.upper(comp.Name) .. (if n > 1 then ` x{n}` else ""),
					Parent = bb,
				})
				make("UICorner", { CornerRadius = UDim.new(0, 6), Parent = tag })
				tag.Activated:Connect(function()
					selected = comp.Id
					render()
				end)
				table.insert(markers, bb)
			end
			table.insert(markers, part)
		end
	end
end

local function setBodySeeThrough(on: boolean)
	if on and car then
		for _, d in car:GetDescendants() do
			if d:IsA("BasePart") and d.Transparency < 1 and not hidden[d] then
				hidden[d] = d.LocalTransparencyModifier
				d.LocalTransparencyModifier = 0.65
			end
		end
	else
		for part, old in hidden do
			if part.Parent then
				part.LocalTransparencyModifier = old
			end
		end
		table.clear(hidden)
	end
end

local cameraConn: RBXScriptConnection? = nil
-- Camera view per tab: yaw / pitch in degrees around the car (0 = behind), distance in car
-- lengths, focus height / position along the car (fractions of its size; + = rear).
local VIEWS = {
	EXHAUST = { yaw = 35, pitch = -4, dist = 0.95, focusY = -0.45, focusZ = 0.1 },
	ENGINE = { yaw = 150, pitch = 22, dist = 0.95, focusY = 0.1, focusZ = -0.3 },
	DRIVETRAIN = { yaw = 95, pitch = 4, dist = 1.0, focusY = -0.25, focusZ = 0 },
	CHASSIS = { yaw = 135, pitch = 6, dist = 0.7, focusY = -0.25, focusZ = -0.32 },
	LOOKS = { yaw = 220, pitch = 18, dist = 1.15, focusY = 0, focusZ = 0 },
	DYNO = { yaw = 70, pitch = 8, dist = 1.2, focusY = 0, focusZ = 0 },
	SOUND = { yaw = 20, pitch = 6, dist = 1.0, focusY = -0.1, focusZ = 0.3 },
}
-- Drive-in cutscene: on open the camera sweeps half way round the car from high and wide, then
-- settles on the tab view; the menu fades in when it lands (Nafis 2026-11-24).
local CUTSCENE_SECS = 2.2
local cutsceneStart = 0
local function cutsceneProgress(): number
	local p = math.clamp((os.clock() - cutsceneStart) / CUTSCENE_SECS, 0, 1)
	return 1 - (1 - p) ^ 3 -- ease out
end
local function setCamera(on: boolean)
	local cam = workspace.CurrentCamera
	if cameraConn then
		cameraConn:Disconnect()
		cameraConn = nil
	end
	if not on then
		cam.CameraType = Enum.CameraType.Custom
		return
	end
	cam.CameraType = Enum.CameraType.Scriptable
	cameraConn = RunService.RenderStepped:Connect(function()
		if not car or not car.Parent then
			return
		end
		local cf, size = car:GetBoundingBox()
		local view = VIEWS[tab] or VIEWS.DYNO
		local sweep = 1 - cutsceneProgress()
		-- Each tab has its own angle; dragging orbits around it, scrolling zooms.
		local target = cf * Vector3.new(0, size.Y * view.focusY, size.Z * view.focusZ)
		local yaw = math.rad(view.yaw) + orbit.yaw + math.rad(200) * sweep
		local pitch = math.clamp(math.rad(view.pitch) + orbit.pitch + math.rad(28) * sweep, math.rad(-12), math.rad(70))
		local dist = size.Z * view.dist * orbit.zoom * (1 + 1.6 * sweep)
		local offset = Vector3.new(math.sin(yaw) * math.cos(pitch), math.sin(pitch), math.cos(yaw) * math.cos(pitch))
			* dist
		local eye = target + cf.Rotation * offset
		local want = CFrame.lookAt(eye, target)
		-- The panel covers the left of the screen: slide the view sideways so the car sits in
		-- the middle of the free space to its right instead of half under the panel.
		local screen = cam.ViewportSize
		if panel.Visible and screen.X > 0 then
			local panelRight = panel.AbsolutePosition.X + panel.AbsoluteSize.X
			local freeCentre = (panelRight + screen.X) / 2
			local shiftPx = freeCentre - screen.X / 2
			local halfHeight = math.tan(math.rad(cam.FieldOfView) / 2) * dist
			local worldPerPx = 2 * halfHeight / screen.Y
			want *= CFrame.new(-shiftPx * worldPerPx, 0, 0)
		end
		cam.CFrame = cam.CFrame:Lerp(want, if sweep > 0 then 0.12 else 0.18)
	end)
end

------------------------------------------------------------------------------------------------
-- Tabs

local renderPopTune: () -> ()
local renderFlameKit: () -> ()

local function clearContent()
	for _, c in content:GetChildren() do
		if not c:IsA("UIListLayout") then
			c:Destroy()
		end
	end
end

local function card(): Frame
	local f = make("Frame", {
		BackgroundColor3 = C.Row,
		BorderSizePixel = 0,
		Size = UDim2.new(1, -6, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = content,
	})
	make("UICorner", { CornerRadius = UDim.new(0, 8), Parent = f })
	make("UIPadding", {
		PaddingLeft = UDim.new(0, 10),
		PaddingRight = UDim.new(0, 10),
		PaddingTop = UDim.new(0, 8),
		PaddingBottom = UDim.new(0, 8),
		Parent = f,
	})
	vlist(f, 4)
	return f
end

local function renderExhaust()
	local comps = state.Exhaust.Components
	if not selected then
		label(
			content,
			if state.Exhaust.Package
				then "This car takes one complete race exhaust. Tap the highlighted system under the car."
				else "Tap a highlighted part under the car: downpipes or headers, cats, resonators and mufflers. Each option changes how loud and raw the car sounds.",
			13,
			C.Muted
		)
		for _, comp in comps do
			local c = card()
			local fittedName = "Stock"
			for _, o in comp.Options do
				if o.Fitted then
					fittedName = o.Name
				end
			end
			label(c, string.upper(comp.Name) .. (if comp.Count > 1 then ` x{comp.Count}` else ""), 14, C.Text, true)
			label(c, `Fitted: {fittedName}`, 12, if comp.Fitted ~= "Stock" then C.Fitted else C.Muted)
			local pick = button(c, "CHOOSE", C.RowHot, 100)
			pick.Activated:Connect(function()
				selected = comp.Id
				render()
			end)
		end
		return
	end
	local comp
	for _, c in comps do
		if c.Id == selected then
			comp = c
		end
	end
	if not comp then
		selected = nil
		renderExhaust()
		return
	end
	local back = button(content, "< ALL PARTS", C.RowHot, 120)
	back.Activated:Connect(function()
		selected = nil
		previewSound(fittedExhaust())
		render()
	end)
	label(
		content,
		string.upper(comp.Name) .. (if comp.Count > 1 then ` x{comp.Count} (price covers all {comp.Count})` else ""),
		16,
		C.Text,
		true
	)
	label(content, comp.Explain, 13, C.Muted)
	for _, option in comp.Options do
		local c = card()
		c.BackgroundColor3 = if option.Fitted then Color3.fromRGB(28, 52, 40) else C.Row
		label(c, option.Name, 14, C.Text, true)
		label(c, option.Explain, 12, C.Muted)
		bar(c, "LOUD", option.Loud, C.Accent)
		bar(c, "RAW", option.Raw, Color3.fromRGB(255, 200, 80))
		bar(c, "POPS", option.Pops, Color3.fromRGB(255, 80, 60))
		local row = make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 32), Parent = c })
		make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), Parent = row })
		local hear = button(row, "HEAR IT", C.RowHot, 100)
		hear.Activated:Connect(function()
			local map = fittedExhaust()
			map[comp.Id] = if option.Id == "Stock" then nil else option.Id
			previewSound(map)
			rev(2.6)
		end)
		if option.Fitted then
			button(row, "FITTED", C.Fitted, 110).AutoButtonColor = false
		else
			local can = state.Cash >= option.Price
			local buy = button(
				row,
				if option.Price == 0 then "BACK TO STOCK" else `FIT {money(option.Price)}`,
				if can then C.Accent else C.RowHot,
				150
			)
			buy.Activated:Connect(function()
				call("BuyExhaust", comp.Id, option.Id)
			end)
		end
	end
end

-- Staged parts of the given groups ("Engine", "Induction", "Transmission", "Chassis", "Extras").
-- SEE ON CAR for nitrous (Abdur 2026-12-18): fires the car's own boost flames for 3 s,
-- in its equipped nitro colour. Local only: Abdur's BoostFX draws any PlayerCar with the
-- AbdurBoostPreview attribute, and a client-set attribute never replicates.
local nitroPeek = 0
local function previewNitro()
	local target = car
	if not target then
		return
	end
	nitroPeek += 1
	local mine = nitroPeek
	target:SetAttribute("AbdurBoostPreview", target:GetAttribute("AbdurBoostColor") or "Stock")
	task.delay(3, function()
		if nitroPeek == mine then
			target:SetAttribute("AbdurBoostPreview", nil)
		end
	end)
end

local function renderGroups(groups: { string })
	label(content, "Each part has 4 stages. Every stage adds power or grip and costs a bit more.", 13, C.Muted)
	local group = ""
	for _, slot in state.Slots do
		if not table.find(groups, slot.Group) then
			continue
		end
		if slot.Group ~= group then
			group = slot.Group
			label(content, string.upper(group), 13, C.Accent, true)
		end
		local c = card()
		label(c, slot.Name, 14, C.Text, true)
		label(c, slot.Explain, 12, C.Muted)
		local row = make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 32), Parent = c })
		make("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, 6),
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Parent = row,
		})
		for i = 1, Tuning.MaxStage do
			make("Frame", {
				BackgroundColor3 = if i <= slot.Stage then C.Accent else Color3.fromRGB(12, 13, 16),
				BorderSizePixel = 0,
				Size = UDim2.fromOffset(22, 8),
				Parent = row,
			})
		end
		if slot.NextPrice then
			local can = state.Cash >= slot.NextPrice
			local buy =
				button(row, `STAGE {slot.Stage + 1}  {money(slot.NextPrice)}`, if can then C.Accent else C.RowHot, 170)
			buy.Activated:Connect(function()
				call("BuyStage", slot.Id)
			end)
		else
			button(row, "MAXED", C.Fitted, 90).AutoButtonColor = false
		end
		if slot.Stage > 0 then
			-- Back to stock: free, takes the part off (no refund).
			button(row, "STOCK", C.Stock, 70).Activated:Connect(function()
				call("StockStage", slot.Id)
			end)
		end
		if slot.Id == "Nitrous" then
			-- Own line: the stage row is already full on the 380 px panel.
			local peek = make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 32), Parent = c })
			button(peek, "SEE NITRO ON CAR", Color3.fromRGB(64, 200, 255), 170).Activated:Connect(previewNitro)
		end
	end
end

local function drawCurve(graph: Frame, points: { any }, maxRpm: number, maxHp: number, color: Color3, upto: number)
	local w, h = graph.AbsoluteSize.X, graph.AbsoluteSize.Y
	local last: Vector2? = nil
	for i, p in points do
		if (i - 1) / (#points - 1) > upto then
			break
		end
		local pt = Vector2.new(p.rpm / maxRpm * w, h - p.hp / maxHp * h)
		if last then
			local d = pt - last
			make("Frame", {
				BackgroundColor3 = color,
				BorderSizePixel = 0,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset((pt.X + last.X) / 2, (pt.Y + last.Y) / 2),
				Size = UDim2.fromOffset(d.Magnitude + 1, 2),
				Rotation = math.deg(math.atan2(d.Y, d.X)),
				Parent = graph,
			})
		end
		last = pt
	end
end

local function renderDyno()
	local stock, tuned = state.Dyno.Stock, state.Dyno.Tuned
	if #tuned == 0 then
		label(content, "No dyno data for this car yet.", 13, C.Muted)
		return
	end
	local peakStock, peakTuned, peakTq, maxRpm = 0, 0, 0, 0
	for i, p in tuned do
		peakTuned = math.max(peakTuned, p.hp)
		peakTq = math.max(peakTq, p.lbft)
		peakStock = math.max(peakStock, stock[i].hp)
		maxRpm = math.max(maxRpm, p.rpm)
	end
	label(content, `{math.floor(peakTuned + 0.5)} hp   {math.floor(peakTq + 0.5)} lb-ft`, 22, C.Text, true)
	label(
		content,
		`Stock {math.floor(peakStock + 0.5)} hp  ·  +{math.floor(peakTuned - peakStock + 0.5)} hp from your tune`,
		13,
		C.Muted
	)
	local graph = make("Frame", {
		BackgroundColor3 = Color3.fromRGB(12, 13, 16),
		BorderSizePixel = 0,
		Size = UDim2.new(1, -6, 0, 180),
		ClipsDescendants = true,
		Parent = content,
	})
	label(content, "Grey: stock  ·  Orange: your tune  ·  x: rpm to redline", 12, C.Muted)
	local run = button(content, "RUN DYNO", C.Accent, 140)
	local maxHp = peakTuned * 1.1
	task.defer(function()
		drawCurve(graph, stock, maxRpm, maxHp, C.Stock, 1)
		drawCurve(graph, tuned, maxRpm, maxHp, C.Accent, 1)
	end)
	run.Activated:Connect(function()
		for _, f in graph:GetChildren() do
			f:Destroy()
		end
		drawCurve(graph, stock, maxRpm, maxHp, C.Stock, 1)
		previewSound(fittedExhaust())
		local drawn = 0
		rev(6, function(x)
			if x - drawn > 0.04 or x >= 1 then
				drawn = x
				drawCurve(graph, tuned, maxRpm, maxHp, C.Accent, x)
			end
		end)
	end)
end

local function slider(parent: Instance, name: string, value: number, enabled: boolean, onChange: (number) -> ())
	label(parent, name, 13, if enabled then C.Text else C.Muted, true)
	local track = make("Frame", {
		BackgroundColor3 = Color3.fromRGB(12, 13, 16),
		BorderSizePixel = 0,
		Size = UDim2.new(1, -20, 0, 10),
		Parent = parent,
	})
	local fill = make("Frame", {
		BackgroundColor3 = if enabled then C.Accent else C.Stock,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(value, 1),
		Parent = track,
	})
	if not enabled then
		return
	end
	local dragging = false
	local function set(x: number)
		local v = math.clamp((x - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)
		fill.Size = UDim2.fromScale(v, 1)
		onChange(v)
	end
	track.InputBegan:Connect(function(input)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			dragging = true
			set(input.Position.X)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if
			dragging
			and (
				input.UserInputType == Enum.UserInputType.MouseMovement
				or input.UserInputType == Enum.UserInputType.Touch
			)
		then
			set(input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		then
			dragging = false
		end
	end)
end

-- Pops / bangs / burble tune: pick a pattern and dial it in like a tuner's overrun map. Everyone
-- nearby hears it (the server puts it on the car).
local popDraft: { [string]: any }? = nil
-- A row of buttons that scrolls sideways when it's wider than the menu (Nafis 2026-11-26:
-- the pattern / colour / button rows were cut off), with a thin horizontal scroll bar.
local function popRow(parent: Instance): Frame
	local row = make("ScrollingFrame", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 44),
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		ScrollingDirection = Enum.ScrollingDirection.X,
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = Color3.fromRGB(255, 120, 60),
		HorizontalScrollBarInset = Enum.ScrollBarInset.None,
		ElasticBehavior = Enum.ElasticBehavior.Never,
		Parent = parent,
	})
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 6),
		VerticalAlignment = Enum.VerticalAlignment.Top,
		Parent = row,
	})
	return row :: any
end
renderPopTune = function()
	local info = state.PopTune
	if not info then
		return
	end
	label(content, "POPS / BANGS / BURBLE TUNE", 13, C.Accent, true)
	if not info.Allowed then
		label(content, "V10, V12 and W16 engines can't take a pop tune.", 12, C.Muted)
		return
	end
	local cur = info.Current
	local d = popDraft
	if not d or d.CarId ~= carId then
		d = {
			CarId = carId,
			Pattern = if cur then cur.Pattern else "Burble",
			Aggr = if cur then cur.Aggr else 0.6,
			Duration = if cur then cur.Duration else 1.5,
			MinRpm = if cur then cur.MinRpm else 0.3,
			MaxRpm = if cur then cur.MaxRpm else 0.9,
		}
		popDraft = d
	end
	local draft = d :: { [string]: any }
	label(
		content,
		if cur
			then `Flashed: {cur.Pattern}. Change the settings and FLASH again (free), or STOCK to remove it.`
			else `Stock map (no pops). The first flash costs {money(info.Price)}; re-tuning after that is free.`,
		12,
		C.Muted
	)
	local pc = card()
	local row = popRow(pc)
	for _, p in info.Patterns do
		local chosen = draft.Pattern == p.Id
		button(row, string.upper(p.Name), if chosen then C.Accent else C.RowHot, 96).Activated:Connect(function()
			draft.Pattern = p.Id
			render()
		end)
	end
	for _, p in info.Patterns do
		if p.Id == draft.Pattern then
			label(pc, p.Explain, 12, C.Muted)
		end
	end
	local sc = card()
	slider(sc, "AGGRESSION (ignition retard: louder, more often)", draft.Aggr, true, function(v)
		draft.Aggr = v
	end)
	slider(sc, `BURBLE TIME (0.3 - 4 s after you lift)`, (draft.Duration - 0.3) / 3.7, true, function(v)
		draft.Duration = 0.3 + 3.7 * v
	end)
	slider(sc, "LOWEST RPM IT POPS AT (% of redline)", draft.MinRpm, true, function(v)
		draft.MinRpm = math.clamp(v, 0.1, 0.9)
	end)
	slider(sc, "HIGHEST RPM IT POPS AT (% of redline)", draft.MaxRpm, true, function(v)
		draft.MaxRpm = math.clamp(v, 0.2, 1)
	end)
	local brow = popRow(sc)
	button(brow, if cur then "FLASH (free)" else `FLASH  {money(info.Price)}`, C.Accent, 150).Activated:Connect(
		function()
			call("SetPopTune", {
				Pattern = draft.Pattern,
				Aggr = draft.Aggr,
				Duration = draft.Duration,
				MinRpm = draft.MinRpm,
				MaxRpm = math.max(draft.MaxRpm, draft.MinRpm + 0.1),
			})
		end
	)
	button(brow, "HEAR IT", C.RowHot, 100).Activated:Connect(function()
		rev(2.6)
	end)
	if cur then
		button(brow, "STOCK", C.Stock, 80).Activated:Connect(function()
			popDraft = nil
			call("StockPopTune")
		end)
	end
end

-- Flame kit: any car. Buy once, then dial in the flame length, size, colour and when it fires.
local flameDraft: { [string]: any }? = nil
renderFlameKit = function()
	local info = state.FlameKit
	if not info then
		return
	end
	label(content, "FLAME KIT", 13, C.Accent, true)
	local cur = info.Current
	local d = flameDraft
	if not d or d.CarId ~= carId then
		d = {
			CarId = carId,
			Length = if cur then cur.Length else 0.4,
			Size = if cur then cur.Size else 0.5,
			Color = if cur then cur.Color else "Classic",
			Trigger = if cur then cur.Trigger else "Pops",
		}
		flameDraft = d
	end
	local draft = d :: { [string]: any }
	label(
		content,
		if cur
			then "Fitted. Change it and SAVE (free), or STOCK to take it off. Flames fire with your pops and bangs."
			else `No flames. The kit costs {money(info.Price)}; changing it after that is free. Fit a pop tune for more fire.`,
		12,
		C.Muted
	)
	local fc = card()
	label(fc, "COLOUR", 13, C.Text, true)
	local crow = popRow(fc)
	for _, c in info.Colors do
		local rgb = Color3.fromRGB(c.Rgb[1], c.Rgb[2], c.Rgb[3])
		local b = button(crow, string.upper(c.Name), if draft.Color == c.Id then rgb else C.RowHot, 86)
		b.Activated:Connect(function()
			draft.Color = c.Id
			render()
		end)
	end
	label(fc, "FLAME TUNE (when it fires)", 13, C.Text, true)
	local trow = popRow(fc)
	for _, tr in info.Triggers do
		button(trow, string.upper(tr.Name), if draft.Trigger == tr.Id then C.Accent else C.RowHot, 110).Activated:Connect(
			function()
				draft.Trigger = tr.Id
				render()
			end
		)
	end
	for _, tr in info.Triggers do
		if tr.Id == draft.Trigger then
			label(fc, tr.Explain, 12, C.Muted)
		end
	end
	local sc = card()
	slider(sc, "FLAME LENGTH (short spit -> long dragged flame)", draft.Length, true, function(v)
		draft.Length = v
	end)
	slider(sc, "FLAME SIZE (thin -> fireball)", draft.Size, true, function(v)
		draft.Size = v
	end)
	local brow = popRow(sc)
	button(brow, if cur then "SAVE (free)" else `BUY  {money(info.Price)}`, C.Accent, 150).Activated:Connect(function()
		call("SetFlameKit", { Length = draft.Length, Size = draft.Size, Color = draft.Color, Trigger = draft.Trigger })
	end)
	button(brow, "SEE IT", C.RowHot, 100).Activated:Connect(function()
		-- Preview the draft on this screen only, then put the real (server) kit back.
		local seeCar = myCar()
		local keys =
			{ FlameColor = draft.Color, FlameLength = draft.Length, FlameSize = draft.Size, FlameTrigger = "Wild" }
		local before = {}
		if seeCar then
			for key, value in keys do
				local was = seeCar:GetAttribute(key)
				before[key] = if was == nil then false else was -- false = had none
				seeCar:SetAttribute(key, value)
			end
			-- A crackle so the preview fires even on a car with no pop tune yet.
			if seeCar:GetAttribute("PopPattern") == nil then
				before.PopPattern, before.PopAggr = false, false
				seeCar:SetAttribute("PopPattern", "Crackle")
				seeCar:SetAttribute("PopAggr", 0.8)
			end
		end
		rev(2.6)
		task.delay(4.5, function()
			if seeCar and seeCar.Parent then
				for key, value in before do
					seeCar:SetAttribute(key, if value == false then nil else value)
				end
			end
		end)
	end)
	if cur then
		button(brow, "STOCK", C.Stock, 80).Activated:Connect(function()
			flameDraft = nil
			call("StockFlameKit")
		end)
	end
end

local function renderSound()
	local max = state.Sound.Max
	local open = max.Loud > 0 or max.PopsMax > 0
	label(
		content,
		if open
			then "Set how loud the car is and how much it pops. Your exhaust parts decide how far these can go."
			else "Fit an exhaust part first: a stock exhaust has no extra loudness or pops to dial in.",
		13,
		C.Muted
	)
	local loud, pops = state.Sound.Loudness, state.Sound.Pops
	local meter = card()
	label(meter, `{state.Sound.Db or "?"} dB  (stock {state.Sound.StockDb or "?"} dB)`, 22, C.Accent, true)
	local range = state.Sound.Range or 300
	label(
		meter,
		`Heard from {math.floor(range)} studs away`
			.. (
				if range >= 2500
					then " - people hear you coming from blocks away."
					elseif range >= 1000 then " - turns heads down the street."
					else "."
			),
		13,
		C.Muted
	)
	bar(meter, "LOUD", math.clamp(((state.Sound.Db or 90) - 85) / 45, 0, 1) * 0.45, C.Accent)
	local c = card()
	slider(c, `LOUDNESS (up to {math.floor(max.Loud * 100)}%)`, loud, max.Loud > 0, function(v)
		loud = v
	end)
	slider(c, `POPS (up to {math.floor(max.PopsMax * 100)}%)`, pops, max.PopsMax > 0, function(v)
		pops = v
	end)
	if open then
		local row = make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 32), Parent = c })
		make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), Parent = row })
		local hear = button(row, "HEAR IT", C.RowHot, 100)
		hear.Activated:Connect(function()
			if car then
				car:SetAttribute("SndLoud", max.Loud * loud)
				car:SetAttribute("SndPops", max.PopsMax * pops)
			end
			rev(2.6)
		end)
		local saveButton = button(row, "SAVE", C.Accent, 100)
		saveButton.Activated:Connect(function()
			call("SetSound", loud, pops)
		end)
	end
	renderPopTune()
	renderFlameKit()
end

local function stagePips(parent: Instance, stage: number)
	for i = 1, Tuning.MaxStage do
		make("Frame", {
			BackgroundColor3 = if i <= stage then C.Accent else Color3.fromRGB(12, 13, 16),
			BorderSizePixel = 0,
			Size = UDim2.fromOffset(22, 8),
			Parent = parent,
		})
	end
end

local function hrow(parent: Instance): Frame
	local row = make("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 32), Parent = parent })
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 6),
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Parent = row,
	})
	return row
end

-- ENGINE: forced induction kits, then the engine / induction parts.
local function renderEngine()
	label(content, "FORCED INDUCTION", 13, C.Accent, true)
	local current = "naturally aspirated"
	for _, kit in state.Kits or {} do
		if kit.Fitted then
			current = string.lower(kit.Name)
		end
	end
	label(
		content,
		`Fitted: {current}. Pick a kit and stage it 1-4; swapping kits starts the new one at stage 1.`,
		12,
		C.Muted
	)
	for _, kit in state.Kits or {} do
		local c = card()
		c.BackgroundColor3 = if kit.Fitted then Color3.fromRGB(28, 52, 40) else C.Row
		label(c, kit.Name .. (if kit.Factory then "  (factory)" else ""), 14, C.Text, true)
		label(c, kit.Explain, 12, C.Muted)
		local row = hrow(c)
		if kit.Fitted then
			stagePips(row, kit.Stage)
		end
		if kit.NextPrice then
			local can = state.Cash >= kit.NextPrice
			local text = if kit.Fitted
				then `STAGE {kit.Stage + 1}  {money(kit.NextPrice)}`
				else `SWAP IN  {money(kit.NextPrice)}`
			local buy = button(row, text, if can then C.Accent else C.RowHot, if kit.Fitted then 170 else 150)
			buy.Activated:Connect(function()
				call("BuyKit", kit.Id)
			end)
		elseif kit.Fitted then
			button(row, "MAXED", C.Fitted, 90).AutoButtonColor = false
		end
		if kit.Fitted and not kit.Factory then
			button(row, "STOCK", C.Stock, 70).Activated:Connect(function()
				call("StockKit")
			end)
		end
	end
	renderGroups({ "Engine", "Induction" })
end

-- DRIVETRAIN: gearing choice, then clutch / gearbox / final drive / diff stages.
local function renderDrivetrain()
	label(content, "GEARING", 13, C.Accent, true)
	for _, g in state.Gearings or {} do
		local c = card()
		c.BackgroundColor3 = if g.Fitted then Color3.fromRGB(28, 52, 40) else C.Row
		label(c, g.Name, 14, C.Text, true)
		label(c, g.Explain, 12, C.Muted)
		local row = hrow(c)
		if g.Fitted then
			button(row, "FITTED", C.Fitted, 110).AutoButtonColor = false
		else
			local can = state.Cash >= g.Price
			local buy = button(
				row,
				if g.Price == 0 then "BACK TO STOCK" else `FIT {money(g.Price)}`,
				if can then C.Accent else C.RowHot,
				150
			)
			buy.Activated:Connect(function()
				call("SetGearing", g.Id)
			end)
		end
	end
	renderGroups({ "Transmission" })
end

-- LOOKS: colour swatches per group. Tap one to see it on the car (live preview), then FIT to buy
-- it or CANCEL to put the car back (Stock puts the factory part back for free).
local function renderLooks()
	label(
		content,
		"LEDs, wheels, glass and interior. Tap a colour to see it on your car, then FIT or CANCEL. Paint is in the paint shop.",
		13,
		C.Muted
	)
	for _, group in state.Cosmetics or {} do
		local c = card()
		label(c, string.upper(group.Name), 14, C.Text, true)
		label(c, group.Explain, 12, C.Muted)
		local current = preview
		if current and current.group == group.Id then
			local option = current.option
			label(c, `Previewing: {option.Name} on your car`, 13, C.Accent, true)
			local row = hrow(c)
			local can = state.Cash >= option.Price
			local fit = button(
				row,
				if option.Price == 0 then "BACK TO STOCK" else `FIT {money(option.Price)}`,
				if can then C.Accent else C.RowHot,
				150
			)
			fit.Activated:Connect(function()
				-- Keep the previewed colours on screen; the server now paints the same ones.
				call("BuyCosmetic", group.Id, option.Id)
				-- Bought: the server paints the same colours, so keep them. Refused: put the car back.
				local bought = false
				for _, g in state and state.Cosmetics or {} do
					for _, o in g.Options do
						if g.Id == group.Id and o.Id == option.Id and o.Fitted then
							bought = true
						end
					end
				end
				clearPreview(not bought)
				render()
			end)
			local cancel = button(row, "CANCEL", C.RowHot, 100)
			cancel.Activated:Connect(function()
				clearPreview(true)
				render()
			end)
		end
		local grid = make("Frame", {
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			Parent = c,
		})
		make("UIGridLayout", {
			CellSize = UDim2.new(0.33, -6, 0, 44),
			CellPadding = UDim2.fromOffset(6, 6),
			SortOrder = Enum.SortOrder.LayoutOrder,
			Parent = grid,
		})
		for i, option in group.Options do
			local swatch = make("TextButton", {
				BackgroundColor3 = option.Color or C.RowHot,
				Font = FONT_BOLD,
				TextSize = 11,
				TextWrapped = true,
				TextColor3 = Color3.new(1, 1, 1),
				TextStrokeTransparency = 0.4,
				Text = option.Name
					.. "\n"
					.. (if option.Fitted then "FITTED" elseif option.Price == 0 then "free" else money(option.Price)),
				LayoutOrder = i,
				AutoButtonColor = not option.Fitted,
				Parent = grid,
			})
			make("UICorner", { CornerRadius = UDim.new(0, 6), Parent = swatch })
			local previewing = current ~= nil and current.group == group.Id and current.option.Id == option.Id
			if option.Fitted then
				make("UIStroke", { Color = C.Fitted, Thickness = 2, Parent = swatch })
				-- tapping the fitted one drops a preview of this group
				swatch.Activated:Connect(function()
					if current and current.group == group.Id then
						clearPreview(true)
						render()
					end
				end)
			else
				if previewing then
					make("UIStroke", { Color = C.Accent, Thickness = 3, Parent = swatch })
				end
				swatch.Activated:Connect(function()
					showPreview(group.Id, option)
					render()
				end)
			end
		end
	end
end

local TABS = { "EXHAUST", "ENGINE", "DRIVETRAIN", "CHASSIS", "LOOKS", "DYNO", "SOUND" }
local tabButtons: { [string]: TextButton } = {}
for _, name in TABS do
	local b = button(tabsRow, name, C.RowHot, 78)
	b.TextSize = if UiKit.IsCompact() then 10 else 12
	b.LayoutOrder = table.find(TABS, name) or 0
	b.Activated:Connect(function()
		clearPreview(true)
		tab = name
		selected = nil
		orbit.yaw, orbit.pitch, orbit.zoom = 0, 0, 1
		previewSound(fittedExhaust())
		render()
	end)
	tabButtons[name] = b
end

function render()
	if not state then
		return
	end
	local vehicle = carId and CarConfig.Vehicles[carId]
	title.Text = if vehicle then string.upper(vehicle.DisplayName) else "TUNING"
	cashLabel.Text = money(state.Cash)
	for name, b in tabButtons do
		b.BackgroundColor3 = if name == tab then C.Accent else C.RowHot
	end
	clearContent()
	if tab == "EXHAUST" then
		renderExhaust()
	elseif tab == "ENGINE" then
		renderEngine()
	elseif tab == "DRIVETRAIN" then
		renderDrivetrain()
	elseif tab == "CHASSIS" then
		renderGroups({ "Chassis", "Extras" })
	elseif tab == "LOOKS" then
		renderLooks()
	elseif tab == "DYNO" then
		renderDyno()
	else
		renderSound()
	end
	setBodySeeThrough(tab == "EXHAUST")
	buildMarkers()
end

------------------------------------------------------------------------------------------------
-- Open / close

local isOpen = false

local function close()
	if not isOpen then
		return
	end
	isOpen = false
	revToken += 1
	gui.Enabled = false
	clearMarkers()
	setBodySeeThrough(false)
	setCamera(false)
	player:SetAttribute("InTuning", nil)
	player:SetAttribute("PreviewRpm", nil)
	player:SetAttribute("PreviewThrottle", nil)
	-- Put the real (server) tune sound and looks back.
	if car and carId and state then
		previewSound(fittedExhaust())
	end
	clearPreview(true)
	state, carId, car, selected = nil, nil, nil, nil
end

-- Is the car in a garage that may tune it? Returns nil, or why not (shown in the banner).
local function garageProblem(c: Model?): string?
	if player:GetAttribute("TuningShop") then
		return nil
	end
	local garageTier = player:GetAttribute("GarageTier")
	if typeof(garageTier) ~= "number" then
		return "Drive into a tuning garage (G on the map) to tune"
	end
	local id = c and c:GetAttribute("VehicleId")
	local vehicle = if typeof(id) == "string" then CarConfig.Vehicles[id] else nil
	local carTier = vehicle and (vehicle :: any).Tier or 1
	if carTier > garageTier then
		return `Tier {carTier} car: this garage only tunes up to tier {garageTier}. Find a tier {carTier}+ garage on the map`
	end
	return nil
end

local function stopped(c: Model): boolean
	local speed = tonumber(c:GetAttribute(Contract.Attributes.Speed)) or 0
	return math.abs(speed) < 4
end

local function canOpen(): boolean
	local c = myCar()
	if not c or player:GetAttribute("InMenu") or garageProblem(c) then
		return false
	end
	return stopped(c)
end

local function open()
	if isOpen then
		return
	end
	if not canOpen() then
		local c = myCar()
		local why = if c then garageProblem(c) else nil
		if c and not why and not stopped(c) then
			why = "Stop the car to tune"
		end
		if why then
			hint.Text = why
			hint.TextColor3 = C.Bad
			hintFlash = os.clock() + 3
		end
		return
	end
	car = myCar()
	carId = car and car:GetAttribute("VehicleId")
	if not carId then
		return
	end
	isOpen = true
	tab, selected = "EXHAUST", nil
	orbit.yaw, orbit.pitch, orbit.zoom = 0, 0, 1
	player:SetAttribute("InTuning", true)
	cutsceneStart = os.clock()
	setCamera(true)
	call("Get")
	if not state then
		close()
		return
	end
	-- The menu appears once the drive-in camera sweep has landed.
	local token = cutsceneStart
	task.delay(CUTSCENE_SECS * 0.85, function()
		if isOpen and token == cutsceneStart then
			gui.Enabled = true
		end
	end)
end

-- Studio tests: set player attribute DevTuning = true / false to open / close.
if RunService:IsStudio() then
	player:GetAttributeChangedSignal("DevTuning"):Connect(function()
		if player:GetAttribute("DevTuning") then
			open()
		else
			close()
		end
	end)
end

closeButton.Activated:Connect(close)
tuneButton.Activated:Connect(open)
-- The garage panel's TUNE button sets "OpenTuning" (to a fresh value each press); open() still
-- refuses unless the car is stopped in a garage that takes its tier.
player:GetAttributeChangedSignal("OpenTuning"):Connect(open)
UserInputService.InputBegan:Connect(function(input, processed)
	if processed or UserInputService:GetFocusedTextBox() then
		return
	end
	if input.KeyCode == Enum.KeyCode.T and not isOpen and player:GetAttribute("GarageTier") then
		open()
	elseif input.KeyCode == Enum.KeyCode.Escape and isOpen then
		close()
	end
end)

-- Orbit: drag (left mouse on the 3D view, or a finger) turns the camera, wheel / pinch zooms.
UserInputService.InputBegan:Connect(function(input, processed)
	if not isOpen or processed then
		return
	end
	if
		input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.MouseButton2
		or input.UserInputType == Enum.UserInputType.Touch
	then
		orbit.dragging = true
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if
		input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.MouseButton2
		or input.UserInputType == Enum.UserInputType.Touch
	then
		orbit.dragging = false
	end
end)
UserInputService.InputChanged:Connect(function(input, processed)
	if not isOpen then
		return
	end
	if
		orbit.dragging
		and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch)
	then
		orbit.yaw -= input.Delta.X * 0.008
		orbit.pitch += input.Delta.Y * 0.006
	elseif input.UserInputType == Enum.UserInputType.MouseWheel and not processed then
		orbit.zoom = math.clamp(orbit.zoom - input.Position.Z * 0.08, 0.55, 1.8)
	end
end)
UserInputService.TouchPinch:Connect(function(_, scale, _, _, processed)
	if isOpen and not processed then
		orbit.zoom = math.clamp(orbit.zoom / math.max(scale, 0.01) ^ 0.05, 0.55, 1.8)
	end
end)

-- Close the shop if the car goes away or leaves the garage; the TUNE button and the banner only
-- while the car is in a garage.
-- Driving in and stopping opens the shop by itself (once per visit; T / TUNE reopens it).
local stoppedSince: number? = nil
local autoOpenedThisVisit = false
RunService.Heartbeat:Connect(function()
	if isOpen and (not car or not car.Parent or garageProblem(car)) then
		close()
	end
	local inGarage = player:GetAttribute("GarageTier") ~= nil or player:GetAttribute("TuningShop") == true
	if not inGarage then
		autoOpenedThisVisit, stoppedSince = false, nil
	elseif not isOpen and not autoOpenedThisVisit then
		local c = myCar()
		if c and stopped(c) and not garageProblem(c) and not player:GetAttribute("InMenu") then
			stoppedSince = stoppedSince or os.clock()
			if os.clock() - (stoppedSince :: number) > 1 then
				autoOpenedThisVisit = true
				open()
			end
		else
			stoppedSince = nil
		end
	end
	tuneButton.Visible = inGarage and not isOpen and not player:GetAttribute("InMenu")
	-- Never over one of Abdur's big panels (LocalPlayer "AbdurPanelOpen").
	local panelUp = player:GetAttribute("AbdurPanelOpen") == true
	if os.clock() < hintFlash then
		hint.Visible = not isOpen and not panelUp
		return
	end
	if inGarage and not isOpen and not player:GetAttribute("InMenu") then
		local c = myCar()
		local why = garageProblem(c)
		local name = player:GetAttribute("GarageName")
		local where = if typeof(name) == "string"
			then `{string.upper(name)} · CARS UP TO TIER {player:GetAttribute("GarageTier")}`
			else "TUNING SHOP"
		hint.Text = if why
			then `{where}  ·  {why}`
			elseif c and not stopped(c) then `{where}  ·  stop to tune`
			else `{where}  ·  press TUNE (T) to tune your car`
		hint.TextColor3 = if why then C.Bad else C.Text
		hint.Visible = not panelUp
	else
		hint.Visible = false
	end
end)
