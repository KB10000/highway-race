--!strict
-- Working mirrors for the car you sit in (data: rig.Mirrors). Each glass is a small screen showing
-- copies of what is really behind you: the nearest cars, plus the biggest pieces of the street.
-- The copies live in a world flipped left to right (x -> -x), so the picture is a true mirror image.
-- Cheap on purpose: few copies, no shadows, drawn 20 times a second, only in the inside views.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local M = {}
M.__index = M

local CARS, CAR_RANGE = 7, 260
local STREET, STREET_RANGE = 70, 280
local STREET_EVERY = 0.6

-- The same place in the flipped world.
function M.flip(cf: CFrame): CFrame
	local x, y, z, a, b, c, d, e, f, g, h, i = cf:GetComponents()
	return CFrame.new(-x, y, z, a, -b, -c, -d, e, f, -g, h, i)
end

local function plain(source: Instance): Model?
	local out = Instance.new("Model")
	for _, p in source:GetDescendants() do
		if p:IsA("BasePart") and p.Transparency < 0.9 and p.Size.Magnitude > 0.8 then
			local archivable = p.Archivable
			p.Archivable = true
			local copy = p:Clone()
			p.Archivable = archivable
			if copy then
				for _, child in copy:GetChildren() do
					if not child:IsA("SurfaceAppearance") and not child:IsA("SpecialMesh") then
						child:Destroy()
					end
				end
				copy.Anchored, copy.CFrame = true, M.flip(p.CFrame)
				copy.Parent = out
			end
		end
	end
	return if #out:GetChildren() > 0 then out else nil
end

function M.new(car: Model, rig: any, holder: BasePart)
	local self = setmetatable({ Car = car, Holder = holder, Views = {}, Next = 0, NextStreet = 0 }, M) :: any
	local small = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	self.Step = if small then 1 / 12 else 1 / 20
	for _, data in rig.Mirrors or {} do
		if small and not data.Main then
			continue
		end
		local glass = Instance.new("Part")
		glass.Name, glass.Size, glass.Transparency = "RigMirror", Vector3.new(data.Size.X, data.Size.Y, 0.01), 1
		glass.CanCollide, glass.CanQuery, glass.CanTouch, glass.Massless, glass.CastShadow = false, false, false, true, false
		local offset = CFrame.lookAt(data.At, data.At + data.Normal)
		glass.CFrame = holder.CFrame * offset
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1, weld.C0, weld.Parent = holder, glass, offset, glass
		local gui = Instance.new("SurfaceGui")
		gui.Face, gui.LightInfluence, gui.Brightness = Enum.NormalId.Front, 0, 1
		gui.CanvasSize = Vector2.new(math.floor(360 * data.Size.X / data.Size.Y * 0.5), 180)
		gui.Name, gui.Adornee, gui.ResetOnSpawn = "RigMirror", glass, false
		gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
		local view = Instance.new("ViewportFrame")
		view.Size, view.BorderSizePixel, view.BackgroundTransparency = UDim2.fromScale(1, 1), 0, 0
		local corner = Instance.new("UICorner")
		corner.CornerRadius, corner.Parent = UDim.new(data.Round or 0.3, 0), view
		local cam = Instance.new("Camera")
		cam.FieldOfView, cam.Parent = data.Fov, view
		view.CurrentCamera, view.Parent = cam, gui
		glass.Parent = holder
		table.insert(self.Views, { data = data, glass = glass, gui = gui, view = view, cam = cam, cars = {}, street = {} })
	end
	return self
end

function M:Clear()
	for _, v in self.Views do
		for _, copy in v.cars do
			copy.model:Destroy()
		end
		for _, copy in v.street do
			copy:Destroy()
		end
		v.cars, v.street = {}, {}
	end
end

function M:Cars(origin: CFrame)
	local near = {}
	for _, tag in { "TrafficCar", "PlayerCar", "PoliceCar" } do
		for _, model in CollectionService:GetTagged(tag) do
			if model ~= self.Car and model:IsA("Model") and model:IsDescendantOf(workspace) then
				local q = origin:PointToObjectSpace(model:GetPivot().Position)
				if q.Z > -6 and q.Magnitude < CAR_RANGE then
					table.insert(near, { model = model, d = q.Magnitude })
				end
			end
		end
	end
	table.sort(near, function(a, b)
		return a.d < b.d
	end)
	for _, v in self.Views do
		local keep, made = {}, 0
		for i = 1, math.min(#near, CARS) do
			local model = near[i].model
			local copy = v.cars[model]
			if not copy and made < 1 then -- one new copy a frame: no hitch
				made += 1
				local built = plain(model)
				if built then
					built.WorldPivot = M.flip(model:GetPivot())
					built.Parent = v.view
					copy = { model = built }
				end
			end
			if copy then
				copy.model:PivotTo(M.flip(model:GetPivot()))
				keep[model] = copy
			end
		end
		for model, copy in v.cars do
			if not keep[model] then
				copy.model:Destroy()
			end
		end
		v.cars = keep
	end
end

function M:Street(origin: CFrame)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip: { Instance } = { self.Car }
	if Players.LocalPlayer.Character then
		table.insert(skip, Players.LocalPlayer.Character)
	end
	for _, tag in { "TrafficCar", "PlayerCar", "PoliceCar" } do
		for _, model in CollectionService:GetTagged(tag) do
			table.insert(skip, model)
		end
	end
	params.FilterDescendantsInstances = skip
	params.MaxParts = 700
	local parts = workspace:GetPartBoundsInBox(origin * CFrame.new(0, 20, STREET_RANGE / 2), Vector3.new(150, 70, STREET_RANGE), params)
	local list = {}
	for _, p in parts do
		if p.Transparency < 0.6 and not p:IsA("Terrain") then
			local s = p.Size
			table.insert(list, { p = p, a = math.max(s.X * s.Y, s.Y * s.Z, s.X * s.Z) })
		end
	end
	table.sort(list, function(a, b)
		return a.a > b.a
	end)
	for _, v in self.Views do
		local keep, count = {}, if v.data.Main then STREET else STREET // 2
		for i = 1, math.min(#list, count) do
			local p = list[i].p
			local copy = v.street[p]
			if not copy and p.Archivable then
				copy = p:Clone()
				for _, child in copy:GetChildren() do
					if not child:IsA("SpecialMesh") and not child:IsA("SurfaceAppearance") then
						child:Destroy()
					end
				end
				copy.Anchored, copy.CFrame, copy.Parent = true, M.flip(p.CFrame), v.view
			end
			keep[p] = copy
		end
		for p, copy in v.street do
			if not keep[p] then
				copy:Destroy()
			end
		end
		v.street = keep
	end
end

function M:Update(inside: boolean, night: number)
	local on = inside and Players.LocalPlayer:GetAttribute("MirrorsOff") ~= true
	for _, v in self.Views do
		v.view.Visible = on
	end
	if not on then
		if self.Was then
			self:Clear()
		end
		self.Was = false
		return
	end
	self.Was = true
	local now = os.clock()
	if now < self.Next then
		return
	end
	self.Next = now + self.Step
	local origin = self.Holder.CFrame
	if now >= self.NextStreet then
		self.NextStreet = now + STREET_EVERY
		self:Street(origin)
	end
	self:Cars(origin)
	local sky = Color3.fromRGB(150, 175, 205):Lerp(Color3.fromRGB(20, 24, 48), night)
	local light = Color3.fromRGB(150, 150, 155):Lerp(Color3.fromRGB(125, 120, 135), night)
	for _, v in self.Views do
		v.view.BackgroundColor3, v.view.Ambient = sky, light
		v.view.LightColor = Color3.fromRGB(230, 225, 215):Lerp(Color3.fromRGB(120, 116, 130), night)
		v.view.LightDirection = -Lighting:GetSunDirection() * Vector3.new(-1, 1, 1)
		v.cam.CFrame = M.flip(origin * CFrame.lookAt(v.data.At, v.data.At + v.data.Look))
	end
end

function M:Destroy()
	self:Clear()
	for _, v in self.Views do
		v.gui:Destroy()
		v.glass:Destroy()
	end
end

return M
