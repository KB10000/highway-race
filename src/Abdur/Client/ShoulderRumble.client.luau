--!strict
-- The rumble strip on the highway's left shoulder: it buzzes the moment the tyres are on it,
-- and after a short grace it drags the car down (Shared/ShoulderRules has the numbers and why).
-- The drag goes through Nafis's DriveHook, only while no scene of his is using it.

local HapticService = game:GetService("HapticService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Contract = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Contract"))
local ShoulderRules = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("ShoulderRules"))
local DriveHook = require(script.Parent.Parent:WaitForChild("Nafis"):WaitForChild("DriveHook")) :: any

local player = Players.LocalPlayer
local CAP = Contract.Units.MphToStudsPerSecond(ShoulderRules.CapMph)
local MIN_SPEED = Contract.Units.MphToStudsPerSecond(ShoulderRules.MinMph)
local SHAKE = 0.05 -- studs the picture trembles at full speed
local FIRST_PERSON = 0.4 -- of that from the driver's seat, where several shakes add up (Nafis, 2026-12-31)
local FULL_SPEED = Contract.Units.MphToStudsPerSecond(150)

local clock = 0
local buzz = 0 -- 0..1, eased
local ours = false -- the limit in DriveHook is this script's
local padOn = false

local function release()
	if ours then
		ours = false
		if DriveHook.limit == CAP then
			DriveHook.limit, DriveHook.limitRate = nil, nil
		end
	end
end

local function rumblePad(strength: number)
	local on = strength > 0.05
	if on or padOn then
		padOn = on
		if UserInputService.GamepadEnabled then
			HapticService:SetMotor(Enum.UserInputType.Gamepad1, Enum.VibrationMotor.Large, strength * 0.5)
		end
	end
end

RunService.Heartbeat:Connect(function(dt)
	local car = Contract.GetPlayerCar(player)
	local body = car and car.PrimaryPart
	local speed = if body then body.AssemblyLinearVelocity.Magnitude else 0
	local on = body ~= nil
		and speed > MIN_SPEED
		and not player:GetAttribute("InMenu")
		and not player:GetAttribute("InTuning")
		and ShoulderRules.IsOn(body.Position)
	clock = ShoulderRules.Step(clock, on, dt)
	buzz += ((if on then math.min(speed / FULL_SPEED, 1) else 0) - buzz) * math.min(dt * 12, 1)
	rumblePad(buzz)

	if on and clock >= ShoulderRules.Grace then
		if DriveHook.limit == nil and not DriveHook.drive and not DriveHook.frozen then
			ours = true
			DriveHook.limit, DriveHook.limitRate = CAP, ShoulderRules.Brake
		end
	else
		release()
	end
end)

-- The tremble, after the camera scripts have placed the picture.
RunService:BindToRenderStep("AbdurShoulderRumble", Enum.RenderPriority.Camera.Value + 6, function()
	local camera = workspace.CurrentCamera
	if buzz < 0.05 or not camera then
		return
	end
	local t = os.clock()
	local size = SHAKE * buzz * (if player:GetAttribute("CarView") == "FirstPerson" then FIRST_PERSON else 1)
	camera.CFrame *= CFrame.new(math.sin(t * 71) * size * 0.5, math.sin(t * 97) * size, 0)
end)
