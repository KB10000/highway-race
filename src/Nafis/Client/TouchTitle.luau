--!strict
-- The words on Roblox's own touch buttons (ContextActionService). On a small phone those are 35 px
-- wide and break a word in two ("NITR"): one line, small enough to fit.
local ContextActionService = game:GetService("ContextActionService")

return function(action: string, words: string)
	ContextActionService:SetTitle(action, words)
	local button = ContextActionService:GetButton(action)
	local title = button and button:FindFirstChild("ActionTitle")
	if title and title:IsA("TextLabel") then
		title.TextWrapped, title.TextSize = false, if #words > 4 then 12 else 14
	end
end
