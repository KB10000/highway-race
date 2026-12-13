# Project EXOTIC: report

2026-12-13 · branch `abdur` · Abdur's side (art/*/Abdur, src/Abdur). No Nafis files edited. Nothing published. Nothing imported into the live place.

## 1. Status in one line

All four cars are modelled, validated and exported (LOD0–3). The abilities, the SINGULARITY rank and all three ways to get the cars are coded. Results:

- 84 Lune rule tests pass.
- 2409 + 314 + 52 existing box/nitro/progress tests pass.
- 36 Studio integration tests pass in a scratch place.
- The brief's AbilityMath spec passes.

**In the live place (2026-12-13, Team Create save v530, not published).** Hooks H1, H3 and H4 are on main. H2 was skipped, so road speed stays under GameTopMph. All the code is live, and each script was fingerprint-checked against main. The cars use stock bodies (Hypercar / Armored / GT) until mesh upload is allowed: Studio's Open Cloud `asset:read`/`asset:write` scope isn't granted.

## 2. Cars

Units: Blender m (1 m = 4 studs). Targets are from `art/reference/Abdur/Exotic_Production/geometry.json`. Tris are LOD0 (≤ 60k total, ≤ 20k per mesh).

| Car | Brief | Length (target / model) | Width | Height | LOD0 | LOD1 | LOD2 | LOD3 | Open issues |
|---|---|---|---|---|---|---|---|---|---|
| AetherX01 | AETHER X-01, flight | 4.85 / 4.85 | 2.02 / 2.011 (−0.43%) | 1.16 / 1.164 (+0.31%) | 39,202 | 29,322 | 11,837 | 2,938 | none |
| HavocX02 | HAVOC X-02, arena combat | 5.20 / 5.20 | 2.18 / 2.176 (−0.20%) | 1.67 / 1.66 (−0.60%) | 41,352 | 29,329 | 11,780 | 2,927 | Trim mesh has 22 zero-area faces (cosmetic; 2 fix passes used, left as is) |
| NullX03 | NULL X-03, phase burst | 5.05 / 5.05 | 2.04 / 2.04 | 1.04 / 1.044 (+0.38%) | 36,094 | 29,248 | 11,838 | 2,934 | none |
| ChronosX04 | CHRONOS X-04, rewind | 4.67 / 4.67 | 1.98 / 1.98 | 1.27 / 1.27 | 42,514 | 29,327 | 11,756 | 2,924 | none |

Files for each car, in `art/export/Abdur/Exotic/<Id>/`:
- `<Id>_LOD0..3.fbx`: each passed an FBX round-trip check (see `manifest.json`).
- `attachments.json`: muzzles, lift points, seat, wheel centres and per-part mesh centres, in Roblox studs from the skin bounding-box bottom centre. Nose is −Z.
- `validate.json`: dimensions, per-mesh checks and deployed envelopes.

Sources live in `art/blender/Abdur/`:
- Kit: `exotic_kit_abdur.py`.
- Car scripts: `exotic_{aether,havoc,null,chronos}_abdur.py`.
- Batch tool: `build_exotic_batch.py`.
- Shared car kit: `carkit_abdur.py` v16.2, which adds the REAR_SEATS and TYRE_W_REAR options. Note: the kit's hash changed, so V5 `--resume` rebuilds.

Previews are `art/blender/Abdur/previews/<Id>_*.png`. The contact sheet is `art/export/Abdur/Exotic/EXOTIC_contact_sheet.png`, with columns front ¾, side, rear ¾, deployed and cabin.

Moving parts are named so the client can pose them:
- AETHER: WingL/R, WingTipL/R, WingCoverL/R, Thrusters, LiftPods.
- HAVOC: TurretYaw (±170°), TurretPitch (−4..32°), MissileLidL/R.
- NULL: PhaseCore, PhaseRings, Fins.
- CHRONOS: ChronoCore, ChronoCoilL/R.

Each moving part carries its pivot, its rest and deployed angles, and its limits as custom properties.

AETHER checks: the deployed wing span is 3.78 m. A 0.26 m hinge arm keeps the deployed wings clear of the rear tyres; the tyre clearance check passes.

**Deviations from the brief:**
- **CHRONOS reactor:** the brief puts it at u = 0.87, which lies 0.6 m inside the body shell. I placed it in the tail face at the same height.
- **Styling:** Abdur asked for "more futuristic" mid-build. All four got:
  - glow light bars;
  - sill blades;
  - hub rings;
  - black roofs;
  - sharper creases.
- **Cabins:** each is a two-seat cabin in its own style: yoke, cage, dial or HUD. The low-angle cabin_driver preview renders dark for three of the cars. The geometry is fine; only the preview lighting is dark.

## 3. How players get them: the SINGULARITY rank

SINGULARITY is a new rank above CALAMITY, coloured violet (150, 90, 255). It is cars only: paints and nitro stay capped at Calamity via `Config.ItemRanks`.

Every win gives a random car the player does not own yet, with equal chance (25% each while all four are unowned). If the player owns all four, the win pays $2,500,000 cash instead.

| Route | Rule | Where |
|---|---|---|
| Midnight Box ($150k in-game cash) | 0.04% SINGULARITY slot (Uncommon 38 → 37.96). Box-scoped pity guarantees one after 2,000 Midnight spins. Street Box spins never count toward it. | `Shared/Config.luau`, `Shared/BoxMath.luau`, `Server/MysteryBox.luau` |
| Playtime | Every 8 h of real driving (seated in your own car, ≥ 20 mph) earns one roll with a 5% win chance. Progress is saved in the Abdur slot (`Extra.Exotic.DriveSeconds`). A stalled tick counts at most 60 s. | `Server/Exotic/ExoticDrops.luau` |
| Game pass "Singularity Key" | One guaranteed SINGULARITY car per account. Ownership is checked on the server with `UserOwnsGamePassAsync`; a purchase prompt result is never trusted on its own. It is redeemed once (a saved flag). The pass id is **0 = disabled**: no real id exists yet. | `ExoticConfig.Drops.KeyPassId` |

**Fail-closed rules:**
- Until all four ids exist in Nafis's CarConfig and the GrantCar/OwnsCar contract exists, `ExoticDrops.Available()` is false. Then:
  - the SINGULARITY odds weight is 0;
  - it is hidden from the odds list and the pity bars;
  - playtime and Key rolls do nothing.
- A failed grant refunds the box price.
- **Paid random items:** the Key is a paid random item, so the code checks `PolicyService.ArePaidRandomItemsRestricted`.
  - Unknown counts as restricted.
  - In restricted regions the Key is not random: it gives the first car of the four the player does not own yet.
  - The odds are shown before purchase everywhere else.
- The box screen gets a bigger SINGULARITY show (longer spin, more rings and confetti).

## 4. Abilities (server-authoritative)

The code lives in four places:
- `src/Abdur/Server/Exotic/ExoticService.luau`: one 30 Hz fixed-step loop, at most 3 catch-up steps per frame.
- `Adapters.luau`: chassis, damage, zones and collision groups.
- `src/Abdur/Server/ExoticMain.server.luau`: the entry point. Setting the workspace attribute `ExoticDisabled` turns the whole system off.
- `src/Abdur/Client/Exotic.client.luau`: input and HUD only.

The rules are pure functions in `src/Abdur/Shared/ExoticMath.luau`. Tuning is in `ExoticConfig.luau`, using the brief's numbers.

**Client → server:** the remote `Abdur_ExoticAction` carries:
- `Input {seq, throttle, steer, pitch, aim}`, sent at 15 Hz;
- `Primary`, `Secondary` and `Mode`.

The server checks every message:
- numbers must be finite, and are clamped to their ranges;
- sequence numbers must only increase, or the message is dropped;
- at most 20 actions per second per player;
- the sender must be the owner, seated in their own car;
- held inputs count as released after 0.5 s without an update.

**Server → client:** the remote `Abdur_ExoticState` carries state and effects.

**What each car does:**
- **AETHER (Q fly, E land, Space/Ctrl climb/dive):**
  - It can take off only inside an `ExoticFlightZone` part, and only from the ground.
  - While flying, the server owns the chassis: Drive/Turn are switched off, and LinearVelocity plus AlignOrientation are added.
  - Energy drains 8/s, about 12.5 s of flight.
  - Climb slows to zero near the 350-stud ceiling.
  - Leaving the flight zone, running out of energy, or the driver leaving all trigger the reserve lander. It always lands at a capped speed and never cuts lift in the air.
  - After landing: a 7 s cooldown, and the chassis is restored exactly as it was.
- **HAVOC (Q or click fire, E next weapon):**
  - Fires only inside an `ExoticArena`, outside SafeZones, and only damages cars that are also in the arena.
  - Laser 8 hp, Raygun 4 hp, Missile 32 hp with 13-stud splash.
  - Heat cap 100. A shot that would pass the cap locks the guns until heat falls to ≤ 35.
  - A shared 0.12 s fire lock, plus a 0.4 s lock when switching weapons.
  - Missiles: 3 charges, then a 16 s reload. At most 3 projectiles per car and 40 on the server.
  - The server does the raycasts and moves the missiles. Aim is clamped to the turret arc.
  - Damage goes through Nafis's `NafisAddDamage` as `hp / targetHp`. The game has no HP of its own.
- **NULL (Q phase):**
  - Needs full energy, ≥ 250 mph, and an `ExoticPhaseCorridor` with enough room ahead.
  - Charges for 0.65 s, then the server anchors the car and moves it.
  - Every sub-step is swept with the full hull box (≤ 12 studs per step, ≤ 24 steps per tick, all or nothing).
  - Speed is capped so the car can stop within the corridor's remaining length.
  - In the phase collision group the car passes only parts tagged `ExoticPhaseable` and other cars. Roads, walls and Barriers still stop it.
  - On exit it is released at ≤ 220 mph, with a 20 s cooldown.
- **CHRONOS (Q rewind):**
  - Records 10 samples a second for 5 s.
  - Rewinds to the grounded sample closest to 3 s old, but only in the same zone, the same car life, and within 500 studs.
  - The car is moved back along the path it actually drove, at 90 mph, with a hull check at each step.
  - If no point is safe: a 2 s lock. After a rewind: a 24 s cooldown.

**Clean-up:** everything is undone if the car is removed or wrecked, the player leaves, or a step errors. The car is released and the error logged.

## 5. Integration mapping and blockers

See `integration_manifest.json` for the full audit. The hooks below are for Nafis; they are mailed in `docs/mail/to-nafis.md`, marked "Needs reply: no".

| # | Hook | Why | Blocks |
|---|---|---|---|
| H1 | Add `AetherX01, HavocX02, NullX03, ChronosX04` to `CarConfig.Vehicles` (rarity SINGULARITY, not for sale) and skins to CarModels | Drops stay off until these exist | Everything |
| H2 | A per-car speed ceiling (attribute `ExoticTopMph`) in `GameTopMph` | NULL's road speed of 500 mph sits above the global 230 mph ceiling. Today it is capped at 230 | NULL's road speed only |
| H3 | `CarController` skips Drive/Turn while the car has `ExoticServerDrive = true` | Otherwise the client fights the server during flight, phase and rewind | AETHER, NULL, CHRONOS in the live game |
| H4 | `PlayerCars` doesn't re-`SetNetworkOwner` while `ExoticServerDrive` is set | The same fight, over network ownership | Same |
| H5 | (Note) CarBuilder paints Body/Mirrors with the player colour | The exotic glow and trim parts keep their own colours. Fine as is | none |

**Map zones still needed.** Abilities are denied (fail closed) until someone places these tagged parts:
- `ExoticFlightZone`
- `ExoticArena`
- `ExoticPhaseCorridor`
- `ExoticPhaseable` (optional)

## 6. Test matrix

| Suite | Where | Result |
|---|---|---|
| `src/Abdur/Dev/tests/ExoticMath.spec.luau` | Lune | **84 / 84**: input validation (NaN, inf, wrong types, sequence numbers, rate limit), 25% split over 10k draws, playtime, flight energy and landing, heat, ammo, splash, phase cap, sweep budget, rewind window, epoch and zone |
| `BoxMath.spec.luau` (updated) | Lune | **2409 / 2409**: rank order, Street Box never gives SINGULARITY, 0.04% shown, box-scoped pity fires on Midnight only, a win resets the counters |
| `NitroUnlocks.spec.luau` (now uses ItemRanks) / `ProgressMath.spec.luau` | Lune | **314 / 314**, **52 / 52** |
| Brief `AbilityMath.spec.lua` | Studio (Edit), our ExoticConfig numbers | **passed** ("EXOTIC helper tests passed") |
| `src/Abdur/Dev/ExoticIntegration.server.luau` | Studio scratch place, Play | **36 / 36** (see below) |
| selene / stylua | all new and changed files | 0 errors, 0 warnings |

**What the integration run covered:**
- AETHER:
  - refused outside the flight zone, takes off inside it;
  - the server owns the chassis while flying;
  - climbs 1 → 162 studs;
  - 900 junk or replayed inputs handled, and stored inputs stay finite;
  - lands, gives the chassis back, sets the cooldown, leaves no movers behind.
- HAVOC:
  - no weapons outside the arena;
  - the laser hits a car in the arena for exactly 8 hp/100;
  - a 200-shot spam is rate-limited;
  - the missile splash lands, and ammo counts down;
  - the raygun overheat lock holds at heat ≤ 100;
  - no damage to a car outside the arena.
- NULL:
  - refused outside the corridor and when too slow;
  - charges, then passes the phaseable wall;
  - ends with a cooldown; collision group and anchoring restored.
- CHRONOS:
  - refuses with no history and sets the fail lock;
  - rewinds 122 studs (~3 s) along its own path;
  - cooldown set, car released;
  - a car removed mid-ability is cleaned up.

**Honest limits of that run:**
- The cars are box stand-ins with the CarBuilder layout, not the FBX meshes. Uploading the meshes needs Abdur.
- No real Nafis CarController ran, so hooks H3/H4 were not exercised.
- The phase run ended on its 2.5 s timer before reaching the solid wall, so "a wall stops it" is proven by the sweep logic and unit tests, not by this Studio run.
- `SafeZones` was a stub (`src/Abdur/Dev/SafeZonesStub.luau`).
- The run found and fixed one real bug: the rewind hull check was touching the road. The hull box is now lifted off the ground.

**Reproduce:**
1. `rojo build src/Abdur/Dev/exotic_test.project.json -o ExoticScratch.rbxlx`
2. Open the file in Studio and press Play.
3. Read the `EXOTIC TEST …` lines in Output.

## 7. No hidden changes

**Changed existing files**, all Abdur-owned:
- `src/Abdur/Shared/Config.luau`: Singularity rank, Midnight odds, pity rule, `Config.ItemRanks`.
- `src/Abdur/Shared/BoxMath.luau`: optional `Box` on pity rules.
- `src/Abdur/Server/MysteryBox.luau`: SINGULARITY roll path, live odds, pity bar shown only when available.
- `src/Abdur/Client/MysteryBox.luau`: SINGULARITY reveal show.
- `src/Abdur/Dev/tests/BoxMath.spec.luau` and `NitroUnlocks.spec.luau`.
- `art/blender/Abdur/carkit_abdur.py`: v16.2, two new options, defaults unchanged.

**Not touched:**
- the old Calamity perk abilities;
- `Main.server` and `Main.client`;
- anything in `src/Nafis`;
- `tls_v3_abdur.py`.

Unrelated uncommitted files in the working tree were left alone and not committed. The new remotes are `Abdur_ExoticAction` and `Abdur_ExoticState`.

## 8. Branch, status and staging

- Pushed to `origin/abdur` in small commits (see the commit list in the hand-over).
- Not published. Not imported into the live place.

**Staging, once Abdur says yes:**
1. Nafis lands H1 (and H3/H4 before the flight/phase/rewind cars go live).
2. Upload the LOD0 FBX for each car (Studio 3D Importer, one MeshPart per mesh, named as in the FBX) and place the skins where CarModels expects them.
3. Place the tagged zone parts on the map.
4. Set `ExoticConfig.Drops.KeyPassId` once a real pass exists.

## 9. Needs a human

1. **Car meshes:** grant `asset:read` + `asset:write` (Studio Assistant MCP Permissions) and approve the export folder. Then the four LOD0 FBX files can be uploaded and placed at ReplicatedStorage.Assets.Nafis.Vehicles.<Id>.
2. **Game pass:** Abdur creates "Singularity Key" (price is his call) and gives the id.
3. **Nafis:** H1/H3/H4 are done on main. H2 (per-car speed ceiling) is optional. Singularity cars use the existing level-20 driving gate.
4. **Map zones:** where the flight zone, arena and phase corridors go.
5. **Publishing:** not done. Waiting on Abdur's explicit say-so.
6. **Optional fixes:** HAVOC Trim's 22 zero-area faces (invisible in renders), and relighting the dark cabin_driver previews.
