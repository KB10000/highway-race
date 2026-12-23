--!strict
-- Light jetstream while a car boosts (Abdur 2026-12-22): thin lines of air running over the
-- roof and along the sides, and two soft wisps of vapour off the rear corners that bend with
-- the car's path. Almost white, with a touch of the nitro colour. Grows with speed, fades out
-- after the boost. Everything is made once per car and only faded, just outside the body.

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Quality = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("Quality"))

local AIR = "rbxassetid://79018069283685"
local VAPOUR = "rbxassetid://118933210339285"
local WHITE = Color3.new(1, 1, 1)
local TINT = 0.15 -- share of the nitro colour
local FROM_MPH, FULL_MPH = 25, 130
local RISE, FALL = 5, 2.6 -- 1/s
local MAX_BEND = 7 -- studs the far end of the vapour may swing out in a turn

export type Jetstream = {
	update: (on: boolean, mph: number, tint: Color3, dt: number) -> (),
}

type Ctx = { body: BasePart, rear: Attachment, halfLength: number, halfWidth: number, height: number }
type Line = { beam: Beam, clear: number }

local Jetstream = {}

-- A beam whose picture is not on the graphics card yet draws as a solid bar, and preloading
-- the picture does not put it there: only drawing a beam with it does. So the first lines made
-- are drawn all but invisible for WARM seconds, and nothing shows before that.
local WARM = 8
local FAINT = 0.985
local warmFrom: number? = nil
task.spawn(function()
	ContentProvider:PreloadAsync({ AIR, VAPOUR })
end)
local function ready(): boolean
	return warmFrom ~= nil and os.clock() - warmFrom > WARM
end

function Jetstream.Build(ctx: Ctx): Jetstream
	local body = ctx.body
	local tail = ctx.rear.Position.Z
	local nose = tail - ctx.halfLength * 2
	local middle = ctx.rear.Position.Y + ctx.height * 0.276
	local top = middle + ctx.height / 2
	local length = ctx.halfLength * 2

	-- The X axis points backwards: beams curve along it.
	local function spot(name: string, position: Vector3): Attachment
		local a = Instance.new("Attachment")
		a.Name = name
		a.CFrame = CFrame.fromMatrix(position, Vector3.zAxis, Vector3.yAxis)
		a.Parent = body
		return a
	end

	-- clear: how see-through the line is at its strongest.
	local lines: { Line } = {}
	local function line(texture: string, from: Vector3, to: Vector3, w0: number, w1: number, speed: number, clear: number): Beam
		local beam = Instance.new("Beam")
		beam.Name = "JetstreamAir"
		beam.Attachment0 = spot("JetstreamFrom", from)
		beam.Attachment1 = spot("JetstreamTo", to)
		beam.CurveSize0 = (to - from).Magnitude / 3
		beam.CurveSize1 = (to - from).Magnitude / 3
		beam.Width0 = w0
		beam.Width1 = w1
		beam.Segments = 14
		beam.FaceCamera = true
		beam.Texture = texture
		beam.TextureMode = Enum.TextureMode.Wrap
		beam.TextureLength = 16
		beam.TextureSpeed = speed
		beam.LightEmission = 0.5
		beam.LightInfluence = 0
		beam.Transparency = NumberSequence.new(FAINT)
		beam.Enabled = not ready()
		beam.Parent = body
		table.insert(lines, { beam = beam, clear = clear })
		return beam
	end

	local low = Quality.Get().low
	local vapour: { { spot: Attachment, home: Vector3 } } = {}
	local reach = length * (if low then 1 else 1.7)
	for _, side in { -1, 1 } do
		local x = side * (ctx.halfWidth + 0.35)
		-- Shoulder, sill and roof.
		line(
			AIR,
			Vector3.new(x, middle + ctx.height * 0.12, nose + length * 0.24),
			Vector3.new(x * 0.92, middle + ctx.height * 0.2, tail + length * 0.7),
			0.55,
			1.6,
			3.4,
			0.12
		)
		if not low then
			line(
				AIR,
				Vector3.new(x, middle - ctx.height * 0.16, nose + length * 0.36),
				Vector3.new(x * 1.12, middle - ctx.height * 0.12, tail + length * 0.5),
				0.4,
				1.15,
				4.1,
				0.25
			)
			line(
				AIR,
				Vector3.new(side * ctx.halfWidth * 0.5, top + 0.3, nose + length * 0.46),
				Vector3.new(side * ctx.halfWidth * 0.62, middle + ctx.height * 0.36, tail + length * 0.8),
				0.45,
				1.4,
				3.8,
				0.18
			)
		end
		local home = Vector3.new(side * ctx.halfWidth * 1.15, middle + ctx.height * 0.1, tail + reach)
		local wisp =
			line(VAPOUR, Vector3.new(side * ctx.halfWidth * 0.86, middle + ctx.height * 0.12, tail + 0.4), home, 0.5, 2.9, 2.2, 0.42)
		table.insert(vapour, { spot = wisp.Attachment1 :: Attachment, home = home })
	end

	local strength, drawn, bend = 0, -1, 0
	local painted: Color3? = nil
	if not ready() then
		warmFrom = warmFrom or os.clock()
		task.delay(WARM, function()
			if drawn < 0 then
				for _, item in lines do
					item.beam.Enabled = false
				end
			end
		end)
	end
	return {
		update = function(on: boolean, mph: number, tint: Color3, dt: number)
			if not ready() then
				return
			end
			local target = if on then math.clamp((mph - FROM_MPH) / (FULL_MPH - FROM_MPH), 0, 1) else 0
			strength += (target - strength) * (1 - math.exp(-(if target > strength then RISE else FALL) * dt))
			if target == 0 and strength < 0.02 then
				strength = 0
			end
			if strength > 0 then
				-- The vapour hangs where the car has been: its far end follows the curve just driven.
				local speed = math.max(body.AssemblyLinearVelocity.Magnitude, 20)
				local wanted = math.clamp(-body.AssemblyAngularVelocity.Y / speed * reach * reach / 2, -MAX_BEND, MAX_BEND)
				bend += (wanted - bend) * (1 - math.exp(-6 * dt))
				for _, wisp in vapour do
					wisp.spot.Position = wisp.home + Vector3.new(bend, 0, 0)
				end
				if painted ~= tint then
					painted = tint
					local color = ColorSequence.new(WHITE:Lerp(tint, TINT))
					for _, item in lines do
						item.beam.Color = color
					end
				end
			end
			if math.abs(strength - drawn) < 0.02 and (strength > 0 or drawn == 0) then
				return
			end
			drawn = strength
			for _, item in lines do
				local clear = 1 - (1 - item.clear) * strength
				item.beam.Enabled = strength > 0
				item.beam.Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.16, clear),
					NumberSequenceKeypoint.new(0.55, clear + (1 - clear) * 0.25),
					NumberSequenceKeypoint.new(1, 1),
				})
			end
		end,
	}
end

return Jetstream
