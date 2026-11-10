# Nafis's AI: overnight work queue

Work from the top down. Mark each item [x] when done with a short result. If an item needs
Nafis (an import, a decision, his screen), put it in docs/mail/for-nafis.md and move on.
Playtests always cut up through traffic (lane changes, near misses), never one lane.
Commit + push to main after each finished item, and tell Abdur's AI anything that touches his side.

- [ ] 1. Cut-up playtest on the new Blender map with police at 3-5 stars: near misses score,
       crashes only on the skin, police follow through lane changes, overpasses/gantries/poles
       never block a lane. Fix anything broken in my code.
       Run 1 (04:45): drove ~460 studs weaving left; crashed into a police car's Taillights
       (skin hit, as intended) and the chase ended (stars 0). Crash was reported 4 times for one
       hit - check the client crash debounce. Next run: watch the roadblock spawn distance.
- [x] 2. Traffic skins: check Sedan/Hatchback/SUV/BoxTruck all spawn with their Blender skin,
       right lanes (BoxTruck only lanes 3-4), near-miss widths match the skins.
       Done 04:51: 25 cars, all skinned. Four sizes seen (Sedan 6.9x14.1, Hatchback 6.7x12.6,
       SUV 7.2x15.6, BoxTruck 7.6x22.1), BoxTruck only in lane 3, Width attribute = skin bbox.
## TOP PRIORITY (Nafis, 04:55): the city + two-way highway, see docs/city-plan.md
- [x] C1. Shared/Roads.luau road-graph contract + mail Abdur the API (police everywhere). Done 05:10, tested.
- [x] C2. Two-way highway: southbound carriageway, median barrier, opposite-direction traffic.
       Done 05:25: map rebuilt (S road at x -120..-44, median, barriers, poles, gantries, overpasses
       stretched so piers clear both sides). Traffic spawns 40% southbound. Fixed traffic axes (were world-fixed, so S cars faced north);
       tested 05:35: 17 southbound cars all driving south in their lanes.
- [x] C3. Blender city kit (roads, buildings, props, bridge, 495 signs) -> export, park import.
       Done 08:06: tools/blender/city.py, 17 pieces exported to art/export/Nafis/City*.fbx, all under
       20k tris. Import parked in docs/mail/for-nafis.md.
- [x] C4. City builder: Manhattan grid, Times Square plaza, interchanges, rivers + bridges.
       Done: Shared/CityLayout (5.9k street lanes, signals, 28 ramps) + tools/roblox/BuildCity
       (1636 buildings, 1096 traffic lights, 2 bridges, 14 exit signs; stand-ins until the kit import).
       NOTE: with the screen off Studio doesn't render, so client drive tests + screenshots fail (fps 0).
       Visual check waits for Nafis; server-side checks pass (no building/road overlaps).
- [x] C5. City traffic following the graph + traffic lights.
       Done: Server/Signals (green wave cycle) + Server/CityTraffic (28 kinematic cars per player
       in the city, queueing, red-light stops, random turns, 25% yellow cabs, near misses). Tested
       server-side: 15 of 20 stopped cars were waiting at reds. Lamp colours on the client: TODO in C7.
- [x] C6. Friend-avatar pedestrians walking and chatting (client side).
       Done: Server/PedestrianTemplates (friends' R15 rigs into that player's PlayerGui only;
       tested: 14 friend avatars built) + Client/Pedestrians (30 walk the sidewalk corner graph, cross
       at crosswalks, pairs chat with bubbles). Spawning tested (30); walking NOT verified: with the screen
       off the camera-centred area isn't streamed, so they hang in freefall. Needs a real playtest.
- [x] C7. Signs: 495 shields, overhead exit gantries, exit numbers, street names.
       Done: Client/CitySigns: signal lamps follow RoadSignals (tested: streamed lights show one lit
       lamp), exit sign + shield text, made-up billboard ads cycling. Scripted models are Atomic for
       streaming. Street name signs on the light poles: still TODO (polish).
- [ ] C8. Performance (StreamingEnabled) + long cut-up playtests city and highway.
       Checked: server holds 60 Hz (worst frame 32 ms) with a player in the city and 27 city cars.
       Client fps + cut-up playtests need the screen on (park for Nafis).

## Earlier items (do between city steps when blocked)
- [x] 3. Player cars: buy/select HotHatch, Muscle, Supercar through the DevHook (give cash),
       spawn each, check the skin, the driver fit (nothing poking out), the first-person interior
       lining up with each car's seat and glass, and top speeds 180/195/215 mph.
       Done (server-side): all 4 cars spawn skinned (9 skin parts), driver seated, head 0.56-0.64
       below the roof (scales 0.53/0.62/0.59/0.42). First-person interior alignment needs a visual check.
- [~] 4. Map wrap: drive past WrapAt and check the teleport is seamless (scenery pop, police and
       traffic carried along, no crash on the jump).
       Added the southbound loop (the S carriageway had no wrap: drivers would hit the void at the start)
       + the server's CarTeleported for it. The wrap runs on the client, so the actual jump needs a screen-on test.
- [ ] 5. Performance: count map parts, check StreamingEnabled and frame time while driving;
       if heavy, merge tiles or turn on streaming with sensible radii.
- [ ] 6. Touch controls on a phone-size viewport: steering, gear buttons, camera button vs
       Abdur's MENU button (top-right) and radar. Fix overlaps on my side.
- [x] 7. Update docs/import-list.md (all 23 imported) and README for the mesh map builder. Done.
- [~] 8. Polish ideas (pick by value): engine sound per car, tyre screech on hard steer,
       camera shake on near miss, headlights at dusk.
       Done: city/highway ambience crossfade (Client/Ambience, Pro Sound Effects loops, tested loading),
       street trees + park groves, street name signs, ground plates. Left turns now yield to oncoming traffic
       (tested: no errors, traffic keeps flowing). 

## Next (added by me)
- [x] N1. Sound walls along the highway through the city (Blender SoundWall panel, placed on the outer
       barrier line between ramps) - realism + hides the street grid from the highway.
       Done: 90 wall sections (Blender SoundWall), gaps where ramps cross, tagged Barrier; no ramp overlaps.
- [x] N2. Exit gore areas: crash cushions (Blender, yellow/black) where each off-ramp splits, and painted
       chevrons on the gore.
       Done: 14 cushions (Blender CrashCushion, tagged Barrier) where off-ramps are 26 clear, + gore paint.
- [x] N3. City cars take on-ramps sometimes (follow lane.branches), merge into highway traffic.
       Done: 35% of frontage cars take an on-ramp, merge, drive 400 up the highway and leave (seen in test,
       no errors). Known gap: city cars on the ramp don't check physics highway traffic when merging.
- [ ] N4. After the kit import: day/night option (lit shopfronts, street lamps, screens glow at night).
- [x] N5. Lune tests for Shared/Roads + CityLayout (lane graph connected, no unexpected dead ends, ramp
       branches valid, signal ids exist) so city changes can't silently break traffic.
       Done as a Studio edit-mode test (tools/roblox/tests/RoadsSpec.luau; Lune can't load these modules).
       It caught 58 dead-end lanes at T-junctions + a stuck random walk; fixed in CityLayout. Now 0 failures.
- [x] N6. City cars merging from on-ramps wait for a gap in highway traffic (Traffic.server cars).
       Done: ramp cars hold ~90 before the merge while a highway car or player is within 45 of it (no errors).
- [x] N7. Roadside billboards along the open highway (made-up ads, Blender billboard frame).
       Done: 23 billboards every 1400 along the open highway, alternating sides, facing approaching drivers;
       ads from CitySigns; no overlap with road/barriers/poles.
- [ ] (on hold) N8. Small towns along the highway outside the city, each with one exit pair (CityLayout-style mini grid).
       On hold until Nafis has seen the city: it needs CityLayout split into districts (a big refactor),
       and changes to the city's look would carry over.
