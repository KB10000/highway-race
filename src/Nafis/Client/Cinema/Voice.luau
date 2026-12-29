--!strict
-- The driver's voice. Breaths and grunts come from the body in the seat; words are THOUGHTS: nobody
-- moves their lips, they are heard inside the head, clear and close wherever the camera is.
-- It speaks because the acting asked for it (RigDriver.heard), so sound and body always agree, and it
-- keeps quiet more often than not. Whose voice it is follows from who they said is driving
-- (DriverVoice: "Male", "Female", "Other"; ReplicatedFirst/DriverChoice, asked once).
-- Our own recordings, made with ElevenLabs (audio-lab/driver_voice).

local TweenService = game:GetService("TweenService")

local Voice = {}
Voice.__index = Voice

Voice.Sheets = { -- "" = not uploaded yet: silent
	Male = {
		Id = "rbxassetid://85570183705923",
		At = {
			here = { { 0.000, 1.745 }, { 1.995, 3.720 } },
			keepup = { { 3.970, 5.735 }, { 5.985, 7.870 } },
			comeon = { { 8.120, 9.475 }, { 9.725, 11.060 } },
			close = { { 11.310, 12.865 }, { 13.115, 14.690 } },
			nottoday = { { 14.940, 16.375 }, { 16.625, 18.090 } },
			whoa = { { 18.340, 19.285 }, { 19.535, 20.680 } },
			nono = { { 20.930, 23.685 }, { 23.935, 26.940 } },
			wayout = { { 27.190, 29.165 }, { 29.415, 31.390 } },
			no = { { 31.640, 32.735 }, { 32.985, 34.100 } },
			over = { { 34.350, 36.345 }, { 36.595, 38.660 } },
			lost = { { 38.910, 40.165 }, { 40.415, 41.570 } },
			inhale = { { 41.820, 43.250 }, { 43.500, 44.230 } },
			gasp = { { 44.480, 45.840 }, { 46.090, 46.570 } },
			effort = { { 46.820, 47.530 }, { 47.780, 48.660 } },
			hit = { { 48.910, 49.530 }, { 49.780, 50.230 } },
			phew = { { 50.480, 51.190 } },
			heh = { { 51.440, 51.820 }, { 52.070, 52.490 } },
			shaky = { { 52.740, 54.460 } },
			argh = { { 54.710, 55.910 }, { 56.160, 57.080 } },
			sigh = { { 57.330, 59.410 } },
		},
	},
	Female = {
		Id = "rbxassetid://82504089980574",
		At = {
			here = { { 0.000, 1.385 }, { 1.635, 3.080 } },
			keepup = { { 3.330, 4.825 }, { 5.075, 6.560 } },
			comeon = { { 6.810, 8.915 }, { 9.165, 11.200 } },
			close = { { 11.450, 13.165 }, { 13.415, 15.130 } },
			nottoday = { { 15.380, 16.875 }, { 17.125, 18.610 } },
			whoa = { { 18.860, 20.065 }, { 20.315, 21.510 } },
			nono = { { 21.760, 23.735 }, { 23.985, 25.830 } },
			wayout = { { 26.080, 28.065 }, { 28.315, 30.350 } },
			no = { { 30.600, 31.735 }, { 31.985, 33.260 } },
			over = { { 33.510, 35.065 }, { 35.315, 36.950 } },
			lost = { { 37.200, 38.585 }, { 38.835, 40.180 } },
			inhale = { { 40.430, 41.120 } },
			gasp = { { 41.370, 42.010 }, { 42.260, 42.950 } },
			effort = { { 43.200, 43.890 }, { 44.140, 44.830 } },
			hit = { { 45.080, 45.660 }, { 45.910, 46.570 } },
			phew = { { 46.820, 47.520 } },
			heh = { { 47.770, 48.960 } },
			shaky = { { 49.210, 50.520 } },
			argh = { { 50.770, 51.620 }, { 51.870, 52.820 } },
			sigh = { { 53.070, 55.070 } },
		},
	},
	Other = {
		Id = "rbxassetid://83707994284810",
		At = {
			here = { { 0.000, 1.565 }, { 1.815, 3.235 } },
			keepup = { { 3.485, 4.780 }, { 5.030, 6.365 } },
			comeon = { { 6.615, 8.900 }, { 9.150, 11.685 } },
			close = { { 11.935, 13.680 }, { 13.930, 15.465 } },
			nottoday = { { 15.715, 17.200 }, { 17.450, 18.955 } },
			whoa = { { 19.205, 20.300 }, { 20.550, 21.635 } },
			nono = { { 21.885, 23.820 }, { 24.070, 25.915 } },
			wayout = { { 26.165, 28.100 }, { 28.350, 30.325 } },
			no = { { 30.575, 31.560 }, { 31.810, 32.945 } },
			over = { { 33.195, 34.620 }, { 34.870, 36.295 } },
			lost = { { 36.545, 37.790 }, { 38.040, 39.295 } },
			inhale = { { 39.545, 40.275 }, { 40.525, 41.205 } },
			gasp = { { 41.455, 42.025 }, { 42.275, 43.065 } },
			effort = { { 43.315, 43.925 }, { 44.175, 44.785 } },
			hit = { { 45.035, 45.755 }, { 46.005, 46.705 } },
			phew = { { 46.955, 48.665 } },
			heh = { { 48.915, 50.295 } },
			shaky = { { 50.545, 52.195 } },
			argh = { { 52.445, 53.455 }, { 53.705, 54.655 } },
			sigh = { { 54.905, 56.695 } },
		},
	},
} :: { [string]: { Id: string, At: { [string]: { { number } } } } }

-- What each piece of acting may sound like: { sound, chance, nerve from, nerve to }. First that fits.
local SAYS: { [string]: { { any } } } = {
	mirror = { { "keepup", 0.5, 0, 0.25 }, { "comeon", 0.2, 0.4, 0.8 }, { "shaky", 0.25, 0.5, 1 } },
	glance = { { "inhale", 0.35, 0.35, 1 } },
	grip = { { "inhale", 0, 0, 1 } }, -- (only in a scene: the breath before the gap)
	flinch = { { "whoa", 0.35, 0.3, 1 }, { "gasp", 0.6, 0.3, 1 }, { "inhale", 0.7, 0, 1 } },
	smirk = { { "heh", 0.8, 0, 1 } },
	blow = { { "close", 0.4, 0, 1 }, { "phew", 0.8, 0, 1 } },
	mutter = { { "nottoday", 0.4, 0, 0.6 }, { "comeon", 0.6, 0, 1 } },
	brace = { { "hit", 0.9, 0, 1 } },
	fight = { { "effort", 0.7, 0, 1 } },
	nitro = { { "here", 0.5, 0, 0.6 }, { "nottoday", 0.4, 0.4, 1 } },
	press = { { "here", 1, 0, 1 } },
	search = { { "nono", 0.6, 0, 1 }, { "wayout", 0.8, 0, 1 } },
	mirrors = { { "shaky", 1, 0, 1 } },
	exhale = { { "lost", 1, 0, 1 } },
	shield = { { "gasp", 1, 0, 1 } },
	strike = { { "argh", 1, 0, 1 } },
	no = { { "no", 1, 0, 1 } },
	letgo = { { "over", 1, 0, 1 } },
}
local THOUGHT = 1.4 -- how loud a thought is
local LEAD = 0.22 -- the car and the band step back first, then the thought comes
local WORDS = { here = true, keepup = true, comeon = true, close = true, nottoday = true, whoa = true, nono = true, wayout = true, no = true, over = true, lost = true }
-- These cut in on anything; the rest wait their turn.
local NOW = { hit = 3, argh = 3, over = 3, no = 3, whoa = 2, gasp = 2, nono = 2, lost = 3 }

-- The same for their voice, as soon as it is known whose it is (see Score.Fetch).
function Voice.Fetch(player: Player)
	local kept: Sound? = nil
	local function take()
		local sheet = Voice.Sheets[player:GetAttribute("DriverVoice")]
		if sheet and sheet.Id ~= "" and not (kept and kept.SoundId == sheet.Id) then
			if kept then
				kept:Destroy()
			end
			local s = Instance.new("Sound")
			s.Name, s.SoundId, s.Volume, s.Parent = "DriverShelf", sheet.Id, 0, game:GetService("SoundService")
			kept = s
		end
	end
	player:GetAttributeChangedSignal("DriverVoice"):Connect(take)
	take()
end

function Voice.new(group: Instance, player: Player)
	local own = Instance.new("SoundGroup")
	own.Name, own.Volume, own.Parent = "Driver", 1, group
	local eq = Instance.new("EqualizerSoundEffect")
	eq.LowGain, eq.MidGain, eq.HighGain, eq.Parent = -2, 1.5, 0, own
	local mind = Instance.new("SoundGroup") -- no distance, no glass in between
	mind.Name, mind.Volume, mind.Parent = "Thoughts", THOUGHT, group
	local self = setmetatable({
		group = own, mind = mind, eq = eq, player = player, now = nil, rank = 0, untilT = 0, nextT = 0, nextWord = 0, said = {}, last = {}, scene = false,
	}, Voice) :: any
	-- One silent start of their sheet, so the first word comes on time.
	for _,bus in {own,mind} do
 local comp=Instance.new("CompressorSoundEffect")
 comp.Threshold,comp.Ratio,comp.Attack,comp.Release,comp.GainMakeup=-16,2.5,.012,.16,1.5
 comp.Parent=bus
 end
 local presence=Instance.new("EqualizerSoundEffect")
 presence.LowGain,presence.MidGain,presence.HighGain,presence.Parent=-3,1.7,.5,mind
 local sheet = Voice.Sheets[player:GetAttribute("DriverVoice")] or Voice.Sheets.Male
	if sheet.Id ~= "" then
		local warm = Instance.new("Sound")
		warm.Name, warm.SoundId, warm.Volume, warm.SoundGroup, warm.Parent = "Warm", sheet.Id, 0, mind, mind
		warm:Play()
		task.delay(2, warm.Stop, warm)
	end
	return self
end

-- A piece of acting has begun.
function Voice:Heard(clip: string, strength: number, nerve: number)
	if self.hush then
		return
	end
	for _, s in SAYS[clip] or {} do
		if nerve >= s[3] and nerve <= s[4] and math.random() < (if self.scene then 1 else s[2] * 0.7 * (0.5 + 0.5 * math.min(strength, 1))) then
			if self:Say(s[1]) then
				return
			end
		end
	end
end

function Voice:Say(name: string): boolean
	local sheet = Voice.Sheets[self.player:GetAttribute("DriverVoice")] or Voice.Sheets.Male
	local takes = sheet and sheet.At[name]
	local now, rank = os.clock(), NOW[name] or 1
	if not takes or (now < self.untilT and rank <= self.rank) or (now < self.nextT and rank < 2 and not self.scene) then
		return false
	end
	if WORDS[name] then
		-- The same words twice in a minute would give the recording away.
		if now - (self.said[name] or -1e9) < 60 and rank < 3 or now < self.nextWord and not self.scene then
			return false
		end
		self.said[name], self.nextWord = now, now + 11
	end
	if #takes == 1 and self.lastName == name then
		return false -- the very same recording is never heard twice running
	end
	self.lastName = name
	local take = math.random(#takes)
	if take == self.last[name] then
		take = take % #takes + 1
	end
	self.last[name] = take
	local from, to = takes[take][1], takes[take][2]
	self.rank, self.untilT, self.nextT = rank, now + to - from, now + to - from + 2.5 + math.random() * 2
	if self.player:GetAttribute("VoiceLog") then -- tests
		self.player:SetAttribute("VoiceLog", `{self.player:GetAttribute("VoiceLog")}{math.floor(now * 10) / 10}:{name};`)
	end
	if sheet.Id == "" then
		return true
	end
	local before = self.now
	if before and before.Parent then -- never chopped off: it fades under the next one
		TweenService:Create(before, TweenInfo.new(0.16, Enum.EasingStyle.Sine), { Volume = 0 }):Play()
		task.delay(0.2, before.Destroy, before)
	end
	local lead = if WORDS[name] and rank < 3 then LEAD else 0
	local s = Instance.new("Sound")
	s.SoundId, s.SoundGroup, s.Volume = sheet.Id, if WORDS[name] then self.mind else self.group, 1
	s.PlaybackRegionsEnabled, s.PlaybackRegion = true, NumberRange.new(from, to)
	s.Parent = s.SoundGroup
	self.now, self.untilT = s, now + lead + to - from
	task.spawn(function()
		-- Nothing steps back for a voice that is still loading: that would be a hole in the sound.
		local t = os.clock()
		while not s.IsLoaded and os.clock() - t < 1.2 do
			task.wait()
		end
		if self.duck and self.now == s then -- the band makes room
			self.duck(lead + to - from, WORDS[name] == true)
		end
		task.wait(lead)
		if s.Parent and self.now == s then
			s:Play()
		end
		task.delay(to - from + 1.5, s.Destroy, s)
	end)
	return true
end

-- Every frame: where the camera is from their head. Inside it is right there; from the road it is
-- a voice behind glass.
function Voice:Place(studs: number)
	local far = math.clamp((studs - 4) / 14, 0, 1)
	self.group.Volume = 1.7 - 1.2 * far
	self.eq.HighGain, self.eq.LowGain = -16 * far, -2 - 5 * far
end

function Voice:Destroy()
	self.group:Destroy()
	self.mind:Destroy()
end

return Voice
