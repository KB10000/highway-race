-- Project EXOTIC entry (Abdur 2026-12-13; named ExoticMain so it never shadows the Exotic folder): SINGULARITY drops (playtime, Singularity Key pass) and
-- the four abilities. Kept out of Main.server so it can be switched off on its own: set the
-- workspace attribute ExoticDisabled = true before the game starts.
if workspace:GetAttribute("ExoticDisabled") == true then
	return
end
local ExoticDrops = require(script.Parent.Exotic.ExoticDrops)
local ExoticService = require(script.Parent.Exotic.ExoticService)

ExoticDrops.Start()
ExoticService.Start()
