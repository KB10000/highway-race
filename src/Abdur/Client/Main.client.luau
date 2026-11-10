--!strict
-- Bootstraps Abdur's client systems.

local GarageShop = require(script.Parent.GarageShop)
local Hud = require(script.Parent.Hud)
local PoliceLights = require(script.Parent.PoliceLights)
local PoliceRadar = require(script.Parent.PoliceRadar)

Hud.Start()
PoliceLights.Start()
PoliceRadar.Start()
GarageShop.Start()
