--!strict
-- The road graph Cash Runs are planned on (Server/Quests/QuestServer). The street job boards and their
-- deliveries that used to live here are gone: missions are in the QUESTS menu (Abdur 2026-12-31).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local MapPlan = require(AbdurShared.MapPlan)
local MapRoute = require(AbdurShared.MapRoute)

local JobBoards = {}

local graph: MapRoute.Graph? = nil

-- nil until the map is built.
function JobBoards.Graph(): MapRoute.Graph?
	return graph
end

function JobBoards.Start()
	task.spawn(function()
		local abdur = workspace:WaitForChild("Abdur", 120) :: Folder
		if not abdur:GetAttribute("StreetsReady") then
			abdur:GetAttributeChangedSignal("StreetsReady"):Wait()
		end
		local plan = MapPlan.Get()
		graph = MapRoute.Build(plan.roads, plan.junctions)
	end)
end

return JobBoards
