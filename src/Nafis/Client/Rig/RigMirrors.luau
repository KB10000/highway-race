--!strict
-- Working mirrors for the car you sit in (data: rig.Mirrors). Each glass is a small screen showing
-- copies of what is really behind you: the nearest cars, plus the biggest pieces of the street.
-- The copies live in a world flipped left to right (x -> -x), so the picture is a true mirror image.
-- Cheap on purpose: only a glass that is on screen and turned towards us is drawn at all, with few
-- copies; the street is plain boxes standing in for the real pieces (measured 2026-12-23: copying the
-- real ones into three mirrors cost up to 24 ms a frame in the tunnel).
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local M = {}
M.__index = M

local CARS, SIDE_CARS, CAR_RANGE = 7, 3, 320
local STREET, SIDE_STREET, STREET_RANGE = 42, 16, 350
local STREET_EVERY = 0.36

-- The same place in the flipped world.
function M.flip(cf: CFrame): CFrame
	local x, y, z, a, b, c, d, e, f, g, h, i = cf:GetComponents()
	return CFrame.new(-x, y, z, a, -b, -c, -d, e, f, -g, h, i)
end

-- What nobody can make out in a mirror: the cabin, rims, trim, the lamps at the far end. All of it was
-- drawn again fifteen times a second, and every such frame was 10 to 20 ms longer (measured 2026-12-25).
local UNSEEN = { "interior", "seat", "dash", "rim", "trim", "lens", "amber", "taillight", "chassis", "dress", "lightleft", "lightright", "paintcoat" }
local PIECES = 14
local function plain(source: Instance): Model?
	local out = Instance.new("Model")
	local pieces = {}
	for _, p in source:GetDescendants() do
		if p:IsA("BasePart") and p.Transparency < 0.9 and p.Size.Magnitude > 2 then
			local name, hidden = p.Name:lower(), false
			for _, word in UNSEEN do
				hidden = hidden or name:find(word, 1, true) ~= nil
			end
			if not hidden then
				table.insert(pieces, p)
			end
		end
	end
	table.sort(pieces, function(a, b)
		return a.Size.Magnitude > b.Size.Magnitude
	end)
	for i, p in pieces do
		if i <= PIECES then
			local archivable = p.Archivable
			p.Archivable = true
			local copy = p:Clone()
			p.Archivable = archivable
			if copy then
				copy.CastShadow = false
				for _, child in copy:GetChildren() do
					if not child:IsA("SpecialMesh") then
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

-- What a police car is at night: a pair of headlamps, and red and blue over them. (Its real lamps are
-- too small to be copied, and light does not glow in here, so these grow a little with distance.)
local function beacons(model: Model, parent: Instance): any
	local lamps = {}
	for i, name in { "LightLeft", "LightRight" } do
		local source = model:FindFirstChild(name, true)
		local light = source and source:FindFirstChildWhichIsA("Light")
		if source and source:IsA("BasePart") and light then
			local lamp = Instance.new("Part")
			lamp.Anchored, lamp.CastShadow, lamp.Material = true, false, Enum.Material.Neon
			lamp.Color = if i == 1 then Color3.fromRGB(255, 40, 45) else Color3.fromRGB(60, 110, 255)
			lamp.Parent = parent
			table.insert(lamps, { part = lamp, source = source, light = light })
		end
	end
	if #lamps == 0 then
		return nil
	end
	local box, size = model:GetBoundingBox()
	local front = model:GetPivot():ToObjectSpace(box)
	for _, side in { -1, 1 } do
		local lamp = Instance.new("Part")
		lamp.Anchored, lamp.CastShadow, lamp.Material = true, false, Enum.Material.Neon
		lamp.Color, lamp.Parent = Color3.fromRGB(255, 250, 235), parent
		table.insert(lamps, { part = lamp, at = front * CFrame.new(side * 2.6, -size.Y * 0.12, -size.Z / 2) })
	end
	return lamps
end

local function shine(lamps: any, model: Model, distance: number, night: number)
	local grow = math.clamp(distance / 26, 1, 2.4)
	for _, l in lamps do
		if l.source then
			local lit = l.light.Enabled and l.light.Brightness > 0.05
			l.part.Size, l.part.Transparency = Vector3.new(1.3, 0.45, 0.5) * grow, if lit then 0 else 1
			l.part.CFrame = M.flip(l.source.CFrame)
		else
			l.part.Size, l.part.Transparency = Vector3.new(0.9, 0.4, 0.2) * grow, if night > 0.4 then 0 else 1
			l.part.CFrame = M.flip(model:GetPivot() * l.at)
		end
	end
end

function M.new(car: Model, rig: any, holder: BasePart)
	local self = setmetatable({ Car = car, Holder = holder, Views = {}, Next = 0, NextStreet = 0 }, M) :: any
	local small = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	self.Step = if small then 1 / 15 else 1 / 24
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
		view.BackgroundColor3 = Color3.fromRGB(20, 24, 48)
		local corner = Instance.new("UICorner")
		corner.CornerRadius, corner.Parent = UDim.new(data.Round or 0.3, 0), view
		local cam = Instance.new("Camera")
		cam.FieldOfView, cam.Parent = data.Fov, view
		view.CurrentCamera, view.Parent = cam, gui
		glass.Parent = holder
		table.insert(self.Views, { data = data, glass = glass, gui = gui, view = view, cam = cam, cars = {}, street = {}, on = nil })
	end
	return self
end

local function empty(v: any)
	for _, copy in v.cars do
		copy.model:Destroy()
	end
	for _, copy in v.street do
		copy:Destroy()
	end
	v.cars, v.street = {}, {}
end

function M:Clear()
	for _, v in self.Views do
		empty(v)
	end
end

-- Can this glass be seen right now? On screen, and its face towards the eye.
local function seen(v: any, car: Model): boolean
	if v.data.Part and not car:FindFirstChild(v.data.Part) then
		return false -- knocked off
	end
	local camera = workspace.CurrentCamera
	if not camera or not v.glass.Parent then
		return false
	end
	local at, eye = v.glass.CFrame, camera.CFrame
	if at.LookVector:Dot(eye.Position - at.Position) <= 0 then
		return false
	end
	local reach = v.glass.Size.X / 2
	for _, side in { 0, -reach, reach } do
		local _, on = camera:WorldToViewportPoint((at * CFrame.new(side, 0, 0)).Position)
		if on then
			return true
		end
	end
	return false
end

function M:Cars(origin: CFrame, night: number)
	local near = {}
	for _, tag in { "TrafficCar", "PlayerCar", "PoliceCar" } do
		for _, model in CollectionService:GetTagged(tag) do
			if model ~= self.Car and model:IsA("Model") and model:IsDescendantOf(workspace) then
				local q = origin:PointToObjectSpace(model:GetPivot().Position)
				if q.Z > -6 and q.Magnitude < CAR_RANGE then
					table.insert(near, { model = model, d = q.Magnitude, police = tag == "PoliceCar" })
				end
			end
		end
	end
	table.sort(near, function(a, b)
		return a.d < b.d
	end)
	for _, v in self.Views do
		if not v.on then
			continue
		end
		local keep, made = {}, 0
 local visible={}
 for _,item in near do
  local point=origin:PointToObjectSpace(item.model:GetPivot().Position)-v.data.At
  if point.Magnitude>0 and point.Unit:Dot(v.data.Look.Unit)>.48 then table.insert(visible,item) end
 end
		for i = 1, math.min(#visible, if v.data.Main then CARS else SIDE_CARS) do
			local model = visible[i].model
			local copy = v.cars[model]
			if not copy and made < (if v.data.Main then 2 else 1) then -- one new copy at a time: no hitch
				made += 1
				local built = plain(model)
				if built then
					built.WorldPivot = M.flip(model:GetPivot())
					built.Parent = v.view
					copy = { model = built, lamps = if visible[i].police then beacons(model, built) else nil }
				end
			end
			if copy then
				copy.model:PivotTo(M.flip(model:GetPivot()))
				if copy.lamps then
					shine(copy.lamps, model, visible[i].d, night)
				end
				keep[model] = copy
			end
		end
		for model, copy in v.cars do
			if not keep[model] then
				copy.model:Destroy()
			end
		end
		v.cars = keep
		if made > 0 then
			self.Next = 0 -- still filling: the next one in the next frame, not a tenth of a second later
		end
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
		-- Foliage has no box shape worth showing, and a box we are inside of (a tunnel) hides the road.
		local q = p.CFrame:PointToObjectSpace(origin.Position)
		local around = math.abs(q.X) < p.Size.X / 2 and math.abs(q.Y) < p.Size.Y / 2 + 1 and math.abs(q.Z) < p.Size.Z / 2
		if p.Transparency < 0.6 and not p:IsA("Terrain") and p.Material ~= Enum.Material.Grass and p.Material ~= Enum.Material.LeafyGrass and not (around and p.Size.Y > 4) then
			local s = p.Size
			table.insert(list, { p = p, a = math.max(s.X * s.Y, s.Y * s.Z, s.X * s.Z) })
		end
	end
	table.sort(list, function(a, b)
		return a.a > b.a
	end)
	for _, v in self.Views do
		if not v.on then
			continue
		end
		local keep, count = {}, if v.data.Main then STREET else SIDE_STREET
		for i = 1, math.min(#list, count) do
			local p = list[i].p
			local copy = v.street[p]
			if not copy then
				copy = Instance.new("Part")
				copy.Size, copy.Color, copy.CastShadow, copy.Anchored = p.Size, p.Color, false, true
				copy.Material = if p.Material == Enum.Material.Neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
				copy.CFrame, copy.Parent = M.flip(p.CFrame), v.view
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
		local was = v.on
		-- The camera is a frame older than the car here: at 120 mph the glass is somewhere else by then, and
		-- a single look said yes, no, yes. So it goes out only after a quarter of a second unseen.
		if on and (v.data.Main or seen(v, self.Car)) then
			v.seenAt = os.clock()
		end
		v.on = on and os.clock() - (v.seenAt or -1) < 0.25
		if was ~= v.on then
			v.view.Visible = v.on
			if v.on then
				self.NextStreet, self.Next = 0, 0 -- drawn at once, never a blank glass
			else
				empty(v)
			end
		end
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
	local origin = self.Holder.CFrame
 for _,v in self.Views do if v.on then v.cam.CFrame=M.flip(origin*CFrame.lookAt(v.data.At,v.data.At+v.data.Look)) end end
 if now < self.Next then
		return
	end
	self.Next = now + self.Step
	if now >= self.NextStreet then
		self.NextStreet = now + STREET_EVERY
		self:Street(origin)
	end
	self:Cars(origin, night)
	local sky = Color3.fromRGB(150, 175, 205):Lerp(Color3.fromRGB(20, 24, 48), night)
	local light = Color3.fromRGB(150, 150, 155):Lerp(Color3.fromRGB(125, 120, 135), night)
	for _, v in self.Views do
		if not v.on then
			continue
		end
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
