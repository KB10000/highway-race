-- Loads the game's own stage files outside Studio.
local fs, luau, roblox = require("@lune/fs"), require("@lune/luau"), require("@lune/roblox")
local DIR = "src/Nafis/First/"
local V2, V3 = roblox.Vector2, roblox.Vector3
local cache, load = {}, nil
local script = { Parent = { WaitForChild = function(_, name) return name end } }
local game = { GetService = function() return { FindFirstChild = function() return nil end } end }
load = function(name)
	if name == "StageEffects" or name == "StageDriver" then return { BLOB = "" } end
	if not cache[name] then
		cache[name] = luau.load(fs.readFile(DIR .. name .. ".luau"), { debugName = name, environment = {
			script = script, game = game, require = load, Vector3 = V3, Vector2 = V2, CFrame = roblox.CFrame, Color3 = roblox.Color3, Enum = roblox.Enum,
			math = math, table = table, string = string, setmetatable = setmetatable, pairs = pairs, ipairs = ipairs, type = type, tostring = tostring, pcall = pcall, warn = print,
		} })()
	end
	return cache[name]
end
return { Stage = load("Stage"), Frame = load("StageFrame"), Scenes = load("StageScenes"), Moves = load("StageMoves"), V2 = V2, V3 = V3 }
