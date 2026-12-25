--!strict
-- Real dents (Abdur 2026-12-22: "the car takes collision damage"). The server records where a
-- player's car was hit (car attribute "Dents", Shared/CrashMath); every client pushes that part
-- of the bodywork in: paint, bumpers, lights, glass and trim near the hit bend together, wheels
-- and cabin don't. Clearing the attribute (tune shop repair) puts the original panels back.
--
-- Uses EditableMesh, which only runs in a live game with Experience Settings > Security > "Allow
-- Mesh / Image APIs" on. While that is off this module does nothing and the older damage looks
-- (scuffed paint, cracked glass, lost mirrors, smoke) carry on by themselves.

local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CrashMath = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("CrashMath"))

local CarDents = {}

local NEAR = 220 -- studs: other players' cars further away keep their old look until you are close
local AT_ONCE = 6 -- panels bent side by side (making an editable mesh is slow but mostly waiting)
-- Wheels, brakes and the steering wheel keep their shape; every other panel can bend.
local RIGID = {
	Wheels = true, Wheel = true, Rims = true, Rim = true, Tyres = true, Tyre = true, Brakes = true, Calipers = true,
	SpareWheel = true, RSAlloy = true, K63Grip = true, K63Hub = true, K63Index = true, K63Keys = true,
	K63Spokes = true, K63Emblem = true, RSGrip = true, RSHub = true, RSIndex = true, RSKeys = true,
}
-- Dark parts right behind the paint go in a little further, or they would poke through it.
local BEHIND = {
	Trim = true, Interior = true, InteriorTrim = true, InteriorDetail = true, PanelGaps = true, Screens = true, Ambient = true,
	RSBlack = true, RSDark = true, RSInsert = true,
}

type Panel = { original: MeshPart, shown: string, at: CFrame }
local panels: { [MeshPart]: Panel } = setmetatable({}, { __mode = "k" }) :: any
local working: { [Instance]: boolean } = {}
local allowed = true
local proven = false -- a panel was bent, so the API is on: until then one is tried at a time

-- `mesh` bent by `dents`. `frame` is the panel in the car body's space, `size` its size.
-- Returns nil if none of the dents reaches it.
function CarDents.Bend(original: MeshPart, frame: CFrame, size: Vector3, dents: { CrashMath.Dent }): MeshPart?
	local reachable = {}
	for _, d in dents do
		local near = frame:PointToObjectSpace(Vector3.new(d.x, d.y, d.z))
		local half = size / 2
		local closest = Vector3.new(
			math.clamp(near.X, -half.X, half.X),
			math.clamp(near.Y, -half.Y, half.Y),
			math.clamp(near.Z, -half.Z, half.Z)
		)
		if (near - closest).Magnitude < CrashMath.DentRadius(d.depth) * 1.3 then
			table.insert(reachable, d)
		end
	end
	if #reachable == 0 then
		return nil
	end
	local behind = BEHIND[original.Name] == true
	local mesh = AssetService:CreateEditableMeshAsync(original.MeshContent, { FixedSize = false })
	local scale = size / original.MeshSize
	local low, high = Vector3.one * math.huge, -Vector3.one * math.huge
	local moved: { number } = {}
	for i, id in mesh:GetVertices() do
		local at = mesh:GetPosition(id)
		low, high = low:Min(at), high:Max(at)
		local p = frame:PointToWorldSpace(at * scale)
		local sx, sy, sz = 0, 0, 0
		for _, d in reachable do
			local bump = math.clamp(math.noise(p.X * 1.3 + d.x, p.Y * 1.7, p.Z * 1.3 + d.z) * 2, -1, 1)
			local x, y, z = CrashMath.Push(d, p.X, p.Y, p.Z, bump)
			if behind and x * x + z * z > 1e-6 then
				local further = 1.2 + 0.1 / math.sqrt(x * x + z * z)
				x, z = x * further, z * further
			end
			sx += x
			sy += y
			sz += z
		end
		if sx * sx + sy * sy + sz * sz > 1e-5 then
			mesh:SetPosition(id, frame:VectorToObjectSpace(Vector3.new(sx, sy, sz)) / scale + at)
			table.insert(moved, id)
		end
		if i % 4000 == 0 then
			task.wait()
		end
	end
	if #moved == 0 then
		mesh:Destroy()
		return nil
	end
	-- Shading follows the new shape.
	local done: { [number]: boolean } = {}
	for _, id in moved do
		for _, normal in mesh:GetVertexNormals(id) do
			if not done[normal] then
				done[normal] = true
				mesh:ResetNormal(normal)
			end
		end
	end
	-- Two specks at the old corners keep the panel's bounds, so it stays exactly in place.
	for _, corner in { low, high } do
		mesh:AddTriangle(mesh:AddVertex(corner), mesh:AddVertex(corner), mesh:AddVertex(corner))
	end
	local bent = AssetService:CreateMeshPartAsync(
		Content.fromObject(mesh),
		{ CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Precise }
	)
	local ok, result, plain = pcall(function()
		return AssetService:CreateDataModelContentAsync(Content.fromObject(mesh))
	end)
	if ok and result == Enum.CreateContentResult.Success then
		bent = AssetService:CreateMeshPartAsync(
			plain,
			{ CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Precise }
		)
		mesh:Destroy() -- the light, read-only copy is all we keep
	end
	return bent
end

local function show(part: MeshPart, look: MeshPart)
	local size = part.Size
	part:ApplyMesh(look)
	part.Size = size
end

local function refresh(car: Model)
	if working[car] or not allowed then
		return
	end
	working[car] = true
	repeat
		local text = car:GetAttribute("Dents")
		local wanted = if typeof(text) == "string" then text else ""
		local dents = CrashMath.Decode(wanted)
		local body = car.PrimaryPart
		local frame = if body then body.CFrame else CFrame.identity
		local jobs: { MeshPart } = {}
		for _, part in car:GetChildren() do
			if not body or not part:IsA("MeshPart") or RIGID[part.Name] then
				continue
			end
			local panel = panels[part]
			if if panel then panel.shown ~= wanted else wanted ~= "" then
				if not panel then
					local original = part:Clone()
					original:ClearAllChildren()
					panels[part] = { original = original, shown = "", at = frame:ToObjectSpace(part.CFrame) }
				end
				table.insert(jobs, part)
			end
		end
		local left = #jobs
		local function work()
			while true do
				local part = table.remove(jobs)
				if not part then
					return
				end
				local p = panels[part]
				local ok, bent = pcall(CarDents.Bend, p.original, p.at, p.original.Size, dents)
				if not ok then
					if allowed and string.find(tostring(bent), "not accessible") then
						allowed = false
						warn("[CarDents] off: turn on Allow Mesh / Image APIs in Experience Settings > Security")
					end
					bent = nil -- off, or no memory left for this panel: it keeps its own shape
				end
				if allowed and part.Parent then
					pcall(show, part, bent or p.original)
				end
				proven = proven or ok
				p.shown = wanted
				left -= 1
				if not allowed then
					left -= #jobs
					table.clear(jobs)
				end
			end
		end
		for _ = 1, if proven then AT_ONCE else 1 do
			task.spawn(work)
		end
		while left > 0 do
			task.wait()
		end
	until not allowed or not car.Parent or (car:GetAttribute("Dents") or "") == wanted
	working[car] = nil
end

function CarDents.Start()
	local player = Players.LocalPlayer
	local function look(car: Instance)
		if not car:IsA("Model") or not car.PrimaryPart then
			return
		end
		local camera = workspace.CurrentCamera
		local mine = car:GetAttribute("OwnerUserId") == player.UserId
		if mine or (camera and (camera.CFrame.Position - car:GetPivot().Position).Magnitude < NEAR) then
			task.spawn(refresh, car)
		end
	end
	local function watch(car: Instance)
		car:GetAttributeChangedSignal("Dents"):Connect(function()
			look(car)
		end)
		car.Destroying:Connect(function()
			working[car] = nil
		end)
	end
	for _, car in CollectionService:GetTagged("PlayerCar") do
		watch(car)
	end
	CollectionService:GetInstanceAddedSignal("PlayerCar"):Connect(watch)
	task.spawn(function()
		while allowed do
			task.wait(2)
			for _, car in CollectionService:GetTagged("PlayerCar") do
				if car:GetAttribute("Dents") then
					look(car)
				end
			end
		end
	end)
end

return CarDents
