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
--   Warp       shimmering shock rings punching out behind the car (hyperdrive)
--   Spirit     ghost afterimages of the car (its biggest body parts) trailing behind it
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
local FIRE = "rbxasset://textures/particles/fire_main.dds"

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
		-- Hovering above and just behind the tail: the chase camera looks down over the car, so
		-- a hole at car height behind it hid the car, and one low on the road sat under the
		-- speedometer (play-tests 2026-11-26). Up here it frames the car from above.
		local centre = ctx.rear.WorldPosition + cf.LookVector * -3.5 + cf.UpVector * (ctx.height + 2.4)
		local radius = 1.35 * scale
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
		-- Fire streaming off the wing tip: the wing shows even while parked (a trail only draws
		-- when it moves; play-test 2026-11-26).
		local fire = emitter(tip, {
			Texture = FIRE,
			EmissionDirection = Enum.NormalId.Back,
			Rate = 45,
			Lifetime = NumberRange.new(0.3, 0.45),
			Speed = NumberRange.new(2, 4),
			SpreadAngle = Vector2.new(20, 20),
			Acceleration = Vector3.new(0, 4, 0),
			Size = NumberSequence.new(1.4, 0),
			Transparency = NumberSequence.new(0.1, 1),
			LightEmission = 1,
		})
		table.insert(trails, { trail = trail, root = root, tip = tip, side = side, fire = fire })
	end
	return {
		update = function(on, _dt, t, core, edge)
			for _, wing in trails do
				wing.trail.Enabled = on
				wing.trail.Color = ColorSequence.new(edge, core:Lerp(edge, 0.5))
				wing.fire.Enabled = on
				wing.fire.Color = ColorSequence.new(core, edge)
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
-- Warp: 5 pooled rings of light punched out behind the car every 0.13 s; each swells and
-- fades as it falls behind (left where it was dropped). A ring is two glowing Beams curved
-- into half circles between the same two points (a force-field disc read too faint,
-- play-test 2026-11-26). Plus streaks of light shooting back.
local function warp(ctx: Context): Special
	local RINGS = 5
	type Ring = {
		anchor: Part,
		left: Attachment,
		right: Attachment,
		beams: { Beam },
		born: number,
		at: CFrame,
	}
	local rings: { Ring } = {}
	for i = 1, RINGS do
		local anchor = neon(Enum.PartType.Block, Vector3.one * 0.2)
		local left = Instance.new("Attachment")
		local right = Instance.new("Attachment")
		-- Both ends' Axis points up the ring, so the curves bow up (top half) or down.
		for _, a in { left, right } do
			a.Axis = Vector3.yAxis
			a.SecondaryAxis = Vector3.zAxis
			a.Parent = anchor
		end
		local beams = {}
		for _ = 1, 2 do
			local beam = Instance.new("Beam")
			beam.Attachment0 = left
			beam.Attachment1 = right
			beam.Segments = 16
			beam.FaceCamera = true
			beam.LightEmission = 1
			beam.LightInfluence = 0
			beam.Brightness = 3
			beam.Enabled = false
			beam.Parent = anchor
			table.insert(beams, beam)
		end
		rings[i] =
			{ anchor = anchor, left = left, right = right, beams = beams, born = -math.huge, at = CFrame.identity }
	end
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
	local LIFE = 0.6
	local nextRing, index = 0, 0
	return {
		update = function(on, _dt, t, core, edge)
			streaks.Enabled = on
			streaks.Color = ColorSequence.new(core)
			if on and t >= nextRing then
				nextRing = t + 0.13
				index = index % RINGS + 1
				local ring = rings[index]
				ring.born = t
				-- The ring stands across the road, in the car's sideways/up plane.
				ring.at = ctx.body.CFrame.Rotation + ctx.rear.WorldPosition + ctx.body.CFrame.LookVector * -1.5
			end
			for _, ring in rings do
				local f = (t - ring.born) / LIFE
				local live = f < 1
				for _, beam in ring.beams do
					beam.Enabled = live
				end
				if live then
					local r = 1.4 + 4.5 * f
					-- A cubic Bezier half circle: control points 4/3 r off each end.
					local k = r * 4 / 3
					-- Lifted with its radius so the lower half stays above the road as it grows.
					ring.anchor.CFrame = ring.at + ring.at.UpVector * (r * 0.8)
					ring.left.Position = Vector3.new(-r, 0, 0)
					ring.right.Position = Vector3.new(r, 0, 0)
					local colour = ColorSequence.new(edge:Lerp(core, f * 0.5))
					local fade = NumberSequence.new(0.05 + 0.95 * f)
					local width = 0.45 * (1 - f * 0.6)
					for side, beam in ring.beams do
						local sign = if side == 1 then 1 else -1
						beam.CurveSize0 = k * sign
						beam.CurveSize1 = -k * sign
						beam.Color = colour
						beam.Transparency = fade
						beam.Width0 = width
						beam.Width1 = width
					end
				end
			end
		end,
		destroy = function()
			for _, ring in rings do
				ring.anchor:Destroy()
			end
			streaks:Destroy()
		end,
	}
end

----------------------------------------------------------------------------------------
-- Spirit: 3 ghost copies of the car, dropped every 0.12 s and fading out behind it. Each ghost
-- is the car's 8 biggest visible body parts as shimmering ForceField copies (meshes kept), so
-- it has the car's shape without cloning the whole model (≤24 parts).
local function spirit(ctx: Context): Special
	local GHOSTS, PIECES = 3, 8
	local candidates: { BasePart } = {}
	for _, d in ctx.car:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 0.5 and d.Size.Magnitude > 1 then
			table.insert(candidates, d)
		end
	end
	table.sort(candidates, function(a, b)
		return a.Size.X * a.Size.Y * a.Size.Z > b.Size.X * b.Size.Y * b.Size.Z
	end)
	local offsets: { CFrame } = {}
	local templates: { BasePart } = {}
	for i = 1, math.min(PIECES, #candidates) do
		local copy = candidates[i]:Clone()
		copy:ClearAllChildren()
		copy.Anchored = true
		copy.CanCollide = false
		copy.CanQuery = false
		copy.CanTouch = false
		copy.CastShadow = false
		copy.Material = Enum.Material.ForceField
		copy.Transparency = 1
		table.insert(templates, copy)
		table.insert(offsets, ctx.body.CFrame:ToObjectSpace(candidates[i].CFrame))
	end
	local ghosts = {}
	for g = 1, GHOSTS do
		local pieces = {}
		for i, template in templates do
			local piece = if g == 1 then template else template:Clone()
			piece.Parent = fxFolder()
			pieces[i] = piece
		end
		ghosts[g] = { pieces = pieces, born = -math.huge }
	end
	local nextDrop, index = 0, 0
	return {
		update = function(on, _dt, t, _core, edge)
			if on and t >= nextDrop then
				nextDrop = t + 0.12
				index = index % GHOSTS + 1
				local ghost = ghosts[index]
				ghost.born = t
				for i, piece in ghost.pieces do
					piece.CFrame = ctx.body.CFrame * offsets[i]
				end
			end
			for _, ghost in ghosts do
				local age = t - ghost.born
				local alpha = if age < 0.4 then 0.15 + age / 0.4 * 0.85 else 1
				for _, piece in ghost.pieces do
					piece.Color = edge
					piece.Transparency = alpha
				end
			end
		end,
		destroy = function()
			for _, ghost in ghosts do
				for _, piece in ghost.pieces do
					piece:Destroy()
				end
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
