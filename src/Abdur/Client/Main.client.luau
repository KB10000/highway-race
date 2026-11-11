--!strict
-- Bootstraps Abdur's client systems.

local Career = require(script.Parent.Career)
local GarageShop = require(script.Parent.GarageShop)
local HowToPlay = require(script.Parent.HowToPlay)
local Hud = require(script.Parent.Hud)
local Megaphone = require(script.Parent.Megaphone)
local PoliceLights = require(script.Parent.PoliceLights)
local PoliceRadar = require(script.Parent.PoliceRadar)
local Rewards = require(script.Parent.Rewards)
local ScreenLights = require(script.Parent.ScreenLights)
local Settings = require(script.Parent.Settings)

Settings.Start() -- first: creates the sound groups and preference attributes others use
Hud.Start()
PoliceLights.Start()
PoliceRadar.Start()
ScreenLights.Start()
GarageShop.Start()
Career.Start()
Rewards.Start()
HowToPlay.Start()
Megaphone.Start() -- Nafis 2026-11-10: police PA lines + helicopter rotors
