--!strict
-- Rigged cars on show (menu, garage, shop windows, crates): a textured body shows its paint only
-- through the texture's tint. Whoever displays a car just colours its "Body" like any other; this
-- passes that colour on. Cars that drive are Client/CarRig's.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Rigs = require(ReplicatedStorage.Nafis:WaitForChild("Rigs"))
local TAG = "RigShell" -- on the Body mesh of the template, so every copy carries it

local function show(shell: Instance)
	local car = shell.Parent
	if not shell:IsA("BasePart") or not car or shell:IsDescendantOf(ReplicatedStorage) or car:FindFirstChild("Chassis") then
		return
	end
	local rig = Rigs.Get(car)
	if not rig then
		return
	end
	local function tint()
		local c, k = shell.Color, rig.Paint.Tone
		for _, name in rig.Paint.To do
			local p = car:FindFirstChild(name)
			local sa = p and p:FindFirstChildOfClass("SurfaceAppearance")
			if sa then
				sa.Color = Color3.new(c.R ^ k, c.G ^ k, c.B ^ k)
			end
		end
		local roof = car:FindFirstChild("Roof")
		local top = roof and roof:FindFirstChildOfClass("SurfaceAppearance")
		if top then
			top.Color = rig.RoofColour
		end
	end
	tint()
	shell:GetPropertyChangedSignal("Color"):Connect(tint)
end

CollectionService:GetInstanceAddedSignal(TAG):Connect(show)
for _, shell in CollectionService:GetTagged(TAG) do
	show(shell)
end
