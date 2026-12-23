--!strict
-- Music, effects and police radio for a film. Tracks are uploaded files (Score.Tracks); effects are
-- windows of one sheet. Anything missing or still loading is simply silent: a scene never waits on
-- it for more than a few seconds. Our own compositions (tools/audio/prologue_score.py).
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Score = {}
Score.__index = Score

Score.Tracks = { -- asset ids; "" = not uploaded yet
	opening = "", pursuit_low = "", pursuit_high = "", pursuit_tension = "", garage = "", sfx = "",
}
local SHEET: { [string]: { number } } = {
	whoosh_fast = { 0.000, 0.800 }, whoosh_big = { 1.050, 2.550 }, whoosh_soft = { 2.800, 3.800 }, title = { 4.050, 13.250 },
	impact = { 13.500, 19.300 }, tag = { 19.550, 25.750 }, freeze = { 26.000, 28.050 }, resume = { 28.300, 29.520 },
	rewind = { 29.770, 30.470 }, good = { 30.720, 32.120 }, heart = { 32.370, 34.270 }, radio_on = { 34.520, 34.650 },
	radio_bed = { 34.900, 38.550 }, radio_off = { 38.800, 39.020 }, heli = { 39.270, 42.920 }, wind = { 43.170, 48.820 },
	city = { 49.070, 56.720 }, door = { 56.970, 63.570 }, switch = { 63.820, 67.520 }, die = { 67.770, 71.070 },
}

function Score.new()
	local group = Instance.new("SoundGroup")
	group.Name, group.Volume, group.Parent = "CinemaScore", 1, SoundService
	local music = Instance.new("SoundGroup")
	music.Name, music.Volume, music.Parent = "Music", 0.8, group
	local eq = Instance.new("EqualizerSoundEffect") -- under water: freezes, slow motion, capture
	eq.LowGain, eq.MidGain, eq.HighGain, eq.Parent = 0, 0, 0, music
	local self = setmetatable({ group = group, music = music, eq = eq, sounds = {}, loops = {}, voice = nil, alive = true }, Score) :: any
	for name, id in Score.Tracks do
		if id ~= "" and name ~= "sfx" then
			local s = Instance.new("Sound")
			s.Name, s.SoundId, s.Volume, s.SoundGroup, s.Parent = name, id, 0, music, group
			s.Looped = name ~= "opening"
			self.sounds[name] = s
		end
	end
	return self
end

function Score:Preload(seconds: number)
	local list = {}
	for _, s in self.sounds do
		table.insert(list, s)
	end
	if Score.Tracks.sfx ~= "" then
		local probe = Instance.new("Sound")
		probe.SoundId, probe.Parent = Score.Tracks.sfx, self.group
		table.insert(list, probe)
	end
	local done = false
	task.spawn(function()
		pcall(ContentProvider.PreloadAsync, ContentProvider, list)
		done = true
	end)
	local began = os.clock()
	while not done and os.clock() - began < seconds do
		task.wait(0.05)
	end
end

local function fade(i: Instance, seconds: number, goal: { [string]: any })
	TweenService:Create(i, TweenInfo.new(seconds, Enum.EasingStyle.Sine), goal):Play()
end

function Score:Play(name: string, volume: number, seconds: number?)
	local s = self.sounds[name]
	if s then
		if not s.IsPlaying then
			s.TimePosition = 0
			s:Play()
		end
		fade(s, seconds or 0.05, { Volume = volume })
	end
end

function Score:Stop(name: string, seconds: number)
	local s = self.sounds[name]
	if s then
		fade(s, seconds, { Volume = 0 })
		task.delay(seconds + 0.05, function()
			if s.Volume < 0.01 then
				s:Stop()
			end
		end)
	end
end

-- 0 = clear, 1 = heard through a wall.
function Score:Muffle(amount: number, seconds: number)
	fade(self.eq, seconds, { HighGain = -60 * amount, MidGain = -22 * amount, LowGain = 2 * amount })
end

function Score:Hit(name: string, volume: number?, speed: number?)
	local region = SHEET[name]
	if Score.Tracks.sfx == "" or not region then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId, s.SoundGroup, s.Volume, s.PlaybackSpeed = Score.Tracks.sfx, self.group, volume or 1, speed or 1
	s.PlaybackRegionsEnabled, s.PlaybackRegion = true, NumberRange.new(region[1], region[2])
	s.Parent = self.group
	s:Play()
	task.delay((region[2] - region[1]) / (speed or 1) + 1, s.Destroy, s)
end

-- A looping effect, by name; volume 0 fades it out. `parent` = a part to hear it from a place.
function Score:Loop(name: string, volume: number, seconds: number?, parent: Instance?)
	local s = self.loops[name]
	if not s and volume > 0 and Score.Tracks.sfx ~= "" then
		local region = SHEET[name]
		s = Instance.new("Sound")
		s.SoundId, s.SoundGroup, s.Volume, s.Looped = Score.Tracks.sfx, self.group, 0, true
		s.PlaybackRegionsEnabled, s.PlaybackRegion, s.LoopRegion = true, NumberRange.new(region[1], region[2]), NumberRange.new(region[1], region[2])
		s.RollOffMinDistance, s.RollOffMaxDistance = 60, 1200
		s.Parent = parent or self.group
		s:Play()
		self.loops[name] = s
	end
	if s then
		fade(s, seconds or 0.4, { Volume = volume })
	end
end

-- Police radio: key click, static, a voice through a small speaker. The words are always shown by
-- the caller; the voice is Roblox's own text to speech and is allowed to be missing.
function Score:Radio(line: string, voice: string?, volume: number?)
	self:Hit("radio_on", 0.5)
	self:Loop("radio_bed", 0.09, 0.05)
	local seconds = 1.1 + #line * 0.058
	task.spawn(function()
		pcall(function()
			if not self.voice then
				local output = Instance.new("AudioDeviceOutput")
				output.Player, output.Parent = Players.LocalPlayer, self.group
				local filter = Instance.new("AudioEqualizer")
				filter.LowGain, filter.MidGain, filter.HighGain, filter.Parent = -32, 8, -14, output
				local dirt = Instance.new("AudioDistortion")
				dirt.Level, dirt.Parent = 0.55, output
				local function wire(a: Instance, b: Instance)
					local w = Instance.new("Wire")
					w.SourceInstance, w.TargetInstance, w.Parent = a, b, output
				end
				wire(filter, dirt)
				wire(dirt, output)
				self.voice = { output = output, filter = filter }
			end
			local say = Instance.new("AudioTextToSpeech")
			say.Text, say.VoiceId, say.Volume = line, voice or "1", volume or 0.9
			say.Speed, say.Parent = 1.12, self.voice.output
			local w = Instance.new("Wire")
			w.SourceInstance, w.TargetInstance, w.Parent = say, self.voice.filter, say
			say:LoadAsync()
			say:Play()
			task.delay(seconds + 5, say.Destroy, say)
		end)
	end)
	task.delay(seconds, function()
		if self.alive then
			self:Loop("radio_bed", 0, 0.08)
			self:Hit("radio_off", 0.45)
		end
	end)
	return seconds
end

function Score:Silence(seconds: number)
	fade(self.group, seconds, { Volume = 0 })
end

function Score:Wake()
	for _, s in self.sounds do
		s:Stop()
		s.Volume = 0
	end
	for name, s in self.loops do
		s:Destroy()
		self.loops[name] = nil
	end
	self:Muffle(0, 0)
	TweenService:Create(self.group, TweenInfo.new(0), { Volume = 1 }):Play()
	self.group.Volume = 1
end

function Score:Destroy()
	self.alive = false
	for _, s in self.loops do
		s:Destroy()
	end
	self.group:Destroy()
end

return Score
