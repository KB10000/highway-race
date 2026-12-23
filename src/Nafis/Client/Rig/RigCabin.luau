--!strict
-- Ambient strips, night glow and the nitro button of the car you sit in (data: rig.Cockpit).
-- Player's choice: LocalPlayer attributes AmbientOn (bool), AmbientColour (Color3), AmbientLevel (0..1).
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")

local M = {}
M.__index = M

M.Colours = {
	Color3.fromRGB(255, 20, 15),
	Color3.fromRGB(40, 110, 255),
	Color3.fromRGB(150, 50, 255),
	Color3.fromRGB(30, 220, 170),
	Color3.fromRGB(255, 140, 30),
	Color3.fromRGB(235, 240, 255),
}

function M.level(on: boolean, brightness: number, night: number): number
	return if on then math.clamp(brightness, 0, 1) * (0.32 + 0.4 * night) else 0
end

-- Button glow: dark when the tank is empty, steady when ready, fast pulse while firing.
function M.button(active: boolean, amount: number, t: number, night: number): number
	if active then
		return 0.75 + 0.25 * math.sin(t * 18)
	end
	return if amount <= 0.02 then 0.1 else 0.35 + 0.15 * night
end

function M.Choice(): (boolean, Color3, number)
	local p = Players.LocalPlayer
	return p:GetAttribute("AmbientOn") ~= false, p:GetAttribute("AmbientColour") or M.Colours[1], tonumber(p:GetAttribute("AmbientLevel")) or 0.8
end

-- Next colour, then off, then round again (key U).
function M.Next()
	local p = Players.LocalPlayer
	local on, colour = M.Choice()
	if not on then
		p:SetAttribute("AmbientOn", true)
		p:SetAttribute("AmbientColour", M.Colours[1])
		return
	end
	local i = table.find(M.Colours, colour) or 0
	if i >= #M.Colours then
		p:SetAttribute("AmbientOn", false)
	else
		p:SetAttribute("AmbientColour", M.Colours[i + 1])
	end
end

function M.new(car: Model, rig: any, holder: BasePart)
	local self = setmetatable({ Car = car, Rig = rig, Lights = {}, Dim = {}, Night = 0, T = 0 }, M) :: any
	for _, g in rig.Cockpit.Glow do
		local a = Instance.new("Attachment")
		a.Name, a.Position, a.Parent = "RigGlow", g.At, holder
		local l = Instance.new("PointLight")
		l.Range, l.Shadows, l.Enabled, l.Color = g.Range, false, false, g.Colour or Color3.new(1, 1, 1)
		l.Parent = a
		table.insert(self.Lights, { light = l, data = g, at = a })
	end
	for name, dim in rig.Cockpit.NightDim or {} do
		local p = car:FindFirstChild(name)
		local skin = p and p:FindFirstChildOfClass("SurfaceAppearance")
		if skin then
			table.insert(self.Dim, { skin = skin, rest = skin.Color, dim = dim })
		end
	end
	local button = car:FindFirstChild(rig.Cockpit.NitroButton)
	if button and button:IsA("BasePart") then
		local l = Instance.new("PointLight")
		l.Name, l.Range, l.Color, l.Shadows = "RigNitro", 0.8, Color3.fromRGB(255, 50, 35), false
		l.Parent = button
		self.Button = l
	end
	return self
end

-- Is the player looking from inside? (The view chosen in CarCamera: where the camera stands is
-- a frame behind the car, metres off at speed.)
function M:Inside(): boolean
	local view = Players.LocalPlayer:GetAttribute("CarView")
	return view == "FirstPerson" or view == "Dashboard"
end

function M:Update(dt: number, isNight: boolean, active: boolean, amount: number)
	self.T += dt
	self.Night += ((if isNight then 1 else 0) - self.Night) * math.min(dt * 2, 1)
	local on, colour, brightness = M.Choice()
	local level = M.level(on, brightness, self.Night)
	for _, name in self.Rig.Cockpit.Strips do
		local p = self.Car:FindFirstChild(name)
		if p and p:IsA("BasePart") then
			p.Material = if level > 0 then Enum.Material.Neon else Enum.Material.SmoothPlastic
			p.Color = if level > 0 then Color3.new(colour.R * level, colour.G * level, colour.B * level) else Color3.fromRGB(20, 20, 22)
		end
	end
	for _, d in self.Dim do
		local k = 1 + (d.dim - 1) * self.Night
		d.skin.Color = Color3.new(d.rest.R * k, d.rest.G * k, d.rest.B * k)
	end
	local inside = self:Inside()
	-- Realistic lighting shows every light at full strength; Soft swallows most of it.
	local soft = if Lighting.LightingStyle == Enum.LightingStyle.Realistic then 0.28 else 1
	for _, g in self.Lights do
		local strength = if g.data.Ambient then level else 1
		g.light.Enabled = inside and self.Night > 0.03 and strength > 0
		g.light.Brightness = g.data.Brightness * self.Night * strength * soft
		if g.data.Ambient then
			g.light.Color = colour
		end
	end
	if self.Button then
		self.Button.Brightness = M.button(active, amount, self.T, self.Night) * 4
	end
end

function M:Destroy()
	for _, g in self.Lights do
		g.at:Destroy()
	end
	for _, d in self.Dim do
		d.skin.Color = d.rest
	end
	if self.Button then
		self.Button:Destroy()
	end
end

return M
