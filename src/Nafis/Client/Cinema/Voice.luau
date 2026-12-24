--!strict
-- The driver's voice. Breaths and grunts come from the body in the seat; words are THOUGHTS: nobody
-- moves their lips, they are heard inside the head, clear and close wherever the camera is.
-- It speaks because the acting asked for it (RigDriver.heard), so sound and body always agree, and it
-- keeps quiet more often than not. Whose voice it is follows from who they said is driving
-- (DriverVoice: "Male", "Female", "Other"; ReplicatedFirst/DriverChoice, asked once).
-- Our own recordings, made with ElevenLabs (audio-lab/driver_voice).

local Voice = {}
Voice.__index = Voice

Voice.Sheets = { -- "" = not uploaded yet: silent
	Male = {
		Id = "rbxassetid://73707151579471",
		At = {
			here = { { 0.000, 1.945 }, { 2.195, 4.120 } },
			keepup = { { 4.370, 6.335 }, { 6.585, 8.670 } },
			comeon = { { 8.920, 10.475 }, { 10.725, 12.260 } },
			close = { { 12.510, 14.265 }, { 14.515, 16.290 } },
			nottoday = { { 16.540, 18.175 }, { 18.425, 20.090 } },
			whoa = { { 20.340, 21.485 }, { 21.735, 23.080 } },
			nono = { { 23.330, 26.285 }, { 26.535, 29.740 } },
			wayout = { { 29.990, 32.165 }, { 32.415, 34.590 } },
			no = { { 34.840, 36.135 }, { 36.385, 37.700 } },
			over = { { 37.950, 40.145 }, { 40.395, 42.660 } },
			lost = { { 42.910, 44.365 }, { 44.615, 46.020 } },
			inhale = { { 46.270, 47.605 }, { 47.855, 48.500 } },
			gasp = { { 48.750, 50.015 }, { 50.265, 50.650 } },
			effort = { { 50.900, 51.515 }, { 51.765, 52.550 } },
			hit = { { 52.800, 53.325 }, { 53.575, 53.930 } },
			phew = { { 54.180, 54.795 } },
			heh = { { 55.045, 55.330 }, { 55.580, 55.905 } },
			shaky = { { 56.155, 57.780 } },
			argh = { { 58.030, 59.135 }, { 59.385, 60.210 } },
			sigh = { { 60.460, 62.445 } },
		},
	},
	Female = {
		Id = "rbxassetid://91510563104817",
		At = {
			here = { { 0.000, 1.585 }, { 1.835, 3.480 } },
			keepup = { { 3.730, 5.425 }, { 5.675, 7.360 } },
			comeon = { { 7.610, 9.915 }, { 10.165, 12.400 } },
			close = { { 12.650, 14.565 }, { 14.815, 16.730 } },
			nottoday = { { 16.980, 18.675 }, { 18.925, 20.610 } },
			whoa = { { 20.860, 22.265 }, { 22.515, 23.910 } },
			nono = { { 24.160, 26.335 }, { 26.585, 28.630 } },
			wayout = { { 28.880, 31.065 }, { 31.315, 33.550 } },
			no = { { 33.800, 35.135 }, { 35.385, 36.860 } },
			over = { { 37.110, 38.865 }, { 39.115, 40.950 } },
			lost = { { 41.200, 42.785 }, { 43.035, 44.580 } },
			inhale = { { 44.830, 45.435 } },
			gasp = { { 45.685, 46.230 }, { 46.480, 47.075 } },
			effort = { { 47.325, 47.920 }, { 48.170, 48.765 } },
			hit = { { 49.015, 49.500 }, { 49.750, 50.315 } },
			phew = { { 50.565, 51.170 } },
			heh = { { 51.420, 52.515 } },
			shaky = { { 52.765, 53.980 } },
			argh = { { 54.230, 54.985 }, { 55.235, 56.090 } },
			sigh = { { 56.340, 58.245 } },
		},
	},
	Other = {
		Id = "rbxassetid://80876628957606",
		At = {
			here = { { 0.000, 1.765 }, { 2.015, 3.670 } },
			keepup = { { 3.920, 5.415 }, { 5.665, 7.200 } },
			comeon = { { 7.450, 9.935 }, { 10.185, 12.920 } },
			close = { { 13.170, 15.115 }, { 15.365, 17.100 } },
			nottoday = { { 17.350, 19.035 }, { 19.285, 20.990 } },
			whoa = { { 21.240, 22.535 }, { 22.785, 24.070 } },
			nono = { { 24.320, 26.455 }, { 26.705, 28.750 } },
			wayout = { { 29.000, 31.135 }, { 31.385, 33.560 } },
			no = { { 33.810, 34.995 }, { 35.245, 36.580 } },
			over = { { 36.830, 38.455 }, { 38.705, 40.330 } },
			lost = { { 40.580, 42.065 }, { 42.315, 43.820 } },
			inhale = { { 44.070, 44.740 }, { 44.990, 45.610 } },
			gasp = { { 45.860, 46.335 }, { 46.585, 47.280 } },
			effort = { { 47.530, 48.045 }, { 48.295, 48.810 } },
			hit = { { 49.060, 49.685 }, { 49.935, 50.540 } },
			phew = { { 50.790, 52.405 } },
			heh = { { 52.655, 53.940 } },
			shaky = { { 54.190, 55.745 } },
			argh = { { 55.995, 56.910 }, { 57.160, 58.015 } },
			sigh = { { 58.265, 59.960 } },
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
local THOUGHT = 2.6 -- how loud a thought is
local WORDS = { here = true, keepup = true, comeon = true, close = true, nottoday = true, whoa = true, nono = true, wayout = true, no = true, over = true, lost = true }
-- These cut in on anything; the rest wait their turn.
local NOW = { hit = 3, argh = 3, over = 3, no = 3, whoa = 2, gasp = 2, nono = 2, lost = 3 }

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
	if self.now then
		self.now:Destroy()
	end
	local s = Instance.new("Sound")
	s.SoundId, s.SoundGroup, s.Volume = sheet.Id, if WORDS[name] then self.mind else self.group, 1
	s.PlaybackRegionsEnabled, s.PlaybackRegion = true, NumberRange.new(from, to)
	s.Parent = s.SoundGroup
	s:Play()
	self.now = s
	if self.duck then -- the band makes room
		self.duck(to - from, WORDS[name] == true)
	end
	task.delay(to - from + 1.5, s.Destroy, s)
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
