--!strict
-- No free way out of a chase (Abdur 2026-11-16: "you should not be able to return to main menu
-- when being chased; instead make it like GTA where there is a safe zone or garage"). While
-- Abdur's Police has you wanted (player attribute AbdurWanted > 0), Roblox's Reset Character
-- is switched off and a hint says where to go; Server/Menu already refuses the main menu.
-- Safe zones: the spawns, the tuning shop and every fuel station apron (Shared/SafeZones).

local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")

local player = Players.LocalPlayer
local blocked: boolean? = nil

local function setReset(allowed: boolean)
	-- SetCore isn't ready the instant the client starts; retry for a few seconds.
	for _ = 1, 20 do
		if pcall(StarterGui.SetCore, StarterGui, "ResetButtonCallback", allowed) then
			return
		end
		task.wait(0.5)
	end
end

local function update()
	local wanted = (tonumber(player:GetAttribute("AbdurWanted")) or 0) > 0
	if wanted == blocked then
		return
	end
	blocked = wanted
	task.spawn(setReset, not wanted)
	if wanted then
		pcall(StarterGui.SetCore, StarterGui, "SendNotification", {
			Title = "Wanted",
			Text = "Lose the cops first: get to a safe zone (fuel station, tuning shop or spawn).",
			Duration = 6,
		})
	end
end

player:GetAttributeChangedSignal("AbdurWanted"):Connect(update)
update()
