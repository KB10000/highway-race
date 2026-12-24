--!strict
-- The 12 northbound entry ramps came down on top of the beltway's right-hand lane: whoever drove in that
-- lane wedged under the ramp and stopped dead (found 2026-12-24 at Exit 2, along 9620). This moves each
-- one 16 studs outwards, beside the lane; its outer wall closes in at the landing, so joining drivers
-- are led onto the beltway; and the walls at the split up on the bridge are joined again.
-- It runs once the freeways stand: they are rebuilt on every server start (Abdur's Server/MapRebuild ->
-- ServerStorage.NafisTools.BuildInterchanges), so changing them in the saved map does nothing.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Highway = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Highway")) :: any

local SHIFT = 16
local RAMP, WALL = 30.7, 48.5 -- lateral of the ramp's middle and of its outer wall, as built
local WALL_END = 40.5 -- where the outer wall meets the beltway's own barrier
local FLAT = Vector3.new(1, 0, 1)

local function wallBetween(like: BasePart, a: Vector3, b: Vector3, parent: Instance)
	local piece = like:Clone()
	piece:ClearAllChildren()
	piece.Name = "Barrier"
	piece.Size = Vector3.new(1.5, like.Size.Y, (b - a).Magnitude + 0.6)
	piece.CFrame = CFrame.lookAt((a + b) / 2, b)
	piece.Parent = parent
	CollectionService:AddTag(piece, "Barrier")
end

type Place = { along: number, lateral: number, high: number }

local function moveOut(model: Instance): boolean
	local place: { [BasePart]: Place } = {}
	local from, to = math.huge, -math.huge -- where it is level with the beltway
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			local along = Highway.GetDistanceAlong(p.Position)
			local at = { along = along, lateral = Highway.GetLateralOffset(p.Position), high = p.Position.Y - Highway.Point(along, 0).Y }
			place[p] = at
			if p.Name == "Road" and math.abs(at.lateral - RAMP) < 3 and at.high < -0.3 then
				from, to = math.min(from, along - p.Size.Z / 2), math.max(to, along + p.Size.Z / 2)
			end
		end
	end
	if to < from then
		return false -- built differently now: leave it alone
	end
	local start = from + 12
	local wall: BasePart? = nil
	for p, at in place do
		p.CFrame += Highway.RightAt(at.along) * SHIFT
		if p.Name == "Barrier" and at.along > start and math.abs(at.lateral - WALL) < 2 then
			if wall then
				p:Destroy()
			else
				wall = p
			end
		elseif (p.Name == "EdgeLine" or p.Name == "LaneDash") and at.along > start - 30 and at.lateral > 25 then
			p.Transparency = 1 -- one lane that ends: these would run on through the wall
		end
	end
	if wall then
		local function at(along: number): Vector3
			local k = math.clamp((along - start) / (to - start), 0, 1)
			return Highway.Point(along, WALL + SHIFT + (WALL_END - WALL - SHIFT) * k) + Vector3.new(0, 1.2, 0)
		end
		local step = (to - start) / 4
		for k = 0, 3 do
			wallBetween(wall, at(start + step * k - (if k == 0 then 14 else 0)), at(start + step * (k + 1)), model)
		end
		wall:Destroy()
	end
	return true
end

type End = { part: BasePart, at: Vector3, out: Vector3 }

local function wallEnds(model: Instance): { End }
	local list = {}
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and p.Name == "Barrier" then
			for _, s in { -1, 1 } do
				table.insert(list, { part = p, at = (p.CFrame * CFrame.new(0, 0, s * p.Size.Z / 2)).Position, out = p.CFrame.LookVector * -s })
			end
		end
	end
	return list
end

-- The V where the ramp leaves the bridge: both walls run on to the point where they meet.
local function closeSplit(ramp: Instance, bridge: Instance, seals: Instance?)
	local rampEnds, bridgeEnds = wallEnds(ramp), wallEnds(bridge)
	local top = -math.huge
	for _, e in rampEnds do
		top = math.max(top, e.at.Y)
	end
	local r: End?, b: End?, best = nil, nil, 40
	for _, e in rampEnds do
		if e.at.Y > top - 1 then
			local free = true
			for _, other in rampEnds do
				if other.part ~= e.part and (other.at - e.at).Magnitude < 4 then
					free = false
					break
				end
			end
			if free then
				for _, f in bridgeEnds do
					local d = ((e.at - f.at) * FLAT).Magnitude
					if math.abs(f.at.Y - e.at.Y) < 2 and d < best then
						r, b, best = e, f, d
					end
				end
			end
		end
	end
	if not r or not b then
		return
	end
	local y = r.part.Position.Y
	local meet = r.at + r.out * 12
	local cross = r.out.X * b.out.Z - r.out.Z * b.out.X
	if math.abs(cross) > 0.02 then
		local t = ((b.at.X - r.at.X) * b.out.Z - (b.at.Z - r.at.Z) * b.out.X) / cross
		if t > 0 and t < 45 then
			meet = r.at + r.out * t
		end
	end
	local middle = (r.at + b.at) / 2
	for _, stub in if seals then seals:GetChildren() else {} do -- the loose piece that closed the old gap
		if stub:IsA("BasePart") and stub.Name == "Barrier" and stub.Size.Z < 12 and (stub.Position - middle).Magnitude < 14 then
			stub:Destroy()
		end
	end
	local function level(p: Vector3): Vector3
		return Vector3.new(p.X, y, p.Z)
	end
	wallBetween(b.part, level(b.at - b.out), level(meet), ramp)
	wallBetween(b.part, level(r.at - r.out), level(meet), ramp)
end

local abdur = workspace:WaitForChild("Abdur", 120)
if not abdur then
	return
end
while not abdur:GetAttribute("StreetsReady") do
	abdur:GetAttributeChangedSignal("StreetsReady"):Wait()
end
local nafis = workspace:WaitForChild("Nafis")
local network = nafis:WaitForChild("Interchanges", 30)
if not network then
	return
end
local moved = 0
for i = 1, 12 do
	local ramp, bridge = network:FindFirstChild(`Exit{i}_NorthEntry`), network:FindFirstChild(`Exit{i}_Bridge`)
	if ramp and not ramp:GetAttribute("BesideLane") and moveOut(ramp) then
		ramp:SetAttribute("BesideLane", SHIFT)
		if bridge then
			closeSplit(ramp, bridge, network:FindFirstChild("EdgeSeals"))
		end
		moved += 1
	end
end
print(`[EntryRamps] {moved} entry ramps moved beside the right-hand lane`)

-- The street lamps (Abdur's Server/FreewayLamps) stand along the ramps as they were built: the ones that
-- are now in the way move with their ramp.
while not abdur:GetAttribute("MapReady") do
	abdur:GetAttributeChangedSignal("MapReady"):Wait()
end
local lamps = abdur:FindFirstChild("FreewayLamps")
if not lamps then
	return
end
local slabs: { BasePart } = {}
for i = 1, 12 do
	local ramp = network:FindFirstChild(`Exit{i}_NorthEntry`)
	for _, p in if ramp and ramp:GetAttribute("BesideLane") then ramp:GetDescendants() else {} do
		if p:IsA("BasePart") and p.Name == "Road" then
			table.insert(slabs, p)
		end
	end
end
local shifted = 0
for _, chunk in lamps:GetChildren() do
	local heads, poles = {}, {}
	for _, p in chunk:GetDescendants() do
		if p:IsA("BasePart") then
			table.insert(if p.Name == "LampPole" then poles else heads, p)
		end
	end
	for _, pole in poles do
		for _, slab in slabs do
			if (pole.Position - slab.Position).Magnitude < slab.Size.Z / 2 + 40 then
				local at = slab.CFrame:PointToObjectSpace(pole.Position)
				if math.abs(at.X) < slab.Size.X / 2 + 1 and math.abs(at.Z) < slab.Size.Z / 2 + 1 and at.Y > 0 and at.Y < 16 then
					local out = Highway.RightAt(Highway.GetDistanceAlong(pole.Position)) * SHIFT
					for _, head in heads do
						if ((head.Position - pole.Position) * FLAT).Magnitude < 10 then
							head.CFrame += out
						end
					end
					pole.CFrame += out
					shifted += 1
					break
				end
			end
		end
	end
end
print(`[EntryRamps] {shifted} street lamps moved with them`)
