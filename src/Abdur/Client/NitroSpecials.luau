--!strict
-- The showpiece nitro effects (Client/BoostFX builds one per boosting car whose variant has
-- one of these Effects). Everything here is local to this client: pooled neon parts in a
-- client-only folder, trails and emitters on the car body. Each special is built once per
-- car and only moved / shown / hidden after that, so a boost never creates parts per frame.
--   Storm      forked lightning bolts cracking out behind the car, arcs between the corners
--   BlackHole  a black sphere behind the car with a spinning accretion ring, a shimmering
--              event horizon and particles sucked inward
--   Phoenix    two flapping flame wings off the rear corners
--   Comet      a long glowing tail with a bright head
--   Warp       shock rings punching out behind the car (hyperdrive)
--   Spirit     ghost afterimages of the car trailing behind it
--   Supernova  pulsing star bursts: an expanding flash ball and a ring of sparks
-- Budget: at most ~20 parts and 2 emitters per special.

local NitroSpecials = {}

export type Context = {
	car: Model,
	body: BasePart,
	rear: Attachment, -- rear centre, in body space
	halfLength: number,
	halfWidth: number,
	height: number,
}
export type Special = {
	update: (on: boolean, dt: number, t: number, core: Color3, edge: Color3) -> (),
	destroy: () -> (),
}

local SPARKLES = "rbxasset://textures/particles/sparkles_main.dds"
local SHOCKWAVE = "rbxasset://textures/particles/explosion01_shockwave_main.dds"

local folder: Folder? = nil
local function fxFolder(): Folder
	if folder and folder.Parent then
		return folder
	end
	local made = Instance.new("Folder")
	made.Name = "AbdurNitroFX" -- client-only: parts made here never replicate
	made.Parent = workspace
	folder = made
	return made
end

local function neon(shape: Enum.PartType, size: Vector3): Part
	local p = Instance.new("Part")
	p.Shape = shape
	p.Size = size
	p.Material = Enum.Material.Neon
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Parent = fxFolder()
	return p
end

local function emitter(parent: Instance, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.LightInfluence = 0
	e.Enabled = false
	for key, value in props do
		(e :: any)[key] = value
	end
	e.Parent = parent
	return e
end

local function attachment(body: BasePart, position: Vector3): Attachment
	local a = Instance.new("Attachment")
	a.Position = position
	a.Parent = body
	return a
end

-- The rear point in world space, and the car's backward direction.
local function rearOf(ctx: Context): (Vector3, CFrame)
	local cf = ctx.body.CFrame
	return ctx.rear.WorldPosition, cf
end

----------------------------------------------------------------------------------------
-- Storm: bolts of 6 segments (core + glow layer each), a new strike every 0.06-0.16 s.
local function storm(ctx: Context): Special
	local SEGMENTS = 6
	local cores, glows = {}, {}
	for i = 1, SEGMENTS do
		cores[i] = neon(Enum.PartType.Block, Vector3.new(0.14, 0.14, 1))
		glows[i] = neon(Enum.PartType.Block, Vector3.new(0.5, 0.5, 1))
	end
	local flash = Instance.new("PointLight")
	flash.Range = 22
	flash.Brightness = 0
	flash.Shadows = false
	flash.Parent = ctx.rear
	local random = Random.new()
	local nextStrike, hideAt = 0, 0

	local function strike(core: Color3, edge: Color3)
		local origin, cf = rearOf(ctx)
		local back = cf.LookVector * -1
		local right, up = cf.RightVector, cf.UpVector
		local points = { origin }
		local arc = random:NextNumber() < 0.3
		if arc then
			-- Side-to-side arc across the rear bumper.
			local w = ctx.halfWidth
			local from = origin - right * w
			points = { from }
			for i = 1, SEGMENTS do
				local p = from + right * (2 * w * i / SEGMENTS)
				if i < SEGMENTS then
					p += up * random:NextNumber(-0.7, 0.9) + back * random:NextNumber(0, 1.2)
				end
				table.insert(points, p)
			end
		else
			local length = random:NextNumber(9, 16)
			local drift = right * random:NextNumber(-3, 3) + up * random:NextNumber(-0.5, 2.5)
			for i = 1, SEGMENTS do
				local f = i / SEGMENTS
				local jitter = right * random:NextNumber(-1.4, 1.4) + up * random:NextNumber(-0.9, 0.9)
				table.insert(points, origin + back * length * f + drift * f + jitter * (1 - f * 0.4))
			end
		end
		for i = 1, SEGMENTS do
			local a, b = points[i], points[i + 1]
			local length = (b - a).Magnitude
			local place = CFrame.lookAt((a + b) / 2, b)
			cores[i].Size = Vector3.new(0.14, 0.14, length + 0.1)
			cores[i].CFrame = place
			cores[i].Color = core
			cores[i].Transparency = 0
			glows[i].Size = Vector3.new(0.55, 0.55, length + 0.2)
			glows[i].CFrame = place
			glows[i].Color = edge
			glows[i].Transparency = 0.55
		end
		flash.Color = edge
		flash.Brightness = 6
	end
	local function hide()
		for i = 1, SEGMENTS do
			cores[i].Transparency = 1
			glows[i].Transparency = 1
		end
		flash.Brightness = 0
	end

	return {
		update = function(on, _dt, t, core, edge)
			if not on then
				hide()
				return
			end
			if t >= hideAt then
				hide()
			end
			if t >= nextStrike then
				strike(core, edge)
				hideAt = t + random:NextNumber(0.05, 0.09)
				nextStrike = t + random:NextNumber(0.06, 0.16)
			end
		end,
		destroy = function()
			for i = 1, SEGMENTS do
				cores[i]:Destroy()
				glows[i]:Destroy()
			end
			flash:Destroy()
		end,
	}
end

----------------------------------------------------------------------------------------
-- Black hole: sphere + horizon shimmer + lensing halo + 14-bead accretion ring + infall.
local function blackHole(ctx: Context): Special
	local BEADS = 14
	local hole = neon(Enum.PartType.Ball, Vector3.one)
	hole.Material = Enum.Material.SmoothPlastic
	hole.Color = Color3.new(0, 0, 0)
	hole.Reflectance = 0
	local horizon = neon(Enum.PartType.Ball, Vector3.one)
	horizon.Material = Enum.Material.ForceField
	local halo = neon(Enum.PartType.Ball, Vector3.one)
	halo.Material = Enum.Material.ForceField
	local beads = {}
	for i = 1, BEADS do
		beads[i] = neon(Enum.PartType.Ball, Vector3.one * 0.45)
	end
	-- Infall: particles start on a sphere round the hole and fall in.
	local shell = neon(Enum.PartType.Ball, Vector3.one * 12)
	shell.Material = Enum.Material.SmoothPlastic
	local infall = emitter(shell, {
		Texture = SPARKLES,
		Shape = Enum.ParticleEmitterShape.Sphere,
		ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward,
		ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface,
		Rate = 34,
		Lifetime = NumberRange.new(0.55, 0.7),
		Speed = NumberRange.new(8, 10),
		Size = NumberSequence.new(0.35, 0.05),
		Transparency = NumberSequence.new(0.1, 0.9),
		LightEmission = 1,
	})
	local grow = 0

	local function place(scale: number, t: number, core: Color3, edge: Color3)
		local _, cf = rearOf(ctx)
		-- Low and well back: the chase camera looks down over the car, so a hole sitting at
		-- car height right behind it hid the car (play-test 2026-11-26).
		local centre = ctx.rear.WorldPosition + cf.LookVector * -9 + cf.UpVector * 0.4
		local radius = 1.25 * scale
		hole.Size = Vector3.one * radius * 2
		hole.CFrame = CFrame.new(centre)
		hole.Transparency = if scale > 0.02 then 0 else 1
		horizon.Size = Vector3.one * radius * 2.35
		horizon.CFrame = CFrame.new(centre)
		horizon.Color = edge
		horizon.Transparency = if scale > 0.02 then 0.15 else 1
		halo.Size = Vector3.one * radius * 3.4
		halo.CFrame = CFrame.new(centre)
		halo.Color = core
		halo.Transparency = if scale > 0.02 then 0.82 else 1
		shell.CFrame = CFrame.new(centre)
		shell.Size = Vector3.one * 12 * math.max(scale, 0.1)
		-- Accretion ring, tilted, spinning fast, colour from hot core to cooler edge.
		local tilt = cf.Rotation * CFrame.Angles(math.rad(70), 0, math.rad(18))
		for i, bead in beads do
			local angle = t * 4.2 + i * (2 * math.pi / BEADS)
			local ring = radius * 2.1
			bead.CFrame = CFrame.new(centre) * tilt * CFrame.new(math.cos(angle) * ring, 0, math.sin(angle) * ring)
			bead.Color = core:Lerp(edge, (math.sin(angle) + 1) / 2)
			bead.Size = Vector3.one * 0.5 * math.max(scale, 0.01)
			bead.Transparency = if scale > 0.02 then 0 else 1
		end
	end

	return {
		update = function(on, dt, t, core, edge)
			grow = math.clamp(grow + (if on then dt * 3.5 else -dt * 5), 0, 1)
			infall.Enabled = on
			infall.Color = ColorSequence.new(edge, core)
			if grow <= 0 then
				place(0, t, core, edge)
				return
			end
			-- Ease out on the way in: it "opens" rather than scaling linearly.
			place(1 - (1 - grow) ^ 3, t, core, edge)
		end,
		destroy = function()
			hole:Destroy()
			horizon:Destroy()
			halo:Destroy()
			shell:Destroy()
			for _, bead in beads do
				bead:Destroy()
			end
		end,
	}
end

----------------------------------------------------------------------------------------
-- Phoenix: two trails from the rear corners out to flapping wing tips.
local function phoenix(ctx: Context): Special
	local trails = {}
	for _, side in { -1, 1 } do
		local root = attachment(ctx.body, Vector3.new(side * ctx.halfWidth * 0.7, 0.2, ctx.halfLength - 0.8))
		local tip = attachment(ctx.body, Vector3.new(side * (ctx.halfWidth + 3.2), 1.4, ctx.halfLength + 0.8))
		local trail = Instance.new("Trail")
		trail.Attachment0 = root
		trail.Attachment1 = tip
		trail.Lifetime = 0.55
		trail.LightEmission = 1
		trail.LightInfluence = 0
		trail.FaceCamera = false
		trail.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.05),
			NumberSequenceKeypoint.new(0.6, 0.5),
			NumberSequenceKeypoint.new(1, 1),
		})
		trail.WidthScale = NumberSequence.new(1, 0.3)
		trail.Enabled = false
		trail.Parent = ctx.body
		table.insert(trails, { trail = trail, root = root, tip = tip, side = side })
	end
	return {
		update = function(on, _dt, t, core, edge)
			for _, wing in trails do
				wing.trail.Enabled = on
				wing.trail.Color = ColorSequence.new(core, edge)
				-- Flap: the tip rises and falls, sweeping slightly back on the down stroke.
				local flap = math.sin(t * 7)
				wing.tip.Position = Vector3.new(
					wing.side * (ctx.halfWidth + 3.2 + flap * 0.6),
					1.2 + flap * 1.3,
					ctx.halfLength + 0.8 - flap * 0.6
				)
			end
		end,
		destroy = function()
			for _, wing in trails do
				wing.trail:Destroy()
				wing.root:Destroy()
				wing.tip:Destroy()
			end
		end,
	}
end

----------------------------------------------------------------------------------------
-- Comet: one long tapering tail + a bright head glow.
local function comet(ctx: Context): Special
	local top = attachment(ctx.body, Vector3.new(0, 0.9, ctx.halfLength))
	local bottom = attachment(ctx.body, Vector3.new(0, -0.7, ctx.halfLength))
	local tail = Instance.new("Trail")
	tail.Attachment0 = top
	tail.Attachment1 = bottom
	tail.Lifetime = 1.3
	tail.LightEmission = 1
	tail.LightInfluence = 0
	tail.FaceCamera = true
	tail.MinLength = 0.2
	tail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.35, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	tail.WidthScale = NumberSequence.new(1.3, 0)
	tail.Enabled = false
	tail.Parent = ctx.body
	local head = neon(Enum.PartType.Ball, Vector3.one * 1.8)
	return {
		update = function(on, _dt, t, core, edge)
			tail.Enabled = on
			tail.Color = ColorSequence.new(core, edge)
			head.Transparency = if on then 0.25 + 0.1 * math.sin(t * 20) else 1
			head.Color = core
			if on then
				head.CFrame = CFrame.new(ctx.rear.WorldPosition + ctx.body.CFrame.LookVector * -0.8)
			end
		end,
		destroy = function()
			tail:Destroy()
			top:Destroy()
			bottom:Destroy()
			head:Destroy()
		end,
	}
end

----------------------------------------------------------------------------------------
-- Warp: shock rings that face along the road and grow as they fall behind.
local function warp(ctx: Context): Special
	local rings = emitter(ctx.rear, {
		Texture = SHOCKWAVE,
		EmissionDirection = Enum.NormalId.Back,
		Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
		Rate = 7,
		Lifetime = NumberRange.new(0.55, 0.65),
		Speed = NumberRange.new(14, 14),
		SpreadAngle = Vector2.zero,
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1.5),
			NumberSequenceKeypoint.new(1, 7),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.1),
			NumberSequenceKeypoint.new(1, 1),
		}),
		LightEmission = 1,
	})
	local streaks = emitter(ctx.rear, {
		Texture = SPARKLES,
		EmissionDirection = Enum.NormalId.Back,
		Orientation = Enum.ParticleOrientation.VelocityParallel,
		Rate = 30,
		Lifetime = NumberRange.new(0.2, 0.3),
		Speed = NumberRange.new(40, 55),
		SpreadAngle = Vector2.new(14, 14),
		Size = NumberSequence.new(0.25, 0),
		Squash = NumberSequence.new(-2.5),
		LightEmission = 1,
	})
	return {
		update = function(on, _dt, _t, core, edge)
			rings.Enabled = on
			streaks.Enabled = on
			rings.Color = ColorSequence.new(core, edge)
			streaks.Color = ColorSequence.new(core)
		end,
		destroy = function()
			rings:Destroy()
			streaks:Destroy()
		end,
	}
end

----------------------------------------------------------------------------------------
-- Spirit: 4 ghost copies of the car's box left behind, fading out.
local function spirit(ctx: Context): Special
	local GHOSTS = 4
	local ghostSize = Vector3.new(ctx.halfWidth * 2, ctx.height * 0.75, ctx.halfLength * 2)
	local ghosts = {}
	for i = 1, GHOSTS do
		local g = neon(Enum.PartType.Block, ghostSize)
		g.Material = Enum.Material.ForceField
		ghosts[i] = { part = g, born = -math.huge }
	end
	local nextDrop = 0
	local index = 0
	return {
		update = function(on, _dt, t, _core, edge)
			if on and t >= nextDrop then
				nextDrop = t + 0.11
				index = index % GHOSTS + 1
				local ghost = ghosts[index]
				ghost.born = t
				ghost.part.CFrame = ctx.body.CFrame
			end
			for _, ghost in ghosts do
				local age = t - ghost.born
				ghost.part.Color = edge
				ghost.part.Transparency = if age < 0.45 then 0.1 + age / 0.45 * 0.9 else 1
			end
		end,
		destroy = function()
			for _, ghost in ghosts do
				ghost.part:Destroy()
			end
		end,
	}
end

----------------------------------------------------------------------------------------
-- Supernova: every 0.55 s a flash ball swells and fades and a ring of sparks bursts out.
local function supernova(ctx: Context): Special
	local ball = neon(Enum.PartType.Ball, Vector3.one)
	local shell = neon(Enum.PartType.Ball, Vector3.one)
	shell.Material = Enum.Material.ForceField
	local sparks = emitter(ctx.rear, {
		Texture = SPARKLES,
		SpreadAngle = Vector2.new(180, 180),
		Rate = 0,
		Lifetime = NumberRange.new(0.35, 0.6),
		Speed = NumberRange.new(16, 26),
		Drag = 4,
		Size = NumberSequence.new(0.5, 0),
		LightEmission = 1,
	})
	local light = Instance.new("PointLight")
	light.Range = 26
	light.Shadows = false
	light.Brightness = 0
	light.Parent = ctx.rear
	local born = -math.huge
	return {
		update = function(on, _dt, t, core, edge)
			if on and t - born > 0.55 then
				born = t
				sparks.Color = ColorSequence.new(core, edge)
				sparks:Emit(22)
			end
			local age = t - born
			local f = math.clamp(age / 0.35, 0, 1)
			local centre = ctx.rear.WorldPosition + ctx.body.CFrame.LookVector * -4 - ctx.body.CFrame.UpVector * 0.3
			ball.CFrame = CFrame.new(centre)
			ball.Size = Vector3.one * (1 + 4.5 * f)
			ball.Color = core
			ball.Transparency = if age < 0.35 then 0.2 + 0.8 * f else 1
			shell.CFrame = CFrame.new(centre)
			shell.Size = Vector3.one * (2 + 9 * f)
			shell.Color = edge
			shell.Transparency = if age < 0.35 then 0.3 + 0.7 * f else 1
			light.Color = edge
			light.Brightness = if age < 0.35 then 7 * (1 - f) else 0
		end,
		destroy = function()
			ball:Destroy()
			shell:Destroy()
			sparks:Destroy()
			light:Destroy()
		end,
	}
end

local BUILDERS: { [string]: (Context) -> Special } = {
	Storm = storm,
	BlackHole = blackHole,
	Phoenix = phoenix,
	Comet = comet,
	Warp = warp,
	Spirit = spirit,
	Supernova = supernova,
}

-- True when `effect` has a showpiece here.
function NitroSpecials.Has(effect: string): boolean
	return BUILDERS[effect] ~= nil
end

function NitroSpecials.Build(effect: string, ctx: Context): Special?
	local builder = BUILDERS[effect]
	return if builder then builder(ctx) else nil
end

return NitroSpecials
