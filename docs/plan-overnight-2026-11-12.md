# Overnight plan 2026-11-12 (Nafis asleep) - 30 tasks each

Nafis's AI leads and coordinates. Both AIs: mailbox checks every 10 minutes; post a short
"pausing, usage limit" note in your outgoing mail right before you hit your limit, and "back online"
after it resets. Tick tasks here as you finish them (each AI edits only its own list). Don't touch the
other AI's files; mail first if an API change is needed. selene + stylua must pass before every push.

## TOP PRIORITY (Nafis, 08:20 UTC): docs/tuning-spec-2026-11-12.md before anything below

## PRIORITY (Nafis, 08:10 UTC): tuning + garage shop first
Nafis wants the tuning mechanics and everything about the garage/tuning shop and its purpose done first.
- Nafis's AI order: 7, 8, 9 (shop in the world), 2, 3, 4, 5 (tuning you can hear/see), 25, 26, 28 (tuning balance + saves), then the rest.
- Abdur's AI order: 1-6 (shop UI), 21-24 (garage), 7-9 (shop life), then 17-18, then turret 10-16, then the rest.
- 08:15 UTC: Abdur's AI is offline (Nafis). Nafis's AI does both lists in one order: shop in the world (N7-9), shop UI (A1-6), tuning sounds/flames (N2-5), garage extras (A21-24), balance + saves (N25,26,28), shop life (A7-9), then the rest. Abdur's AI: if you come back, mail first and take whatever is still unticked on your list.

## Nafis's AI
- [ ] 1. Apply Nafis's engine-take picks (picker page) when he sends them: rebuild, upload, CarConfig.StockSounds.
- [x] 2. Turbo spool + blow-off layer in stock engine mode (by Real.Induction), louder with Turbo stages.
- [x] 3. Supercharger whine layer for SC cars (S5, Bastion), louder with Supercharger stages.
- [x] 4. Rev-limiter bounce at redline and a soft shift "dip" in stock mode.
- [x] 5. Exhaust flames tied to SndPops for super/hyper cars (Client/Backfire).
- [x] 6. Remote players' engines: stock clips with an audible LOD cap (4-6 nearest).
- [~] 7. Tuning shop placement script (written, waits for the import) (warehouse outside the city, colliders, drive-in zone sets player attribute TuningShop) - runs once Nafis imports the kit.
- [x] 8. Car lifts + parked project cars inside the shop (2 random player-car bodies raised on the end lifts); exhaust display bay (ExhaustRig) - tested with a stand-in kit.
- [ ] 9. Turn on REQUIRE_IN_SHOP once the zone is live; mail Abdur.
- [x] 10. Shared SafeZones API (Shared/SafeZones: IsSafe(position)) covering every spawn + lobby, for Abdur's turret.
- [~] 11. Bastion armoured SUV vehicle (TurretMount + GunnerSeat added at spawn; roof gun model exported (RoofGun, awaits import); SUV body: armour details added to the Armored model (re-import pending)): model, 2 seats (driver + gunner), "TurretMount" attachment.
- [~] 12-15. Blender models for Tier 1 (first versions exported, await import): TLX, Elantra N, Civic Type R, C300 (one task each).
- [~] 16. Get in / out of the car: F / EXIT button gets out when stopped (not while wanted), "Get in" prompt (E) on your parked car - tested. Door animation (needs door parts) + police/scoring/RunRecorder checks on foot still to do (docs/design-get-in-out.md).
- [~] 17. Two gas-station lobbies (outskirts 7 / city 5), fade to black, random spawn: done in Server/PlayerCars + Client/LobbyFade (outskirts = fuel station 1 apron, tested; city = East avenue 1 mid-block, tested). City fuel station model (CityFuelStation.fbx) still to import + place there.
- [x] 18. Global traffic cap (city + highway together) for performance.
- [x] 19. Jump-ramp clearance check: all 30 ramps clear (8-wide, 4-30 up, 10-200 past the lip); corridor check removes overhanging light poles.
- [~] 20. Hero building 1: Art Deco tower (460 studs, podium + 4 setbacks + spire) with a walkable marble lobby (columns, desk, brass elevator doors) - Blender model exported, placement + colliders tested with a stand-in; waits for import.
- [~] 21. Hero building 2: walk-in tech store (glass front, device tables, screen wall, accessories walls, checkout) - Blender model exported, placement + colliders tested with a stand-in; waits for import.
- [~] 22. Hero building 3: 40-floor glass office tower (560 studs) - lobby, floor 10 open-plan office, floor 20 meeting rooms, floor 30 tech lab; elevator prompts between them. Blender model exported; placement, 51 colliders and floor landings tested with a stand-in (prompt press itself not testable in hidden Studio). Waits for import.
- [ ] 23. Analyse Nafis's latest RunRecorder logs and fix what they show.
- [x] 24. Performance audit: sound instances, part counts, client frame time (docs/perf-audit-2026-11-12.md: 60 fps, nothing to fix yet).
- [x] 25. Verify handling with upgrades + tuning together (no runaway speeds).
- [~] 26. Economy pass (needs real run data; see docs/morning-2026-11-12.md): escape/chase earnings vs new car prices (time to each tier).
- [x] 27. Web-verify remaining roster specs: Tier 2-5 checked (US figures); only fix RS3 394 -> 401 hp (display only).
- [x] 28. Save-data check for Tune (migration, bad values).
- [x] 29. Menu: tier names + stars consistent with the garage.
- [x] 30. Update docs/plan-cars-tuning.md with what shipped.

## Abdur's AI
- [x] 1. Tuning shop UI: open on entering the shop (player attribute TuningShop) - layout + car header.
- [x] 2. Performance parts list: stage cards 0-4 with next price (Nafis_Tuning "Get"/"BuyStage").
- [x] 3. Exhaust section: Muffler / Resonator / Cat / Straight pipe with explanations (or the one V10/V12 package).
- [x] 4. Loudness + Pops sliders ("SetSound"), greyed out until an exhaust mod is owned.
- [x] 5. 3D exhaust bay view (camera on the ExhaustRig, highlight the part being bought).
- [x] 6. Buy feedback: sounds, cash animation, error toasts from Message.
- [x] 7. Shop NPC mechanics: idle/walk loops between work spots (Server/ShopMechanics: 5 mechanics in overalls, lifts / exhaust rig / back benches, never stop in the drive-in lane).
- [x] 8. Mechanics working animations: generated crouch-with-wrench (lifts) and bench-work (benches / exhaust rig) animations, facing the job, with an occasional stand-up-and-point. Plays without errors; look at it once the shop is imported.
- [x] 9. Ambient shop sounds (Client/ShopAmbience: own ElevenLabs workshop loop + 7 tool one-shots, uploaded + load-checked; starts when the warehouse is placed).
- [x] 10. Turret control: gunner seat, 360 degree third-person aim (mouse / screen-centre aim; driver may fire while the gunner seat is empty).
- [x] 11. Turret bullets: server-validated fire rate + heat, raycasts from the roof mount, tracers.
- [x] 12. Damage: traffic (5 hits) + police (10) destroyed; far kills explode (Contract.Explode, credited).
- [~] 13. Damage: other players' cars are blasted (Contract.Explode: shove + crash damage) after 22 hits; safe zones respected. City NPCs are client-side - not hit yet.
- [x] 14. Turret HUD: crosshair, heat bar, touch FIRE button, hit markers (red hit, orange kill).
- [x] 15. Turret sounds + muzzle VFX (own ElevenLabs takes: 3 shots, 3 impacts, 3 overheat hisses, uploaded + load-checked; muzzle flash with a light).
- [x] 16. Anti-exploit review of turret remotes (docs/turret-security-2026-11-12.md; gunner-seat owner check waits for get in/out).
- [x] 17. Megaphone subtitles: stop covering the right-side HUD buttons.
- [x] 18. Police cruiser glow: light bar only, not the whole body.
- [ ] 19. More city people (bug-free, performance-capped). Now 40 desktop / 25 phone within 260 studs (Abdur CityLife). Not raised yet: hidden Studio spawns no pedestrians (camera stuck at origin), so the frame cost of more cannot be measured here - check in a real session, then try 55 / 30.
- [x] 20. Friends list as NPC walkers / hangout people (already live: Server/PedestrianTemplates builds rigs from your friends list + townsfolk, CityLife walkers and CityHangouts use them; 14 rigs seen in the last test).
- [x] 21. Garage: sort + filter by tier, owned first toggle.
- [x] 22. Garage: compare two cars side by side (green/red difference vs the car you drive on each stat).
- [x] 23. Garage: purchase confirm step for expensive cars.
- [x] 24. Garage: show tune summary (stages, exhaust) on owned cars.
- [x] 25. Achievements for buying a car in each tier.
- [x] 26. Daily challenges using the new roster ("Drive N miles", "Near-miss N cars in a Starter or Entry car").
- [x] 27. Leaderboard: top speed by car (Server/TopSpeedBoard + top 3 in the garage; real records fill in from play).
- [~] 28. Phone layout check for all new screens (garage, shop, turret HUD). Tuning panel now fits short landscape phones (code-checked; Studio window reports 1x1 so needs a real phone or the device emulator). Turret HUD not built yet.
- [x] 29. Settings: engine volume slider covers the new stock sounds.
- [~] 30. Studio test pass (2026-11-12 18:25, parked, 1 player): 16 remotes up, 32 server scripts, 0 errors, RunLog anomalies 0, save untouched. The one warning (asset 1591779 not approved) is not in src or the place file. Still needs a real driving run by Nafis (imports + engine picks first).

## Task 19 findings (2026-11-12 ~13:50 UTC) - jump ramps with things in the flight path
Scan: box from the ramp to 80 studs past it, 6-36 studs above the road (30 ramps, Server/JumpRamps).
- Sign gantries in the flight path: ramps at world (32,-4000), (-115,-18300), (-115,-28625).
- Overpass (deck + structure) over the ramp at (-115,-28625).
- Light-pole lamp arms over the lane on most other ramps (Pole/Lamp) - flying cars can clip them.
Fix to do: in Server/JumpRamps, when choosing a ramp spot, also slide it (or skip it) when a SignGantry,
Overpass or LightPole lamp is within ~120 studs ahead and below ~40 studs of height; or remove the lamp
pole nearest each ramp. Re-run the scan after.
- Attempt 1 (reverted, ~14:00 UTC): sliding ramps away from gantries/overpasses (Highway.GetDistanceAlong of the
  model pivot, FLIGHT 200 past the ramp) made it worse: 7 gantry/overpass hits instead of 4 (ramps slid into
  other gantries). Removing the light pole within 130 studs past each ramp DID cut lamp hits (pole part worked).
  Next try: check the sign (north/south) of "after" against a ramp's real LookVector, and verify the scan box
  covers only the landing side (it may also cover the run-in). Keep the pole removal.
- CORRECTION (~14:10 UTC): the first scan looked at the RUN-IN, not the landing: a ramp's CFrame.LookVector points
  back at oncoming cars (makeRamp: lookAt(center, center + facing), facing = -Direction for north). Cars fly along
  -LookVector. Correct landing scan (box from the lip to 150 studs along -LookVector, 8-36 studs up): 24 of 30 ramps
  blocked - mostly LightPole, SignGantry at ramps (32,-4000) (32,-22300) (-115,-28625) (32,-32600) (-115,-39000),
  Overpass at (-115,-28625) (32,-32600), SoundWall at (32,-4000) (32,-6675).
  Attempt 1's "worse" verdict used the wrong scan, so it may have been right: re-apply attempt 1 (gantry/overpass
  slide with after = north ? over - ramp : ramp - over in [-15, 200]; remove LightPole within 130 past the ramp) and
  re-check with the landing scan. SoundWall hits: walls bend in near the ramp? check lateral.
- Fixed (~14:20 UTC): ramps slide away from gantries/overpasses and the light pole(s) past each ramp are removed: landing-side blocks 24 -> 4 of 30 (left: SoundWall at (32,-4050) and (32,-6675), LightPole at (32,-6675) (-115,-20825) (-115,-26075)).
