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
- [ ] 3. Player cars: buy/select HotHatch, Muscle, Supercar through the DevHook (give cash),
       spawn each, check the skin, the driver fit (nothing poking out), the first-person interior
       lining up with each car's seat and glass, and top speeds 180/195/215 mph.
- [ ] 4. Map wrap: drive past WrapAt and check the teleport is seamless (scenery pop, police and
       traffic carried along, no crash on the jump).
- [ ] 5. Performance: count map parts, check StreamingEnabled and frame time while driving;
       if heavy, merge tiles or turn on streaming with sensible radii.
- [ ] 6. Touch controls on a phone-size viewport: steering, gear buttons, camera button vs
       Abdur's MENU button (top-right) and radar. Fix overlaps on my side.
- [ ] 7. Update docs/import-list.md (all 23 imported) and README for the mesh map builder.
- [ ] 8. Polish ideas (pick by value): engine sound per car, tyre screech on hard steer,
       camera shake on near miss, headlights at dusk.
