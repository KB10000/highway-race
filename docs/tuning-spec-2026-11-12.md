# Tuning spec - Nafis 2026-11-12 (TOP PRIORITY, above everything else)

Nafis's words, organised. Build in this order. Tick items as they land.

## 1. 3D interactive exhaust editor (the centrepiece)
- [ ] In the tuning shop the camera moves under / behind the car and shows its exhaust system in 3D.
- [ ] Each exhaust component gets a highlight box on screen at its real position: hover / tap a box to select it.
- [ ] Components, per car, matching the real car's layout (count included; look each car up online):
      downpipe(s), catalytic converter(s), resonator(s), muffler(s), tips. Twin-turbo cars have 2 downpipes,
      most V6/V8/V10/V12 cars have 2 cats, etc. Store the layout per car in data (Shared/Tuning).
- [ ] Each component has options, every option costs money (Stock is the free default):
      Stock -> Delete ("none") -> aftermarket parts (e.g. Sport, Race, Titanium for mufflers; high-flow cat / cat delete; catted / catless downpipe).
- [ ] Every option (including "none") has its own loudness, rawness (EQ) and pop amount, set by me per part type.
      Deleting everything = loudest; aftermarket race parts = loud but tuned; stock = quiet.
- [ ] The engine sound updates live while editing (preview before buying).
- [ ] Open question to ask Nafis: earlier rule "V10/V12 cars only get one full aftermarket package". Keep it until he says otherwise.

## 2. Flames
- [ ] Exhaust flames ONLY on V10 and V12 cars (Huracan STO, R8, 812). Remove flames from every other car, including other super/hyper cars.

## 3. Dyno test
- [ ] A dyno in the tuning shop: drive on / run, the car revs to redline on the rollers with its engine sound.
- [ ] Shows an hp + torque curve (stock vs current tune) and peak numbers, from the car's real specs scaled by its tune.

## 4. Staged performance parts (stages 1-4, each costs money)
- [ ] Engine / ECU tune 1-4 (all cars).
- [ ] Turbo 1-4 (turbo and twin-turbo cars only; quad-turbo Chiron counts as turbo).
- [ ] Supercharger 1-4 (supercharged cars only).
- [ ] NA path for naturally aspirated cars (headers/cams 1-4).
- [ ] Intercooler 1-4 (forced induction only), fuel system 1-4, intake 1-4.
- [ ] Transmission with its own slots: clutch 1-4, gearbox (shift speed) 1-4, final drive (accel vs top speed) 1-4, differential (LSD) 1-4.
- [ ] Chassis: tyres 1-4, suspension 1-4, brakes 1-4, weight reduction 1-4.
- [ ] Anything else a real tuner would expect (e.g. nitrous). Keep each slot simple: stage cards with clear effects.

## 5. Server + data
- [ ] Extend Shared/Tuning + Server/TuningShop for per-component exhaust parts and the new slots; migrate existing Tune saves (old Muffler/Resonator/Cat/StraightPipe flags map onto the new components).
- [ ] Prices scale with car price; balance so a maxed Tier 1 car doesn't beat higher tiers outright.

## Notes
- Abdur's AI is offline (Nafis, 08:15 UTC): Nafis's AI builds the UI too.
- The warehouse kit still needs Nafis to import (or approve art/export/Nafis for uploads).
