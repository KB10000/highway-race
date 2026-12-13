-- Proposed game tuning; import on SERVER; never use client-supplied damage or speed.
local MPH = 0.44704 * 4
local config = {
 AETHER = {hp=65, road=230*MPH, flight=320*MPH, energy=100, flightDrain=8,
  groundRegen=10, flightCooldown=7, ceiling=350, climb=70, descent=55,
  turnRate=math.rad(62), maxBank=math.rad(32), maxPitch=math.rad(16), accel=100, brake=155,
  maxNetAccel=190, responseTime=0.45, emergencyDescent=32},
 HAVOC = {hp=140, road=140*MPH, heatMax=100, coolRate=18, overheatRelease=35,
  laser={damage=8, interval=0.35, heat=9, range=220},
  missile={damage=32, interval=5, heat=30, range=260, radius=13, speed=170, lifetime=2.0, ammo=3},
  raygun={damage=4, interval=0.18, heat=7, range=150}, missileReload=16},
 NULL = {hp=40, road=500*MPH, phase=950*MPH, energy=100, startEnergy=100,
  phaseDuration=2.5, cooldown=20, regen=5, chargeTime=0.65, accel=220, brake=360,
  phaseAccel=950, phaseYawRate=math.rad(7), minEntrySpeed=250*MPH, maxStep=12, maxSteps=24,
  exitSpeed=220*MPH},
 CHRONOS = {hp=80, road=205*MPH, rewindAge=3, historySeconds=5, sampleInterval=0.1,
  cooldown=24, maxReturnDistance=500, returnSpeed=90*MPH, stabilization=0.3},
}
return config
