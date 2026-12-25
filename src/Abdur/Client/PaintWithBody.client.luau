--!strict
-- Painted parts that are not called Body, Roof or Mirrors (doors, boot lid and mirror caps of a car
-- with moving parts) follow the colour of their car's Body, wherever the car is shown: road, garage,
-- menu, shop, crates. A part opts in with the tag PaintWithBody.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TAG = "PaintWithBody"

local function follow(part: Instance)
	local car = part.Parent
	if not part:IsA("BasePart") or not car or part:IsDescendantOf(ReplicatedStorage) then
		return
	end
	local body = car:FindFirstChild("Body") or car:WaitForChild("Body", 10)
	if not body or not body:IsA("BasePart") then
		return
	end
	local function copy()
		part.Color, part.Material, part.Reflectance = body.Color, body.Material, body.Reflectance
	end
	copy()
	for _, property in { "Color", "Material", "Reflectance" } do
		local link = body:GetPropertyChangedSignal(property):Connect(copy)
		part.Destroying:Once(function()
			link:Disconnect()
		end)
	end
end

CollectionService:GetInstanceAddedSignal(TAG):Connect(function(part)
	task.spawn(follow, part)
end)
for _, part in CollectionService:GetTagged(TAG) do
	task.spawn(follow, part)
end
