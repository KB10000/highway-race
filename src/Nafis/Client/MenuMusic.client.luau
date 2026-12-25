--!strict
-- Music for the main menu (Nafis, 2026-12-25): the tutorial's garage piano, and now and then the
-- quiet half of its chase. The same uploaded files (Cinema/Score), nothing new to load for somebody
-- who has just played the tutorial, and after the tutorial the piano simply goes on.
--   Loudness: Settings > Menus (and Master). It stops for PLAY and for a replay of the opening.
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Score = require(script.Parent:WaitForChild("Cinema"):WaitForChild("Score")) :: any

local player = Players.LocalPlayer
local gui = player:WaitForChild("PlayerGui")

-- { tracks and how loud, seconds }. Whole passes of the loops, so a change falls on a bar.
local PARTS: { { tracks: { [string]: number }, seconds: number } } = {
	{ tracks = { garage = 0.3 }, seconds = 96 },
	{ tracks = { pursuit1 = 0.14, pursuit2 = 0.15, pursuit3 = 0.18 }, seconds = 64 },
}
local CROSS = 3 -- seconds one part takes to give way to the next
local IN, OUT = 2.5, 0.6

local sounds: { [string]: Sound } = {}
local playing, fetched = false, false
local part, partEnds = 1, 0

local function wanted(): boolean
	return player:GetAttribute("InMenu") == true
		and player:GetAttribute("Loaded") == true
		and not player:GetAttribute("DeathCameraActive") -- the opening has the screen
		and not player:GetAttribute("PrologueOffer")
		and not player:GetAttribute("PrologueTravel")
		and gui:FindFirstChild("MainMenu") ~= nil
end

local function fade(sound: Sound, volume: number, seconds: number)
	TweenService:Create(sound, TweenInfo.new(seconds, Enum.EasingStyle.Sine), { Volume = volume }):Play()
end

local function get(name: string): Sound?
	local id = Score.Tracks[name]
	if not id or id == "" then
		return nil
	end
	local audio = SoundService:FindFirstChild("HighwayAudio")
	local group = audio and audio:FindFirstChild("Menus")
	if not group or not group:IsA("SoundGroup") then
		return nil -- the mixer is Abdur's Settings; without it nobody could turn this down
	end
	local sound = sounds[name]
	if not sound then
		sound = Instance.new("Sound")
		sound.Name, sound.SoundId, sound.Looped, sound.Volume = "MenuMusic_" .. name, id, true, 0
		sound.SoundGroup, sound.Parent = group, SoundService
		sounds[name] = sound
	end
	return sound
end

local function hush(seconds: number, only: { [string]: number }?)
	for name, sound in sounds do
		if only and not only[name] then
			continue
		end
		fade(sound, 0, seconds)
		task.delay(seconds + 0.05, function()
			if sound.Volume < 0.005 then
				sound:Stop()
			end
		end)
	end
end

local function start(index: number, seconds: number, from: number): boolean
	local list: { [Sound]: number } = {}
	for name, volume in PARTS[index].tracks do
		local sound = get(name)
		if not sound then
			return false
		end
		list[sound] = volume
	end
	for sound in list do
		if not sound.IsLoaded and index > 1 then
			return false -- layers that load one after the other also start one after the other (0.2 s apart)
		end
	end
	for sound, volume in list do
		sound:Stop()
		sound.TimePosition = from
		sound:Play()
		fade(sound, volume, seconds)
	end
	part, partEnds = index, os.clock() + PARTS[index].seconds - from
	return true
end

while true do
	task.wait(0.2)
	local want = wanted()
	if want and not playing then
		-- The garage of the tutorial is still fading out: pick the same piano up where it is.
		local film = SoundService:FindFirstChild("CinemaScore")
		local before = film and film:FindFirstChild("garage")
		local from = if before and before:IsA("Sound") and before.IsPlaying then before.TimePosition else 0
		playing = start(1, IN, from)
		if playing and not fetched then
			fetched = true
			task.spawn(function()
				local list = {}
				for _, p in PARTS do
					for name in p.tracks do
						table.insert(list, get(name) :: any)
					end
				end
				pcall(ContentProvider.PreloadAsync, ContentProvider, list)
			end)
		end
	elseif not want and playing then
		playing = false
		hush(OUT)
	elseif playing and os.clock() > partEnds - CROSS then
		local before = part
		if start(part % #PARTS + 1, CROSS, 0) then
			hush(CROSS, PARTS[before].tracks)
		else
			partEnds += 48 -- not loaded yet: the same again
		end
	end
end
