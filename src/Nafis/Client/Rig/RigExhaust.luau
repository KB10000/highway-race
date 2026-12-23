--!strict
-- Exhaust flames of a rigged car (data: rig.Exhaust). Every pipe fires on its own: a tiny white-hot
-- core at the tip, then one to three small ragged puffs that break off, fall behind and burn out in
-- about a tenth of a second, with a faint glow on the bumper.
local M = {}

local FIRE = "rbxasset://textures/particles/fire_main.dds"
local WHITE = Color3.fromRGB(255, 246, 214)
local ORANGE = Color3.fromRGB(255, 150, 45)

local function seq(list: { { number } }): NumberSequence
	local keys = {}
	for _, k in list do
		table.insert(keys, NumberSequenceKeypoint.new(k[1], k[2], k[3] or 0))
	end
	return NumberSequence.new(keys)
end

local function colours(colour: Color3): (ColorSequence, ColorSequence)
	return ColorSequence.new(WHITE, WHITE:Lerp(colour, 0.35)),
		ColorSequence.new({
			ColorSequenceKeypoint.new(0, WHITE:Lerp(colour, 0.25)),
			ColorSequenceKeypoint.new(0.35, colour),
			ColorSequenceKeypoint.new(1, colour:Lerp(Color3.fromRGB(120, 25, 5), 0.7)),
		})
end

function M.new(car: Model, rig: any): any
	local anchor = car:FindFirstChild(rig.Anchor.Part)
	if not rig.Exhaust or not anchor or not anchor:IsA("BasePart") then
		return nil
	end
	local r = rig.Exhaust.Radius
	local tips = {}
	for _, at in rig.Exhaust.Tips do
		local a = Instance.new("Attachment")
		a.Name, a.Position, a.Parent = "RigPipe", at - rig.Anchor.At, anchor
		local core = Instance.new("ParticleEmitter")
		core.Texture, core.Rate, core.LightEmission, core.LightInfluence = FIRE, 0, 1, 0
		core.LockedToPart, core.ZOffset, core.Brightness = true, 0.3, 4
		core.Lifetime, core.Speed = NumberRange.new(0.04, 0.09), NumberRange.new(0, 1)
		core.Rotation = NumberRange.new(0, 360)
		core.Size = seq({ { 0, r * 1.3, r * 0.3 }, { 1, r * 0.5 } })
		core.Transparency = seq({ { 0, 0 }, { 0.6, 0.15 }, { 1, 1 } })
		core.Parent = a
		local puff = Instance.new("ParticleEmitter")
		puff.Texture, puff.Rate, puff.LightEmission, puff.LightInfluence = FIRE, 0, 0.9, 0
		puff.EmissionDirection, puff.SpreadAngle = Enum.NormalId.Back, Vector2.new(9, 9)
		puff.Lifetime, puff.Speed, puff.Drag = NumberRange.new(0.09, 0.2), NumberRange.new(3, 11), 3
		puff.VelocityInheritance, puff.Acceleration = 0.78, Vector3.new(0, 5, 0)
		puff.Rotation, puff.RotSpeed, puff.Brightness = NumberRange.new(0, 360), NumberRange.new(-260, 260), 2.5
		puff.Size = seq({ { 0, r * 1.1, r * 0.3 }, { 0.35, r * 2.2, r * 0.6 }, { 1, r * 0.7 } })
		puff.Transparency = seq({ { 0, 0.05 }, { 0.5, 0.25 }, { 1, 1 } })
		puff.Parent = a
		local light = Instance.new("PointLight")
		light.Range, light.Brightness, light.Shadows, light.Enabled, light.Parent = 5, 1.1, false, false, a
		table.insert(tips, { at = a, core = core, puff = puff, light = light })
	end
	return tips
end

-- strength 0..1: how many puffs, how long the burst lasts. `size` / `length` 0..1 from a flame kit.
function M.Fire(tips: any, strength: number, colour: Color3?, size: number?, length: number?)
	local tint = colour or ORANGE
	local hot, body = colours(tint)
	local random = Random.new()
	for _, tip in tips do
		if not tip.at.Parent or (strength < 0.6 and random:NextNumber() < 0.3) then
			continue -- a light crackle does not light every pipe
		end
		tip.core.Color, tip.puff.Color, tip.light.Color = hot, body, tint:Lerp(Color3.fromRGB(255, 60, 20), 0.5)
		tip.puff.Lifetime = NumberRange.new(0.09 + 0.1 * (length or 0), 0.2 + 0.35 * (length or 0))
		local bursts = random:NextInteger(1, 1 + math.floor(strength * 2.5))
		task.spawn(function()
			task.wait(random:NextNumber(0, 0.05))
			for _ = 1, bursts do
				if not tip.at.Parent then
					return
				end
				tip.core:Emit(2)
				tip.puff:Emit(random:NextInteger(1, 2) + math.floor(strength * 2 + 2 * (size or 0)))
				tip.light.Enabled = true
				task.wait(random:NextNumber(0.035, 0.07))
				tip.light.Enabled = false
				task.wait(random:NextNumber(0, 0.05))
			end
		end)
	end
end

function M.Destroy(tips: any)
	for _, tip in tips do
		tip.at:Destroy()
	end
end

return M
