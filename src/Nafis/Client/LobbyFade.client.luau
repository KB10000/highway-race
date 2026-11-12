--!strict
-- Fade to black and back when the server spawns your car at a lobby (plan A17). Server/
-- PlayerCars sets the player attribute "SpawnFade" just before it places the car; this shows
-- black at once, holds while the car lands and the driver is fitted, then fades in.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local HOLD = 1.1
local FADE_IN = 0.8

local gui = Instance.new("ScreenGui")
gui.Name = "LobbyFade"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 50
gui.Parent = player:WaitForChild("PlayerGui")
local black = Instance.new("Frame")
black.Size = UDim2.fromScale(1, 1)
black.BackgroundColor3 = Color3.new(0, 0, 0)
black.BackgroundTransparency = 1
black.BorderSizePixel = 0
black.Parent = gui
local label = Instance.new("TextLabel")
label.AnchorPoint = Vector2.new(0.5, 0.5)
label.Position = UDim2.fromScale(0.5, 0.5)
label.Size = UDim2.fromOffset(400, 30)
label.BackgroundTransparency = 1
label.Font = Enum.Font.GothamBold
label.TextSize = 20
label.TextColor3 = Color3.new(1, 1, 1)
label.TextTransparency = 1
label.Text = ""
label.Parent = black

local token = 0
player:GetAttributeChangedSignal("SpawnFade"):Connect(function()
	token += 1
	local mine = token
	black.BackgroundTransparency = 0
	local lobby = player:GetAttribute("Lobby")
	label.Text = if lobby == "City" then "CITY STATION" elseif lobby == "Outskirts" then "HIGHWAY STATION" else ""
	label.TextTransparency = 0
	task.wait(HOLD)
	if mine ~= token then
		return
	end
	local info = TweenInfo.new(FADE_IN, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(black, info, { BackgroundTransparency = 1 }):Play()
	TweenService:Create(label, info, { TextTransparency = 1 }):Play()
end)
