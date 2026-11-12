# Roof gun (Nafis_Turret) security review, 2026-11-12

What a cheating client can send is `("Fire", aimPoint)`. The server checks everything else.

| Risk | Check on the server | Status |
|---|---|---|
| Garbage arguments | action must equal "Fire"; aim must be a Vector3 and not NaN | OK |
| Firing from a car without a gun / someone else's seat | Humanoid.SeatPart must be the GunnerSeat or the driver seat of a HasTurret car (driver only while the gunner seat is empty); not wrecked | OK |
| Machine-gun spam | 0.088 s minimum between accepted shots (~11/s), heat per shot, 2 s overheat lock; the rate check runs before the raycast | OK |
| Shooting through walls or from anywhere | the ray starts at the roof TurretMount (server position), max 450 studs, own car excluded; the client only gives a direction | OK |
| Hurting people in safe havens | shooter in a safe zone can't fire; hits inside a safe zone do nothing | OK |
| Faking damage numbers | hit points live on the server per target model | OK |
| Self-damage | own car excluded from the ray; kills closer than the blast radius + 6 studs only wreck, no explosion | OK |
| Tracer flood to every client | one FireAllClients per accepted shot (rate-limited above); clients skip tracers more than 900 studs from their camera | OK |
| Strangers in your gunner seat | Server/PlayerCars stands anyone up who is not the owner or the owner's Roblox friend (Occupant check, SeatWeld removed) | OK (2026-11-12) |
| No lag compensation | shots use the server's current positions; fast targets need a little lead | Accepted |

# Tuning shop (Nafis_Tuning) review, 2026-11-12 evening
| Risk | Check | Status |
|---|---|---|
| Buying for a car you don't own | OwnedCars checked on every request | OK |
| Fake part / option names | Tuning.GetSlot / GetExhaust must resolve server-side | OK (tested: "Unknown part") |
| Negative or double spend | cash checked before, and re-checked inside the synchronous PlayerData.Update write | OK (hardened) |
| Spamming buys | 0.2 s per player | OK |
| Spamming Get (state building) | 0.05 s per player, extra requests answered with nil | OK (added) |
| Sound values | numbers only, NaN rejected, clamped 0..1 | OK |
| Buying outside the shop | REQUIRE_IN_SHOP (server zone attribute; client-set attributes don't replicate) | Off until the warehouse import |
