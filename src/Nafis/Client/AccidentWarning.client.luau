-- CAR ACCIDENT warning (Server/Accidents, CarConfig.Accidents; Nafis 2026-12-13).
-- While you drive towards an accident scene that has its Warn attribute on (pre-existing
-- crashes, and live crashes once police and the ambulance are there), a small chip above the
-- minimap shows how far ahead it is (Abdur 2026-12-20: the big yellow banner over the road was
-- in the way). Live crashes happening in front of you get no warning.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contract = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Contract"))
local CarConfig = require(ReplicatedStorage:WaitForChild("Nafis"):WaitForChild("CarConfig"))
local UiKit = require(script.Parent.Parent:WaitForChild("Abdur"):WaitForChild("UiKit"))
local HudDock = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("HudDock"))

local Highway = Contract.Highway
local CFG = CarConfig.Accidents
local player = Players.LocalPlayer
local YELLOW = Color3.fromRGB(255, 204, 0)
local INK = Color3.fromRGB(20, 18, 10)

local gui = Instance.new("ScreenGui")
gui.Name = "AccidentWarning"
gui.ResetOnSpawn = false
gui.DisplayOrder = 3 -- with the minimap
gui:SetAttribute("Owner", "Nafis")
UiKit.HideInMenu(gui)

local banner = Instance.new("Frame")
banner.Name = "Banner"
banner.BackgroundColor3 = HudDock.Colors.Glass
banner.BackgroundTransparency = 0.12
banner.BorderSizePixel = 0
banner.Visible = false
banner.Parent = gui
UiKit.Corner(banner, 7)
local stroke = Instance.new("UIStroke")
stroke.Color = YELLOW
stroke.Transparency = 0.35
stroke.Thickness = 1.5
stroke.Parent = banner

-- Just above the minimap; on touch (map at the top) under the map, or under the trap chips on
-- a portrait phone.
local function place()
	local size = gui.AbsoluteSize
	if size.X < 100 or size.Y < 100 then
		return
	end
	local dock = HudDock.Layout(size.X, size.Y, UiKit.IsCompact())
	local y = dock.map.y - 38
	if UiKit.IsCompact() then
		y = dock.map.y + dock.map.h + 8
		if dock.chips.y >= y then
			y = dock.chips.y + dock.maxChips * (dock.chips.h + dock.chipGap)
		end
	end
	banner.Position = UDim2.fromOffset(dock.map.x, y)
	banner.Size = UDim2.fromOffset(150, 28)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)

-- The caution sign: a yellow triangle with a black edge and "!" (drawn, so it looks the same
-- on every device).
local caution = Instance.new("Frame")
caution.Name = "Caution"
caution.BackgroundTransparency = 1
caution.Position = UDim2.fromOffset(6, 4)
caution.Size = UDim2.fromOffset(52, 50)
local cautionScale = Instance.new("UIScale")
cautionScale.Scale = 0.4
cautionScale.Parent = caution
caution.Parent = banner
local function edge(x0: number, y0: number, x1: number, y1: number, thick: number, color: Color3, z: number)
	local line = Instance.new("Frame")
	local dx, dy = x1 - x0, y1 - y0
	local len = math.sqrt(dx * dx + dy * dy)
	line.AnchorPoint = Vector2.new(0.5, 0.5)
	line.Position = UDim2.fromOffset((x0 + x1) / 2, (y0 + y1) / 2)
	line.Size = UDim2.fromOffset(len + thick * 0.6, thick)
	line.Rotation = math.deg(math.atan2(dy, dx))
	line.BackgroundColor3 = color
	line.BorderSizePixel = 0
	line.ZIndex = z
	line.Parent = caution
	return line
end
-- filled triangle from horizontal strips, then a black outline
for i = 0, 22 do
	local y = 6 + i * 1.8
	local half = (y - 4) * 0.56
	local strip = Instance.new("Frame")
	strip.BackgroundColor3 = YELLOW
	strip.BorderSizePixel = 0
	strip.Position = UDim2.fromOffset(26 - half, y)
	strip.Size = UDim2.fromOffset(half * 2, 2)
	strip.ZIndex = 2
	strip.Parent = caution
end
edge(26, 3, 3, 46, 4, INK, 3)
edge(26, 3, 49, 46, 4, INK, 3)
edge(3, 46, 49, 46, 4, INK, 3)
local bang = Instance.new("TextLabel")
bang.BackgroundTransparency = 1
bang.Position = UDim2.fromOffset(16, 13)
bang.Size = UDim2.fromOffset(20, 30)
bang.FontFace = UiKit.BoldFont
bang.Text = "!"
bang.TextColor3 = INK
bang.TextScaled = true
bang.ZIndex = 4
bang.Parent = caution

local title = Instance.new("TextLabel")
title.Name = "Title"
title.BackgroundTransparency = 1
title.Position = UDim2.fromOffset(34, 0)
title.Size = UDim2.new(0, 60, 1, 0)
title.FontFace = UiKit.BoldFont
title.Text = "CRASH"
title.TextColor3 = HudDock.Colors.Text
title.TextSize = 14
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = banner
local detail = Instance.new("TextLabel")
detail.Name = "Detail"
detail.BackgroundTransparency = 1
detail.Position = UDim2.new(1, -70, 0, 0)
detail.Size = UDim2.new(0, 60, 1, 0)
detail.FontFace = UiKit.Font
detail.Text = ""
detail.TextColor3 = YELLOW
detail.TextSize = 14
detail.TextXAlignment = Enum.TextXAlignment.Right
detail.Parent = banner

gui.Parent = player:WaitForChild("PlayerGui")
place()

-- ---------- which scene is ahead of me ----------
local function myCar(): Model?
	for _, car in CollectionService:GetTagged(Contract.Tags.PlayerCar) do
		if car:IsA("Model") and car:GetAttribute("OwnerUserId") == player.UserId then
			return car
		end
	end
	return nil
end

local HALF = Highway.GetRoadWidth() / 2 + Highway.ShoulderWidth
local function onSouth(lateral: number): boolean?
	if math.abs(lateral) <= HALF then
		return false
	elseif math.abs(lateral - Highway.GetSouthboundOffset()) <= HALF then
		return true
	end
	return nil
end

-- Distance ahead (studs) to `scene` along my way, or nil if it isn't ahead of me.
local function aheadOf(scene: Instance, body: BasePart): number?
	local velocity = body.AssemblyLinearVelocity
	if scene:GetAttribute("Kind") == "Freeway" then
		local position, forward = scene:GetAttribute("Position"), scene:GetAttribute("Forward")
		if typeof(position) ~= "Vector3" or typeof(forward) ~= "Vector3" then
			return nil
		end
		local rel = position - body.Position
		local ahead = rel:Dot(forward)
		local side = (rel - forward * ahead)
		if velocity:Dot(forward) > 5 and Vector3.new(side.X, 0, side.Z).Magnitude < 60 then
			return ahead
		end
		return nil
	end
	local along = scene:GetAttribute("Along")
	if typeof(along) ~= "number" then
		return nil
	end
	local mine, lateral = Highway.Locate(body.Position)
	local south = onSouth(lateral)
	if south == nil or south ~= (scene:GetAttribute("South") == true) then
		return nil
	end
	local sign = if south then -1 else 1
	if velocity:Dot(Highway.DirectionAt(mine)) * sign < 5 then
		return nil -- not driving towards it
	end
	return Highway.Delta(mine, along) * sign
end

local showing = false
local function show(ahead: number)
	local feet = math.max(math.floor(ahead * 0.92 / 10 + 0.5) * 10, 10)
	detail.Text = `{feet} FT`
	showing = true
	banner.Visible = true
end

local function hide()
	if showing then
		showing = false
		banner.Visible = false
	end
end

while true do
	task.wait(0.2)
	local car = myCar()
	local body = car and car.PrimaryPart
	local best: number? = nil
	if body and player:GetAttribute("OnFoot") ~= true then
		local scenes = CollectionService:GetTagged("AccidentScene")
		table.move(CollectionService:GetTagged("AccidentSoon"), 1, 99, #scenes + 1, scenes) -- about to happen
		for _, scene in scenes do
			if scene:GetAttribute("Warn") then
				local ahead = aheadOf(scene, body)
				if ahead and ahead > CFG.WarnUntil and ahead < CFG.WarnFrom then
					best = if best then math.min(best, ahead) else ahead
				end
			end
		end
	end
	if best then
		show(best)
	else
		hide()
	end
end
