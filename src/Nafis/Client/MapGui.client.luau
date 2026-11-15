--!strict
-- GTA-style map (task 4c, Nafis 2026-11-15): a north-up minimap in the bottom-left corner that
-- follows the car (police show as red dots), and a full map on M (or a click on the minimap).
-- Drawn once from road data: the beltway loop (Shared/Highway), the interchange network
-- (workspace.Nafis.Interchanges.InterchangePathData) and the city grid (Shared/CityLayout).
-- Map axes: right = world +X, down = world +Z (the highway runs up the map).

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local CityLayout = require(ReplicatedStorage.Shared.CityLayout)
local Highway = Contract.Highway

local player = Players.LocalPlayer

local COLORS = {
	Background = Color3.fromRGB(28, 33, 40),
	Beltway = Color3.fromRGB(255, 196, 64),
	Network = Color3.fromRGB(235, 236, 240),
	City = Color3.fromRGB(140, 148, 160),
	Player = Color3.fromRGB(255, 255, 255),
	Police = Color3.fromRGB(255, 60, 60),
	Frame = Color3.fromRGB(12, 14, 18),
}
local MINI_SIZE = 220 -- px
local MINI_SCALE = 0.045 -- px per stud (~4,900 studs across)

type Seg = { a: Vector2, b: Vector2, w: number, color: Color3, order: number }
local segs: { Seg } = {}
local lo, hi = Vector2.new(math.huge, math.huge), Vector2.new(-math.huge, -math.huge)

local function flat(p: Vector3): Vector2
	return Vector2.new(p.X, p.Z)
end

local function addLine(points: { Vector3 }, width: number, color: Color3, order: number)
	for i = 2, #points do
		local a, b = flat(points[i - 1]), flat(points[i])
		if (b - a).Magnitude > 1 then
			table.insert(segs, { a = a, b = b, w = width, color = color, order = order })
			lo = Vector2.new(math.min(lo.X, a.X, b.X), math.min(lo.Y, a.Y, b.Y))
			hi = Vector2.new(math.max(hi.X, a.X, b.X), math.max(hi.Y, a.Y, b.Y))
		end
	end
end

local function collect()
	table.clear(segs)
	-- Beltway: both carriageways as one thick line down the middle of the median.
	local mid = Highway.GetSouthboundOffset() / 2
	local loop = {}
	for along = 0, Highway.LoopLength, 300 do
		table.insert(loop, Highway.Point(along, mid))
	end
	table.insert(loop, Highway.Point(0, mid))
	addLine(loop, 170, COLORS.Beltway, 3)
	-- Interchange network (ramps, radials, rings, links), thinned to ~120-stud steps.
	local root = workspace:FindFirstChild("Nafis")
	local folder = root and root:FindFirstChild("Interchanges")
	local holder = folder and folder:FindFirstChild("InterchangePathData")
	if holder and holder:IsA("StringValue") then
		local ok, data = pcall(HttpService.JSONDecode, HttpService, holder.Value)
		if ok and type(data) == "table" and type(data.paths) == "table" then
			for _, path in data.paths do
				local pts, last = {}, nil
				for i, q in path.points or {} do
					local p = Vector3.new(q[1], q[2], q[3])
					if not last or (p - last).Magnitude >= 120 or i == #path.points then
						table.insert(pts, p)
						last = p
					end
				end
				addLine(pts, math.max(tonumber(path.width) or 40, 40), COLORS.Network, 2)
			end
		end
	end
	-- City grid: avenues along the highway, cross streets between them, both sides.
	local first, last = CityLayout.StreetAlong(0), CityLayout.StreetAlong(CityLayout.Streets - 1)
	for _, side in { "E", "W" } :: { CityLayout.Side } do
		local x0, x1 = CityLayout.AvenueX(side, 0), CityLayout.AvenueX(side, CityLayout.Avenues - 1)
		for k = 0, CityLayout.Avenues - 1 do
			local x = CityLayout.AvenueX(side, k)
			addLine({ CityLayout.Point(x, first), CityLayout.Point(x, last) }, 50, COLORS.City, 1)
		end
		for j = 0, CityLayout.Streets - 1 do
			local along = CityLayout.StreetAlong(j)
			addLine({ CityLayout.Point(x0, along), CityLayout.Point(x1, along) }, 40, COLORS.City, 1)
		end
	end
	table.sort(segs, function(a, b)
		return a.order < b.order
	end)
end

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

-- Road segments as rotated frames on `canvas` at `scale` px per stud.
local function draw(canvas: Frame, scale: number, minPx: number)
	for _, c in canvas:GetChildren() do
		if c.Name == "Road" then
			c:Destroy()
		end
	end
	canvas.Size = UDim2.fromOffset((hi.X - lo.X) * scale, (hi.Y - lo.Y) * scale)
	for i, s in segs do
		local d = s.b - s.a
		local centre = ((s.a + s.b) / 2 - lo) * scale
		local thick = math.max(s.w * scale, minPx)
		make("Frame", {
			Name = "Road",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(centre.X, centre.Y),
			Size = UDim2.fromOffset(d.Magnitude * scale + thick, thick),
			Rotation = math.deg(math.atan2(d.Y, d.X)),
			BackgroundColor3 = s.color,
			BorderSizePixel = 0,
			ZIndex = 2 + s.order,
			LayoutOrder = i,
			Parent = canvas,
		})
	end
end

------------------------------------------------------------------------------------------------
-- GUI

local gui = make("ScreenGui", {
	Name = "MapGui",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 3,
	Parent = player:WaitForChild("PlayerGui"),
})

-- Minimap
local mini = make("Frame", {
	Name = "Minimap",
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 16, 1, -16),
	Size = UDim2.fromOffset(MINI_SIZE, MINI_SIZE),
	BackgroundColor3 = COLORS.Background,
	ClipsDescendants = true,
	Parent = gui,
})
make("UICorner", { CornerRadius = UDim.new(0, 14), Parent = mini })
make("UIStroke", { Color = COLORS.Frame, Thickness = 3, Parent = mini })
local miniCanvas = make("Frame", { Name = "Canvas", BackgroundTransparency = 1, Parent = mini })
local miniArrow = make("TextLabel", {
	Name = "Player",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(24, 24),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBlack,
	Text = "▲",
	TextSize = 22,
	TextColor3 = COLORS.Player,
	TextStrokeTransparency = 0.2,
	ZIndex = 20,
	Parent = mini,
})
local miniHint = make("TextLabel", {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -8, 0, 6),
	Size = UDim2.fromOffset(60, 16),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	Text = "MAP [M]",
	TextSize = 11,
	TextColor3 = COLORS.Network,
	TextXAlignment = Enum.TextXAlignment.Right,
	ZIndex = 20,
	Parent = mini,
})
local miniButton = make("TextButton", {
	BackgroundTransparency = 1,
	Size = UDim2.fromScale(1, 1),
	Text = "",
	ZIndex = 25,
	Parent = mini,
})
local _ = miniHint

-- Full map
local full = make("Frame", {
	Name = "FullMap",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.new(0, 0, 0),
	BackgroundTransparency = 0.35,
	Visible = false,
	ZIndex = 30,
	Parent = gui,
})
local fullBoard = make("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	BackgroundColor3 = COLORS.Background,
	ZIndex = 31,
	Parent = full,
})
make("UICorner", { CornerRadius = UDim.new(0, 12), Parent = fullBoard })
make("UIStroke", { Color = COLORS.Frame, Thickness = 4, Parent = fullBoard })
local fullCanvas = make("Frame", { Name = "Canvas", BackgroundTransparency = 1, Parent = fullBoard })
local fullArrow = make("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Size = UDim2.fromOffset(30, 30),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBlack,
	Text = "▲",
	TextSize = 26,
	TextColor3 = COLORS.Player,
	TextStrokeTransparency = 0,
	ZIndex = 40,
	Parent = fullBoard,
})
make("TextLabel", {
	Position = UDim2.fromOffset(0, -34),
	Size = UDim2.new(1, 0, 0, 28),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBlack,
	Text = "MAP   [M] to close",
	TextSize = 20,
	TextColor3 = COLORS.Network,
	ZIndex = 40,
	Parent = fullBoard,
})
local downtown = make("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Size = UDim2.fromOffset(140, 22),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBlack,
	Text = "DOWNTOWN",
	TextSize = 16,
	TextColor3 = COLORS.Beltway,
	TextStrokeTransparency = 0.3,
	ZIndex = 40,
	Parent = fullBoard,
})
local closeFull = make("TextButton", {
	BackgroundTransparency = 1,
	Size = UDim2.fromScale(1, 1),
	Text = "",
	ZIndex = 30,
	Parent = full,
})

------------------------------------------------------------------------------------------------
-- State

local built = false
local fullScale = 0.01

local function build()
	collect()
	if #segs == 0 then
		return
	end
	built = true
	draw(miniCanvas, MINI_SCALE, 2)
end

local function layoutFull()
	local camera = workspace.CurrentCamera
	local view = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	if view.X < 200 or view.Y < 200 then
		view = Vector2.new(1280, 720) -- a hidden / not-yet-shown window reports a tiny viewport
	end
	local span = hi - lo
	fullScale = math.min(view.X * 0.9 / span.X, (view.Y * 0.9 - 40) / span.Y)
	fullBoard.Size = UDim2.fromOffset(span.X * fullScale, span.Y * fullScale)
	draw(fullCanvas, fullScale, 2)
	local centre = flat(CityLayout.Point(0, (CityLayout.Start + CityLayout.End) / 2))
	local p = (centre - lo) * fullScale
	downtown.Position = UDim2.fromOffset(p.X, p.Y)
end

local function setFull(on: boolean)
	if on and not built then
		build()
	end
	if on and built then
		layoutFull()
	end
	full.Visible = on and built
	mini.Visible = not full.Visible
end

miniButton.Activated:Connect(function()
	setFull(true)
end)
closeFull.Activated:Connect(function()
	setFull(false)
end)
UserInputService.InputBegan:Connect(function(input, processed)
	if processed or UserInputService:GetFocusedTextBox() then
		return
	end
	if input.KeyCode == Enum.KeyCode.M then
		setFull(not full.Visible)
	elseif input.KeyCode == Enum.KeyCode.Escape and full.Visible then
		setFull(false)
	end
end)

-- Studio tests: player attribute DevMap = true / false opens / closes the full map.
if RunService:IsStudio() then
	player:GetAttributeChangedSignal("DevMap"):Connect(function()
		setFull(player:GetAttribute("DevMap") == true)
	end)
end

-- Police dots on the minimap (pooled).
local dots: { Frame } = {}
local function dot(i: number): Frame
	local d = dots[i]
	if not d then
		d = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(8, 8),
			BackgroundColor3 = COLORS.Police,
			BorderSizePixel = 0,
			ZIndex = 15,
			Parent = mini,
		})
		make("UICorner", { CornerRadius = UDim.new(1, 0), Parent = d })
		dots[i] = d
	end
	return d
end

local nextTry = 0
RunService.Heartbeat:Connect(function()
	if not built then
		local now = os.clock()
		if now >= nextTry then
			nextTry = now + 3 -- the network data replicates in after the world builds
			build()
		end
		mini.Visible = false
		return
	end
	local car = Contract.GetPlayerCar(player)
	local character = player.Character
	local focus: BasePart? = (car and car.PrimaryPart)
		-- lihfolk-ignore: findfirstchild-chain (guarded by 'character and', result checked below)
		or (character and character:FindFirstChild("HumanoidRootPart") :: BasePart?)
	local hidden = player:GetAttribute("InMenu") or player:GetAttribute("InTuning")
	mini.Visible = not full.Visible and focus ~= nil and not hidden
	if not focus then
		return
	end
	local p = flat(focus.Position)
	local look = focus.CFrame.LookVector
	local heading = math.deg(math.atan2(look.X, -look.Z))
	local half = MINI_SIZE / 2
	local rel = (p - lo) * MINI_SCALE
	miniCanvas.Position = UDim2.fromOffset(half - rel.X, half - rel.Y)
	miniArrow.Rotation = heading
	if full.Visible then
		local fp = (p - lo) * fullScale
		fullArrow.Position = UDim2.fromOffset(fp.X, fp.Y)
		fullArrow.Rotation = heading
	end
	-- Police within the minimap's view.
	local n = 0
	for _, police in CollectionService:GetTagged("PoliceCar") do
		if police:IsA("Model") then
			local q = flat(police:GetPivot().Position)
			local offset = (q - p) * MINI_SCALE
			if math.abs(offset.X) < half - 6 and math.abs(offset.Y) < half - 6 then
				n += 1
				dot(n).Position = UDim2.fromOffset(half + offset.X, half + offset.Y)
				dot(n).Visible = true
			end
		end
	end
	for i = n + 1, #dots do
		dots[i].Visible = false
	end
end)
