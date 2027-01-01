--!strict
-- Flashes the red/blue light bars (and their glow) on every PoliceCar, and gives chasing
-- police cars a looping siren when Config.Audio.SirenSoundId is set. Client-side only,
-- so it costs no network traffic. Parked roadblock cars flash but stay silent.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Config = require(AbdurShared:WaitForChild("Config"))
local Names = require(AbdurShared:WaitForChild("Names"))
local Settings = require(script.Parent.Settings)

local RED = Color3.fromRGB(255, 30, 30)
local BLUE = Color3.fromRGB(30, 80, 255)
local FLASH_INTERVAL = 0.25
local HEADLIGHT_ON = Color3.fromRGB(255, 250, 230)
local HEADLIGHT_DIM = Color3.fromRGB(90, 88, 80)

local PoliceLights = {}

local function addSiren(car: Instance)
	local audio = Config.Audio
	if audio.SirenSoundId == "" or not car:IsA("Model") or car:GetAttribute(Names.Attributes.Roadblock) then
		return
	end
	local anchor = car.PrimaryPart or car:FindFirstChildWhichIsA("BasePart")
	if not anchor or anchor:FindFirstChild("Siren") then
		return
	end
	local siren = Instance.new("Sound")
	siren.Name = "Siren"
	siren.SoundId = audio.SirenSoundId
	siren.Volume = audio.SirenVolume
	siren.Looped = true
	siren.RollOffMinDistance = audio.SirenRollOffMin
	siren.RollOffMaxDistance = audio.SirenRollOffMax
	siren.SoundGroup = Settings.GetSoundGroup("Siren") -- volume set in the settings menu
	siren.Parent = anchor
	-- Start at a random point so several cars don't wail in perfect sync.
	siren.TimePosition = math.random() * 2
	siren:Play()
end

-- Burning road flares: their light flickers like a real flame (client-side only). The light
-- is only on at night (Lighting attribute IsNight); by day the Neon flame is enough.
local function flickerFlares()
	local random = Random.new()
	while true do
		task.wait(0.07)
		local night = Lighting:GetAttribute("IsNight") == true
		for _, flare in CollectionService:GetTagged(Names.Tags.Flare) do
			local flame = flare:FindFirstChild("Flame") or (flare:IsA("Model") and flare.PrimaryPart)
			local light = flame and flame:FindFirstChild("FlareLight")
			if light and light:IsA("PointLight") then
				light.Enabled = night
				if night then
					light.Brightness = 0.45 + random:NextNumber() * 0.5
					light.Range = 7 + random:NextNumber() * 3
				end
			end
		end
	end
end

-- Blown up or burnt out: bars and siren are dead (headlights: attribute LightsBroken).
local function killLights(car: Instance)
	for _, name in { "StealthLeft", "StealthRight", "LightLeft", "LightRight" } do
		local lamp = car:FindFirstChild(name)
		if lamp and lamp:IsA("BasePart") then
			lamp.Color = Color3.fromRGB(28, 26, 26)
			lamp.Material = Enum.Material.SmoothPlastic
			for _, light in lamp:GetChildren() do
				if light:IsA("Light") then
					light.Enabled = false
				end
			end
		end
	end
	local siren = car:FindFirstChild("Siren", true)
	if siren and siren:IsA("Sound") then
		siren:Stop()
	end
end

function PoliceLights.Start()
	task.spawn(flickerFlares)
	-- Sirens: police models are built on the server and replicate in, so give each one
	-- its sound as it arrives (and any already there).
	CollectionService:GetInstanceAddedSignal(Names.Tags.PoliceCar):Connect(function(car)
		task.defer(addSiren, car) -- let its parts replicate first
	end)
	for _, car in CollectionService:GetTagged(Names.Tags.PoliceCar) do
		addSiren(car)
	end

	task.spawn(function()
		local phase = false
		while true do
			task.wait(FLASH_INTERVAL)
			phase = not phase
			for _, car in CollectionService:GetTagged(Names.Tags.PoliceCar) do
				if car:GetAttribute("Exploded") then
					killLights(car)
					continue
				end
				-- Grille and visor lights (StealthLeft / StealthRight) flash against the roof bar.
				local lowLeft, lowRight = car:FindFirstChild("StealthLeft"), car:FindFirstChild("StealthRight")
				if lowLeft and lowLeft:IsA("BasePart") and lowRight and lowRight:IsA("BasePart") then
					lowLeft.Color = if phase then BLUE else RED
					lowRight.Color = if phase then RED else BLUE
				end
				local left = car:FindFirstChild("LightLeft")
				local right = car:FindFirstChild("LightRight")
				if left and left:IsA("BasePart") and right and right:IsA("BasePart") then
					left.Color = if phase then RED else BLUE
					right.Color = if phase then BLUE else RED
					for _, bar in { left, right } do
						local glow = bar:FindFirstChild("Glow")
						if glow and glow:IsA("PointLight") then
							glow.Color = bar.Color
						end
					end
				end
				-- Wig-wag: chasing cars pulse their headlights with the bar (parked roadblock
				-- cars keep them steady).
				local headlights = car:FindFirstChild("Headlights")
				if headlights and headlights:IsA("BasePart") and not car:GetAttribute(Names.Attributes.Roadblock) then
					headlights.Color = if phase then HEADLIGHT_ON else HEADLIGHT_DIM
				end
			end
		end
	end)
end

return PoliceLights
