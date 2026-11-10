--!strict
-- Flashes the red/blue light bars on every PoliceCar. Client-side only, so it costs
-- no network traffic.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Names = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("Names"))

local RED = Color3.fromRGB(255, 30, 30)
local BLUE = Color3.fromRGB(30, 80, 255)
local FLASH_INTERVAL = 0.25

local PoliceLights = {}

function PoliceLights.Start()
	task.spawn(function()
		local phase = false
		while true do
			task.wait(FLASH_INTERVAL)
			phase = not phase
			for _, car in CollectionService:GetTagged(Names.Tags.PoliceCar) do
				local left = car:FindFirstChild("LightLeft")
				local right = car:FindFirstChild("LightRight")
				if left and left:IsA("BasePart") and right and right:IsA("BasePart") then
					left.Color = if phase then RED else BLUE
					right.Color = if phase then BLUE else RED
					for _, bar in { left, right } do
						local glow = bar:FindFirstChild("Glow")
						if glow and glow:IsA("PointLight") then
							glow.Color = bar.Color
						end
					end
				end
			end
		end
	end)
end

return PoliceLights
