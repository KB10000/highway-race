-- Background ambience, crossfaded by where the camera is:
--   * city streets: traffic wash, horns, voices (louder near the plaza),
--   * highway: freeway roar.
-- Both loops play through SoundService.HighwayAudio > Effects, so the settings menu's
-- Effects / Master volumes apply. Sounds: Roblox Creator Store, Pro Sound Effects (free).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local CityLayout = require(ReplicatedStorage.Shared.CityLayout)
local Highway = require(ReplicatedStorage.Shared.Highway)

local CITY_SOUND = "rbxassetid://9112867198" -- city traffic wash, honks, voices
local HIGHWAY_SOUND = "rbxassetid://9112784654" -- freeway traffic
local CITY_VOLUME = 0.55
local HIGHWAY_VOLUME = 0.35
local FADE = 1.5 -- seconds to crossfade

local function group(): SoundGroup
	local root = SoundService:FindFirstChild("HighwayAudio")
	if not root then
		root = Instance.new("SoundGroup")
		root.Name = "HighwayAudio"
		root.Parent = SoundService
	end
	local effects = root:FindFirstChild("Effects")
	if not effects then
		effects = Instance.new("SoundGroup")
		effects.Name = "Effects"
		effects.Parent = root
	end
	return effects :: SoundGroup
end

local function loop(id: string): Sound
	local sound = Instance.new("Sound")
	sound.SoundId = id
	sound.Looped = true
	sound.Volume = 0
	sound.SoundGroup = group()
	sound.Parent = SoundService
	sound:Play()
	return sound
end

local city = loop(CITY_SOUND)
local highway = loop(HIGHWAY_SOUND)

local function cityWeight(position: Vector3): number
	local along = Highway.GetDistanceAlong(position)
	if along < CityLayout.Start - 150 or along > CityLayout.End + 150 then
		return 0
	end
	-- Inside the city band: full city sound once off the highway corridor.
	local lateral = Highway.GetLateralOffset(position)
	local corridorEast = Highway.GetRoadWidth() / 2 + Highway.ShoulderWidth
	local corridorWest = Highway.GetSouthboundOffset() - corridorEast
	local outside = math.max(lateral - corridorEast, corridorWest - lateral, 0)
	return math.clamp(0.35 + outside / 120, 0, 1)
end

RunService.Heartbeat:Connect(function(dt)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local position = camera.CFrame.Position
	local w = cityWeight(position)
	local plaza = math.clamp(1 - math.abs(Highway.GetDistanceAlong(position) - CityLayout.PlazaAlong) / 800, 0, 1)
	local cityTarget = CITY_VOLUME * w * (1 + 0.4 * plaza)
	local highwayTarget = HIGHWAY_VOLUME * (1 - w * 0.8)
	local k = math.clamp(dt / FADE, 0, 1)
	city.Volume += (cityTarget - city.Volume) * k
	highway.Volume += (highwayTarget - highway.Volume) * k
end)
