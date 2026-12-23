--!strict
-- Downtown at half past ten: somebody is still up behind some of those windows. Lit panes on the
-- towers along the last mile of the prologue, on this client only, added as the buildings stream in
-- and gone with the scene.
local UserInputService = game:GetService("UserInputService")

local CityLights = {}

local REACH = 620 -- studs from the car
local MOST = if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then 420 else 900 -- panes at once
local WARM, COOL = Color3.fromRGB(255, 208, 146), Color3.fromRGB(186, 212, 255)
-- rows of lights, share of the height used (stone towers step in higher up), pane size, floor height
local GLASS = { rows = 20, top = 0.94, width = { 8, 30 }, height = 3, floor = 10 }
local STONE = { rows = 17, top = 0.5, width = { 3, 3 }, height = 4.4, floor = 9 }
local TOWER = { rows = 16, top = 0.94, width = { 3, 3 }, height = 4.4, floor = 9 }
local HOUSE = { rows = 7, top = 0.86, width = { 3, 3 }, height = 4, floor = 10 }

function CityLights.Start(folder: Instance, where: () -> Vector3): () -> ()
	local done: { [Instance]: boolean } = {}
	local panes: { BasePart } = {} -- oldest first; the ones far behind are used again
	local alive = true
	local params = OverlapParams.new()
	params.MaxParts = 3500
	local function light(part: BasePart, kind: any)
		local size = part.Size
		local rng = Random.new(math.floor(part.Position.X * 7 + part.Position.Z * 13))
		local tint = if rng:NextNumber() < 0.74 then WARM else COOL
		local toRoad = part.CFrame:PointToObjectSpace(where())
		for row = 1, kind.rows do
			-- Mostly the faces that can be seen from the street we are on.
			local alongX = math.abs(toRoad.X) / size.X > math.abs(toRoad.Z) / size.Z
			if rng:NextNumber() < 0.4 then
				alongX = not alongX
			end
			local sign = if alongX then math.sign(toRoad.X) else math.sign(toRoad.Z)
			local wide = if alongX then size.Z else size.X
			local out = (if alongX then size.X else size.Z) / 2 + 0.2
			local floors = math.max(math.floor(size.Y * kind.top / kind.floor), 2)
			local y = -size.Y / 2 + rng:NextInteger(1, floors) * kind.floor + 2
			local long = rng:NextNumber(kind.width[1], kind.width[2])
			local rooms = if kind.width[1] == kind.width[2] then rng:NextInteger(1, 3) else 1
			local at = rng:NextNumber(-0.42, 0.42) * (wide - long)
			local color = tint:Lerp(Color3.new(), rng:NextNumber(0.1, 0.55))
			for k = 0, rooms - 1 do
				local side = at + k * 6
				if math.abs(side) + long / 2 < wide / 2 - 1 then
					local pane = if #panes >= MOST then table.remove(panes, 1) :: BasePart else Instance.new("Part")
					table.insert(panes, pane)
					pane.Anchored, pane.CanCollide, pane.CanTouch, pane.CanQuery, pane.CastShadow = true, false, false, false, false
					pane.Material, pane.Color = Enum.Material.Neon, color
					pane.Size = if alongX then Vector3.new(0.3, kind.height, long) else Vector3.new(long, kind.height, 0.3)
					pane.CFrame = part.CFrame * (if alongX then CFrame.new(sign * out, y, side) else CFrame.new(side, y, sign * out))
					pane.Parent = folder
				end
			end
		end
	end
	task.spawn(function()
		while alive do
			local made = 0
			for _, part in workspace:GetPartBoundsInRadius(where() + Vector3.new(0, 60, 0), REACH, params) do
				if not alive then
					break
				end
				if done[part] or part.Size.Y < 30 then
					continue
				end
				local model = part.Parent
				local kind = if part.Name == "Glass" and model and model.Name:find("GlassTower") then GLASS
					elseif part.Name == "Part" and part.Size.X > 20 and part.Size.Z > 20 and part.Transparency < 0.5 then (if part.Material == Enum.Material.Glass then GLASS elseif part.Size.Y > 110 then TOWER else HOUSE)
					elseif part.Name == "Body" and part.Size.Y > 140 then STONE
					elseif part.Name == "Body" and part.Size.X > 18 and part.Size.Z > 18 then HOUSE
					else nil
				done[part] = true
				if kind then
					light(part, kind)
					made += 1
					if made % 3 == 0 then
						task.wait()
					end
				end
			end
			task.wait(0.7)
		end
	end)
	return function()
		alive = false
	end
end

return CityLights
