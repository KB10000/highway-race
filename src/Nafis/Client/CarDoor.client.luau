--!strict
-- Getting out of / back into your car (docs/design-get-in-out.md). F (or the EXIT button on
-- touch) gets out while the car is nearly stopped; a "Get in" prompt on your own parked car
-- (only you see it) gets back in. The server (Server/PlayerCars, Nafis_CarDoor) checks
-- everything: speed, wanted level, ownership, distance.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Contract = require(ReplicatedStorage.Shared.Contract)

local player = Players.LocalPlayer
local remote = ReplicatedStorage.Nafis:WaitForChild("Remotes"):WaitForChild("Nafis_CarDoor") :: RemoteEvent

local EXIT_KEY = Enum.KeyCode.F
local EXIT_MAX_MPH = 5

local function drivingSlowly(): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local car = Contract.GetPlayerCar(player)
	if not humanoid or not car or not humanoid.SeatPart or not humanoid.SeatPart:IsA("VehicleSeat") then
		return false
	end
	if not humanoid.SeatPart:IsDescendantOf(car) then
		return false
	end
	local speed = tonumber(car:GetAttribute(Contract.Attributes.Speed)) or 0
	return Contract.Units.StudsPerSecondToMph(speed) <= EXIT_MAX_MPH
end

UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == EXIT_KEY and drivingSlowly() then
		remote:FireServer("Exit")
	end
end)

-- Touch: a small EXIT button while stopped in the car.
local gui = Instance.new("ScreenGui")
gui.Name = "CarDoor"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")
local exitButton = Instance.new("TextButton")
exitButton.AnchorPoint = Vector2.new(1, 0)
exitButton.Position = UDim2.new(1, -16, 0, 120)
exitButton.Size = UDim2.fromOffset(70, 36)
exitButton.BackgroundColor3 = Color3.fromRGB(30, 30, 36)
exitButton.TextColor3 = Color3.new(1, 1, 1)
exitButton.Font = Enum.Font.GothamBold
exitButton.TextSize = 14
exitButton.Text = "EXIT"
exitButton.Visible = false
exitButton.Parent = gui
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 8)
corner.Parent = exitButton
exitButton.Activated:Connect(function()
	if drivingSlowly() then
		remote:FireServer("Exit")
	end
end)

-- "Get in" prompt on the driver side of your own parked car.
local prompt: ProximityPrompt? = nil
local function updatePrompt()
	local car = Contract.GetPlayerCar(player)
	local parked = car and car:GetAttribute("Parked") == true
	local seat = car and car:FindFirstChildOfClass("VehicleSeat")
	-- Also when we're just standing outside our car (a spawn seat that didn't take).
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local outside = humanoid ~= nil
		and humanoid.SeatPart == nil
		and humanoid.Health > 0
		and not (character :: Model):GetAttribute("Fitting")
	if seat and (parked or outside) then
		if not prompt or prompt.Parent ~= seat then
			if prompt then
				prompt:Destroy()
			end
			local newPrompt = Instance.new("ProximityPrompt")
			newPrompt.ActionText = "Get in"
			newPrompt.ObjectText = "Your car"
			newPrompt.KeyboardKeyCode = Enum.KeyCode.E
			newPrompt.MaxActivationDistance = 12
			newPrompt.RequiresLineOfSight = false
			newPrompt.Triggered:Connect(function()
				remote:FireServer("Enter")
			end)
			newPrompt.Parent = seat
			prompt = newPrompt
		end
	elseif prompt then
		prompt:Destroy()
		prompt = nil
	end
end

task.spawn(function()
	while true do
		task.wait(0.25)
		updatePrompt()
		exitButton.Visible = UserInputService.TouchEnabled and drivingSlowly()
	end
end)
