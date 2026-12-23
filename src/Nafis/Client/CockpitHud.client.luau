--!strict
-- First person in a detailed car: the dash shows the speed, so the on-screen speedometer moves to
-- the bottom-right corner, smaller, and leaves the wheel and dials clear. Back in place in every
-- other view. Computers only (touch screens keep the layout made round their buttons).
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

while true do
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
