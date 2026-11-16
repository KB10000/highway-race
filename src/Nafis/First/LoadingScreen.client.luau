--!strict
-- Loading screen (ReplicatedFirst, runs before anything else): replaces Roblox's default
-- one, preloads the game's models and sounds with a progress bar and rotating tips, then
-- fades out and sets the LocalPlayer attribute "Loaded" so Client/MainMenu can take over.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
ReplicatedFirst:RemoveDefaultLoadingScreen()

local BG = Color3.fromRGB(10, 12, 18)
local ACCENT = Color3.fromRGB(255, 70, 90)
local TIPS = {
	"Cut close past traffic for NEAR MISS points.",
	"Hold Shift through a bend to drift.",
	"Space pulls the handbrake for tight turns.",
	"Hold N for nitro. Near misses and drifts refill it.",
	"Smash lamp posts and hit the yellow ramps on the shoulder.",
	"Lose the cops by getting out of sight.",
	"Hit a fuel pump. Then keep driving.",
}

local gui = Instance.new("ScreenGui")
gui.Name = "LoadingScreen"
gui.IgnoreGuiInset = true
gui.DisplayOrder = 100
gui.ResetOnSpawn = false

local back = Instance.new("Frame")
back.Size = UDim2.fromScale(1, 1)
back.BackgroundColor3 = BG
back.BorderSizePixel = 0
back.Parent = gui
local gradient = Instance.new("UIGradient")
gradient.Color = ColorSequence.new(Color3.fromRGB(28, 20, 40), BG)
gradient.Rotation = 90
gradient.Parent = back

local function label(text: string, size: UDim2, position: UDim2, font: Enum.Font, color: Color3): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = size
	l.Position = position
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Font = font
	l.Text = text
	l.TextColor3 = color
	l.TextScaled = true
	l.Parent = back
	return l
end

local title = label(
	"UNTITLED HIGHWAY",
	UDim2.fromScale(0.7, 0.12),
	UDim2.fromScale(0.5, 0.4),
	Enum.Font.GothamBlack,
	Color3.new(1, 1, 1)
)
local stroke = Instance.new("UIStroke")
stroke.Color = ACCENT
stroke.Thickness = 2
stroke.Parent = title
local tip = label(
	TIPS[1],
	UDim2.fromScale(0.6, 0.035),
	UDim2.fromScale(0.5, 0.62),
	Enum.Font.GothamMedium,
	Color3.fromRGB(190, 195, 210)
)
local status = label(
	"Loading...",
	UDim2.fromScale(0.3, 0.025),
	UDim2.fromScale(0.5, 0.7),
	Enum.Font.Gotham,
	Color3.fromRGB(130, 135, 150)
)

local track = Instance.new("Frame")
track.AnchorPoint = Vector2.new(0.5, 0.5)
track.Position = UDim2.fromScale(0.5, 0.55)
track.Size = UDim2.fromScale(0.42, 0.012)
track.BackgroundColor3 = Color3.fromRGB(40, 42, 52)
track.BorderSizePixel = 0
track.Parent = back
local trackCorner = Instance.new("UICorner")
trackCorner.CornerRadius = UDim.new(1, 0)
trackCorner.Parent = track
local fill = Instance.new("Frame")
fill.Size = UDim2.fromScale(0, 1)
fill.BackgroundColor3 = ACCENT
fill.BorderSizePixel = 0
fill.Parent = track
local fillCorner = Instance.new("UICorner")
fillCorner.CornerRadius = UDim.new(1, 0)
fillCorner.Parent = fill

gui.Parent = player:WaitForChild("PlayerGui")

local tipIndex = 1
task.spawn(function()
	while gui.Parent do
		task.wait(3.5)
		tipIndex = tipIndex % #TIPS + 1
		tip.Text = TIPS[tipIndex]
	end
end)

local function setProgress(fraction: number)
	TweenService:Create(fill, TweenInfo.new(0.25), { Size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1) }):Play()
	status.Text = `Loading {math.floor(fraction * 100)}%`
end

if not game:IsLoaded() then
	game.Loaded:Wait()
end
setProgress(0.1)

-- Preload the game's own assets (models, sounds) in chunks so the bar moves.
local assets = game:GetService("ReplicatedStorage"):WaitForChild("Assets", 15)
local list: { Instance } = {}
if assets then
	for _, d in assets:GetDescendants() do
		if d:IsA("MeshPart") or d:IsA("Sound") or d:IsA("Decal") or d:IsA("Texture") then
			table.insert(list, d)
		end
	end
end
-- The recorded engine sets and flame shots (CarConfig.EngineSamples) live only as ids,
-- so preload them through throwaway Sound objects: no "Timeout" on the first rev.
local nafisShared = game:GetService("ReplicatedStorage"):WaitForChild("Nafis", 15)
local configModule = nafisShared and nafisShared:WaitForChild("CarConfig", 15)
if configModule and configModule:IsA("ModuleScript") then
	local ok, CarConfig = pcall(require, configModule)
	if ok then
		local function addId(id: any)
			if type(id) == "string" and id ~= "" then
				local sound = Instance.new("Sound")
				sound.SoundId = id
				table.insert(list, sound)
			end
		end
		for _, set in CarConfig.EngineSamples do
			for _, value in set do
				if type(value) == "table" then
					for _, id in value do
						addId(id)
					end
				else
					addId(value)
				end
			end
		end
		for _, id in CarConfig.FlameShot do
			addId(id)
		end
		-- Crash / screech / wind / horn / siren takes (CarConfig.DrivingSounds).
		for _, value in CarConfig.DrivingSounds or {} do
			if type(value) == "table" then
				for _, id in value do
					addId(id)
				end
			else
				addId(value)
			end
		end
	end
end
-- Recorded police lines (Shared/PoliceVoices): the first megaphone call lands on time.
local sharedFolder = game:GetService("ReplicatedStorage"):FindFirstChild("Shared")
local voices = sharedFolder and sharedFolder:FindFirstChild("PoliceVoices")
if voices and voices:IsA("ModuleScript") then
	local ok, PoliceVoices = pcall(require, voices)
	if ok then
		for _, id in PoliceVoices.Lines do
			local sound = Instance.new("Sound")
			sound.SoundId = id
			table.insert(list, sound)
		end
	end
end
local CHUNK = 20
local CHUNK_TIMEOUT = 4
local TOTAL_TIMEOUT = 25
local preloadStart = os.clock()
local done = 0
for i = 1, #list, CHUNK do
	local chunk = table.move(list, i, math.min(i + CHUNK - 1, #list), 1, {})
	-- An asset the account can't load (e.g. private audio in a collaborator's Studio) makes
	-- PreloadAsync hang until it times out, so each chunk gets at most CHUNK_TIMEOUT seconds
	-- and the whole preload at most TOTAL_TIMEOUT: loading never sticks on one bad asset.
	local finished = false
	task.spawn(function()
		pcall(ContentProvider.PreloadAsync, ContentProvider, chunk)
		finished = true
	end)
	local started = os.clock()
	while not finished and os.clock() - started < CHUNK_TIMEOUT do
		task.wait(0.1)
	end
	done += #chunk
	if os.clock() - preloadStart > TOTAL_TIMEOUT then
		break
	end
	setProgress(0.1 + 0.85 * done / math.max(#list, 1))
end
setProgress(1)
task.wait(0.4)

player:SetAttribute("Loaded", true)
local fade = TweenInfo.new(0.6)
TweenService:Create(back, fade, { BackgroundTransparency = 1 }):Play()
for _, d in back:GetDescendants() do
	if d:IsA("TextLabel") then
		TweenService:Create(d, fade, { TextTransparency = 1 }):Play()
	elseif d:IsA("UIStroke") then
		TweenService:Create(d, fade, { Transparency = 1 }):Play()
	elseif d:IsA("Frame") then
		TweenService:Create(d, fade, { BackgroundTransparency = 1 }):Play()
	end
end
task.wait(0.7)
gui:Destroy()
