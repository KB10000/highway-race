--!strict
-- The very first thing a new player sees, before even the loading screen: who is behind the wheel.
-- Asked once and saved (Settings.DriverVoice); it decides how the driver of the opening sounds
-- (Client/Cinema/Voice). It asks about the character in the car, never about the person playing,
-- and says nothing about why. The answer is a Player attribute: "Male" | "Female" | "Other".
--    DriverChoice.Ask()                waits until they have chosen
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local DriverChoice = {}

DriverChoice.Kinds = { "Male", "Female", "Other" }
local WORDS = { Male = "MAN", Female = "WOMAN", Other = "OTHER" }
local FAMILY = "rbxasset://fonts/families/Montserrat.json"
local WHITE = Color3.new(1, 1, 1)
local HOT = Color3.fromRGB(255, 90, 46)

function DriverChoice.Get(): string?
	local kind = Players.LocalPlayer:GetAttribute("DriverVoice")
	return if table.find(DriverChoice.Kinds, kind) then kind else nil
end

function DriverChoice.Ask(): string
	local player = Players.LocalPlayer
	local known = DriverChoice.Get()
	if known then
		return known
	end
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.IgnoreGuiInset, gui.DisplayOrder, gui.ResetOnSpawn = "DriverChoice", true, 1000, false
	gui.ScreenInsets = Enum.ScreenInsets.None -- to the very edges, past a phone's notch
	local back = Instance.new("Frame")
	back.Size, back.BackgroundColor3, back.BorderSizePixel, back.Active, back.Parent = UDim2.fromScale(1, 1), Color3.fromRGB(8, 8, 14), 0, true, gui

	local title = Instance.new("TextLabel")
	title.AnchorPoint, title.Position, title.Size = Vector2.new(0.5, 1), UDim2.fromScale(0.5, 0.4), UDim2.fromScale(0.8, 0.075)
	title.BackgroundTransparency, title.Text, title.TextScaled, title.TextColor3 = 1, "WHO'S DRIVING?", true, WHITE
	title.FontFace = Font.new(FAMILY, Enum.FontWeight.Heavy, Enum.FontStyle.Italic)
	title.Parent = back

	local row = Instance.new("Frame")
	row.AnchorPoint, row.Position, row.Size, row.BackgroundTransparency = Vector2.new(0.5, 0), UDim2.fromScale(0.5, 0.48), UDim2.fromScale(0.86, 0.15), 1
	row.Parent = back
	local wide = Instance.new("UISizeConstraint")
	wide.MaxSize, wide.Parent = Vector2.new(1100, 150), row
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.FillDirection, list.HorizontalAlignment, list.Padding, list.Parent = Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, UDim.new(0.02, 0), row

	local chosen: string? = nil
	local first: TextButton? = nil
	for i, kind in DriverChoice.Kinds do
		local b = Instance.new("TextButton")
		b.Name, b.Size, b.Text, b.AutoButtonColor, b.LayoutOrder = kind, UDim2.fromScale(0.32, 1), WORDS[kind], false, i
		b.BackgroundColor3, b.BackgroundTransparency, b.BorderSizePixel = WHITE, 0.9, 0
		b.FontFace, b.TextColor3, b.TextScaled = Font.new(FAMILY, Enum.FontWeight.ExtraBold), WHITE, true
		local pad = Instance.new("UIPadding")
		pad.PaddingTop, pad.PaddingBottom, pad.PaddingLeft, pad.PaddingRight = UDim.new(0.32, 0), UDim.new(0.32, 0), UDim.new(0.08, 0), UDim.new(0.08, 0)
		pad.Parent = b
		local corner = Instance.new("UICorner")
		corner.CornerRadius, corner.Parent = UDim.new(0, 16), b
		local stroke = Instance.new("UIStroke")
		stroke.ApplyStrokeMode, stroke.Color, stroke.Transparency, stroke.Thickness, stroke.Parent = Enum.ApplyStrokeMode.Border, WHITE, 0.7, 2, b
		local function light(on: boolean)
			local info = TweenInfo.new(0.12)
			TweenService:Create(b, info, { BackgroundColor3 = if on then HOT else WHITE, BackgroundTransparency = if on then 0.05 else 0.9 }):Play()
			TweenService:Create(stroke, info, { Transparency = if on then 1 else 0.7 }):Play()
		end
		b.MouseEnter:Connect(function()
			light(true)
		end)
		b.MouseLeave:Connect(function()
			light(false)
		end)
		b.SelectionGained:Connect(function()
			light(true)
		end)
		b.SelectionLost:Connect(function()
			light(false)
		end)
		b.Activated:Connect(function()
			chosen = chosen or kind
		end)
		b.Parent = row
		first = first or b
	end
	gui.Parent = player:WaitForChild("PlayerGui")
	if UserInputService.GamepadEnabled then
		GuiService.SelectedObject = first
	end
	-- 1, 2, 3 on a keyboard.
	local keys = { Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three }
	ContextActionService:BindActionAtPriority("DriverChoice", function(_: string, state: Enum.UserInputState, input: InputObject)
		local i = table.find(keys, input.KeyCode)
		if i and state == Enum.UserInputState.Begin then
			chosen = chosen or DriverChoice.Kinds[i]
		end
		return Enum.ContextActionResult.Sink
	end, false, 5000, table.unpack(keys))
	while not chosen do
		task.wait()
	end
	ContextActionService:UnbindAction("DriverChoice")
	GuiService.SelectedObject = nil
	player:SetAttribute("DriverVoice", chosen)
	task.spawn(function() -- saved for good
		local storage = game:GetService("ReplicatedStorage")
		local nafis = storage:WaitForChild("Nafis", 60)
		local remotes = nafis and nafis:WaitForChild("Remotes", 60)
		local settings = remotes and remotes:WaitForChild("Nafis_Settings", 60)
		if settings and settings:IsA("RemoteFunction") then
			for _ = 1, 5 do
				local ok, saved = pcall(settings.InvokeServer, settings, "Set", { DriverVoice = chosen })
				if ok and saved and saved.DriverVoice == chosen then
					return
				end
				task.wait(1)
			end
		end
	end)
	for _, d in back:GetDescendants() do
		if d:IsA("TextButton") or d:IsA("TextLabel") then
			TweenService:Create(d, TweenInfo.new(0.25), { TextTransparency = 1, BackgroundTransparency = 1 }):Play()
		elseif d:IsA("UIStroke") then
			TweenService:Create(d, TweenInfo.new(0.25), { Transparency = 1 }):Play()
		end
	end
	local out = TweenService:Create(back, TweenInfo.new(0.5), { BackgroundTransparency = 1 })
	out.Completed:Connect(function()
		gui:Destroy()
	end)
	out:Play()
	return chosen :: string
end

return DriverChoice
