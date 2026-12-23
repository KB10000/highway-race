--!strict
-- First person in a detailed car: the dash shows the speed, so the on-screen speedometer moves to
-- the bottom-right corner, smaller, and leaves the wheel and dials clear. Back in place in every
-- other view. Computers only (touch screens keep the layout made round their buttons).
-- In every car: the button rail on the right and the help buttons step aside while you drive, and
-- come back when you slow down or move the mouse to the right edge. Their keys always work.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Rigs = require(ReplicatedStorage:WaitForChild("Nafis"):WaitForChild("Rigs"))
local player = Players.LocalPlayer
local SCALE = 0.72
local CASH = 0.44 -- the cash pill beside it, share of its width (Abdur/Client/Hud)

local moved: { frame: GuiObject, anchor: Vector2, position: UDim2, scale: UIScale }? = nil

local function wanted(): boolean
	if player:GetAttribute("CarView") ~= "FirstPerson" or (UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled) then
		return false
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	local car = seat and seat:FindFirstAncestorOfClass("Model")
	return car ~= nil and CollectionService:HasTag(car, "PlayerCar") and Rigs.Get(car) ~= nil
end

local HIDE_MPH, SHOW_MPH = 18, 8
local EDGE = 0.12 -- share of the screen at the right that brings the buttons back
local RAILS = { AbdurMenu = "Buttons", DrivingGuide = "QuickHelp" }
local hidden = false

local function speedNow(): number?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	return if seat and seat:IsA("VehicleSeat") then seat.AssemblyLinearVelocity.Magnitude * 0.28 * 2.237 else nil
end

local function rails()
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		return
	end
	local mph = speedNow()
	local camera = workspace.CurrentCamera
	local mouse = UserInputService:GetMouseLocation()
	local reaching = UserInputService.MouseBehavior == Enum.MouseBehavior.Default
		and camera ~= nil
		and mouse.X > camera.ViewportSize.X * (1 - EDGE)
	if not mph or mph < SHOW_MPH or reaching then
		hidden = false
	elseif mph > HIDE_MPH then
		hidden = true
	end
	local gui = player:FindFirstChildOfClass("PlayerGui")
	for screen, name in RAILS do
		local owner = gui and gui:FindFirstChild(screen)
		local frame = owner and owner:FindFirstChild(name)
		if frame and frame:IsA("GuiObject") and frame.Visible == hidden then
			frame.Visible = not hidden
		end
	end
end

while true do
	rails()
	local on = wanted()
	if moved and (not on or not moved.frame.Parent) then
		if moved.frame.Parent then
			moved.frame.AnchorPoint, moved.frame.Position = moved.anchor, moved.position
		end
		moved.scale:Destroy()
		moved = nil
	elseif on and not moved then
		local frame = player:WaitForChild("PlayerGui"):FindFirstChild("Speedometer", true)
		if frame and frame:IsA("GuiObject") then
			local scale = Instance.new("UIScale")
			scale.Name, scale.Scale, scale.Parent = "CockpitScale", SCALE, frame
			moved = { frame = frame, anchor = frame.AnchorPoint, position = frame.Position, scale = scale }
		end
	end
	if moved then
		moved.frame.AnchorPoint, moved.frame.Position =
			Vector2.one, UDim2.new(1, -math.ceil(moved.frame.AbsoluteSize.X * CASH) - 22, 1, -14)
	end
	task.wait(0.2)
end
