--!strict
-- DEV ONLY (Studio playtests of the dev place). The command bar gets its own copy of
-- every module, so it can't reach the running Police/Scoring state directly; this hook
-- calls them from the server's copy instead:
--   ServerStorage.AbdurDevHook:Invoke("AddHeat", player, amount)
--   ServerStorage.AbdurDevHook:Invoke("Stars", player)        --> number
--   ServerStorage.AbdurDevHook:Invoke("EndChase", player)
--   ServerStorage.AbdurDevHook:Invoke("Bank", player)         --> cash
--   ServerStorage.AbdurDevHook:Invoke("RunScore", player)     --> number

local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

if not RunService:IsStudio() then
	return
end

local abdurServer = ServerScriptService:WaitForChild("Abdur")
local Police = require(abdurServer:WaitForChild("Police"))
local Scoring = require(abdurServer:WaitForChild("Scoring"))

local hook = Instance.new("BindableFunction")
hook.Name = "AbdurDevHook"
hook:SetAttribute("Owner", "Abdur")

local commands: { [string]: (Player, ...any) -> any } = {
	AddHeat = function(player, amount)
		Police.AddHeat(player, amount)
		return Police.GetStars(player)
	end,
	Stars = function(player)
		return Police.GetStars(player)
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
}

hook.OnInvoke = function(command: string, player: Player, ...: any)
	local fn = commands[command]
	if not fn then
		error(`AbdurDevHook: unknown command {command}`)
	end
	return fn(player, ...)
end

hook.Parent = ServerStorage
