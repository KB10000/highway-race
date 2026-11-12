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
| Strangers in your gunner seat | anyone seated in the GunnerSeat may fire. Today players can't leave their cars, so only an exploit could seat them. Revisit when get-in/out (plan A16) lands: limit the gunner seat to the owner's friends or party | Later |
| No lag compensation | shots use the server's current positions; fast targets need a little lead | Accepted |
