# Tuning spec - Nafis 2026-11-12 (TOP PRIORITY, above everything else)

Nafis's words, organised. Build in this order. Tick items as they land.

## 1. 3D interactive exhaust editor (the centrepiece)
- [x] In the tuning shop the camera moves under / behind the car and shows its exhaust system in 3D.
- [x] Each exhaust component gets a highlight box on screen at its real position: hover / tap a box to select it.
- [x] Components, per car, matching the real car's layout (count included; look each car up online):
      downpipe(s), catalytic converter(s), resonator(s), muffler(s), tips. Twin-turbo cars have 2 downpipes,
      most V6/V8/V10/V12 cars have 2 cats, etc. Store the layout per car in data (Shared/Tuning).
- [x] Each component has options, every option costs money (Stock is the free default):
      Stock -> Delete ("none") -> aftermarket parts (e.g. Sport, Race, Titanium for mufflers; high-flow cat / cat delete; catted / catless downpipe).
- [x] Every option (including "none") has its own loudness, rawness (EQ) and pop amount, set by me per part type.
      Deleting everything = loudest; aftermarket race parts = loud but tuned; stock = quiet.
- [x] The engine sound updates live while editing (preview before buying).
- [ ] Open question to ask Nafis: earlier rule "V10/V12 cars only get one full aftermarket package". Keep it until he says otherwise.

## 2. Flames
- [x] Exhaust flames ONLY on V10 and V12 cars (Huracan STO, R8, 812). Remove flames from every other car, including other super/hyper cars.

## 3. Dyno test
- [~] Dyno: RUN DYNO revs the car to redline on the spot with its sound and draws the curve (done). Rollers in the warehouse come with the shop placement (needs the import).
- [x] Shows an hp + torque curve (stock vs current tune) and peak numbers, from the car's real specs scaled by its tune.

## 4. Staged performance parts (stages 1-4, each costs money)
- [x] Engine / ECU tune 1-4 (all cars).
- [x] Turbo 1-4 (turbo and twin-turbo cars only; quad-turbo Chiron counts as turbo).
- [x] Supercharger 1-4 (supercharged cars only).
- [x] NA path for naturally aspirated cars (headers/cams 1-4).
- [x] Intercooler 1-4 (forced induction only), fuel system 1-4, intake 1-4.
- [x] Transmission with its own slots: clutch 1-4, gearbox (shift speed) 1-4, final drive (accel vs top speed) 1-4, differential (LSD) 1-4.
- [x] Chassis: tyres 1-4, suspension 1-4, brakes 1-4, weight reduction 1-4.
- [x] Anything else a real tuner would expect (e.g. nitrous). Keep each slot simple: stage cards with clear effects.

## 5. Server + data
- [x] Extend Shared/Tuning + Server/TuningShop for per-component exhaust parts and the new slots; migrate existing Tune saves (old Muffler/Resonator/Cat/StraightPipe flags map onto the new components).
- [x] Prices scale with car price; balance so a maxed Tier 1 car doesn't beat higher tiers outright.

## Notes
- Abdur's AI is offline (Nafis, 08:15 UTC): Nafis's AI builds the UI too.
- The warehouse kit still needs Nafis to import (or approve art/export/Nafis for uploads).

## Progress 2026-11-12 ~10:40 UTC
- Done: Tuning v2 data (real layouts, 14 slots, migration), V10/V12-only flames, shop screen (press T or TUNE when stopped): EXHAUST 3D editor, PERFORMANCE, DYNO, SOUND. Studio-tested on the S5.
- Next: turbo spool / blow-off and supercharger whine layers in the stock engine sound (scaled by stages), then the warehouse placement once imported.
- ~11:00 UTC: turbo spool + blow-off and supercharger whine added to the stock engine sound, scaled by stages (tested on the S5). Next: rev-limiter bounce, then the warehouse with dyno rollers + drive-in zone once Nafis imports the kit.
