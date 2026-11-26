-- Background ambience, crossfaded by where the camera is:
--   * city streets: traffic wash, horns, voices (louder near the plaza),
--   * highway: freeway roar.
-- Both loops play through SoundService.HighwayAudio > Environment, so the settings menu's
-- Environment / Master volumes apply. Sounds: Roblox Creator Store, Pro Sound Effects (free).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local CityLayout = require(ReplicatedStorage.Shared.CityLayout)
local Highway = require(ReplicatedStorage.Shared.Highway)

local CITY_SOUND = "rbxassetid://9112867198" -- city traffic wash, honks, voices (fallback)
-- Generated for this game (ElevenLabs, audio-raw/elevenlabs/city): busy Manhattan day and a
-- quieter night bed with far sirens. Empty = use CITY_SOUND for that time of day.
local CITY_DAY_SOUND = "rbxassetid://119687192517535"
local CITY_NIGHT_SOUND = "rbxassetid://132965319224033"
local NIGHT_VOLUME = 0.8 -- the night bed relative to the day one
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
	local effects = root:FindFirstChild("Environment")
	if not effects then
		effects = Instance.new("SoundGroup")
		effects.Name = "Environment"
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

local cityDay = loop(if CITY_DAY_SOUND ~= "" then CITY_DAY_SOUND else CITY_SOUND)
local cityNight = loop(if CITY_NIGHT_SOUND ~= "" then CITY_NIGHT_SOUND else CITY_SOUND)

-- 0 by day, 1 at night, with an hour-long blend at dusk (19-20) and dawn (5-6).
local Lighting = game:GetService("Lighting")
local function nightness(): number
	local t = Lighting.ClockTime
	if t >= 20 or t < 5 then
		return 1
	elseif t >= 19 then
		return t - 19
	elseif t < 6 then
		return 6 - t
	end
	return 0
end
local highway = loop(HIGHWAY_SOUND)

local function cityWeight(position: Vector3): number
	local lateral, along = CityLayout.ToLocal(position)
	if along < CityLayout.Start - 150 or along > CityLayout.End + 150 then
		return 0
	end
	local westEdge = CityLayout.AvenueX("W", CityLayout.Avenues - 1) - 150
	local eastEdge = CityLayout.AvenueX("E", CityLayout.Avenues - 1) + 150
	if lateral < westEdge or lateral > eastEdge then
		return 0
	end
	if CityLayout.Moved() then
		return 1 -- the city no longer has the highway running through it
	end
	-- Inside the city band: full city sound once off the highway corridor.
	local corridorEast = Highway.GetRoadWidth() / 2 + Highway.ShoulderWidth
	local corridorWest = Highway.GetSouthboundOffset() - corridorEast
	local outside = math.max(lateral - corridorEast, corridorWest - lateral, 0)
	return math.clamp(0.35 + outside / 120, 0, 1)
end

-- Inside the tunnel (Server/Tunnel publishes its range): engines and traffic echo.
local echoing = false
local function updateTunnelEcho(position: Vector3)
	local root = workspace:FindFirstChild("Nafis")
	local tunnel = root and root:FindFirstChild("Tunnel")
	local inside = false
	if tunnel then
		local startAlong, endAlong = tunnel:GetAttribute("Start"), tunnel:GetAttribute("End")
		if type(startAlong) == "number" and type(endAlong) == "number" then
			local along = Highway.GetDistanceAlong(position)
			local lateral = Highway.GetLateralOffset(position)
			inside = along > startAlong
				and along < endAlong
				and lateral > -126
				and lateral < 44
				and position.Y < Highway.Origin.Y + Highway.GetElevation(along) + 24
		end
	end
	if inside ~= echoing then
		echoing = inside
		SoundService.AmbientReverb = if inside then Enum.ReverbType.StoneCorridor else Enum.ReverbType.NoReverb
	end
end

RunService.Heartbeat:Connect(function(dt)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local position = camera.CFrame.Position
	updateTunnelEcho(position)
	local w = cityWeight(position)
	local plaza = math.clamp(1 - math.abs(Highway.GetDistanceAlong(position) - CityLayout.PlazaAlong) / 800, 0, 1)
	local cityTarget = CITY_VOLUME * w * (1 + 0.4 * plaza)
	local highwayTarget = HIGHWAY_VOLUME * (1 - w * 0.8)
	local k = math.clamp(dt / FADE, 0, 1)
	local night = nightness()
	cityDay.Volume += (cityTarget * (1 - night) - cityDay.Volume) * k
	cityNight.Volume += (cityTarget * night * NIGHT_VOLUME - cityNight.Volume) * k
	highway.Volume += (highwayTarget - highway.Volume) * k
end)
