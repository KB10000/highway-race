--!strict
-- City ambience near the camera (Config.CityAudio, licensed audio by Nafis):
--   Clubs (night only): music from the doorway (House / HipHop alternating by the club's
--     Index), muffled bass-only through the walls; it opens up for ~2 s whenever someone
--     walks in or out (CityAudio.DoorUsed, called by Client/CityLife). Queue crowd at the rope.
--   Cafes (day + evening): terrace chatter, and quiet jazz from the doorway.
-- Only places within PLAY_RADIUS get sounds; an empty id in the config skips that sound.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Abdur"):WaitForChild("Config"))
local Settings = require(script.Parent.Settings)

local CityAudio = {}

local PLAY_RADIUS = 220
local STOP_RADIUS = 260
local MUFFLED = { LowGain = 4, MidGain = -18, HighGain = -30 }
local OPEN = { LowGain = 0, MidGain = 0, HighGain = 0 }
local OPEN_SECONDS = 2

type Place = {
	model: Model,
	kind: string,
	sounds: { Sound },
	music: Sound?,
	eq: EqualizerSoundEffect?,
	door: Attachment?,
	openUntil: number,
	neon: { BasePart }, -- club NeonFrame / NeonTrim parts (flicker at night)
}

local places: { [Model]: Place } = {}

local function ids(): { [string]: string }
	return (Config :: any).CityAudio or {}
end

local function spot(model: Model, name: string): Attachment?
	for _, d in model:GetDescendants() do
		if d:IsA("Attachment") and d.Name == name then
			return d
		end
	end
	return nil
end

local function makeSound(parent: Instance, id: string, volume: number, minDistance: number, maxDistance: number): Sound
	local sound = Instance.new("Sound")
	sound.SoundId = id
	sound.Looped = true
	sound.Volume = volume
	sound.RollOffMinDistance = minDistance
	sound.RollOffMaxDistance = maxDistance
	sound.SoundGroup = Settings.GetSoundGroup("Environment")
	sound.Parent = parent
	return sound
end

local function active(kind: string): boolean
	local t = Lighting.ClockTime
	if kind == "Club" then
		return t >= 20 or t < 4
	end
	return t >= 7 and t < 23 -- cafes: day and evening
end

local function findNeon(model: Model): { BasePart }
	local found = {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and (part.Name == "NeonFrame" or part.Name == "NeonTrim") then
			table.insert(found, part)
		end
	end
	return found
end

local function build(model: Model, kind: string): Place
	local place: Place = { model = model, kind = kind, sounds = {}, openUntil = 0, neon = findNeon(model) }
	local list = ids()
	local door = spot(model, "Door")
	place.door = door
	if kind == "Club" then
		local index = model:GetAttribute("Index")
		local odd = typeof(index) ~= "number" or index % 2 == 1
		local musicId = if odd then list.ClubHouse else list.ClubHipHop
		if door and musicId and musicId ~= "" then
			local music = makeSound(door, musicId, 1.1, 20, 140)
			local eq = Instance.new("EqualizerSoundEffect")
			eq.LowGain, eq.MidGain, eq.HighGain = MUFFLED.LowGain, MUFFLED.MidGain, MUFFLED.HighGain
			eq.Parent = music
			place.music, place.eq = music, eq
			table.insert(place.sounds, music)
		end
		local rope = spot(model, "Queue")
		if rope and list.ClubQueueCrowd and list.ClubQueueCrowd ~= "" then
			table.insert(place.sounds, makeSound(rope, list.ClubQueueCrowd, 0.5, 10, 70))
		end
	else
		local seat = spot(model, "Seat")
		if seat and list.CafeAmbience and list.CafeAmbience ~= "" then
			table.insert(place.sounds, makeSound(seat, list.CafeAmbience, 0.6, 10, 80))
		end
		if door and list.CafeJazz and list.CafeJazz ~= "" then
			table.insert(place.sounds, makeSound(door, list.CafeJazz, 0.25, 8, 60))
		end
	end
	return place
end

local function destroy(place: Place)
	for _, sound in place.sounds do
		sound:Destroy()
	end
end

-- Someone walked through `door`: open up the club's sound for a moment.
function CityAudio.DoorUsed(door: Attachment)
	for _, place in places do
		if place.door == door and place.eq then
			place.openUntil = os.clock() + OPEN_SECONDS
			TweenService:Create(place.eq, TweenInfo.new(0.25), OPEN):Play()
		end
	end
end

function CityAudio.Start()
	local timer = 0
	RunService.Heartbeat:Connect(function(dt)
		timer += dt
		if timer < 0.5 then
			return
		end
		timer = 0
		local abdur = workspace:FindFirstChild("Abdur")
		local cityLife = abdur and abdur:FindFirstChild("CityLife")
		local camera = workspace.CurrentCamera
		if not cityLife or not camera then
			return
		end
		local focus = camera.Focus.Position
		local now = os.clock()

		for model, place in places do
			local far = not model.Parent or (model:GetPivot().Position - focus).Magnitude > STOP_RADIUS
			if far then
				destroy(place)
				places[model] = nil
			else
				local on = active(place.kind)
				for _, sound in place.sounds do
					if on and not sound.IsPlaying then
						sound:Play()
					elseif not on and sound.IsPlaying then
						sound:Stop()
					end
				end
				-- Tired neon: now and then a club sign stutters off and on (night only).
				-- StreamingEnabled: the sign may stream in after the place was built.
				if on and place.kind == "Club" and #place.neon == 0 then
					place.neon = findNeon(model)
				end
				if on and #place.neon > 0 and math.random() < 0.04 then
					local part = place.neon[math.random(1, #place.neon)]
					-- One slow dim and back (2026-11-24, photosensitivity): the old 0.06 s
					-- off / 0.08 s on bursts flickered at ~7 Hz.
					task.spawn(function()
						part.LocalTransparencyModifier = 0.45
						task.wait(0.35)
						part.LocalTransparencyModifier = 0
					end)
				end
				if place.eq and place.openUntil > 0 and now > place.openUntil then
					place.openUntil = 0
					TweenService:Create(place.eq, TweenInfo.new(0.6), MUFFLED):Play()
				end
			end
		end

		for _, model in cityLife:GetChildren() do
			local kind = model:GetAttribute("CityLife")
			if
				model:IsA("Model")
				and (kind == "Club" or kind == "Cafe")
				and not places[model]
				and (model:GetPivot().Position - focus).Magnitude <= PLAY_RADIUS
			then
				places[model] = build(model, kind :: string)
			end
		end
	end)
end

return CityAudio
