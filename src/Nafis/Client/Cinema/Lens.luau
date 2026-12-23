--!strict
-- The camera a film is shot through: hand-held life, inertia, focus. One owner at a time; Release
-- hands the camera back as it was.
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Lens = {}
Lens.__index = Lens

-- Roblox's own accessibility setting, or the player attribute "ReduceMotion".
function Lens.Calm(): boolean
	return GuiService.ReducedMotionEnabled or Players.LocalPlayer:GetAttribute("ReduceMotion") == true
end

function Lens.new(name: string)
	local dof = Instance.new("DepthOfFieldEffect")
	dof.Name, dof.Enabled, dof.FarIntensity, dof.NearIntensity, dof.InFocusRadius, dof.Parent = "CinemaFocus", false, 0, 0, 12, Lighting
	local self = setmetatable({ name = name, dof = dof, frame = nil, kick = 0, source = nil, fill = nil }, Lens) :: any
	-- A soft lamp beside the camera, as on any film set: shape for whatever is close, never a source you notice.
	local stand = Instance.new("Part")
	stand.Name, stand.Size, stand.Transparency, stand.Anchored = "CinemaFill", Vector3.one * 0.2, 1, true
	stand.CanCollide, stand.CanTouch, stand.CanQuery, stand.CastShadow = false, false, false, false
	local lamp = Instance.new("SpotLight")
	lamp.Face, lamp.Range, lamp.Angle, lamp.Brightness, lamp.Shadows = Enum.NormalId.Front, 46, 80, 0, false
	lamp.Color, lamp.Parent = Color3.fromRGB(214, 226, 255), stand
	stand.Parent = workspace
	self.stand, self.lamp = stand, lamp
	RunService:BindToRenderStep(name, Enum.RenderPriority.Last.Value + 5, function(dt)
		local source = self.source
		if source then
			self:Look(source(dt), dt)
		else
			self.lamp.Brightness = 0
		end
	end)
	return self
end

-- One jolt (impacts, flybys): strength in studs, dies away in about a third of a second.
function Lens:Kick(strength: number)
	self.kick = math.max(self.kick, strength)
end

function Lens:Look(f: any, dt: number)
	local camera = workspace.CurrentCamera
	if not camera or not f then
		return
	end
	local t = os.clock()
	local calm = Lens.Calm()
	self.kick *= math.exp(-dt * 9)
	local shake = (f.shake or 0.15) * (if calm then 0.15 else 1)
	local kick = self.kick * (if calm then 0.1 else 1)
	local cf = CFrame.lookAt(f.eye, f.look)
	-- Slow drift of a held camera, quick rattle of a kicked one.
	cf *= CFrame.new(math.noise(t * 1.3, 1) * shake, math.noise(t * 1.6, 5) * shake, 0)
		* CFrame.new(math.noise(t * 23, 2) * kick, math.noise(t * 27, 6) * kick, 0)
	cf *= CFrame.Angles(
		math.noise(t * 1.1, 9) * shake * 0.028 + math.noise(t * 21, 3) * kick * 0.02,
		math.noise(t * 0.9, 13) * shake * 0.028,
		math.rad(f.roll or 0) + math.noise(t * 0.7, 17) * shake * 0.02
	)
	camera.CameraType, camera.CFrame, camera.FieldOfView = Enum.CameraType.Scriptable, cf, f.fov or 50
	self.stand.CFrame = cf * CFrame.new(-2.5, 2, 0)
	self.lamp.Brightness = f.light or 0.28
	local blur = f.blur or 0
	self.dof.Enabled = blur > 0
	if blur > 0 then
		self.dof.FocusDistance = f.focus or (f.look - f.eye).Magnitude
		self.dof.FarIntensity, self.dof.NearIntensity = blur, blur * 0.6
	end
end

function Lens:Release()
	RunService:UnbindFromRenderStep(self.name)
	self.dof:Destroy()
	self.stand:Destroy()
	self.source = nil
end

return Lens
