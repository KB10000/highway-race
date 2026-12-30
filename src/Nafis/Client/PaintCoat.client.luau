--!strict
-- The clear lacquer on the Nisson Zed. Roblox's materials know metal and roughness but no lacquer over
-- the paint, and without one a textured body looks like clay. So every painted panel gets a second, clear
-- skin a hair above it that does nothing but mirror the sky. Looks only, on this screen only.
-- Cars without a texture on their body (Abdur's rebuilt ones) mirror by themselves: Part.Reflectance.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")

local TAG = "RigShell" -- on the Body mesh of the template, so every copy carries it
local FAR = 110 -- studs; further away the skin is too thin to stay clear of its panel

-- The skins are meshes of their own (Assets.Nafis.ZedCoat: Coat_Body, Coat_Door_L ...), made from the outer
-- paint only and standing a hair above it. An enlarged copy of a panel will not do: its folded edges come
-- through and draw dark patches. Each carries "Offset", its place on the panel. No mesh = no lacquer.
-- Source: cars/NissonZed/lacquer/coat.py
local PANELS = { "Body", "Door_L", "Door_R", "Hatch", "Roof", "Mirror_L", "Mirror_R" }
local MESHES = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Nafis"):FindFirstChild("ZedCoat")

-- A dark sky gives nothing to mirror and only dims the paint, so at night the lacquer gets thinner.
local function daylight(): number
	return math.clamp((Lighting:GetSunDirection().Y + 0.1) / 0.25, 0, 1)
end
local day = daylight()

type Coat = { shell: BasePart, skins: { [BasePart]: BasePart }, near: boolean }
local coats: { [Instance]: Coat } = {}

-- Clearness by the finish of the paint (Abdur's PaintShop leaves it on the panel): 1 = none.
local function clearness(shell: BasePart): number
	local car = shell.Parent
	if car and car:GetAttribute("AbdurPaint") then
		local shine = shell.Reflectance
		return if shine < 0.02 then 1 elseif shine > 0.5 then 0.35 elseif shine > 0.25 then 0.68 else 0.76
	end
	return 0.76
end

local function refresh(coat: Coat)
	local clear = 1 - (1 - clearness(coat.shell)) * (0.4 + 0.6 * day)
	for panel, skin in coat.skins do
		local hidden = not coat.near or panel.Transparency > 0.4 or panel.LocalTransparencyModifier > 0.4
		skin.Transparency = if hidden then 1 else clear
	end
end

local function remove(shell: Instance)
	local coat = coats[shell]
	if coat then
		coats[shell] = nil
		for _, skin in coat.skins do
			skin:Destroy()
		end
	end
end

local function add(shell: Instance)
	local car = shell.Parent
	if not car or not car:IsA("Model") or car.Name == "Reflection" then
		return
	end
	if coats[shell] or not shell:IsA("BasePart") or shell:IsDescendantOf(ReplicatedStorage) then
		return
	end
	if not MESHES or not shell:FindFirstChildOfClass("SurfaceAppearance") then
		return
	end
	local coat: Coat = { shell = shell, skins = {}, near = true }
	coats[shell] = coat
	for _, name in PANELS do
		local mesh = MESHES:FindFirstChild("Coat_" .. name)
		local panel = car:FindFirstChild(name)
		if mesh and mesh:IsA("MeshPart") and panel and panel:IsA("MeshPart") and panel:FindFirstChildOfClass("SurfaceAppearance") then
			local skin = mesh:Clone()
			skin.Name = "PaintCoat"
			skin.Anchored, skin.Massless = false, true
			skin.CanCollide, skin.CanTouch, skin.CanQuery, skin.AudioCanCollide, skin.CastShadow = false, false, false, false, false
			skin.Material, skin.Color, skin.Reflectance = Enum.Material.SmoothPlastic, Color3.new(), 1
			local weld = Instance.new("Weld")
			weld.Part0, weld.Part1 = panel, skin
			weld.C0 = CFrame.new(mesh:GetAttribute("Offset") or Vector3.zero)
			weld.Parent = skin
			skin.CFrame = panel.CFrame * weld.C0
			skin.Parent = panel
			coat.skins[panel] = skin
			for _, property in { "Transparency", "LocalTransparencyModifier" } do
				panel:GetPropertyChangedSignal(property):Connect(function()
					if coats[shell] == coat then
						refresh(coat)
					end
				end)
			end
		end
	end
	refresh(coat)
	shell:GetPropertyChangedSignal("Reflectance"):Connect(function()
		if coats[shell] == coat then
			refresh(coat)
		end
	end)
	car:GetAttributeChangedSignal("AbdurPaint"):Connect(function()
		if coats[shell] == coat then
			refresh(coat)
		end
	end)
end

CollectionService:GetInstanceAddedSignal(TAG):Connect(function(shell)
	task.defer(add, shell) -- its neighbours arrive in the same moment
end)
CollectionService:GetInstanceRemovedSignal(TAG):Connect(remove)
for _, shell in CollectionService:GetTagged(TAG) do
	task.spawn(add, shell)
end

while true do
	task.wait(0.5)
	local camera = Workspace.CurrentCamera
	local now = daylight()
	local changed = math.abs(now - day) > 0.02
	if changed then
		day = now
	end
	for _, coat in coats do
		local near = camera ~= nil and (coat.shell.Position - camera.CFrame.Position).Magnitude < FAR
		if near ~= coat.near or changed then
			coat.near = near
			refresh(coat)
		end
	end
end
