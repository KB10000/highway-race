--!strict
-- The opening has a server of its own (Nafis, 2026-12-24). A brand new player who joins the game is
-- sent on to a private server of this same place, plays the film, the lessons, the chase and picks a
-- first car there, alone, and is then brought back to the main game. That happens once in the life
-- of a save (Settings.SeenTutorial). Server/Prologue decides who goes and when.
--    Travel.Tutorial          this is such a private server
--    Travel.Enabled           moving players works here (never in Studio)
--    Travel.Go(player, "out" | "home", note?)   yields; true = gone, false = could not, they are still here
--    Travel.From(player)      the note they arrived with, or nil
-- On the player: PrologueTravel ("out" | "home") while they are being moved; Client/PrologueTravel
-- draws the screen. Nobody is ever stuck on this: whoever cannot be moved plays on where they are.
-- Studio tests: workspace DevTravel = "ok" | "fail" (pretends), DevTutorialServer = true.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local PlayerData = require(script.Parent.PlayerData)

local STUDIO = RunService:IsStudio()
local TRIES, PATIENCE = 3, if STUDIO then 3 else 30

local Travel = {}
-- A reserved server has an id of its own and no owner (a private server somebody bought has both).
Travel.Tutorial = game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0
	or STUDIO and workspace:GetAttribute("DevTutorialServer") == true
Travel.Enabled = not STUDIO or workspace:GetAttribute("DevTravel") ~= nil

local moving: { [Player]: { failed: Enum.TeleportResult? } } = {}
TeleportService.TeleportInitFailed:Connect(function(player: Player, result: Enum.TeleportResult, message: string)
	local m = moving[player]
	if m and result ~= Enum.TeleportResult.IsTeleporting then
		warn(`[Prologue] moving {player.UserId}: {result.Name} {message}`)
		m.failed = result
	end
end)

local function send(player: Player, options: TeleportOptions)
	if STUDIO then
		local log = workspace:GetAttribute("DevTravelLog") or ""
		local data: any = options:GetTeleportData()
		workspace:SetAttribute("DevTravelLog", `{log}{player.UserId}:{data.Prologue}:{if options.ShouldReserveServer then "new server" else "main game"};`)
		assert(workspace:GetAttribute("DevTravel") ~= "fail", "pretending to fail")
		return
	end
	TeleportService:TeleportAsync(game.PlaceId, { player }, options)
end

function Travel.Go(player: Player, where: string, note: string?): boolean
	if not Travel.Enabled or moving[player] then
		return false
	end
	local m: { failed: Enum.TeleportResult? } = { failed = nil }
	moving[player] = m
	player:SetAttribute("PrologueTravel", where)
	task.wait(0.4) -- their screen first
	PlayerData.SaveNow(player) -- (the last save and the release of the lock follow when they leave)
	for try = 1, TRIES do
		m.failed = nil
		local options = Instance.new("TeleportOptions")
		options.ShouldReserveServer = where == "out"
		options:SetTeleportData({ Prologue = note or where })
		local ok, problem = pcall(send, player, options)
		if ok then
			local began = os.clock()
			while player.Parent and not m.failed and os.clock() - began < PATIENCE do
				task.wait(0.2)
			end
		else
			warn(`[Prologue] moving {player.UserId}: {problem}`)
		end
		if not player.Parent then
			moving[player] = nil
			return true
		end
		if try < TRIES then
			task.wait(if STUDIO then 0.5 else 2 * try)
		end
	end
	moving[player] = nil
	if not player.Parent then
		return true
	end
	player:SetAttribute("PrologueTravel", nil)
	return false
end

function Travel.From(player: Player): string?
	local ok, join = pcall(player.GetJoinData, player)
	local data = ok and join and join.TeleportData
	local note = type(data) == "table" and data.Prologue
	return if type(note) == "string" then note else nil
end

Players.PlayerRemoving:Connect(function(player)
	moving[player] = nil
end)

return Travel
