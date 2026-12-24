--!strict
-- A small tab on the edge of the screen, half way up, for as long as somebody drives in the opening:
-- press it to change the camera (C, or Y on a pad, does the same), and under it, faintly, the keys.
-- It is not part of the lessons and never asks for anything (Nafis, 2026-12-24).
--    local close = SideTab.Open(gui, onPress)
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Keybinds = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Keybinds")) :: any

local SideTab = {}

local FAMILY = "rbxasset://fonts/families/Montserrat.json"
local WHITE, SOFT = Color3.new(1, 1, 1), Color3.fromRGB(206, 214, 228)
local NICE = { LeftShift = "SHIFT", RightShift = "SHIFT", LeftControl = "CTRL", Space = "SPACE", Return = "ENTER" }

local function key(action: string): string
	local value = Players.LocalPlayer:GetAttribute(`Keybind{action}`)
	local name = if Keybinds.IsValidKeyName(value) then value else Keybinds.Defaults[action]
	return NICE[name] or tostring(name):upper()
end

local function text(parent: Instance, words: string, position: UDim2, size: UDim2, weight: Enum.FontWeight, high: number, color: Color3, alpha: number, side: Enum.TextXAlignment): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency, l.Position, l.Size = 1, position, size
	l.FontFace = Font.new(FAMILY, weight, Enum.FontStyle.Normal)
	l.Text, l.TextSize, l.TextColor3, l.TextTransparency, l.TextXAlignment = words, high, color, alpha, side
	l.TextStrokeColor3, l.TextStrokeTransparency = Color3.new(), 0.75
	l.Parent = parent
	return l
end

function SideTab.Open(gui: Instance, onPress: () -> ()): () -> ()
	local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	-- Thumbs are on the right side of a phone, so there it sits on the left edge.
	local right = not touch
	local holder = Instance.new("CanvasGroup")
	holder.Name, holder.BackgroundTransparency, holder.GroupTransparency = "SideTab", 1, 1
	holder.AnchorPoint, holder.Position = Vector2.new(if right then 1 else 0, 0.5), UDim2.fromScale(if right then 1 else 0, 0.5)
	holder.Size = UDim2.fromOffset(132, 214)
	local scale = Instance.new("UIScale")
	scale.Parent = holder
	local camera = workspace.CurrentCamera
	local function fit()
		scale.Scale = math.clamp((if camera then camera.ViewportSize.Y else 900) / 900, 0.72, 1.5)
	end
	fit()

	local tab = Instance.new("TextButton")
	tab.Name, tab.Text, tab.AutoButtonColor, tab.Selectable = "Camera", "", false, false
	tab.AnchorPoint, tab.Position, tab.Size = Vector2.new(if right then 1 else 0, 0), UDim2.fromScale(if right then 1 else 0, 0), UDim2.fromOffset(58, 58)
	tab.BackgroundColor3, tab.BackgroundTransparency, tab.BorderSizePixel, tab.Parent = Color3.fromRGB(8, 10, 16), 0.62, 0, holder
	-- Round on the side that faces the road, flush with the edge on the other.
	local corner = Instance.new("UICorner")
	local round, square = UDim.new(0, 12), UDim.new(0, 0)
	corner.TopLeftRadius, corner.BottomLeftRadius = if right then round else square, if right then round else square
	corner.TopRightRadius, corner.BottomRightRadius = if right then square else round, if right then square else round
	corner.Parent = tab
	-- A camera, drawn: body, lens, viewfinder.
	local function shape(x: number, y: number, w: number, h: number, round: number, color: Color3, alpha: number): Frame
		local f = Instance.new("Frame")
		f.AnchorPoint, f.Position, f.Size = Vector2.new(0.5, 0.5), UDim2.new(0.5, x, 0, y), UDim2.fromOffset(w, h)
		f.BackgroundColor3, f.BackgroundTransparency, f.BorderSizePixel, f.Parent = color, alpha, 0, tab
		local c = Instance.new("UICorner")
		c.CornerRadius, c.Parent = UDim.new(0, round), f
		return f
	end
	shape(-4, 14, 9, 5, 2, WHITE, 0.15)
	shape(0, 23, 26, 16, 4, WHITE, 0.15)
	shape(0, 23, 10, 10, 5, Color3.fromRGB(20, 24, 34), 0)
	local word = text(tab, if touch then "VIEW" else "C  VIEW", UDim2.new(0, 0, 0, 36), UDim2.new(1, 0, 0, 14), Enum.FontWeight.Bold, 11, WHITE, 0.15, Enum.TextXAlignment.Center)

	local list = Instance.new("Frame")
	list.BackgroundTransparency, list.Position, list.Size, list.Parent = 1, UDim2.fromOffset(0, 66), UDim2.new(1, 0, 1, -66), holder
	local function write()
		list:ClearAllChildren()
		if touch then
			return -- their buttons are on the screen already
		end
		local pad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
		word.Text = if pad then "Y  VIEW" else "C  VIEW"
		local rows = if pad
			then { { "RT", "Gas" }, { "LT", "Brake" }, { "L", "Steer" }, { "B", "Handbrake" }, { "RB", "Nitro" } }
			else { { "W", "Gas" }, { "S", "Brake" }, { "A  D", "Steer" }, { key("Drift"), "Drift" }, { key("Handbrake"), "Handbrake" }, { key("Nitro"), "Nitro" } }
		for i, row in rows do
			local y = (i - 1) * 22
			local chip = text(list, row[1], UDim2.new(1, -56, 0, y), UDim2.fromOffset(48, 18), Enum.FontWeight.Bold, 11, WHITE, 0.25, Enum.TextXAlignment.Center)
			chip.BackgroundColor3, chip.BackgroundTransparency = Color3.fromRGB(8, 10, 16), 0.68
			local c = Instance.new("UICorner")
			c.CornerRadius, c.Parent = UDim.new(0, 5), chip
			text(list, row[2], UDim2.fromOffset(0, y), UDim2.new(1, -64, 0, 18), Enum.FontWeight.Medium, 12, SOFT, 0.3, Enum.TextXAlignment.Right)
		end
	end
	write()
	local connections = {
		tab.Activated:Connect(function()
			onPress()
			tab.BackgroundTransparency = 0.25
			TweenService:Create(tab, TweenInfo.new(0.35), { BackgroundTransparency = 0.62 }):Play()
		end),
		tab.MouseEnter:Connect(function()
			tab.BackgroundTransparency = 0.4
		end),
		tab.MouseLeave:Connect(function()
			tab.BackgroundTransparency = 0.62
		end),
		UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(write),
	}
	if camera then
		table.insert(connections, camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit))
	end
	holder.Parent = gui
	TweenService:Create(holder, TweenInfo.new(0.8), { GroupTransparency = 0.12 }):Play()
	return function()
		for _, connection in connections do
			connection:Disconnect()
		end
		local gone = TweenService:Create(holder, TweenInfo.new(0.3), { GroupTransparency = 1 })
		gone.Completed:Connect(function()
			holder:Destroy()
		end)
		gone:Play()
	end
end

-- How much nitro is left: a thin blue line in the corner. show(0..1) every frame; second result closes it.
function SideTab.Tank(gui: Instance): ((number) -> (), () -> ())
	local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local holder = Instance.new("CanvasGroup")
	holder.Name, holder.BackgroundTransparency, holder.GroupTransparency = "NitroTank", 1, 0.08
	-- (a phone has its pedals in the bottom corners)
	holder.AnchorPoint = if touch then Vector2.new(0.5, 1) else Vector2.new(1, 1)
	holder.Position = if touch then UDim2.new(0.5, 0, 1, -14) else UDim2.new(1, -26, 1, -26)
	holder.Size = UDim2.fromOffset(196, 28)
	local label = text(holder, "NITRO", UDim2.fromOffset(0, 0), UDim2.new(1, 0, 0, 14), Enum.FontWeight.Bold, 12, WHITE, 0.1, Enum.TextXAlignment.Right)
	local back = Instance.new("Frame")
	back.Position, back.Size, back.BackgroundColor3, back.BackgroundTransparency, back.BorderSizePixel, back.Parent = UDim2.fromOffset(0, 19), UDim2.new(1, 0, 0, 7), Color3.fromRGB(8, 10, 16), 0.45, 0, holder
	local bar = Instance.new("Frame")
	bar.AnchorPoint, bar.Position, bar.Size, bar.BorderSizePixel, bar.Parent = Vector2.new(1, 0), UDim2.fromScale(1, 0), UDim2.fromScale(1, 1), 0, back
	for _, f in { back, bar } do
		local c = Instance.new("UICorner")
		c.CornerRadius, c.Parent = UDim.new(1, 0), f
	end
	holder.Parent = gui
	local BLUE, LOW = Color3.fromRGB(64, 150, 255), Color3.fromRGB(150, 160, 178)
	return function(tank: number)
		bar.Size = UDim2.fromScale(math.clamp(tank, 0, 1), 1)
		bar.BackgroundColor3 = if tank < 0.12 then LOW else BLUE
		label.TextTransparency = if tank < 0.12 then 0.5 else 0.1
	end, function()
		holder:Destroy()
	end
end

return SideTab
