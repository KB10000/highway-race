--!strict
-- Phones and tablets: sideways while driving, free to turn everywhere else (menus, garage, on foot).
-- The tutorial holds its own (Client/Prologue); DeathCameraActive says it, or a crash, has the screen.
local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")

local player = Players.LocalPlayer
local gui = player:WaitForChild("PlayerGui") :: PlayerGui
local FREE = StarterGui.ScreenOrientation
local LET_GO = 1.5 -- a respawn or a swap of cars must not turn the picture there and back

local asked = 0

local function driving(): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	return seat ~= nil and seat:IsA("VehicleSeat") and not player:GetAttribute("InMenu")
end

local function refresh()
	asked += 1
	if player:GetAttribute("DeathCameraActive") then
		return
	end
	if driving() then
		gui.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor
	elseif gui.ScreenOrientation ~= FREE then
		local mine = asked
		task.delay(LET_GO, function()
			if mine == asked and not driving() and not player:GetAttribute("DeathCameraActive") then
				gui.ScreenOrientation = FREE
			end
		end)
	end
end

local function watch(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid and humanoid:IsA("Humanoid") then
		humanoid:GetPropertyChangedSignal("SeatPart"):Connect(refresh)
	end
	refresh()
end

player.CharacterAdded:Connect(watch)
player:GetAttributeChangedSignal("InMenu"):Connect(refresh)
player:GetAttributeChangedSignal("DeathCameraActive"):Connect(refresh)
if player.Character then
	watch(player.Character)
end
