--!strict
-- What a player sees while Server/PrologueTravel moves them between the main game and the opening's own
-- server: on the way out the loading screen simply stays, on the way home the title on black. Both go
-- along through the teleport.
local Players = game:GetService("Players")
local TeleportService = game:GetService("TeleportService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local cover: ScreenGui? = nil

local function make(text: string): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.IgnoreGuiInset, gui.ResetOnSpawn, gui.DisplayOrder = "PrologueTravel", true, false, 200
	local black = Instance.new("CanvasGroup")
	black.Size, black.BackgroundColor3, black.BorderSizePixel, black.Parent = UDim2.fromScale(1, 1), Color3.new(), 0, gui
	local function line(words: string, y: number, high: number, weight: Enum.FontWeight, color: Color3)
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency, l.AnchorPoint, l.Position, l.Size = 1, Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, y), UDim2.fromScale(0.8, high)
		l.FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", weight, Enum.FontStyle.Italic)
		l.Text, l.TextColor3, l.TextScaled, l.Parent = words, color, true, black
	end
	line("UNTITLED HIGHWAY", 0.47, 0.085, Enum.FontWeight.ExtraBold, Color3.new(1, 1, 1))
	line(text, 0.56, 0.032, Enum.FontWeight.Medium, Color3.fromRGB(196, 204, 218))
	return gui
end

local function refresh()
	local where = player:GetAttribute("PrologueTravel")
	if not where then
		if cover then
			local old = cover
			cover = nil
			local black = old:FindFirstChildOfClass("CanvasGroup")
			if black then
				TweenService:Create(black, TweenInfo.new(0.6), { GroupTransparency = 1 }):Play()
			end
			task.delay(0.7, old.Destroy, old)
		end
		return
	end
	local loading = playerGui:FindFirstChild("LoadingScreen")
	if where == "out" and loading and not player:GetAttribute("Loaded") then
		local copy = loading:Clone()
		local back = copy:FindFirstChildOfClass("Frame")
		if back then
			back.BackgroundTransparency = 0 -- its pictures (LoadingScenes) stay behind
		end
		pcall(TeleportService.SetTeleportGui, TeleportService, copy)
		return
	end
	if not cover then
		local gui = make(if where == "home" then "The city is yours." else "One moment.")
		gui.Parent = playerGui
		cover = gui
		pcall(TeleportService.SetTeleportGui, TeleportService, gui:Clone())
	end
end
player:GetAttributeChangedSignal("PrologueTravel"):Connect(refresh)
player:GetAttributeChangedSignal("Loaded"):Connect(refresh)
refresh()
