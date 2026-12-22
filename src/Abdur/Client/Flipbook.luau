--!strict
-- Animated effect sheets (64 small drawings on one image) played by a single particle.
-- Every sheet is described once here; callers only say which one, where and how big.
--   Flipbook.Burst("Fireball", position, { size = 30 })
--   local stop = Flipbook.Loop("Column", attachment, { size = 56, color = CYAN })
-- Emitters are pooled per sheet, so a pile-up reuses the oldest one instead of making more.
-- "Grey" sheets take any colour; the others are already painted.
local ContentProvider = game:GetService("ContentProvider")
local Quality = require(game:GetService("ReplicatedStorage"):WaitForChild("Abdur").Quality)

export type Options = {
	size: number,
	color: Color3?,
	time: number?, -- seconds the drawing takes, else the sheet's own
	delay: number?,
	spin: number?, -- fixed turn in degrees, so repeats don't look stamped
	glow: number?, -- 0 painted over the scene, 1 pure light
	bright: number?,
	front: number?, -- studs towards the camera
}

type Sheet = {
	image: string,
	frames: number, -- drawings used; the rest of the sheet is empty
	time: number,
	glow: number,
	bright: number,
	upright: boolean?, -- stands on the ground, so it must not roll with the camera
	rise: number?, -- how far to lift it (in sizes) so its foot sits on the ground
}

local SHEETS: { [string]: Sheet } = {
	Fireball = { image = "rbxassetid://103230481432439", frames = 64, time = 1.5, glow = 0.15, bright = 1.15 },
	Plasma = { image = "rbxassetid://122957938524133", frames = 32, time = 0.65, glow = 1, bright = 1.3 }, -- grey
	GroundSlam = { image = "rbxassetid://113823466164540", frames = 53, time = 1.25, glow = 0.35, bright = 2, upright = true, rise = 0.32 },
	Nova = { image = "rbxassetid://74861882490228", frames = 58, time = 1.4, glow = 1, bright = 1.2, upright = true, rise = 0.23 }, -- grey
	Column = { image = "rbxassetid://83009992887916", frames = 64, time = 2.4, glow = 1, bright = 1.4, upright = true, rise = 0.39 }, -- grey
	Lightning = { image = "rbxassetid://86914818387065", frames = 64, time = 1.6, glow = 1, bright = 1.2, upright = true, rise = 0.25 }, -- grey
	Flame = { image = "rbxassetid://85587289304757", frames = 64, time = 2, glow = 1, bright = 1.2 }, -- grey
	Chevrons = { image = "rbxassetid://133747886606632", frames = 64, time = 0.8, glow = 1, bright = 1 }, -- grey
	Rebirth = { image = "rbxassetid://129677294968560", frames = 51, time = 1.6, glow = 1, bright = 1.2 },
	WinPad = { image = "rbxassetid://133830421940199", frames = 64, time = 2, glow = 0.3, bright = 1.2, upright = true, rise = 0.35 },
	Upgrade = { image = "rbxassetid://105826771627885", frames = 48, time = 1.2, glow = 1, bright = 1.2, upright = true, rise = 0.3 },
	GemShower = { image = "rbxassetid://87071490879716", frames = 64, time = 2, glow = 0, bright = 1.2 },
	HitFlash = { image = "rbxassetid://101647858589677", frames = 22, time = 0.35, glow = 1, bright = 1.2 },
	StarBurst = { image = "rbxassetid://77492371567803", frames = 23, time = 0.8, glow = 0.5, bright = 1.2 },
}

local Flipbook = {}
Flipbook.Sheets = SHEETS

local WHITE = Color3.new(1, 1, 1)
local POOL, POOL_LOW = 8, 3

local function build(name: string, parent: Instance): ParticleEmitter
	local sheet = SHEETS[name]
	local e = Instance.new("ParticleEmitter")
	e.Name = "Flip" .. name
	e.Enabled = false
	e.Rate = 0
	e.Speed = NumberRange.new(0)
	e.LockedToPart = true
	e.LightInfluence = 0
	e.Texture = sheet.image
	e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid8x8
	e.FlipbookMode = Enum.ParticleFlipbookMode.OneShot
	e.FlipbookBlendFrames = true
	e.Orientation = if sheet.upright
		then Enum.ParticleOrientation.FacingCameraWorldUp
		else Enum.ParticleOrientation.FacingCamera
	e.Parent = parent
	return e
end

-- Returns how long one play lasts, blank tail included.
local function dress(e: ParticleEmitter, sheet: Sheet, o: Options): number
	local life = (o.time or sheet.time) * 64 / sheet.frames
	e.Lifetime = NumberRange.new(life)
	e.Size = NumberSequence.new(o.size)
	e.Color = ColorSequence.new(o.color or WHITE)
	e.LightEmission = o.glow or sheet.glow
	e.Brightness = o.bright or sheet.bright
	e.ZOffset = o.front or 1
	e.Rotation = NumberRange.new(if sheet.upright then 0 else o.spin or 0)
	return life
end

type Slot = { spot: Attachment, emitter: ParticleEmitter }
local pools: { [string]: { slots: { Slot }, next: number } } = {}

function Flipbook.Burst(name: string, position: Vector3, o: Options)
	if o.delay and o.delay > 0 then
		local later = table.clone(o)
		later.delay = nil
		task.delay(o.delay, Flipbook.Burst, name, position, later)
		return
	end
	local sheet = SHEETS[name]
	local pool = pools[name]
	if not pool then
		pool = { slots = {}, next = 1 }
		pools[name] = pool
	end
	local limit = if Quality.Get().low then POOL_LOW else POOL
	local index = if pool.next > limit then 1 else pool.next
	pool.next = index + 1
	local slot = pool.slots[index]
	if not slot then
		local spot = Instance.new("Attachment")
		spot.Name = "AbdurFlipbook"
		spot.Parent = workspace.Terrain
		slot = { spot = spot, emitter = build(name, spot) }
		pool.slots[index] = slot
	end
	slot.emitter:Clear()
	slot.spot.WorldPosition = position + Vector3.yAxis * ((sheet.rise or 0) * o.size)
	dress(slot.emitter, sheet, o)
	slot.emitter:Emit(1)
end

-- Plays over and over at `spot` (an Attachment the caller moves) until the returned function runs.
function Flipbook.Loop(name: string, spot: Attachment, o: Options): () -> ()
	local sheet = SHEETS[name]
	local emitter = build(name, spot)
	local life = dress(emitter, sheet, o)
	local running = true
	task.spawn(function()
		while running and emitter.Parent do
			emitter:Emit(1)
			task.wait(life)
		end
	end)
	return function()
		running = false
		emitter:Destroy()
	end
end

-- One emitter kept on `spot`; call the returned function to play the sheet once.
function Flipbook.Rig(name: string, spot: Attachment, o: Options): (color: Color3?) -> ()
	local sheet = SHEETS[name]
	local emitter = build(name, spot)
	dress(emitter, sheet, o)
	return function(color)
		if color then
			emitter.Color = ColorSequence.new(color)
		end
		emitter:Emit(1)
	end
end

-- Lift for a sheet that stands on the ground, for callers that place their own attachment.
function Flipbook.Rise(name: string, size: number): Vector3
	return Vector3.yAxis * ((SHEETS[name].rise or 0) * size)
end

-- Fetches sheets ahead of time; without this the first blast would be blank.
function Flipbook.Preload(names: { string })
	task.spawn(function()
		local list = {}
		for _, name in names do
			table.insert(list, SHEETS[name].image)
		end
		pcall(function()
			ContentProvider:PreloadAsync(list)
		end)
	end)
end

return Flipbook
