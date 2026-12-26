--!strict
-- A speed camera clocked you (Server/SpeedCams): two quick pops of light by the road, and a small
-- card at the right edge with your speed and your best there. The full board is in Career.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local AbdurShared = ReplicatedStorage:WaitForChild("Abdur")
local Cams = require(AbdurShared:WaitForChild("SpeedCams"))
local Quality = require(AbdurShared:WaitForChild("Quality"))
local Contract = require(ReplicatedStorage:WaitForChild("Shared").Contract)
local ArcadeKit = require(script.Parent.ArcadeKit)
local UiKit = require(script.Parent.UiKit)

local SHOWN = 2.6 -- seconds
local W, H = 236, 78
local UP = 0.13 -- between the help buttons and the menu buttons
local MUTED = Color3.fromRGB(181, 175, 210)

local SpeedCam = {}

function SpeedCam.Start()
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "AbdurSpeedCam"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 6
	gui:SetAttribute("Owner", "Abdur")
	UiKit.HideInMenu(gui)
	UiKit.HideWhenBusy(gui)

	local card = ArcadeKit.Frame({
		Name = "Card",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, W + 20, UP, 0),
		Size = UDim2.fromOffset(W, H),
		BackgroundColor3 = Color3.fromRGB(13, 11, 26),
		BackgroundTransparency = 0.12,
		Visible = false,
		Parent = gui,
	})
	ArcadeKit.Slant(card, 14, true, false, H)
	local scale = Instance.new("UIScale")
	scale.Scale = if UiKit.IsCompact() then 0.72 else 1
	scale.Parent = card
	local function line(y: number, height: number, font: Font): TextLabel
		return ArcadeKit.Label({
			Position = UDim2.fromOffset(34, y),
			Size = UDim2.fromOffset(W - 48, height),
			FontFace = font,
			TextScaled = false,
			TextSize = height,
			TextXAlignment = Enum.TextXAlignment.Right,
			ZIndex = 3,
			Parent = card,
		})
	end
	local place = line(8, 15, UiKit.BoldFont)
	place.TextColor3 = MUTED
	local speed = line(24, 30, UiKit.ArcadeFont)
	local note = line(56, 15, UiKit.BoldFont)
	local function inMph(n: number): string
		return `{math.floor(n)} MPH`
	end
	UiKit.CountTo(speed, 0, inMph)

	-- One light, moved to the camera that went off.
	local spotLight = Instance.new("Attachment")
	spotLight.Name = "SpeedCamFlash"
	spotLight.Parent = workspace.Terrain
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(235, 242, 255)
	light.Range = 60
	light.Brightness = 0
	light.Shadows = false
	light.Parent = spotLight

	local function flash(spot: Cams.Spot)
		local car = Contract.GetPlayerCar(player)
		local y = if car then car:GetPivot().Position.Y else 0
		local side = spot.width / 2
		spotLight.WorldPosition = Vector3.new(spot.x + spot.da * side, y + 14, -(spot.a - spot.dx * side))
		for _ = 1, if Quality.Get().low then 1 else 2 do
			light.Brightness = 9
			TweenService:Create(light, TweenInfo.new(0.14, Enum.EasingStyle.Quad), { Brightness = 0 }):Play()
			task.wait(0.17)
		end
	end

	local shows = 0
	local function show(spot: Cams.Spot, mph: number, before: number)
		shows += 1
		local mine = shows
		local best = mph > before
		place.Text = spot.name:upper()
		UiKit.CountTo(speed, mph, inMph, 0.35)
		note.Text = if not best
			then `Best {before} mph`
			elseif before > 0 then `NEW BEST  +{mph - before}`
			else "FIRST TIME HERE"
		note.TextColor3 = if best then ArcadeKit.Yellow else MUTED
		card.Visible = true
		TweenService:Create(card, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Position = UDim2.new(1, 0, UP, 0),
		}):Play()
		UiKit.PlaySound("Flash", 1.25)
		if best then
			task.delay(0.35, UiKit.PlaySound, "WinSmall")
		end
		task.wait(SHOWN)
		if shows ~= mine then
			return
		end
		local out = TweenService:Create(card, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = UDim2.new(1, W + 20, UP, 0),
		})
		out:Play()
		out.Completed:Wait()
		if shows == mine then
			card.Visible = false
		end
	end

	local remote = AbdurShared:WaitForChild("Remotes"):WaitForChild(Cams.Remote) :: RemoteEvent
	remote.OnClientEvent:Connect(function(kind: string, id: any, mph: any, before: any)
		local spot = kind == "Hit" and Cams.ById[id]
		if spot then
			task.spawn(flash, spot)
			show(spot, mph, before)
		end
	end)
	gui.Parent = player:WaitForChild("PlayerGui")
end

return SpeedCam
