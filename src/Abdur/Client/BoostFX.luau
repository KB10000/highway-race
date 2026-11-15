--!strict
-- Nitro on screen (Nafis 2026-11-15: "screen-side part ... yes, in your HUD"): while your
-- car's NitroActive attribute is on (Nafis's CarController), streaks of light rush out
-- from the centre of the screen and the camera hums with a light shake. Strength grows
-- with speed. Nafis's controller already does the FOV kick and the exhaust flames.
-- Respects the "Screen flashes + police lights" setting (AbdurScreenLights = false = off).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Contract = require(ReplicatedStorage.Shared.Contract)
local Names = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("Names"))

local LINES = 26
local SHAKE = 0.06 -- radians at full strength (tiny)

local BoostFX = {}

function BoostFX.Start()
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "AbdurBoostFX"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 2 -- under the HUD
	gui:SetAttribute("Owner", Names.Owner)
	local holder = Instance.new("Frame")
	holder.Size = UDim2.fromScale(1, 1)
	holder.BackgroundTransparency = 1
	holder.Parent = gui

	type Streak = { frame: Frame, angle: number, progress: number, speed: number }
	local streaks: { Streak } = {}
	local random = Random.new()
	for _ = 1, LINES do
		local frame = Instance.new("Frame")
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.BorderSizePixel = 0
		frame.BackgroundColor3 = Color3.fromRGB(200, 230, 255)
		frame.BackgroundTransparency = 1
		frame.Parent = holder
		table.insert(streaks, {
			frame = frame,
			angle = random:NextNumber(0, math.pi * 2),
			progress = random:NextNumber(),
			speed = random:NextNumber(1.6, 2.6),
		})
	end
	gui.Parent = player:WaitForChild("PlayerGui")

	local strength = 0
	RunService.RenderStepped:Connect(function(dt)
		local car = Contract.GetPlayerCar(player)
		local body = car and car.PrimaryPart
		local on = car ~= nil
			and car:GetAttribute("NitroActive") == true
			and player:GetAttribute(Names.Attributes.ScreenLights) ~= false
		local mph = if body then Contract.Units.StudsPerSecondToMph(body.AssemblyLinearVelocity.Magnitude) else 0
		local target = if on then math.clamp(mph / 160, 0.35, 1) else 0
		strength += (target - strength) * math.clamp(dt * 6, 0, 1)
		holder.Visible = strength > 0.02
		if not holder.Visible then
			return
		end
		local size = holder.AbsoluteSize
		local radius = math.max(size.X, size.Y) * 0.75
		for _, streak in streaks do
			streak.progress += dt * streak.speed * (0.6 + strength)
			if streak.progress > 1 then
				streak.progress -= 1
				streak.angle = random:NextNumber(0, math.pi * 2)
			end
			-- From 25% of the way out to the edge, growing longer as it goes.
			local distance = radius * (0.25 + streak.progress * 0.75)
			local length = 30 + streak.progress * 140 * strength
			local x = size.X / 2 + math.cos(streak.angle) * distance
			local y = size.Y / 2 + math.sin(streak.angle) * distance
			streak.frame.Position = UDim2.fromOffset(x, y)
			streak.frame.Size = UDim2.fromOffset(length, 2)
			streak.frame.Rotation = math.deg(streak.angle)
			streak.frame.BackgroundTransparency = 1 - strength * 0.55 * math.sin(streak.progress * math.pi)
		end
		-- A light hum on the camera.
		local camera = workspace.CurrentCamera
		if camera then
			local t = os.clock()
			camera.CFrame = camera.CFrame
				* CFrame.Angles(
					math.sin(t * 37) * SHAKE * strength * 0.02,
					math.sin(t * 29) * SHAKE * strength * 0.02,
					0
				)
		end
	end)
end

return BoostFX
