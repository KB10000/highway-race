--!strict
-- Detailed cars bring a "rig": one settings module per car in this folder (pivots, suspension
-- table, lamps, cockpit). Client/CarRig plays them all, so a new car only needs its own file.
-- A skin opts in with the attribute CarRig = "<module name>" on its Body mesh.

local Rigs = {}

export type Pivot = { At: Vector3, Axis: Vector3 }

local loaded: { [string]: any } = {}

function Rigs.Load(id: string): any?
	if loaded[id] == nil then
		local module = script:FindFirstChild(id)
		loaded[id] = if module and module:IsA("ModuleScript") then (require :: any)(module) else false
	end
	return loaded[id] or nil
end

-- The rig of a built car (or nil for every car without one).
function Rigs.Get(car: Instance?): any?
	local shell = car and car:FindFirstChild("Body")
	local id = shell and shell:GetAttribute("CarRig")
	return if typeof(id) == "string" then Rigs.Load(id) else nil
end

-- The meshes a tuning-shop look colours. Ordinary skins have one mesh per look; a rig lists its own.
local PLAIN = { Headlights = { "Headlights" }, Rims = { "Rims" }, Tint = { "Glass" }, Interior = { "Interior" } }
function Rigs.LookParts(car: Instance?, look: string): { string }
	local rig = Rigs.Get(car)
	return rig and rig.Looks and rig.Looks[look] or PLAIN[look] or {}
end

return Rigs
