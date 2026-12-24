--!strict
-- The driver's voice: breaths, grunts and a few words under their breath, a man's or a woman's.
-- It speaks because the acting asked for it (RigDriver.heard), so sound and body always agree, and it
-- keeps quiet more often than not. Roblox does not tell a game who is playing, so the avatar decides
-- to begin with and the player can change it on the screen (DriverVoice: "Male", "Female", "Off").
-- Our own recordings, made with ElevenLabs (audio-lab/driver_voice).
local MarketplaceService = game:GetService("MarketplaceService")

local Voice = {}
Voice.__index = Voice

Voice.Kinds = { "Male", "Female", "Off" }
Voice.Sheets = { -- "" = not uploaded yet: silent
	Male = {
		Id = "",
		At = {
			here = { { 0.000, 0.875 }, { 1.125, 2.030 } },
			keepup = { { 2.280, 3.035 }, { 3.285, 4.050 } },
			comeon = { { 4.300, 5.815 }, { 6.065, 7.490 } },
			close = { { 7.740, 8.735 }, { 8.985, 9.950 } },
			nottoday = { { 10.200, 11.145 }, { 11.395, 12.310 } },
			whoa = { { 12.560, 13.105 }, { 13.355, 13.940 } },
			nono = { { 14.190, 15.445 }, { 15.695, 17.000 } },
			wayout = { { 17.250, 18.595 }, { 18.845, 20.230 } },
			no = { { 20.480, 20.935 }, { 21.185, 21.640 } },
			over = { { 21.890, 22.665 }, { 22.915, 23.690 } },
			lost = { { 23.940, 24.645 }, { 24.895, 25.640 } },
			inhale = { { 25.890, 26.475 } },
			gasp = { { 26.725, 27.240 }, { 27.490, 27.935 } },
			effort = { { 28.185, 28.610 }, { 28.860, 29.405 } },
			hit = { { 29.655, 30.060 }, { 30.310, 30.745 } },
			phew = { { 30.995, 32.570 } },
			heh = { { 32.820, 34.085 } },
			shaky = { { 34.335, 35.700 } },
			argh = { { 35.950, 36.845 }, { 37.095, 38.010 } },
			sigh = { { 38.260, 39.835 } },
		},
	},
	Female = {
		Id = "",
		At = {
			here = { { 0.000, 0.885 }, { 1.135, 2.080 } },
			keepup = { { 2.330, 3.325 }, { 3.575, 4.560 } },
			comeon = { { 4.810, 6.415 }, { 6.665, 8.200 } },
			close = { { 8.450, 9.665 }, { 9.915, 11.130 } },
			nottoday = { { 11.380, 12.375 }, { 12.625, 13.610 } },
			whoa = { { 13.860, 14.565 }, { 14.815, 15.510 } },
			nono = { { 15.760, 17.235 }, { 17.485, 18.830 } },
			wayout = { { 19.080, 20.565 }, { 20.815, 22.350 } },
			no = { { 22.600, 23.235 }, { 23.485, 24.260 } },
			over = { { 24.510, 25.565 }, { 25.815, 26.950 } },
			lost = { { 27.200, 28.085 }, { 28.335, 29.180 } },
			inhale = { { 29.430, 30.035 } },
			gasp = { { 30.285, 30.830 }, { 31.080, 31.675 } },
			effort = { { 31.925, 32.520 }, { 32.770, 33.365 } },
			hit = { { 33.615, 34.100 }, { 34.350, 34.915 } },
			phew = { { 35.165, 35.770 } },
			heh = { { 36.020, 37.115 } },
			shaky = { { 37.365, 38.580 } },
			argh = { { 38.830, 39.585 }, { 39.835, 40.690 } },
			sigh = { { 40.940, 42.845 } },
		},
	},
} :: { [string]: { Id: string, At: { [string]: { { number } } } } }

-- What each piece of acting may sound like: { sound, chance, nerve from, nerve to }. First that fits.
local SAYS: { [string]: { { any } } } = {
	mirror = { { "keepup", 0.5, 0, 0.25 }, { "comeon", 0.2, 0.4, 0.8 }, { "shaky", 0.25, 0.5, 1 } },
	glance = { { "inhale", 0.35, 0.35, 1 } },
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
local WORDS = { here = true, keepup = true, comeon = true, close = true, nottoday = true, whoa = true, nono = true, wayout = true, no = true, over = true, lost = true }
-- These cut in on anything; the rest wait their turn.
local NOW = { hit = 3, argh = 3, over = 3, no = 3, whoa = 2, gasp = 2, nono = 2, lost = 3 }

function Voice.new(group: Instance, player: Player)
	local own = Instance.new("SoundGroup")
	own.Name, own.Volume, own.Parent = "Driver", 1, group
	local eq = Instance.new("EqualizerSoundEffect")
	eq.LowGain, eq.MidGain, eq.HighGain, eq.Parent = -2, 1.5, 0, own
	local self = setmetatable({
		group = own, eq = eq, player = player, now = nil, rank = 0, untilT = 0, nextT = 0, nextWord = 0, said = {}, last = {}, scene = false,
	}, Voice) :: any
	local kind = player:GetAttribute("DriverVoice")
	if not table.find(Voice.Kinds, kind) then
		player:SetAttribute("DriverVoice", "Male")
		task.spawn(function()
			local guess = Voice.Guess(player)
			if guess and player:GetAttribute("DriverVoicePicked") ~= true then
				player:SetAttribute("DriverVoice", guess)
			end
		end)
	end
	return self
end

-- The names of what the avatar wears usually say it ("... Woman - Torso", "Boy's hair").
function Voice.Guess(player: Player): string?
	local character = player.Character
	local human = character and character:FindFirstChildOfClass("Humanoid")
	local ok, wears = pcall(function()
		return (human :: Humanoid):GetAppliedDescription()
	end)
	if not ok or not wears then
		return nil
	end
	local ids = { wears.Torso, wears.Head, wears.LeftLeg, wears.Face }
	for _, id in string.split(wears.HairAccessory, ",") do
		table.insert(ids, tonumber(id) or 0)
	end
	local votes, waiting = 0, 0
	for _, id in ids do
		if id ~= 0 then
			waiting += 1
			task.spawn(function()
				local found, info = pcall(MarketplaceService.GetProductInfoAsync, MarketplaceService, id, Enum.InfoType.Asset)
				if found and info and typeof(info.Name) == "string" then
					votes += Voice.Reads(info.Name)
				end
				waiting -= 1
			end)
		end
	end
	local began = os.clock()
	while waiting > 0 and os.clock() - began < 6 do
		task.wait(0.1)
	end
	return if votes > 0 then "Female" elseif votes < 0 then "Male" else nil
end

function Voice.Reads(name: string): number -- 1 a woman's, -1 a man's, 0 doesn't say
	local text = " " .. name:lower():gsub("[^%a]+", " ") .. " "
	for _, w in { "woman", "women", "womans", "womens", "girl", "girls", "female", "lady", "ladies", "she", "her", "queen", "princess", "ponytail", "pigtails" } do
		if text:find(` {w} `, 1, true) then
			return 1
		end
	end
	for _, w in { "man", "men", "mans", "mens", "boy", "boys", "male", "guy", "dude", "he", "his", "king", "beard" } do
		if text:find(` {w} `, 1, true) then
			return -1
		end
	end
	return 0
end

function Voice.Next(player: Player): string
	local at = table.find(Voice.Kinds, player:GetAttribute("DriverVoice")) or 1
	local kind = Voice.Kinds[at % #Voice.Kinds + 1]
	player:SetAttribute("DriverVoicePicked", true)
	player:SetAttribute("DriverVoice", kind)
	return kind
end

-- A piece of acting has begun.
function Voice:Heard(clip: string, strength: number, nerve: number)
	for _, s in SAYS[clip] or {} do
		if nerve >= s[3] and nerve <= s[4] and math.random() < (if self.scene then 1 else s[2] * (0.5 + 0.5 * math.min(strength, 1))) then
			if self:Say(s[1]) then
				return
			end
		end
	end
end

function Voice:Say(name: string): boolean
	local sheet = Voice.Sheets[self.player:GetAttribute("DriverVoice")]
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
		self.said[name], self.nextWord = now, now + 7
	end
	local take = math.random(#takes)
	if take == self.last[name] then
		take = take % #takes + 1
	end
	self.last[name] = take
	local from, to = takes[take][1], takes[take][2]
	self.rank, self.untilT, self.nextT = rank, now + to - from, now + to - from + 1.6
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
	s.SoundId, s.SoundGroup, s.Volume = sheet.Id, self.group, 1
	s.PlaybackRegionsEnabled, s.PlaybackRegion = true, NumberRange.new(from, to)
	s.Parent = self.group
	s:Play()
	self.now = s
	if self.duck then -- the band makes room
		self.duck(to - from)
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
end

return Voice
