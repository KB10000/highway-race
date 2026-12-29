--!strict
-- Music, effects and police radio for a film. Tracks are uploaded files (Score.Tracks); effects are
-- windows of one sheet. Anything missing or still loading is simply silent: a scene never waits on
-- it for more than a few seconds. Our own compositions (tools/audio/prologue_score2.py).
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Score = {}
Score.__index = Score

Score.Tracks = { -- asset ids; "" = not uploaded yet
	opening = "rbxassetid://126912778614154", pursuit1 = "rbxassetid://115761205150075", pursuit2 = "rbxassetid://132389586314379", pursuit3 = "rbxassetid://137873638559483", pursuit4 = "rbxassetid://101964367155843", pursuit5 = "rbxassetid://125336104358956", capture = "rbxassetid://78518501207046", title = "rbxassetid://70387661471729", garage = "rbxassetid://75931251371362", sfx = "rbxassetid://89655482358362",
}
-- The pursuit is five recordings of the same sixteen bars, always running together. This is how
-- loud each one is at intensity 1 to 5 (pulse, drums, strings, brass, everyone).
local LAYERS = { { 1, 0, 0, 0, 0 }, { 0.9, 0.9, 0, 0, 0 }, { 0.8, 1, 1.05, 0, 0 }, { 0.65, 1, 1, 1.15, 0 }, { 0.5, 1, 0.9, 1.1, 1.35 } }
local LOOPED = { pursuit1 = true, pursuit2 = true, pursuit3 = true, pursuit4 = true, pursuit5 = true, garage = true }
local MUSIC = 1.45 -- (Nafis, 2026-12-24: the music was hardly heard at 0.8)
local LEVEL = 2.85 -- (was 3.3: peaks touched full scale at the nitro)
-- the whole film against the game around it (measured in a recording, 2026-12-24: at 1 the car buried it by 16 dB)
local SHEET: { [string]: { number } } = {
	whoosh_fast = { 0.000, 0.800 }, whoosh_big = { 1.050, 2.550 }, whoosh_soft = { 2.800, 3.800 }, title = { 4.050, 13.250 },
	impact = { 13.500, 19.300 }, tag = { 19.550, 25.750 }, freeze = { 26.000, 28.050 }, resume = { 28.300, 29.520 },
	rewind = { 29.770, 30.470 }, good = { 30.720, 32.120 }, heart = { 32.370, 34.270 }, radio_on = { 34.520, 34.650 },
	radio_bed = { 34.900, 38.550 }, radio_off = { 38.800, 39.020 }, heli = { 39.270, 42.920 }, wind = { 43.170, 48.820 },
	city = { 49.070, 56.720 }, door = { 56.970, 63.570 }, switch = { 63.820, 67.520 }, die = { 67.770, 71.070 },
}

-- Studio only: every cue with its wall-clock time, so a recording made before the tracks are
-- uploaded can be scored afterwards (tools/audio/score_video.py).
local function note(...: any)
	if RunService:IsStudio() then
		local log = Players.LocalPlayer:GetAttribute("ScoreLog") or ""
		local parts = { DateTime.now().UnixTimestampMillis, ... }
		for i, v in parts do
			parts[i] = tostring(v)
		end
		Players.LocalPlayer:SetAttribute("ScoreLog", log .. table.concat(parts, ",") .. ";")
	end
end

-- Unpacking the tracks stops the picture for half a second in all (measured 2026-12-29). So it is done
-- once, behind the loading screen, and one of each is kept: every later one starts at once.
function Score.Fetch()
	local shelf = Instance.new("Folder")
	shelf.Name = "CinemaShelf"
	for name, id in Score.Tracks do
		if id ~= "" then
			local s = Instance.new("Sound")
			s.Name, s.SoundId, s.Volume, s.Parent = name, id, 0, shelf
		end
	end
	shelf.Parent = SoundService
end

function Score.new()
	local group = Instance.new("SoundGroup")
	group.Name, group.Volume, group.Parent = "CinemaScore", LEVEL, SoundService
	local music = Instance.new("SoundGroup")
	music.Name, music.Volume, music.Parent = "Music", MUSIC, group
	local eq = Instance.new("EqualizerSoundEffect") -- under water: freezes, slow motion, capture
	eq.LowGain, eq.MidGain, eq.HighGain, eq.Parent = 0, 0, 0, music
	local tone=Instance.new("EqualizerSoundEffect")
 tone.Name="ScoreContour"
 tone.LowGain,tone.MidGain,tone.HighGain,tone.Parent=1,-2,.6,music
 local control=Instance.new("CompressorSoundEffect")
 control.Name="PeakControl"
 control.Threshold,control.Ratio,control.Attack,control.Release,control.GainMakeup=-7,3,.009,.16,0
 control.Parent=group
 local self = setmetatable({ group = group, music = music, eq = eq, sounds = {}, loops = {}, voice = nil, alive = true }, Score) :: any
	for name, id in Score.Tracks do
		if id ~= "" and name ~= "sfx" then
			local s = Instance.new("Sound")
			s.Name, s.SoundId, s.Volume, s.SoundGroup, s.Parent = name, id, 0, music, group
			s.Looped = LOOPED[name] == true
 if name:match("^pursuit") then s.PlaybackSpeed=1.055 end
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
	note("play", name, volume, seconds or 0.05)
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
	note("stop", name, seconds)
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

-- How hard the chase is pressing, 0 (off) to 5, in between allowed. The layers never restart.
function Score:Intensity(level: number, seconds: number)
	note("intensity", level, seconds)
	local lead = self.sounds.pursuit1
	if not lead then
		return
	end
	if level <= 0 then
		for i = 1, 5 do
			self:Stop("pursuit" .. i, seconds)
		end
		return
	end
	level = math.clamp(level, 1, 5)
	local low = math.floor(level)
	local mix = level - low
	for i = 1, 5 do
		local s = self.sounds["pursuit" .. i]
		if s then
			if not s.IsPlaying then
				s.TimePosition = if i > 1 and lead.IsPlaying then lead.TimePosition else 0
				s:Play()
			elseif i > 1 and s.Volume < 0.02 and math.abs(s.TimePosition - lead.TimePosition) > 0.03 then
				s.TimePosition = lead.TimePosition -- corrected only while nobody can hear it
			end
			local a, b = LAYERS[low][i], LAYERS[math.min(low + 1, 5)][i]
			fade(s, seconds, { Volume = a + (b - a) * mix })
		end
	end
end

-- 0 = clear, 1 = heard through a wall.
function Score:Muffle(amount: number, seconds: number)
	note("muffle", amount, seconds)
	fade(self.eq, seconds, { HighGain = -60 * amount, MidGain = -22 * amount, LowGain = 2 * amount })
end

function Score:Hit(name: string, volume: number?, speed: number?)
	note("hit", name, volume or 1, speed or 1)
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
	note("loop", name, volume, seconds or 0.4)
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
	self:Loop("radio_bed", 0.055, 0.05)
	local token={}
 self.dispatch=token
 local seconds = 1.1 + #line * 0.058
	fade(self.music, 0.25, { Volume = MUSIC * 0.49 }) -- the band makes room for the voice
	task.spawn(function()
		pcall(function()
			if not self.voice then
				local output = Instance.new("AudioDeviceOutput")
				output.Player, output.Parent = Players.LocalPlayer, self.group
				local filter = Instance.new("AudioEqualizer")
				filter.LowGain, filter.MidGain, filter.HighGain, filter.Parent = -18, 5, -7, output
				local dirt = Instance.new("AudioDistortion")
				dirt.Level, dirt.Parent = 0.19, output
				local function wire(a: Instance, b: Instance)
					local w = Instance.new("Wire")
					w.SourceInstance, w.TargetInstance, w.Parent = a, b, output
				end
				wire(filter, dirt)
				-- (measured 2026-12-24: 6 to 15 dB under the engine, nobody could follow a word)
				local lift = Instance.new("AudioFader")
				lift.Volume, lift.Parent = 2.2, output
				wire(dirt, lift)
				wire(lift, output)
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
		if self.alive and self.dispatch==token then
 self.dispatch=nil
			self:Loop("radio_bed", 0, 0.08)
			if not self.room then fade(self.music, .72, {Volume=MUSIC}) end
			self:Hit("radio_off", 0.45)
		end
	end)
	return seconds
end

-- Room for a voice: the music steps back while it speaks.
function Score:Room(seconds: number, left: number?)
	fade(self.music, 0.28, { Volume = MUSIC * math.min(left or .5,if self.dispatch then .49 else 1) })
	local mine = {}
	self.room = mine
	task.delay(seconds, function()
		if self.alive and self.room == mine then
			self.room=nil
 if not self.dispatch then fade(self.music,.8,{Volume=MUSIC}) end
		end
	end)
end

function Score:Silence(seconds: number)
	note("silence", seconds)
	fade(self.group, seconds, { Volume = 0 })
end

function Score:Wake()
	note("wake")
	for _, s in self.sounds do
		s:Stop()
		s.Volume = 0
	end
	for name, s in self.loops do
		s:Destroy()
		self.loops[name] = nil
	end
	self:Muffle(0, 0)
	-- (back to the film's own level: at 1 the title and the garage played 9 dB too quiet)
	TweenService:Create(self.group, TweenInfo.new(0), { Volume = LEVEL }):Play()
	self.group.Volume = LEVEL
end

function Score:Destroy()
	self.alive = false
	for _, s in self.loops do
		s:Destroy()
	end
	self.group:Destroy()
end

return Score
