--!strict
-- Graphics budget for this client (2026-11-20 performance pass). Client-only.
--
-- "Low" when the player picks it in Settings, or on Auto when the device is a touch-only
-- phone/tablet or Roblox's graphics slider is set to 1-4. Low means fewer real lights
-- (street lamps, headlights, neon pools), no bloom / sun rays / depth of field, shorter light
-- ranges and a smaller crowd. Scripts read Quality.Get() each time they budget (it's a
-- cheap table read) and can listen to Quality.Changed.
--
--   local Quality = require(ReplicatedStorage.Abdur.Quality)
--   local budget = Quality.Get()   -- budget.lamps, budget.carBeams, ...
--   Quality.Changed:Connect(function(budget) ... end)

-- Services are looked up when used, so the pure rule (Quality.Pick) loads under Lune tests.
local function service(name: string): any
	return game:GetService(name)
end

export type Budget = {
	low: boolean,
	lightRadius: number, -- lamps / headlights only light up this close to the camera
	lamps: number, -- street lamp SpotLights lit at once
	carBeams: number, -- headlight SpotLights (your own car always gets one on top)
	cones: number, -- visible headlight cones (Beams)
	tails: number, -- red tail glow PointLights
	signs: number, -- neon sign SurfaceLight pools
	effects: boolean, -- bloom, sun rays, depth of field
	crowd: number, -- pedestrian crowd multiplier
	hangoutRadius: number, -- people at cafes / benches this close to the camera
}

local HIGH: Budget = {
	low = false,
	lightRadius = 380,
	lamps = 32,
	carBeams = 8,
	cones = 14,
	tails = 12,
	signs = 10,
	effects = true,
	crowd = 1,
	hangoutRadius = 150,
}

local LOW: Budget = {
	low = true,
	lightRadius = 240,
	lamps = 10,
	carBeams = 2,
	cones = 6,
	tails = 4,
	signs = 3,
	effects = false,
	crowd = 0.6,
	hangoutRadius = 100,
}

-- LocalPlayer attribute set by Client/Settings: "Auto" (default), "Low" or "High".
local ATTRIBUTE = "AbdurGraphics"
local MODES = { "Auto", "Low", "High" }

local Quality = {}
Quality.Attribute = ATTRIBUTE
Quality.Modes = MODES
Quality.High = HIGH
Quality.Low = LOW

local listeners: { (Budget) -> () } = {}
local current: Budget = HIGH

local function gameSettings(): any
	local ok, settings = pcall(function()
		return UserSettings():GetService("UserGameSettings")
	end)
	return if ok then settings else nil
end

-- Pure rule (unit-tested): which budget for this device and choice.
function Quality.Pick(mode: string?, touchOnly: boolean, savedLevel: number?): Budget
	if mode == "Low" then
		return LOW
	elseif mode == "High" then
		return HIGH
	end
	if touchOnly then
		return LOW
	end
	-- SavedQualityLevel: 0 = Automatic, 1..10 = the slider. 1-4 is a weak PC.
	if savedLevel and savedLevel >= 1 and savedLevel <= 4 then
		return LOW
	end
	return HIGH
end

local function evaluate(): Budget
	local player = service("Players").LocalPlayer
	local mode = player and player:GetAttribute(ATTRIBUTE)
	local touchOnly = service("UserInputService").TouchEnabled and not service("UserInputService").KeyboardEnabled
	local level: number? = nil
	local settings = gameSettings()
	if settings then
		local ok, value = pcall(function()
			return settings.SavedQualityLevel.Value
		end)
		level = if ok then value else nil
	end
	return Quality.Pick(if typeof(mode) == "string" then mode else nil, touchOnly, level)
end

-- Bloom, sun rays and the place's depth of field are local switches (DayNight on the server
-- only changes their strength, never Enabled), so low just turns them off here.
local EFFECTS = { "BloomEffect", "SunRaysEffect", "DepthOfFieldEffect" }
local effectsOff: { [Instance]: boolean } = {}
local function applyEffects(budget: Budget)
	for _, child in service("Lighting"):GetChildren() do
		if table.find(EFFECTS, child.ClassName) then
			local effect = child :: any
			if not budget.effects and effect.Enabled then
				effectsOff[child] = true
				effect.Enabled = false
			elseif budget.effects and effectsOff[child] then
				effectsOff[child] = nil
				effect.Enabled = true
			end
		end
	end
end

local function refresh()
	local budget = evaluate()
	if budget == current then
		return
	end
	current = budget
	applyEffects(budget)
	for _, listener in listeners do
		task.spawn(listener, budget)
	end
end

function Quality.Get(): Budget
	return current
end

Quality.Changed = {
	Connect = function(_self: any, fn: (Budget) -> ())
		table.insert(listeners, fn)
	end,
}

local started = false
-- Idempotent; any client script may call it (Client/Main does, first thing).
function Quality.Start()
	if started then
		return
	end
	started = true
	current = evaluate()
	applyEffects(current)
	local player = service("Players").LocalPlayer
	if player then
		player:GetAttributeChangedSignal(ATTRIBUTE):Connect(refresh)
	end
	service("UserInputService").LastInputTypeChanged:Connect(refresh)
	local settings = gameSettings()
	if settings then
		pcall(function()
			settings:GetPropertyChangedSignal("SavedQualityLevel"):Connect(refresh)
		end)
	end
end

return Quality
