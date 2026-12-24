--!strict
-- Smooth despawns (Abdur 2026-11-26: "make sure they despawn in a smooth type of way").
-- FadeOut.Model(model, seconds) takes a police unit, trap or prop out of play at once (no
-- collisions, no tags, out of its folder so no system counts it any more), fades it to
-- invisible and then destroys it. Lights dim, effects stop, signs fade with it.

local CollectionService = game:GetService("CollectionService")
local TweenService = game:GetService("TweenService")

local FadeOut = {}

local DEFAULT_SECONDS = 1.2
local GLIDE = 0.35 -- a car taken out while driving rolls on this share of its speed ...
local GLIDE_MAX = 6 -- ... at most this far (studs): it no longer collides, so not into the next car

local function fadingFolder(): Folder
	local folder = workspace:FindFirstChild("FadingPolice")
	if not folder then
		local created = Instance.new("Folder")
		created.Name = "FadingPolice"
		created.Parent = workspace
		folder = created
	end
	return folder :: Folder
end

function FadeOut.Model(model: Instance?, seconds: number?)
	if not model or not model.Parent or model:GetAttribute("FadingOut") then
		return
	end
	local duration = seconds or DEFAULT_SECONDS
	model:SetAttribute("FadingOut", true)
	for _, tag in CollectionService:GetTags(model) do
		CollectionService:RemoveTag(model, tag)
	end
	local info = TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	-- Without collisions a loose car drops through the road (Abdur 2026-12-24: it sank 67 studs
	-- while fading). Hold it at its height and let it roll out instead.
	local root = if model:IsA("Model") then model.PrimaryPart else nil
	if root and not root.Anchored then
		local roll = root.AssemblyLinearVelocity * Vector3.new(1, 0, 1) * duration * GLIDE
		root.Anchored = true
		if roll.Magnitude > 1 then
			roll = roll.Unit * math.min(roll.Magnitude, GLIDE_MAX)
			TweenService:Create(root, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				CFrame = root.CFrame + roll,
			}):Play()
		end
	end
	local parts = if model:IsA("BasePart") then { model :: Instance } else {}
	for _, item in model:GetDescendants() do
		table.insert(parts, item)
	end
	for _, item in parts do
		if item:IsA("BasePart") then
			item.CanCollide = false
			item.CanTouch = false
			item.CanQuery = false
			if item.Transparency < 1 then
				TweenService:Create(item, info, { Transparency = 1 }):Play()
			end
		elseif item:IsA("Decal") or item:IsA("Texture") then
			TweenService:Create(item, info, { Transparency = 1 }):Play()
		elseif item:IsA("Light") then
			TweenService:Create(item, info, { Brightness = 0 }):Play()
		elseif
			item:IsA("ParticleEmitter")
			or item:IsA("Fire")
			or item:IsA("Smoke")
			or item:IsA("Sparkles")
			or item:IsA("Beam")
			or item:IsA("Trail")
			or item:IsA("SurfaceGui")
			or item:IsA("BillboardGui")
		then
			(item :: any).Enabled = false
		elseif item:IsA("Sound") then
			TweenService:Create(item, info, { Volume = 0 }):Play()
		elseif item:IsA("Highlight") then
			TweenService:Create(item, info, { FillTransparency = 1, OutlineTransparency = 1 }):Play()
		end
	end
	model.Parent = fadingFolder()
	task.delay(duration + 0.1, function()
		model:Destroy()
	end)
end

return FadeOut
