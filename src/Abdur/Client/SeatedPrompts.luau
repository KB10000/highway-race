--!strict
-- Building doors only work on foot (Server/Interiors), so their prompts stay away while you sit in
-- a car instead of offering an E that does nothing.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local SeatedPrompts = {}

function SeatedPrompts.Start()
	local player = Players.LocalPlayer
	local seated = false
	local function set(door: Instance)
		if door:IsA("ProximityPrompt") then
			door.Enabled = not seated
		end
	end
	local function apply(now: boolean)
		if now ~= seated then
			seated = now
			for i, door in CollectionService:GetTagged("AbdurDoor") do
				set(door)
				if i % 400 == 0 then
					task.wait()
				end
			end
		end
	end
	CollectionService:GetInstanceAddedSignal("AbdurDoor"):Connect(function(door)
		if seated then
			task.defer(set, door)
		end
	end)
	local function watch(character: Model)
		local humanoid = character:WaitForChild("Humanoid", 20)
		if humanoid and humanoid:IsA("Humanoid") then
			humanoid:GetPropertyChangedSignal("SeatPart"):Connect(function()
				apply(humanoid.SeatPart ~= nil)
			end)
			apply(humanoid.SeatPart ~= nil)
		end
	end
	player.CharacterAdded:Connect(watch)
	if player.Character then
		task.spawn(watch, player.Character)
	end
end

return SeatedPrompts
