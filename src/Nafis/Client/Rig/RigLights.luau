--!strict
-- Every lamp of a rigged car, each on its own (data: rig.Lamps / rig.Beams). Neon hides behind a
-- texture, so a lit lamp puts its SurfaceAppearance aside and an unlit one gets it back.
local BrakeColour = require(game:GetService("ReplicatedStorage"):WaitForChild("Abdur"):WaitForChild("BrakeColour")) :: any

local M = {}
M.__index = M

local BLINK = 0.36 -- seconds on, then off

-- Tail and brake light colour from the tuning shop (nil = the rig's own red).
local REAR = { Running = 0.25, Brake = 0, Brake3 = 0 } -- how much darker than the bought colour
local function rearColour(car: Model, name: string): Color3?
	local own = REAR[name] and BrakeColour.Of(car)
	return own and own:Lerp(Color3.new(), REAR[name])
end

function M.blink(t: number): boolean
	return t % (BLINK * 2) < BLINK
end

function M.new(car: Model, rig: any)
	return setmetatable({ Car = car, Rig = rig, Lit = {}, Looks = {}, Spots = {}, Holder = nil }, M) :: any
end

-- `holder` is the body's carrier part (its CFrame is the layout origin). Only near cars get beams.
function M:Beams(holder: BasePart?, shadows: boolean)
	if holder == self.Holder then
		return
	end
	for _, list in self.Spots do
		for _, s in list do
			if s.Parent then
				s.Parent:Destroy()
			end
		end
	end
	self.Spots, self.Holder = {}, holder
	if not holder then
		return
	end
	for name, b in self.Rig.Beams do
		self.Spots[name] = {}
		for _, side in { -1, 1 } do
			local at = Vector3.new(b.At.X * side, b.At.Y, b.At.Z)
			local a = Instance.new("Attachment")
			a.Name = "Rig" .. name
			a.CFrame = CFrame.lookAt(at, at + b.Dir)
			a.Parent = holder
			local s = Instance.new("SpotLight")
			s.Face = Enum.NormalId.Front
			s.Range, s.Angle, s.Brightness, s.Color = b.Range, b.Angle, b.Brightness, rearColour(self.Car, name) or b.Colour
			s.Shadows = shadows and b.Shadows == true
			s.Enabled = self.Lit[name] == true
			s.Parent = a
			table.insert(self.Spots[name], s)
		end
	end
end

function M:Set(name: string, on: boolean)
	local lamp = self.Rig.Lamps[name]
	if not lamp or self.Lit[name] == on then
		return
	end
	self.Lit[name] = on
	-- Headlight colour from the tuning shop.
	local own = self.Car:GetAttribute("CosHeadlights")
	local looks = self.Rig.Looks and self.Rig.Looks.Headlights or {}
	local rear = rearColour(self.Car, name)
	for _, partName in lamp.Parts do
		local p = self.Car:FindFirstChild(partName)
		if p and p:IsA("BasePart") then
			local look = self.Looks[p]
			if not look then
				look = { Skin = p:FindFirstChildOfClass("SurfaceAppearance"), Colour = p.Color, Material = p.Material }
				self.Looks[p] = look
			end
			if look.Skin then
				look.Skin.Parent = if on then nil else p
			end
			p.Material = if on then Enum.Material.Neon else look.Material
			p.Color = if on then (if typeof(own) == "Color3" and table.find(looks, partName) then own else rear or lamp.Colour) else look.Colour
		end
	end
	local beam = self.Rig.Beams[name]
	for _, s in self.Spots[name] or {} do
		s.Color = rear or beam.Colour
		s.Enabled = on
	end
	self:Lens()
end

-- The headlight colour changed: light them again in the new one.
function M:Recolour()
	for name, on in self.Lit do
		if on then
			self.Lit[name] = nil
			self:Set(name, true)
		end
	end
end

function M:Lens()
	local data = self.Rig.Lens
	local p = data and self.Car:FindFirstChild(data.Part)
	if not p or not p:IsA("BasePart") then
		return
	end
	self.LensRest = self.LensRest or p.Transparency
	local lit = false
	for _, name in data.By do
		lit = lit or self.Lit[name] == true
	end
	p.Transparency = if lit then data.Lit else self.LensRest
end

function M:Destroy()
	for name in self.Rig.Lamps do
		self:Set(name, false)
	end
	self:Beams(nil, false)
end

return M
