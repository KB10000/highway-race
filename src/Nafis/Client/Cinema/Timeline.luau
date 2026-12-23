--!strict
-- A film on one clock: shots, cues and slow motion, all functions of time, so a take is the same at
-- any frame rate and always lands on the music. Used by the prologue; made for any scene (car
-- reveals, story moments, trailers).
--   local film = Timeline.new({ { 0, 1 }, { 20, 1 }, { 20.2, 0.07 }, { 24, 1 } })  -- time : speed
--   film:Shot(0, function(u, t, w) return { eye = ..., look = ..., fov = 40 } end, { inside = true })
--   film:Cue(5.5, function() ... end)
--   film:Play(length, onFrame) yields until the end or film:Skip()
-- `w` is story time: real time bent by the speed track. Put moving things at places made from `w`.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Timeline = {}
Timeline.__index = Timeline

export type Frame = { eye: Vector3, look: Vector3, fov: number?, roll: number?, shake: number?, blur: number?, focus: number? }
type Shot = { at: number, fn: (number, number, number) -> Frame, options: { [string]: any } }
type Cue = { at: number, fn: () -> (), done: boolean, always: boolean }

local STEP = 1 / 120

-- Straight lines between { time, value } keys, eased at both ends.
function Timeline.Track(keys: { { number } }, t: number): number
	if t <= keys[1][1] then
		return keys[1][2]
	end
	for i = 2, #keys do
		local a, b = keys[i - 1], keys[i]
		if t < b[1] then
			local k = (t - a[1]) / math.max(b[1] - a[1], 1e-6)
			k = k * k * (3 - 2 * k)
			return a[2] + (b[2] - a[2]) * k
		end
	end
	return keys[#keys][2]
end

-- A smooth path through points: { { time, Vector3 }, ... } (Catmull-Rom).
function Timeline.Path(keys: { { any } }, t: number): Vector3
	local n = #keys
	if t <= keys[1][1] then
		return keys[1][2]
	elseif t >= keys[n][1] then
		return keys[n][2]
	end
	local i = 1
	while keys[i + 1][1] <= t do
		i += 1
	end
	local p1, p2 = keys[i][2], keys[i + 1][2]
	local p0 = if i > 1 then keys[i - 1][2] else p1 * 2 - p2
	local p3 = if i + 2 <= n then keys[i + 2][2] else p2 * 2 - p1
	local k = (t - keys[i][1]) / (keys[i + 1][1] - keys[i][1])
	return 0.5 * ((2 * p1) + (p2 - p0) * k + (2 * p0 - 5 * p1 + 4 * p2 - p3) * k * k + (3 * p1 - p0 - 3 * p2 + p3) * k * k * k)
end

function Timeline.new(speed: { { number } }?)
	local self = setmetatable({ shots = {} :: { Shot }, cues = {} :: { Cue }, cuts = {} :: { { number } }, speed = speed or { { 0, 1 } }, story = { 0 }, t = 0, skipped = false, playing = false }, Timeline) :: any
	return self
end

function Timeline:Shot(at: number, fn: (number, number, number) -> Frame, options: { [string]: any }?)
	table.insert(self.shots, { at = at, fn = fn, options = options or {} })
	table.sort(self.shots, function(a: Shot, b: Shot)
		return a.at < b.at
	end)
end

-- `always`: also runs when the film is skipped past it (things later scenes need).
function Timeline:Cue(at: number, fn: () -> (), always: boolean?)
	table.insert(self.cues, { at = at, fn = fn, done = false, always = always == true })
end

-- Leaves out everything from `from` to `to`: the film steps over it in one frame, and cues inside do
-- not run (unless `always`). For a shorter version of the same film; cut its music at the same places.
function Timeline:Cut(from: number, to: number)
	table.insert(self.cuts, { from, to })
	table.sort(self.cuts, function(a, b)
		return a[1] < b[1]
	end)
end

function Timeline:Speed(t: number): number
	return Timeline.Track(self.speed, t)
end

-- Story time at real time t.
function Timeline:Story(t: number): number
	local story = self.story
	local need = math.floor(t / STEP) + 2
	while #story < need do
		local i = #story
		story[i + 1] = story[i] + STEP * self:Speed((i - 0.5) * STEP)
	end
	local i = math.floor(t / STEP)
	local k = t / STEP - i
	return story[i + 1] + (story[i + 2] - story[i + 1]) * k
end

function Timeline:Current(t: number): (Shot?, number)
	local found, stop = nil, math.huge
	for _, shot in self.shots do
		if shot.at <= t then
			found = shot
		else
			stop = shot.at
			break
		end
	end
	return found, stop
end

function Timeline:Skip()
	self.skipped = true
end

-- `onFrame(t, w, shot, u, dt)` runs before each picture. Returns true if it played to the end.
function Timeline:Play(length: number, onFrame: (number, number, Shot?, number, number) -> ()): boolean
	self.t, self.skipped, self.playing = 0, false, true
	for _, cue in self.cues do
		cue.done = false
	end
	local began = os.clock()
	local thread = coroutine.running()
	-- First in the frame: what moves is placed before any rig or camera looks at it.
	RunService:BindToRenderStep("CinemaTimeline", Enum.RenderPriority.First.Value, function(dt)
		-- Studio only, for looking at one frame: jump to DevAt, stand still at DevHold (seconds).
		if RunService:IsStudio() then
			local jump, hold = Players.LocalPlayer:GetAttribute("DevAt"), Players.LocalPlayer:GetAttribute("DevHold")
			if typeof(jump) == "number" then
				Players.LocalPlayer:SetAttribute("DevAt", nil)
				began = os.clock() - jump
			end
			if typeof(hold) == "number" and os.clock() - began > hold then
				began = os.clock() - hold
			end
		end
		local t = os.clock() - began
		for _, cut in self.cuts do
			if t >= cut[1] and t < cut[2] then
				began -= cut[2] - cut[1]
				t += cut[2] - cut[1]
				for _, cue in self.cues do
					if not cue.always and cue.at >= cut[1] and cue.at < cut[2] then
						cue.done = true
					end
				end
			end
		end
		t = math.min(t, length)
		self.t = t
		for _, cue in self.cues do
			if not cue.done and cue.at <= t then
				cue.done = true
				task.spawn(cue.fn)
			end
		end
		local shot, stop = self:Current(t)
		local u = if shot then math.clamp((t - shot.at) / math.max(math.min(stop, length) - shot.at, 1e-3), 0, 1) else 0
		onFrame(t, self:Story(t), shot, u, dt)
		if self.skipped or t >= length then
			RunService:UnbindFromRenderStep("CinemaTimeline")
			self.playing = false
			if self.skipped then
				for _, cue in self.cues do
					if not cue.done and cue.always then
						cue.done = true
						task.spawn(cue.fn)
					end
				end
			end
			task.defer(thread)
		end
	end)
	coroutine.yield()
	return not self.skipped
end

return Timeline
