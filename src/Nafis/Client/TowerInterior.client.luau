--!strict
-- Furnishes the floor you are standing on in an enterable building (task 5 step 4).
-- Buildings mark themselves with an invisible part tagged "Enterable" (CollectionService):
--   CFrame      floor-0 centre, -Z towards the entrance (FloorThemes frame)
--   Seed        number, picks the floor themes
--   FloorH      studs per storey
--   Walkable    "0,10,20,30" walkable storey numbers
--   Width/Depth floor size inside the walls
--   CoreMin/CoreMax  Vector2 (x, z) keep-out for the elevator core (optional)
-- Only the local floor is built (client-side, no replication), from Assets/Nafis/InteriorKit,
-- with theme lighting and a floor label. Leaving the floor clears it.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local FloorThemes = require(ReplicatedStorage.Nafis.FloorThemes)

local player = Players.LocalPlayer
local assets = ReplicatedStorage:WaitForChild("Assets", 30)
local nafis = assets and assets:WaitForChild("Nafis", 30)
local kit = nafis and nafis:WaitForChild("InteriorKit", 10)
if not kit then
	print("[TowerInterior] Assets/Nafis/InteriorKit not imported yet (docs/import-list.md); floors stay empty")
	return
end

local LIGHT_STEP = 26
local MAX_LIGHTS = 12

local current: { key: string, folder: Folder }? = nil

local function walkable(tag: BasePart): { number }
	local list = {}
	for s in string.gmatch(tostring(tag:GetAttribute("Walkable") or "0"), "%-?%d+") do
		table.insert(list, tonumber(s) :: number)
	end
	return list
end

local function showLabel(text: string)
	local gui = player:FindFirstChildOfClass("PlayerGui")
	if not gui then
		return
	end
	local screen = gui:FindFirstChild("FloorLabel") :: ScreenGui? -- lihfolk-ignore: findfirstchild-chain (nil-checked below)
	if not screen then
		local s = Instance.new("ScreenGui")
		s.Name = "FloorLabel"
		s.ResetOnSpawn = false
		local label = Instance.new("TextLabel")
		label.Name = "Text"
		label.AnchorPoint = Vector2.new(0.5, 0)
		label.Position = UDim2.new(0.5, 0, 0, 70)
		label.Size = UDim2.fromOffset(420, 40)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamBold
		label.TextSize = 26
		label.TextColor3 = Color3.new(1, 1, 1)
		label.TextStrokeTransparency = 0.4
		label.Parent = s
		s.Parent = gui
		screen = s
	end
	local label = (screen :: ScreenGui):FindFirstChild("Text")
	if not label or not label:IsA("TextLabel") then
		return
	end
	label.Text = text
	label.TextTransparency = 0
	TweenService:Create(label, TweenInfo.new(1.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 2.5), {
		TextTransparency = 1,
	}):Play()
end

local function clear()
	if current then
		current.folder:Destroy()
		current = nil
		player:SetAttribute("InteriorMood", nil)
	end
end

local function build(tag: BasePart, storey: number, index: number, count: number)
	local seed = tonumber(tag:GetAttribute("Seed")) or 1
	local floorH = tonumber(tag:GetAttribute("FloorH")) or 14
	local width = tonumber(tag:GetAttribute("Width")) or 60
	local depth = tonumber(tag:GetAttribute("Depth")) or 40
	local theme = FloorThemes.ThemeFor(seed, index, count)
	local keepOut = {}
	local cmin, cmax = tag:GetAttribute("CoreMin"), tag:GetAttribute("CoreMax")
	if typeof(cmin) == "Vector2" and typeof(cmax) == "Vector2" then
		table.insert(keepOut, { x0 = cmin.X, x1 = cmax.X, z0 = cmin.Y, z1 = cmax.Y })
	end
	if index == 0 then -- keep the entrance walkway clear
		table.insert(keepOut, { x0 = -8, x1 = 8, z0 = -depth / 2, z1 = -depth / 2 + 10 })
	end
	local plan = FloorThemes.Plan(theme, width, depth, keepOut, seed * 101 + storey)

	local folder = Instance.new("Folder")
	folder.Name = "TowerInterior"
	local base = tag.CFrame * CFrame.new(0, storey * floorH + 0.25, 0)
	for _, p in plan do
		local template = kit:FindFirstChild(p.prop)
		if template and template:IsA("Model") then
			local model = template:Clone()
			local lift = FloorThemes.WallHung[p.prop] or 0
			model:PivotTo(base * CFrame.new(p.x, lift, p.z) * CFrame.Angles(0, p.yaw, 0))
			for _, part in model:GetDescendants() do
				if part:IsA("BasePart") then
					part.Anchored = true
					part.CanCollide = false
					part.CanQuery = false
					part.CastShadow = false
				end
			end
			model.Parent = folder
		end
	end
	-- Ceiling lights on a grid, theme colour.
	local light = theme.light
	local colour = Color3.fromRGB(light[1], light[2], light[3])
	local lights = 0
	for x = -width / 2 + LIGHT_STEP / 2, width / 2, LIGHT_STEP do
		for z = -depth / 2 + LIGHT_STEP / 2, depth / 2, LIGHT_STEP do
			if lights < MAX_LIGHTS then
				lights += 1
				local holder = Instance.new("Part")
				holder.Name = "Light"
				holder.Anchored = true
				holder.CanCollide = false
				holder.CanQuery = false
				holder.Transparency = 1
				holder.Size = Vector3.new(1, 1, 1)
				holder.CFrame = base * CFrame.new(x, floorH - 2, z)
				local point = Instance.new("PointLight")
				point.Color = colour
				point.Brightness = theme.brightness
				point.Range = LIGHT_STEP * 1.1
				point.Shadows = false
				point.Parent = holder
				holder.Parent = folder
			end
		end
	end
	folder.Parent = workspace
	current = { key = `{tag:GetFullName()}#{storey}`, folder = folder }
	player:SetAttribute("InteriorMood", theme.mood)
	showLabel(if storey == 0 then theme.label else `Floor {storey} - {theme.label}`)
end

local nextCheck = 0
RunService.Heartbeat:Connect(function()
	local now = os.clock()
	if now < nextCheck then
		return
	end
	nextCheck = now + 0.3
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		clear()
		return
	end
	for _, tag in CollectionService:GetTagged("Enterable") do
		if tag:IsA("BasePart") then
			local width = tonumber(tag:GetAttribute("Width")) or 60
			local depth = tonumber(tag:GetAttribute("Depth")) or 40
			local floorH = tonumber(tag:GetAttribute("FloorH")) or 14
			local localPos = tag.CFrame:PointToObjectSpace(root.Position)
			if math.abs(localPos.X) < width / 2 + 1 and math.abs(localPos.Z) < depth / 2 + 1 and localPos.Y > 0 then
				local storey = math.floor(localPos.Y / floorH)
				local list = walkable(tag)
				local index = table.find(list, storey)
				if index then
					local key = `{tag:GetFullName()}#{storey}`
					if not current or current.key ~= key then
						clear()
						build(tag, storey, index - 1, #list)
					end
					return
				end
			end
		end
	end
	clear()
end)
