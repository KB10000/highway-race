--!strict
-- SHIELD $2,500 button over the speedometer: there only while the car has no shield. One tap (or T,
-- or D-pad up) buys one (Server/Shield). While a shield is on, the gauge shows its three plates.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local ShieldMath = require(AbdurShared:WaitForChild("ShieldMath"))
local UiKit = require(script.Parent.UiKit)

local KEY = Enum.KeyCode.T
local PAD = Enum.KeyCode.DPadUp
local STEEL = Color3.fromRGB(196, 222, 244)
local BAD = Color3.fromRGB(255, 96, 84)
local INK = Color3.fromRGB(9, 11, 18)
local SAY_FOR = 1.4 -- seconds an answer stays on the button

local ShieldButton = {}

local function money(n: number): string
	return (tostring(n):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

-- `gui` is the HUD it lives in, `frame` the speedometer. Returns what to call every frame.
function ShieldButton.new(gui: ScreenGui, frame: Frame): (car: Model) -> ()
	local player = Players.LocalPlayer
	local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local offer = `SHIELD  ${money(ShieldMath.Price)}` .. (if touch then "" else "   T")

	local button = Instance.new("TextButton")
	button.Name = "BuyShield"
	button.AnchorPoint = Vector2.new(0.5, 1)
	button.Position = UDim2.new(0.5, 0, 0, -5)
	button.Size = if touch then UDim2.fromOffset(148, 36) else UDim2.fromOffset(158, 26)
	button.BackgroundColor3 = INK
	button.BackgroundTransparency = 0.15
	button.AutoButtonColor = true
	button.FontFace = UiKit.BoldFont
	button.TextSize = 14
	button.TextColor3 = STEEL
	button.Text = offer
	button.Visible = false
	button.ZIndex = 8
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = button
	local edge = Instance.new("UIStroke")
	edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	edge.Thickness = 1.5
	edge.Color = STEEL
	edge.Transparency = 0.35
	edge.Parent = button
	button.Parent = frame
	UiKit.SoundOnly(button)

	local asking, saidAt = false, -math.huge
	local function say(message: string, color: Color3)
		saidAt = os.clock()
		button.Text = message
		button.TextColor3 = color
		edge.Color = color
	end
	local function buy()
		if asking or not button.Visible then
			return
		end
		local remote = AbdurShared.Remotes:FindFirstChild("Abdur_Shield")
		if not remote or not remote:IsA("RemoteFunction") then
			return
		end
		asking = true
		task.spawn(function()
			local ok, done, message = pcall(remote.InvokeServer, remote)
			asking = false
			if ok and done then
				UiKit.PlaySound("Unlock")
			else
				UiKit.PlaySound("Denied")
				say(if ok and typeof(message) == "string" then message else "TRY AGAIN", BAD)
			end
		end)
	end
	button.Activated:Connect(buy)
	UserInputService.InputBegan:Connect(function(input, handled)
		if handled or (input.KeyCode ~= KEY and input.KeyCode ~= PAD) then
			return
		end
		-- In a tune shop T opens the tuning screen.
		if gui.Enabled and frame.Visible and not player:GetAttribute("GarageTier") then
			buy()
		end
	end)

	local had = false
	return function(car: Model)
		local left, showing = ShieldMath.Read(car)
		if had and left == 0 and showing then
			UiKit.PlaySound("Flash", 0.7)
		end
		had = left > 0
		button.Visible = not showing
		if saidAt > 0 and os.clock() - saidAt > SAY_FOR then
			saidAt = -math.huge
			button.Text = offer
			button.TextColor3 = STEEL
			edge.Color = STEEL
		end
	end
end

return ShieldButton
