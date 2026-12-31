-- Lune test. Run from the repo root: lune run src/Abdur/Dev/tests/FirstDriveGoals.spec.luau

local Goals = require("../../Shared/FirstDriveGoals")

local saved = {}
assert(Goals.state(saved).current == "near_miss")
assert(Goals.count(saved, "near_miss") == nil and Goals.count(saved, "near_miss") == nil)
assert(Goals.count(saved, "near_miss").Cash == 500, "the third one finishes it")
assert(Goals.count(saved, "near_miss") == nil and saved.near_miss == 3, "never pays twice")
assert(Goals.count(saved, "nonsense") == nil)
assert(Goals.count(saved, "escape").Key == "NitroTier1", "a later goal can finish first")
assert(Goals.state(saved).current == "upgrade")
Goals.count(saved, "upgrade")
Goals.count(saved, "wheel")
assert(Goals.state(saved).current == nil, "all done")

assert(not Goals.hasUpgrade({}) and not Goals.hasUpgrade({ Upgrades = { A = { Engine = 0 } }, Tune = { A = {} } }))
assert(Goals.hasUpgrade({ Upgrades = { A = { Engine = 1 } } }))
assert(Goals.hasUpgrade({ Tune = { A = { Stages = { Exhaust = 1 } } } }))

local cars = { A = { Price = 1 }, B = { Price = 3 }, C = { Price = 2 }, Won = { Price = 1.5, NotForSale = true } }
assert(Goals.nextCar(cars, {}) == nil)
assert(Goals.nextCar(cars, { "A" }) == "C" and Goals.nextCar(cars, { "A", "C" }) == "B")
assert(Goals.nextCar(cars, { "B" }) == nil and Goals.nextCar(cars, { "removed car" }) == nil)
print("FirstDriveGoals: ok")
