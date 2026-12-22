--!strict
-- Highway Race. Local, car-relative ribbons for the nitro gallery and driving.
-- All render objects are allocated on selection, never during the animation loop.
local Flipbook = require(script.Parent:WaitForChild("Flipbook"))
local Quality = require(game:GetService("ReplicatedStorage"):WaitForChild("Abdur").Quality)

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

local function spirit(ctx: Context): Special
	local GHOSTS, PIECES = 2, 6
	local candidates: { BasePart } = {}
	for _, d in ctx.car:GetDescendants() do
		if
			d:IsA("BasePart")
			and d.Archivable
			and not d:IsA("Seat")
			and not d:IsA("VehicleSeat")
			and d.Transparency < 0.5
			and d.Size.Magnitude > 1
		then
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
		copy.Material = Enum.Material.Neon
		if copy:IsA("MeshPart") then
			copy.TextureID = ""
		end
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
				nextDrop = t + 0.16
				index = index % GHOSTS + 1
				local ghost = ghosts[index]
				ghost.born = t
				for i, piece in ghost.pieces do
					piece.CFrame = ctx.body.CFrame * offsets[i]
				end
			end
			for _, ghost in ghosts do
				local age = t - ghost.born
				local alpha = if age < 0.4 then 0.75 + age / 0.4 * 0.25 else 1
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

local V = Vector3.new
local X, Y, Z = Vector3.xAxis, Vector3.yAxis, Vector3.zAxis
local sin, cos, pi = math.sin, math.cos, math.pi
local veil = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.73),
	NumberSequenceKeypoint.new(0.4, 0.61),
	NumberSequenceKeypoint.new(1, 0.86),
})
local solid = NumberSequence.new(0.085)
local accents = {
	Flame = 10,
	Fire = 10,
	Lightning = 16,
	Storm = 22,
	Ice = 20,
	Toxic = 12,
	Plasma = 6,
	Phoenix = 16,
	Comet = 7,
	Galaxy = 9,
	Spirit = 6,
	Rainbow = 7,
	Void = 9,
	BlackHole = 10,
	Warp = 10,
	Supernova = 16,
}
local beads = { Toxic = 6, Comet = 2, Galaxy = 9, BlackHole = 2, Void = 1, Supernova = 2 }

-- Repeatable 0-1 noise, so a bolt keeps its shape until the next strike.
local function rnd(n: number): number
	local s = sin(n * 12.9898) * 43758.5453
	return s - math.floor(s)
end

type Stroke = { a: Attachment, b: Attachment, ink: Beam, aura: Beam }
local function brush(body: BasePart): Stroke
	local function anchor(): Attachment
		local a = Instance.new("Attachment")
		a.Name = "NitroSpline"
		a.Parent = body
		return a
	end
	local a, b = anchor(), anchor()
	local function ribbon(glow: boolean): Beam
		local beam = Instance.new("Beam")
		beam.Name = if glow then "Bloom" else "HotEdge"
		beam.Attachment0 = a
		beam.Attachment1 = b
		beam.LightEmission = if glow then 0.94 else 0.46
		beam.LightInfluence = 0
		beam.Transparency = if glow then veil else solid
		beam.FaceCamera = true
		beam.Enabled = false
		beam.Segments = 12
		beam.Parent = a
		return beam
	end
	return { a = a, b = b, ink = ribbon(false), aura = ribbon(true) }
end

function NitroSpecials.Has(effect: string): boolean
	return (accents :: { [string]: number })[effect] ~= nil
end

function NitroSpecials.Build(effect: string, ctx: Context): Special?
	local count = (accents :: { [string]: number })[effect]
	if not count then
		return nil
	end
	local lines: { Stroke } = {}
	local dots: { Part } = {}
	local ghost = if effect == "Spirit" then spirit(ctx) else nil
	local base = ctx.rear.Position
	local width = math.clamp(ctx.halfWidth * 0.61, 1.15, 2.45)
	for i = 1, count do
		lines[i] = brush(ctx.body)
	end
	for i = 1, (beads :: { [string]: number })[effect] or 0 do
		local dot = neon(Enum.PartType.Ball, Vector3.one)
		dot.Name = "Nitro" .. effect
		dots[i] = dot
	end
	local k = 0
	local visible = false
	local phase = 0
	local core, edge = Color3.new(1, 1, 1), Color3.new(0, 1, 1)
	local function arc(p: Vector3, q: Vector3, u: Vector3, v: Vector3, a: number, b: number, c: Color3?, d: Color3?)
		k += 1
		local line = lines[k]
		line.a.Position = base + p
		line.b.Position = base + q
		if u.Magnitude > 0.001 then
			line.a.Axis = u.Unit
		end
		if v.Magnitude > 0.001 then
			line.b.Axis = v.Unit
		end
		local hue = c or core
		local tip = d or edge
		local ink, glow = line.ink, line.aura
		ink.CurveSize0 = u.Magnitude
		ink.CurveSize1 = v.Magnitude
		ink.Width0 = a
		ink.Width1 = b
		ink.Color = ColorSequence.new(hue, tip)
		glow.CurveSize0 = ink.CurveSize0
		glow.CurveSize1 = ink.CurveSize1
		glow.Width0 = 3.1 * a
		glow.Width1 = 3.1 * b
		glow.Color = ColorSequence.new(tip)
	end
	local function hoop(p: Vector3, r: Vector3, h: Vector3, w: number, tint: Color3?)
		local u = h * (4 / 3)
		arc(p - r, p + r, u, -u, w, w * 0.48, tint, edge)
		arc(p + r, p - r, -u, u, w * 0.48, w, tint, edge)
	end
	local function orb(i: number, p: Vector3, r: number, c: Color3, alpha: number)
		local dot = dots[i]
		dot.CFrame = ctx.body.CFrame * CFrame.new(base + p)
		dot.Size = Vector3.one * r
		dot.Transparency = alpha
		dot.Color = c
	end
	-- A jagged bolt of n strokes that narrows to a point. Returns a joint to fork from.
	local function bolt(p: Vector3, way: Vector3, n: number, seed: number, wild: number, w: number): Vector3
		local last, fork = p, p
		for j = 1, n do
			local f = j / n
			local kick = V(rnd(seed + j * 3.1) - 0.5, rnd(seed + j * 5.7) - 0.32, rnd(seed + j * 7.3) - 0.5)
			local q = p + way * f + kick * (wild * (0.4 + 0.6 * f))
			arc(last, q, Vector3.zero, Vector3.zero, w * (1.1 - f + 1 / n), w * (1.1 - f), core, edge)
			last = q
			if j == math.ceil(n / 2) then
				fork = q
			end
		end
		return fork
	end
	local function enabled(on: boolean)
		if on == visible then
			return
		end
		visible = on
		for _, line in lines do
			line.ink.Enabled = on
			line.aura.Enabled = on
		end
		if not on then
			for _, dot in dots do
				dot.Transparency = 1
			end
		end
	end
	local function render(t: number)
		k = 0
		local pulse = sin(t * 9)
		if effect == "Flame" then
			-- A breathing jet: hot needle, two tongues winding round it, bright pulses shot down it.
			for s = -1, 1, 2 do
				local p = X * (s * width)
				local reach = 5.7 + 0.75 * sin(t * 11 + s) + 0.4 * sin(t * 23)
				arc(p, p + Z * reach + Y * (0.2 * sin(t * 7 + s)), Z * 2, Z * 2, 0.5, 0.01, core, edge)
				for j = 1, 2 do
					local a = (t * 9 + j * pi) * s
					local side = V(cos(a), sin(a), 0)
					arc(
						p + side * 0.16,
						p + Z * (4.4 + 0.9 * sin(t * 6 + j)) + side * 0.62 + Y * 0.3,
						side * 1.5 + Z * 1.6,
						V(-sin(a), cos(a), 0) * 1.7 + Z * 1.9,
						0.27,
						0.01,
						edge,
						edge
					)
				end
				for j = 1, 2 do
					local f = (t * 2.3 + j / 2) % 1
					local w = 0.36 * (1 - f) * math.min(f * 8, 1)
					local z = 0.5 + f * 4.4
					arc(p + Z * z, p + Z * (z + 1), Vector3.zero, Vector3.zero, w + 0.01, 0.01, core, edge)
				end
			end
		elseif effect == "Fire" then
			-- Counter-rotating tongues terminate in a needle point at each outlet.
			local n = 5
			for s = -1, 1, 2 do
				local p = X * (s * width)
				for j = 1, n do
					local a = 2 * pi * j / n + t * 8
					local reach = 6.9 + 2.2 * sin(a * 2.1 + t * 7)
					local side = V(cos(a), sin(a), 0)
					local h = 1.22
					arc(
						p + side * 0.11,
						p + Z * reach + side * h + Y * h * 0.83,
						side * h * 1.52 + Z * 1.6,
						side * h * 1.8 + Z * 2.1,
						if j == 1 then 0.55 else 0.25,
						0.009,
						if j % 2 == 0 then edge else core,
						edge
					)
				end
			end
		elseif effect == "Phoenix" then
			-- Stagger primary feathers from the wing tip down to each root.
			for s = -1, 1, 2 do
				local beat = sin(t * 4.4)
				for j = 0, 7 do
					local u = j / 7
					local p = V(s * (width * 0.7 + u * 0.48), u * 0.18, u * 1.15)
					local q = V(
						s * (width + 5.35 - u * 4.22),
						(0.84 + u * 0.16) + (2.3 + 1.12 * beat) * (1 - u) - 1.6 * u,
						1.86 + u * 7.4
					)
					arc(
						p,
						q,
						V(s * (3.65 - u * 2), 2.15 + beat * 0.75, 0.73),
						V(s * 0.56, 0.96 + beat * 0.48, 2.15 + 1.8 * u),
						0.48 - 0.24 * u,
						0.024,
						core:Lerp(edge, u * 0.65),
						edge
					)
				end
			end
		elseif effect == "Lightning" or effect == "Storm" then
			local storm = effect == "Storm"
			local strike = math.floor(t * 10)
			for s = -1, 1, 2 do
				local seed = strike * 17.3 + s * 4.1
				local p = V(s * width, 0, 0)
				local way = V(s * 1.1, 0.5, if storm then 10.5 else 7.6)
				local fork = bolt(p, way, 6, seed, if storm then 2.7 else 2.1, 0.13)
				bolt(fork, V(s * 2.1, 1, 2.3), 2, seed + 40, 1.1, 0.065)
				if storm then
					bolt(fork, V(s * -1.5, 1.5, 3), 2, seed + 80, 1.2, 0.06)
				end
			end
			if storm then
				-- One arc jumps between the two outlets.
				bolt(X * -width, X * width * 2, 2, strike * 9.7, 1.3, 0.08)
			end
		elseif effect == "Rainbow" then
			for j = -3, 3 do
				local tint = Color3.fromHSV((t * 0.19 + j / 7) % 1, 0.9, 1)
				local x = j * 0.63
				arc(
					V(x, 0, 0),
					V(x * 1.82, 0.4 + sin(t * 4 + j * 0.63) * 0.72, 12.4 - math.abs(j) * 0.7),
					V(x * 0.45, 1.36, 4),
					V(x * 0.62, -1.6, 3),
					0.49,
					0.085,
					tint:Lerp(core, 0.15),
					tint
				)
			end
		elseif effect == "Ice" then
			-- Pointed crystals flung back, each two strokes that meet at its widest part. They glint.
			for j = 1, 10 do
				local f = (j / 10 + t * 0.89) % 1
				local a = j * 2.62
				local p = V(cos(a) * (width + f * 2), 0.65 + sin(a) * (0.95 + f * 0.84), 0.35 + f * 8.7)
				local dir = V(cos(a) * 0.51, 0.22 + sin(a) * 0.62, 1.9).Unit
				local grow = sin(f * pi)
				local long = (0.75 + 0.6 * rnd(j)) * grow + 0.05
				local w = (0.2 + 0.13 * rnd(j * 3)) * grow * (0.72 + 0.28 * sin(t * 13 + j * 2)) + 0.004
				arc(p, p + dir * long, Vector3.zero, Vector3.zero, 0.004, w, edge, core)
				arc(p + dir * long, p + dir * (long * 1.55), Vector3.zero, Vector3.zero, w, 0.004, core, edge)
			end
		elseif effect == "Toxic" then
			-- Bubbles boil out of the fumes, wobble, swell and pop; small drops spit out below them.
			for i = 1, 6 do
				local f = (i * 0.37 + t * 0.62) % 1
				local a = i * 2.4 + math.floor(i * 0.37 + t * 0.62) * 1.9
				local p = V(cos(a) * (width + 0.5) + 0.22 * sin(t * 5 + i), 0.1 + 2.3 * f + 0.3 * sin(a), 0.9 + 5.6 * f)
				local pop = math.max(0, (f - 0.88) / 0.12)
				local r = (0.16 + 0.44 * f) * (1 + 0.7 * pop)
				local squash = 1 + 0.13 * sin(t * 9 + i * 2)
				hoop(p, X * r * squash, Y * r / squash, 0.075 * (1 - pop) + 0.002, core)
				local g = (i / 6 + t * 1.3) % 1
				local b = i * 1.83
				orb(
					i,
					V(cos(b) * (width + g), 0.35 + 1.5 * g - 1.9 * g * g, 0.6 + 5 * g),
					0.21 * (1 - g) + 0.03,
					edge,
					0.1 + 0.6 * g
				)
			end
		elseif effect == "Plasma" or effect == "Spirit" then
			local wisps = effect == "Spirit"
			for i = 1, 6 do
				local a = t * 4 + i * pi / 3
				local x, z = cos(a), sin(a)
				local q = V(x * 3.4, 0.65 + z * 1.67, 10 + sin(a * 2) * 2)
				local p = V((if i % 2 == 0 then 1 else -1) * width * 0.93, 0, 0)
				arc(
					p,
					q,
					V(-z * 4, 1.6 + x * 1.5, 2),
					V(z * 4.7, -x * 3.7, 3),
					if wisps then 0.19 else 0.32,
					0.018,
					if i % 2 == 0 then core else edge,
					edge
				)
			end
		elseif effect == "Comet" then
			local p = V(0, 0.48 + 0.23 * pulse, 2.8)
			orb(1, p, 1.54, core, 0.025)
			orb(2, p, 2.37, edge, 0.64)
			for i = 1, 7 do
				local a = t * 2 + i * pi * 2 / 7
				local v = V(cos(a), sin(a), 0)
				arc(
					p + 0.57 * v,
					p + V(0.9 * sin(a), 0.76 * cos(a), 14.3 + 3 * cos(a * 3)),
					v * 1.95 + Z * 4,
					Z * 5 + v,
					if i == 1 then 1.2 else 0.21,
					0.02,
					core,
					edge
				)
			end
		elseif effect == "Galaxy" then
			for j = 1, 9 do
				local a = t * 1.8 + j * 2 * pi / 9
				local v = V(cos(a) * 3.6, sin(a) * 1.57, 0)
				local tangent = V(-sin(a) * 4.86, cos(a) * 2.55, 0)
				local tint = Color3.fromHSV((t * 0.043 + j / 17 + 0.55) % 1, 0.74, 1)
				local p = Y * 0.56 + Z * (6.2 + 2 * cos(a)) + v
				arc(X * (0.43 * v.X), p, tangent + Z * 2, tangent + Z * 2.5, 0.24, 0.031, tint, edge)
				orb(j, p, 0.14 + 0.13 * (1 + sin(a * 3)), core:Lerp(tint, 0.48), 0.08)
			end
		elseif effect == "Void" then
			-- A dark core cut by three slanting blades, trailed by six torn ribbons.
			local p = V(0, 0.64, 3.2)
			orb(1, p, 1.65, Color3.fromRGB(5, 1, 9), 0)
			dots[1].Material = Enum.Material.SmoothPlastic
			for j = -1, 1 do
				local q = p + X * (j * 0.89) + Z * 1.15
				arc(q + V(-1.38, -1.64, 0.14), q + V(1.38, 1.64, 0.36), X * 0.75, Y * 1.5, 0.034, 0.205, edge, edge)
			end
			for j = 1, 6 do
				local a = 2 * pi * j / 6 + 0.31 * sin(t * 3)
				local v = V(cos(a), sin(a) * 0.53, 0)
				arc(
					p + v * 0.9,
					p + v * 3.6 + Z * (6 + 1.75 * cos(a * 3 + t * 4)),
					v * 4 + Z,
					v * -2.6 + Z * 3,
					0.47,
					0.016,
					edge,
					core:Lerp(edge, 0.52)
				)
			end
		elseif effect == "BlackHole" then
			local p = V(0, 0.99, 4.38)
			local r = 1.59
			orb(1, p, r * 2, Color3.fromRGB(2, 1, 4), 0)
			dots[1].Material = Enum.Material.SmoothPlastic
			orb(2, p, r * 2.12, edge, 0.955)
			local lean = sin(t * 1.36) * 0.34
			local x = V(cos(lean), sin(lean), 0)
			local y = V(-sin(lean), cos(lean), 0)
			hoop(p, x * r * 1.12, y * r * 1.12, 0.135, core)
			hoop(p, x * 4.2, y * 0.59 + Z * 2.66, 0.194, core)
			for i = 1, 6 do
				local a = t * 2 + 2 * pi * i / 6
				local v = x * cos(a) + (y * 0.36 + Z * 0.86) * sin(a)
				local d = x * (-sin(a)) + (y * 0.36 + Z * 0.86) * cos(a)
				arc(p + v * 1.82, p + v * 4.24, d * 2, d * 3, 0.21, 0.017, core, edge)
			end
		elseif effect == "Warp" then
			for j = 1, 5 do
				local f = (t * 1.12 + j * 0.2) % 1
				local radius = 1.06 + f * 4.3
				hoop(
					V(0, 0.45 + f * 0.65, f * 12 + 0.34),
					X * radius,
					Y * radius * 0.63,
					0.22 * (1 - f) + 0.012,
					core:Lerp(edge, f)
				)
			end
		elseif effect == "Supernova" then
			local p = V(0, 0.84, 3.6)
			local r = 1.25 + 0.33 * pulse
			orb(1, p, 1.14 * r, core, 0)
			orb(2, p, 1.85 * r, edge, 0.64)
			hoop(p, V(3.69, 0.22, 0), V(0, 0.84, 2.4), 0.095, core)
			for i = 1, 14 do
				local a = t * 0.85 + i * pi / 7
				local v = V(cos(a), sin(a) * 0.79, 0.4 + 0.69 * cos(a * 3))
				arc(
					p,
					p + v * ((if i % 2 == 0 then 5 else 3) + 0.54 * sin(a * 4 + t * 6)),
					v + Z * 1.2,
					v * 2,
					0.31,
					0.01,
					core,
					edge
				)
			end
		end
	end
	-- Electric nitros also crackle: a small burst of arcs now and then, from the drawn sheet.
	local crackle: ((Color3?) -> ())? = nil
	local crackleSpot: Attachment? = nil
	local nextCrackle = 0
	if (effect == "Lightning" or effect == "Storm") and not Quality.Get().low then
		local spot = Instance.new("Attachment")
		spot.Name = "NitroCrackle"
		spot.Position = base + V(0, 0.7, 1.4)
		spot.Parent = ctx.body
		crackleSpot = spot
		crackle = Flipbook.Rig("Plasma", spot, { size = if effect == "Storm" then 6.5 else 5, time = 0.45, front = 0.5 })
	end
	local timer = 0
	return {
		update = function(on, dt, t, c, d)
			if ghost then
				ghost.update(on, dt, t, c, d)
			end
			if not on then
				enabled(false)
				phase = 0
				nextCrackle = 0
				return
			end
			phase += dt
			if crackle and phase >= nextCrackle then
				nextCrackle = phase + 0.55 + 0.5 * rnd(phase)
				crackle(d)
			end
			timer += dt
			if visible and timer < 1 / 35 then
				return
			end
			timer = 0
			core, edge = c, d
			render(phase)
			enabled(true)
		end,
		destroy = function()
			if ghost then
				ghost.destroy()
			end
			for _, line in lines do
				line.a:Destroy()
				line.b:Destroy()
			end
			for _, dot in dots do
				dot:Destroy()
			end
			if crackleSpot then
				crackleSpot:Destroy()
			end
		end,
	}
end

return NitroSpecials
