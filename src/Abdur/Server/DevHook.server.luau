--!strict
-- STUDIO PLAY-TESTS ONLY (does nothing on live servers). The command bar gets its own
-- copy of every module, so it can't reach the running Police/Scoring state directly;
-- this hook calls the server's copy instead:
--   ServerStorage.AbdurDevHook:Invoke("SetStars", player, 4)   --> stars (jump straight to a level)
--   ServerStorage.AbdurDevHook:Invoke("AddHeat", player, 120)  --> stars
--   ServerStorage.AbdurDevHook:Invoke("Stars", player)         --> stars
--   ServerStorage.AbdurDevHook:Invoke("Heat", player)          --> heat
--   ServerStorage.AbdurDevHook:Invoke("EndChase", player)      (no bank, no bust)
--   ServerStorage.AbdurDevHook:Invoke("Bank", player)          --> cash
--   ServerStorage.AbdurDevHook:Invoke("RunScore", player)      --> unbanked score
-- Example (command bar, during Play): local p = game.Players:GetPlayers()[1]
--   game.ServerStorage.AbdurDevHook:Invoke("SetStars", p, 5)

local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

if not RunService:IsStudio() then
	return
end

local Police = require(script.Parent:WaitForChild("Police"))
local Scoring = require(script.Parent:WaitForChild("Scoring"))
local Escalation = require(script.Parent:WaitForChild("Escalation"))

local hook = Instance.new("BindableFunction")
hook.Name = "AbdurDevHook"
hook:SetAttribute("Owner", "Abdur")

local commands: { [string]: (Player, ...any) -> any } = {
	SetStars = function(player, stars)
		return Police.SetStars(player, stars)
	end,
	AddHeat = function(player, amount)
		Police.AddHeat(player, amount)
		return Police.GetStars(player)
	end,
	Stars = function(player)
		return Police.GetStars(player)
	end,
	Heat = function(player)
		return Police.GetHeat(player)
	end,
	EndChase = function(player)
		Police.EndChase(player)
		return true
	end,
	Bank = function(player)
		return Scoring.Bank(player)
	end,
	RunScore = function(player)
		return Scoring.GetRunScore(player)
	end,
	-- Max stars and skip the wait: the alien saucer arrives on the next tick.
	Ufo = function(player)
		Police.SetStars(player, math.huge)
		Escalation.SkipToInvasion(player)
		return Police.GetStars(player)
	end,
}

hook.OnInvoke = function(command: string, player: Player, ...: any)
	local fn = commands[command]
	if not fn then
		error(`AbdurDevHook: unknown command {command}`)
	end
	if typeof(player) ~= "Instance" or not player:IsA("Player") then
		error("AbdurDevHook: second argument must be a Player")
	end
	return fn(player, ...)
end

hook.Parent = ServerStorage
