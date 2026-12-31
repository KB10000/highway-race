--!strict
-- Bootstraps Abdur's client systems.

local Career = require(script.Parent.Career)
local CityLife = require(script.Parent.CityLife)
local CityHangouts = require(script.Parent.CityHangouts)
local SeatedPrompts = require(script.Parent.SeatedPrompts)
local CityAudio = require(script.Parent.CityAudio)
local GarageShop = require(script.Parent.GarageShop)
local HowToPlay = require(script.Parent.HowToPlay)
local Hud = require(script.Parent.Hud)
local Megaphone = require(script.Parent.Megaphone)
local MysteryBox = require(script.Parent.MysteryBox)
local NearMissFX = require(script.Parent.NearMissFX)
local NumberPlates = require(script.Parent.NumberPlates)
local PaintFX = require(script.Parent.PaintFX)
local PhotoMode = require(script.Parent.PhotoMode)
local Abilities = require(script.Parent.Abilities)
local BoostFX = require(script.Parent.BoostFX)
local DriveFX = require(script.Parent.DriveFX)
local HitShield = require(script.Parent.HitShield)
local WorldEvents = require(script.Parent.WorldEvents)
local Events = require(script.Parent.Events)
local PoliceLights = require(script.Parent.PoliceLights)
local PoliceRadar = require(script.Parent.PoliceRadar)
local RainFX = require(script.Parent.RainFX)
local Puddles = require(script.Parent.Puddles)
local SpeedCam = require(script.Parent.SpeedCam)
local CarLamps = require(script.Parent.CarLamps)
local Rewards = require(script.Parent.Rewards)
local RunCard = require(script.Parent.RunCard)
local ScreenLights = require(script.Parent.ScreenLights)
local Settings = require(script.Parent.Settings)
local Tutorial = require(script.Parent.Tutorial)
local Unstick = require(script.Parent.Unstick)
local TyreRepair = require(script.Parent.TyreRepair)
local CarRepair = require(script.Parent.CarRepair)
local CarDents = require(script.Parent.CarDents)
local CameraGuard = require(script.Parent.CameraGuard)
local JobBoard = require(script.Parent.JobBoard)
local QuestClient = require(script.Parent.Quests.QuestClient)
local TuneBay = require(script.Parent.TuneBay)
local WantedFX = require(script.Parent.WantedFX)

require(game:GetService("ReplicatedStorage"):WaitForChild("Abdur"):WaitForChild("Quality")).Start() -- graphics budget (phones / low graphics: fewer lights, no bloom)
Settings.Start() -- first: creates the sound groups and preference attributes others use
Hud.Start()
PoliceLights.Start()
PoliceRadar.Start()
ScreenLights.Start()
WantedFX.Start() -- wanted-level vignette / colour grade / searchlight glare / arrival kicks
GarageShop.Start()
task.spawn(TuneBay.Start) -- tuning shop doors, your private bay (other cars muted), LEAVE GARAGE
Career.Start()
MysteryBox.Start() -- car spins by rarity (BOX button, B key)
PaintFX.Start() -- animated rare paints (chameleon, galaxy, glow, void, rainbow) on every car
Abilities.Start() -- Calamity car abilities (F / Y / touch)
BoostFX.Start() -- nitro speed lines + camera hum
HitShield.Start() -- the shield, seen only when the car is hit
task.spawn(WorldEvents.Start) -- supply drops and street races
DriveFX.Start() -- tyre haze, hit sparks / glass / dust, rain drops on the ground
task.spawn(NearMissFX.Start) -- the rush of air when you just miss a car
task.spawn(RainFX.Start) -- rain drops on your car's glass and paint
task.spawn(Puddles.Start) -- puddles in the gutters that mirror the lamps at night
task.spawn(SpeedCam.Start) -- the card when a speed camera clocks you
task.spawn(CarLamps.Start) -- lamps in fog, rain and the tunnel, and their glow
Events.Start() -- SWAT / city alert / army / alien invasion banners, purple sky, tractor beam
Rewards.Start()
Unstick.Start() -- "Stuck? Press R" when the car is wedged or tipped over
TyreRepair.Start() -- "REPAIR TYRES" prompt after a spike strip
task.spawn(CarRepair.Start) -- REPAIR CAR while your damaged car is in a tune shop
CarDents.Start() -- bends the bodywork where cars were hit (needs the Mesh / Image APIs setting)
NumberPlates.Start() -- the owner's username on the number plate
CameraGuard.Start() -- the walking camera never ends up inside vehicles or walls
task.spawn(JobBoard.Start) -- hood job boards: offers panel, JOB timer, the black van
task.spawn(QuestClient.Start) -- Quest Board: board panel, mission tracker, seller / van scenes, summary
task.spawn(RunCard.Start) -- end-of-run results card
task.spawn(PhotoMode.Start) -- PHOTO button / F2: free camera, filters, SNAP
HowToPlay.Start()
task.spawn(Tutorial.Init) -- live coach; starts on Nafis's menu "TutorialRequested"
Megaphone.Start() -- Nafis 2026-11-10: police PA lines + helicopter rotors
CityLife.Start() -- pedestrians that obey the walk signals (takes over from Nafis's Pedestrians)
CityHangouts.Start() -- people at cafes, benches, bus stops, food carts; club queues at night
SeatedPrompts.Start() -- no door prompts while driving
CityAudio.Start() -- club music (muffled through the walls), cafe chatter + jazz
