--!strict
-- The pictures behind the loading screen: six moments of the game with time almost stopped (a chase, a gap
-- beside a lorry downtown, three cars abreast, a cruiser going over, the run home at sunset, a slide in front
-- of a lorry).
-- Every scene was built and lit in Blender with our own cars and cut into depth layers
-- (brand/LoadingScreen, SceneSheets.luau). Here the layers creep past each other, the fire and the smoke roll
-- on between a few drawn moments, the wheels crawl round, police light swings from red to blue, and rain,
-- glass and sparks hang in the air. The mouse leans the camera; without one it drifts by itself.
-- Real cars cannot be used: they are what the loading screen is waiting for.
local ContentProvider = game:GetService("ContentProvider")
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Sheets = require(script.Parent:WaitForChild("SceneSheets")) :: any

local Scenes = {}

local LENGTH = 7.5 -- seconds a scene stays
local CHANGE = 0.9 -- seconds of a change
local MARGIN = 1.1 -- the pictures were drawn this much larger than the screen
local PATIENCE = 11 -- seconds after which a scene gives way even if time stood still in it
local LEAN = Vector2.new(0.020, 0.013) -- how far the mouse moves the nearest layer (share of the width)

type Piece = { image: string, at: Vector2, size: Vector2, box: { number } } -- box: x, y, w, h in the picture, 0..1
type Bit = { label: ImageLabel, x: number, y: number, vx: number, vy: number, turn: number, spin: number, depth: number, size: number, tall: number, alpha: number, beat: number }

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- What hangs in the air of a scene. from/to: where it is spread (share of the picture); drift: per second.
local RAIN = { sprite = "rain", kinds = 6, count = 26, from = { 0, 0 }, to = { 1, 1 }, drift = { -0.001, 0.010 }, size = { 0.014, 0.042 }, depth = { 0.8, 1.7 }, alpha = { 0.25, 0.75 }, spin = 0 }
local BOKEH = { sprite = "bokeh", kinds = 3, count = 5, from = { 0, 0.1 }, to = { 1, 0.95 }, drift = { 0.002, 0.004 }, size = { 0.03, 0.075 }, depth = { 1.8, 2.4 }, alpha = { 0.10, 0.26 }, spin = 0 }
local AIR: { [string]: { any } } = {
	chase = { RAIN, BOKEH },
	cut = {
		RAIN,
		{ sprite = "spark", kinds = 5, count = 16, from = { 0.325, 0.50 }, to = { 0.350, 0.57 }, away = 0.030, size = { 0.028, 0.085 }, depth = { 1, 1.3 }, alpha = { 0.7, 1 }, spin = 0 },
		{ sprite = "ember", kinds = 4, count = 12, from = { 0.30, 0.46 }, to = { 0.38, 0.62 }, away = 0.018, size = { 0.007, 0.018 }, depth = { 1, 1.4 }, alpha = { 0.6, 1 }, spin = 0 },
	},
	crash = {
		{ sprite = "glass", kinds = 12, count = 20, from = { 0.18, 0.34 }, to = { 0.60, 0.74 }, away = 0.012, size = { 0.018, 0.075 }, depth = { 1, 1.7 }, alpha = { 0.6, 1 }, spin = 9 },
		{ sprite = "ember", kinds = 4, count = 26, from = { 0.02, 0.14 }, to = { 0.64, 0.72 }, away = 0.010, size = { 0.006, 0.020 }, depth = { 0.8, 1.8 }, alpha = { 0.5, 1 }, spin = 0 },
		{ sprite = "spark", kinds = 5, count = 12, from = { 0.26, 0.54 }, to = { 0.46, 0.66 }, away = 0.026, size = { 0.024, 0.075 }, depth = { 1, 1.4 }, alpha = { 0.6, 1 }, spin = 0 },
	},
	race = { RAIN, BOKEH },
	sunset = {
		BOKEH,
		{ sprite = "ember", kinds = 4, count = 18, from = { 0, 0.2 }, to = { 1, 0.95 }, away = 0.004, size = { 0.004, 0.010 }, depth = { 0.8, 2 }, alpha = { 0.25, 0.6 }, spin = 0 },
	},
	slide = {
		RAIN,
		BOKEH,
		{ sprite = "ember", kinds = 4, count = 10, from = { 0.30, 0.66 }, to = { 0.40, 0.76 }, away = 0.016, size = { 0.005, 0.014 }, depth = { 1, 1.4 }, alpha = { 0.5, 1 }, spin = 0 },
	},
}
local ORDER = { "chase", "cut", "race", "crash", "sunset", "slide" }

local function picture(parent: Instance, piece: Piece, z: number): ImageLabel
	local l = Instance.new("ImageLabel")
	l.BackgroundTransparency = 1
	l.Image = piece.image
	l.ImageRectOffset, l.ImageRectSize = piece.at, piece.size
	l.Position = UDim2.fromScale(piece.box[1], piece.box[2])
	l.Size = UDim2.fromScale(piece.box[3], piece.box[4])
	l.ZIndex = z
	l.Parent = parent
	return l
end

local function clear(parent: Instance, name: string, z: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.BorderSizePixel = 0
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = UDim2.fromScale(0.5, 0.5)
	f.Size = UDim2.fromScale(1, 1)
	f.ZIndex = z
	f.Parent = parent
	return f
end

type Scene = { root: Frame, step: (t: number, dt: number, lean: Vector2) -> () }

local function build(parent: Instance, name: string, light: boolean): Scene
	local def = Sheets.Scenes[name]
	local root = clear(parent, name, 1)
	root.ClipsDescendants = true
	root.Visible = false
	local moves: { { frame: Frame, depth: number, shift: Vector2, push: number } } = {}
	local beats: { (t: number) -> () } = {}
	for z, layer in def.layers do
		local f = clear(root, layer.name, z * 10)
		table.insert(moves, { frame = f, depth = layer.depth, shift = Vector2.new(layer.shift[1], layer.shift[2]), push = layer.push })
		for _, piece in layer.a or {} do
			picture(f, piece, z * 10)
		end
		if layer.b and not light then -- the same layer in the other police light
			local other: { ImageLabel } = {}
			for _, piece in layer.b do
				table.insert(other, picture(f, piece, z * 10 + 1))
			end
			table.insert(beats, function(t)
				local k = smooth(0.5 + 0.75 * math.sin(t * 2.4))
				for _, l in other do
					l.ImageTransparency = 1 - k
				end
			end)
		end
		for _, book in layer.books or {} do -- drawn moments that melt into each other
			local pages: { ImageLabel } = {}
			for n, piece in book.pages do
				local l = picture(f, piece, z * 10 + 2 + n)
				l.ImageTransparency = 1
				table.insert(pages, l)
			end
			local solid = book.solid -- a wheel: the page below stays whole while the next one comes in
			table.insert(beats, function(t)
				local at = math.clamp(t / (LENGTH + CHANGE), 0, 0.9999) * (#pages - 1)
				local n, part = math.floor(at) + 1, at % 1
				for i, l in pages do
					local a = 0
					if i == n then
						a = if solid then 1 else math.min(1, 2 * (1 - part))
					elseif i == n + 1 then
						a = if solid then part else math.min(1, 2 * part)
					end
					l.ImageTransparency = 1 - a
				end
			end)
		end
		for _, glow in layer.glows or {} do
			local r = Sheets.Fx[glow.sprite]
			local l = picture(f, { image = Sheets.FxImage, at = Vector2.new(r[1], r[2]), size = Vector2.new(r[3], r[4]), box = { glow.x, glow.y, glow.w, glow.w * 16 / 9 * (glow.tall or r[4] / r[3]) } }, z * 10 + 20)
			l.AnchorPoint = Vector2.new(0.5, 0.5)
			l.ImageColor3 = Color3.fromRGB(glow.color[1], glow.color[2], glow.color[3])
			l.Rotation = glow.turn or 0
			table.insert(beats, function(t)
				local k = 1
				if glow.beat then -- goes with the police lights
					k = smooth(0.5 + 0.75 * math.sin(t * 2.4 + (if glow.beat > 0 then 0 else math.pi)))
				elseif glow.flicker then
					k = 0.86 + 0.14 * math.noise(t * 1.6, glow.x * 50)
				end
				l.ImageTransparency = 1 - glow.alpha * k
			end)
		end
	end

	local bits: { Bit } = {}
	local rng = Random.new(#name * 31 + 5)
	for _, kind in AIR[name] do
		for _ = 1, if light then math.ceil(kind.count / 2) else kind.count do
			local r = Sheets.Fx[kind.sprite .. rng:NextInteger(0, kind.kinds - 1)]
			local x, y = rng:NextNumber(kind.from[1], kind.to[1]), rng:NextNumber(kind.from[2], kind.to[2])
			local size = kind.size[1] + (kind.size[2] - kind.size[1]) * rng:NextNumber() ^ 2
			local vx, vy, turn = 0, 0, rng:NextNumber(0, 360)
			if kind.away then -- flung out from the middle of where it starts
				local cx, cy = (kind.from[1] + kind.to[1]) / 2, (kind.from[2] + kind.to[2]) / 2
				local out = Vector2.new(x - cx, (y - cy) * 9 / 16) + Vector2.new(rng:NextNumber(-0.02, 0.02), rng:NextNumber(-0.03, 0.01))
				local dir = if out.Magnitude > 0 then out.Unit else Vector2.new(0, -1)
				local speed = kind.away * rng:NextNumber(0.5, 1.4)
				vx, vy = dir.X * speed, dir.Y * speed * 16 / 9
				if kind.sprite == "spark" then
					turn = math.deg(math.atan2(dir.Y, dir.X))
					local reach = rng:NextNumber(0, 0.07) -- already some way out
					x, y = x + dir.X * reach, y + dir.Y * reach * 16 / 9
				end
			else
				vx, vy = kind.drift[1], kind.drift[2] * rng:NextNumber(0.7, 1.3)
				turn = 0
			end
			local depth = rng:NextNumber(kind.depth[1], kind.depth[2])
			local l = Instance.new("ImageLabel")
			l.BackgroundTransparency = 1
			l.AnchorPoint = Vector2.new(0.5, 0.5)
			l.Image = Sheets.FxImage
			l.ImageRectOffset, l.ImageRectSize = Vector2.new(r[1], r[2]), Vector2.new(r[3], r[4])
			l.ZIndex = if depth > 1 then 90 else 15
			l.Parent = root
			table.insert(bits, {
				label = l, x = x, y = y, vx = vx, vy = vy, turn = turn, spin = rng:NextNumber(-1, 1) * kind.spin, depth = depth, size = size,
				tall = r[4] / r[3], alpha = rng:NextNumber(kind.alpha[1], kind.alpha[2]), beat = rng:NextNumber(0, 6),
			})
		end
	end

	return {
		root = root,
		step = function(t: number, _dt: number, lean: Vector2)
			local u = t / LENGTH
			for _, m in moves do
				local zoom = MARGIN * (1 + m.push * u)
				-- Nothing may move further than the spare picture round the edge.
				local spare = (zoom - 1) / 2 - 0.002
				local x = m.shift.X * (u - 0.5) - lean.X * m.depth
				local y = m.shift.Y * (u - 0.5) - lean.Y * m.depth * 16 / 9
				m.frame.Size = UDim2.fromScale(zoom, zoom)
				m.frame.Position = UDim2.fromScale(0.5 + math.clamp(x, -spare, spare), 0.5 + math.clamp(y, -spare, spare))
			end
			for _, beat in beats do
				beat(t)
			end
			for _, b in bits do
				local l = b.label
				local grow = 1 + 0.05 * u * b.depth
				l.Position = UDim2.fromScale(
					0.5 + (b.x + b.vx * t - 0.5) * grow * MARGIN - lean.X * b.depth,
					0.5 + (b.y + b.vy * t - 0.5) * grow * MARGIN - lean.Y * b.depth * 16 / 9
				)
				l.Size = UDim2.fromScale(b.size * grow, b.size * grow * b.tall * 16 / 9)
				l.Rotation = b.turn + b.spin * t
				l.ImageTransparency = 1 - b.alpha * (0.85 + 0.15 * math.sin(t * 1.3 + b.beat))
			end
		end,
	}
end

-- Loads the pictures of one scene; true when all of them are really there.
local function fetch(name: string, light: boolean): boolean
	local ids: { [string]: boolean } = { [Sheets.FxImage] = true }
	for _, layer in Sheets.Scenes[name].layers do
		for _, p in layer.a or {} do
			ids[p.image] = true
		end
		for _, p in if light then {} else layer.b or {} do
			ids[p.image] = true
		end
		for _, book in layer.books or {} do
			for _, p in book.pages do
				ids[p.image] = true
			end
		end
	end
	local list, good = {}, true
	for id in ids do
		local l = Instance.new("ImageLabel")
		l.Image = id
		table.insert(list, l)
	end
	ContentProvider:PreloadAsync(list, function(_, status)
		if status ~= Enum.AssetFetchStatus.Success then
			good = false
		end
	end)
	for _, l in list do
		l:Destroy()
	end
	return good
end

export type Handle = { Dark: (number) -> (), Lift: (number) -> () }

-- Shows the scenes on a screen of their own, under everything of `order` and above. `ready` runs once, when
-- the first one is on. Dark(seconds) goes to black and waits for it; Lift(seconds) then uncovers the game
-- and takes everything away.
function Scenes.Play(playerGui: Instance, order: number, light: boolean, ready: () -> ()): Handle
	local calm = GuiService.ReducedMotionEnabled
	local gui = Instance.new("ScreenGui")
	gui.Name = "LoadingScenes"
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.DisplayOrder = order - 1
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui
	local holder = Instance.new("Frame")
	holder.Name = "Scenes"
	holder.Size = UDim2.fromScale(1, 1)
	holder.BackgroundColor3 = Color3.new()
	holder.BorderSizePixel = 0
	holder.ClipsDescendants = true
	holder.Visible = false
	holder.Parent = gui
	-- 16:9 pictures that always cover the screen, whatever its shape.
	local cover = clear(holder, "Cover", 1)
	local function fit()
		local size = holder.AbsoluteSize
		local wide = if size.Y > 0 then size.X / size.Y else 16 / 9
		cover.Size = if wide >= 16 / 9 then UDim2.fromScale(1, wide * 9 / 16) else UDim2.fromScale(16 / 9 / wide, 1)
	end
	holder:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	-- Shade where the words are, and round the edge.
	local function shade(rotation: number, keys: { NumberSequenceKeypoint }, z: number)
		local f = clear(holder, "Shade", z)
		f.BackgroundTransparency, f.BackgroundColor3 = 0, Color3.fromRGB(6, 3, 14)
		local g = Instance.new("UIGradient")
		g.Rotation, g.Transparency = rotation, NumberSequence.new(keys)
		g.Parent = f
	end
	local key = NumberSequenceKeypoint.new
	shade(90, { key(0, 0.72), key(0.14, 0.60), key(0.38, 0.66), key(0.52, 1), key(0.76, 1), key(0.87, 0.42), key(1, 0.2) }, 5)
	shade(0, { key(0, 0.6), key(0.18, 1), key(0.82, 1), key(1, 0.6) }, 6)
	local black = clear(holder, "Black", 20)
	black.BackgroundColor3, black.BackgroundTransparency = Color3.new(), 0

	local made: { Scene } = {}
	local over = false
	task.spawn(function()
		for _, name in ORDER do
			local ok, good = pcall(fetch, name, light)
			if over then
				return
			end
			if ok and good then
				table.insert(made, build(cover, name, light))
			end
			task.wait(if #made < 2 then 0.5 else 3) -- one after the other: unpacking pictures costs time too
		end
	end)

	local at, clock, before, since = 0, 0, 0, 0
	-- Loading a city makes the picture stop for a moment again and again. A film that jerks shows it, one in
	-- which time stands still does not: `pace` falls to nothing while the machine is busy and comes back
	-- slowly when it has time again.
	local pace, usual, busy, shownFor = 0, 1 / 60, 0.4, 0
	local lean, left, swing = Vector2.zero, 0, false
	local closing, dark = 0, 0
	local loop: RBXScriptConnection
	loop = RunService.RenderStepped:Connect(function(dt)
		local real = dt
		if real > 0.075 and real > usual * 1.6 or usual > 0.09 then
			busy = 0.7
		else
			busy = math.max(0, busy - real)
		end
		usual += (math.min(real, 0.2) - usual) * 0.06
		dt = math.min(real, 1 / 25)
		pace = if busy > 0 then math.max(0, pace - dt * 9) else math.min(1, pace + dt * 0.9)
		local flow = dt * smooth(pace)
		if #made == 0 then
			return
		end
		if at == 0 then
			at = 1
			made[1].root.Visible = true
			holder.Visible = true
			task.spawn(ready)
		end
		clock += flow
		since += if before > 0 or since < CHANGE then dt else flow -- a change that has begun is finished
		shownFor += math.min(real, 0.5)
		-- The camera leans after the mouse, slowly, like something heavy.
		local goal = Vector2.new(math.sin(os.clock() * 0.23), math.sin(os.clock() * 0.31)) * 0.5
		if calm then
			goal = Vector2.zero
		elseif UserInputService.MouseEnabled then
			local size, mouse = holder.AbsoluteSize, UserInputService:GetMouseLocation()
			if size.X > 0 and size.Y > 0 then
				goal = goal * 0.3 + Vector2.new(math.clamp(mouse.X / size.X * 2 - 1, -1, 1), math.clamp(mouse.Y / size.Y * 2 - 1, -1, 1))
			end
		end
		lean = lean:Lerp(goal * LEAN, 1 - math.exp(-2.6 * flow))
		if (clock >= LENGTH or (shownFor > PATIENCE and #made > 1)) and closing == 0 and before == 0 then
			before, at = at, at % #made + 1
			left, clock, since, shownFor = clock, 0, 0, 0
			swing = at % 2 == 1 and not calm and pace > 0.8
			if at == before then
				before = 0 -- only one so far: it starts again out of the dark
			end
			for i, s in made do
				s.root.Visible = i == at or i == before
				s.root.ZIndex = if i == at then 1 else 2
			end
		end
		made[at].step(clock, dt, lean)
		local veil = 0
		if before > 0 then
			local k = since / CHANGE
			if k >= 1 then
				made[before].root.Visible = false
				made[before].root.Position = UDim2.fromScale(0.5, 0.5)
				before = 0
			else
				made[before].step(left + since * smooth(pace), dt, lean)
				-- By turns: a dip to black, and a swing of the camera.
				if not swing then
					veil = 1 - math.abs(k - 0.5) * 2
					veil = smooth(veil * 1.35)
					made[before].root.Visible = k < 0.5
				else
					local w = smooth(k)
					w = w * w * (3 - 2 * w)
					made[before].root.Position = UDim2.fromScale(0.5 - w, 0.5)
					made[at].root.Position = UDim2.fromScale(1.5 - w, 0.5)
					veil = 0.35 * math.sin(math.pi * w)
				end
			end
		elseif since < CHANGE then
			veil = 1 - smooth(since / CHANGE) -- the first picture comes out of the dark
		end
		if before == 0 then
			made[at].root.Position = UDim2.fromScale(0.5, 0.5)
		end
		if closing > 0 then
			dark = math.min(1, dark + dt / closing)
			veil = math.max(veil, smooth(dark))
		end
		black.BackgroundTransparency = 1 - veil
	end)

	local lifted = false
	return {
		Dark = function(seconds: number)
			over = true
			if at > 0 then
				closing = math.max(seconds, 0.01)
				task.wait(seconds + 0.05)
			end
		end,
		Lift = function(seconds: number)
			if lifted then
				return
			end
			lifted, over = true, true
			-- The menu is being set up right now: stay dark until frames come evenly again.
			local even, began = 0, os.clock()
			while even < 6 and os.clock() - began < 2.5 do
				even = if RunService.RenderStepped:Wait() < 0.06 then even + 1 else 0
			end
			loop:Disconnect()
			for _, m in made do
				m.root:Destroy()
			end
			if at > 0 then
				holder.BackgroundTransparency = 1
				for _, f in holder:GetChildren() do
					if f:IsA("GuiObject") and f ~= black then
						f:Destroy()
					end
				end
				local out = TweenService:Create(black, TweenInfo.new(seconds, Enum.EasingStyle.Sine), { BackgroundTransparency = 1 })
				out:Play()
				out.Completed:Wait()
			end
			gui:Destroy()
		end,
	}
end

return Scenes
