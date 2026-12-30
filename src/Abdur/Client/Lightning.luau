--!strict
-- Forked lightning between two points: a white core in a soft coloured glow that jumps to a new
-- shape several times and dies away. Bolts are pooled; nothing runs while there are none.
local RunService = game:GetService("RunService")
local Quality = require(game:GetService("ReplicatedStorage"):WaitForChild("Abdur").Quality)

export type Options = {
	color: Color3,
	width: number?, -- studs, of the core
	time: number?, -- seconds
	wild: number?, -- how far it strays from the straight line, share of its length
	forks: number?,
}
type Bolt = {
	points: { Attachment },
	beams: { { beam: Beam, wide: number, clear: number } },
	from: Vector3,
	to: Vector3,
	wild: number,
	born: number,
	life: number,
	jump: number,
}

local Lightning = {}
local STREAK = "rbxassetid://108951697737982" -- a soft line of light, bright in its middle quarter
local WHITE = Color3.new(1, 1, 1)
local JOINTS = 14
local MOST = 20 -- bolts at once
local LAYERS = { { 3, 0, 0.9 }, { 9, 0.5, 0.25 }, { 24, 0.82, 0 } } -- width, clear, share of white
local idle: { Bolt }, live: { Bolt } = {}, {}
local made = 0
local running: RBXScriptConnection? = nil
local random = Random.new()

local function build(): Bolt
	made += 1
	local bolt: Bolt = { points = {}, beams = {}, from = Vector3.zero, to = Vector3.zero, wild = 0, born = 0, life = 1, jump = 0 }
	for i = 1, JOINTS do
		local a = Instance.new("Attachment")
		a.Name = "AbdurLightning"
		a.Parent = workspace.Terrain
		bolt.points[i] = a
	end
	for i = 1, JOINTS - 1 do
		for _, layer in LAYERS do
			local beam = Instance.new("Beam")
			beam.Attachment0, beam.Attachment1 = bolt.points[i], bolt.points[i + 1]
			beam.FaceCamera = true
			beam.Segments = 1
			beam.Texture = STREAK
			beam.TextureMode = Enum.TextureMode.Stretch
			beam.TextureSpeed = 0
			beam.LightEmission, beam.LightInfluence = 1, 0
			beam.Enabled = false
			beam.Parent = bolt.points[i]
			table.insert(bolt.beams, { beam = beam, wide = layer[1], clear = layer[2] })
		end
	end
	return bolt
end

local function shape(bolt: Bolt)
	local line = bolt.to - bolt.from
	local frame = CFrame.lookAt(bolt.from, bolt.to, if math.abs(line.Unit.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis)
	local stray = line.Magnitude * bolt.wild
	for i, point in bolt.points do
		local t = (i - 1) / (JOINTS - 1)
		local loose = stray * math.max(math.sin(math.pi * t), 0) ^ 0.6
		point.WorldPosition = bolt.from
			+ line * t
			+ frame:VectorToWorldSpace(Vector3.new(random:NextNumber(-loose, loose), random:NextNumber(-loose, loose), 0))
	end
end

local function step()
	local now = os.clock()
	for i = #live, 1, -1 do
		local bolt = live[i]
		local t = (now - bolt.born) / bolt.life
		if t >= 1 then
			for _, b in bolt.beams do
				b.beam.Enabled = false
			end
			table.remove(live, i)
			table.insert(idle, bolt)
		elseif now > bolt.jump then
			bolt.jump = now + 0.05
			shape(bolt)
			local see = (1 - t) * random:NextNumber(0.55, 1)
			for _, b in bolt.beams do
				b.beam.Transparency = NumberSequence.new(1 - (1 - b.clear) * see)
			end
		end
	end
	if #live == 0 and running then
		running:Disconnect()
		running = nil
	end
end

function Lightning.Strike(from: Vector3, to: Vector3, o: Options)
	if (to - from).Magnitude < 0.5 then
		return
	end
	local ready = table.remove(idle)
	if not ready then
		if made >= MOST then
			return
		end
		ready = build()
	end
	local bolt = ready :: Bolt
	local width = o.width or 0.3
	bolt.from, bolt.to, bolt.wild = from, to, o.wild or 0.09
	bolt.born, bolt.life, bolt.jump = os.clock(), o.time or 0.3, 0
	for i, piece in bolt.beams do
		local layer = LAYERS[(i - 1) % #LAYERS + 1]
		piece.beam.Width0, piece.beam.Width1 = width * piece.wide, width * piece.wide
		piece.beam.Color = ColorSequence.new(o.color:Lerp(WHITE, layer[3]))
		piece.beam.Enabled = true
	end
	table.insert(live, bolt)
	if not running then
		running = RunService.Heartbeat:Connect(step)
	end
	step()
	if Quality.Get().low then
		return
	end
	for _ = 1, o.forks or 0 do
		local start = bolt.points[random:NextInteger(3, JOINTS - 3)].WorldPosition
		local length = (to - from).Magnitude * random:NextNumber(0.15, 0.3)
		local way = ((to - from).Unit + random:NextUnitVector() * 0.9).Unit
		Lightning.Strike(start, start + way * length, { color = o.color, width = width * 0.55, time = bolt.life * 0.7, wild = 0.14 })
	end
end

return Lightning
