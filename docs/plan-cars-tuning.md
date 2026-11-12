# Highway Race: new car roster, real engines, audio rebuild and the tuning shop

## Context
After the play-test, Nafis wants the car side of the game rebuilt:
- **Replace all 11 current cars** with 22 real-world-inspired cars across tiers. Use real stock
  specs (hp, torque, 0-60, top speed, weight, drivetrain, engine) researched online, with prices
  scaled from real prices. Give each car a renamed, non-trademark name and a 1-7 star rating.
- **Rebuild the engine, pops, burble, flame and idle audio from scratch with ElevenLabs.** The
  current system is "terrible". Target the quality of top Roblox car games (real tuned-car
  audio). This is a quality bar only: no copying another game's assets.
- **Detailed Blender models for every car**, from online reference photos. Original designs:
  no logos or badges.
- **A big tuning shop** in a warehouse outside the city: busy NPC mechanics, cars on lifts, and a
  3D interactive bay. Exhaust options are taught clearly (muffler, resonator and cat deletes);
  turbo stages 1-4 make a real difference to sound and power; everything else stays simple.
  Cosmetics and flames are included.
- **Armoured SUV with a roof machine gun** as the priciest car: 2 seats, a 360° third-person
  turret that can destroy cars and cruisers and kill NPCs and players. All spawn points are safe
  havens.
- **Starting cash**: new players get enough to buy any one Tier 1 car.
- **Split with Abdur's AI.**

Still carried over from the earlier list: ramps (in progress), get in and out of the car, the two
gas-station lobbies (7 outskirts / 5 city, server size 12, already set), a global traffic cap, and
walkable hero buildings.

## Roster (real model -> game name; specs from web research at build time)
- **Tier 1 Starter** (4, same real engines): Acura TLX A-Spec -> "Akura TL-S"; Hyundai Elantra N
  -> "Hyundai-style Elantra"; Honda Civic Type R -> "Civik Type-X"; Mercedes C300 -> "Merc C3".
- **Tier 2 Entry**: Audi S5 B8.5 3.0 supercharged; BMW M440i Gran Coupe; Toyota Camry TRD;
  Nissan Z.
- **Tier 3**: Mustang GT 5.0 NA; BMW M3 Competition; Supra Mk4; Mercedes-AMG C63; Audi RS3.
- **Tier 4**: Porsche 911; Corvette C8 ZR1; Nissan GT-R; Audi R8 V10.
- **Tier 5 Hyper** ("tier 6" in the request): Lamborghini SVJ V10; Ferrari 812 Superfast V12;
  McLaren P1; Bugatti Chiron.
- **Special**: Armoured SUV with a roof gun (most expensive).

Final names are chosen when built: recognisable, but no trademarks. Each car stores real stats
(hp, lb-ft, 0-60, top speed, kg, drivetrain, engine layout, aspiration) and stars (1-7) from a
formula over power-to-weight, 0-60, top speed and handling. Game handling maps from real numbers:
`AccelMph` from 0-60, `MaxSpeedMph` scaled, steering from weight and drivetrain.
Prices: real price / 4 in game $, about $8k-$15k for Tier 1. **Starting cash = $15,000**, enough
for any Tier 1 car. Old saves: owned old cars are refunded as cash, then the new data loads.

## Who does what
**Nafis's AI (me):**
1. **Car data** (`CarConfig.Vehicles`): researched specs, names, stars, prices; save migration.
2. **Audio rebuild with ElevenLabs** through the ElevenLabs MCP, following the vault recipe:
   - 3-4 RPM loops per engine for on-load and off-load, crossfaded with equal-power curves.
   - Idle, burble, pops, bangs, flames and turbo / blow-off / supercharger layers.
   - Rebuild `CarSounds` sample mode to match.
   - Exhaust mods (deletes, stages) change gain, EQ and pop rate.
   - Nafis reviews the takes before they're uploaded.
3. **Blender models** for all 22 cars, extending `tools/blender/cars.py` specs with more detail.
   Done in batches by tier, Tier 1 first.
4. **Tuning backend**: an `Upgrades` rework covering exhaust (muffler / resonator / cat delete,
   full straight pipe), turbo or supercharger stages 1-4 (+hp and +loudness per stage),
   transmission, tyres, cosmetics (kits, paint, flames).
5. **Tuning-shop building** in Blender (warehouse, lifts, tool walls, parked project cars), its
   location outside the city, and the drive-in bay trigger.
6. **Armoured SUV vehicle**: model, 2 seats, turret mount.
7. Still carried over: ramps, get in and out, lobbies, traffic cap, hero buildings.

**Abdur's AI:**
1. **Tuning-shop UI**: the 3D interactive bay screens and the explanations of each exhaust option.
2. **Shop NPC mechanics**: walking and working animation loops.
3. **Machine-gun combat**: the 360° third-person turret control, bullets and damage, destroying
   cars and cruisers, killing NPCs and players, and safe havens at all spawns. Server-validated.
4. **New-player cash and garage UI** for the new roster (stars, real stats display).
5. Already queued: more city people, NPCs plus friends, subtitle overlap, cruiser glow.

## Order
1. Car data and specs research, plus save migration, using the existing bodies as placeholders.
2. Audio rebuild, one engine family at a time, with Nafis reviewing.
3. Tier 1 Blender models, then the other tiers.
4. Tuning backend, then the shop building (Abdur builds the UI and NPCs in parallel).
5. Armoured SUV, with Abdur's turret.
6. The carried-over items.

## Verification
- Every step: `selene src` and `stylua --check src`.
- Studio play tests through the MCP (DevDrive, RunRecorder), and the Garage list checked against
  the spec table.
- Nafis listens to audio takes before upload.
- Nafis plays a human test after each milestone; his runs are recorded and analysed.

## Implementation notes (roster -> CarConfig.Vehicles)
- Real -> game handling: MaxSpeedMph = 160 + (realTop - 130) * 0.65; AccelMph = 34 + (7 - zeroTo60) * 10;
  BrakeMph 130 (T1) .. 170 (T5); GripAccel 360 (T1) .. 450 (T5); steering ~2.3 / 0.9, RWD slightly
  looser, AWD steadier. Store real stats in a Real = {Hp, Torque, ZeroTo60, TopMph, Drive, Engine} table.
- Engine sound keys until the audio rebuild: I4, I5, V6 (NA V6), V6SC (S5), V6TT (twin-turbo
  V6 / I6 / flat-6), V8 (NA V8), V8TT, V10, V12; W16 -> V8TT for now.
- Placeholder bodies (Skin) until the Blender models: sedans -> SportSedan/Starter, hatch -> HotHatch,
  coupes -> Coupe, Mustang -> Muscle, supercars -> Supercar/GT, hypers -> Hypercar, Bastion -> Armored.
- New players: $15,000 cash and no car. Old saves: owned old cars are refunded at their old price.

## Tuning rules from Nafis (2026-11-12)
- Every performance part that can be staged is staged 1-4: turbo AND supercharger stages, ECU, intake, transmission, tyres, suspension, brakes, weight.
- Only the EXHAUST is advanced + 3D interactive: players control loudness AND their pops (off / burble / crackle / bangs; flames on super + hyper).
- V10 and V12 cars: exhaust is ONE full aftermarket exhaust package (no separate muffler / resonator / cat deletes).

## Done
- Roster live in CarConfig (22 cars, makeCar() maps real specs to handling; Real + Stars fields; Garage.Get exposes them).
- Save v2: new players $15,000 + no car; old cars refunded; PlayerCars sets NeedsCar and spawns nothing until a car is owned; menu PLAY -> "BUY YOUR FIRST CAR" opens the Garage.
- Stock engine sounds for all 22 cars (66 clips, CarConfig.StockSounds; idle / cruise / start, rpm-driven pitch, rev limiter, induction whine + blow-off scaled by tune). Nafis can still re-pick takes on the picker page.
- Tuning v2 (Shared/Tuning, Server/TuningShop, Client/TuningShop; spec docs/tuning-spec-2026-11-12.md):
  - 3D exhaust editor: per-car real layouts (downpipes, headers, cats, resonators, mufflers - as many as the real car has), highlight boxes at their spots, Stock / None / aftermarket options with prices and LOUD / RAW / POPS, HEAR IT preview. V10 / V12 cars keep the one full-package rule.
  - Stages 1-4: ECU, turbo / supercharger / cams (whichever the real car has), intercooler (forced induction only), intake, fuel, clutch, gearbox, final drive, differential, tyres, suspension, brakes, weight, nitrous.
  - Dyno tab (stock vs tuned curves, RUN DYNO sweep) and a SOUND tab (loudness, pops).
  - Flames only on V10 / V12 cars (Client/Backfire); pops on every car.
  - Garage shows "TUNED: N stages · M exhaust parts"; T key / TUNE button opens the shop (anywhere for now: REQUIRE_IN_SHOP waits for the warehouse import).
- Garage: 5 tiers with stars and real specs, tier filter chips, confirm tap for $50k+ cars, compare vs the car you drive, top-3 top-speed records per car.
- Tuning shop warehouse kit (TuningShop, CarLift, ExhaustRig) and Tier 1 car bodies exported from Blender; placement script ready (waits for import).
- Bastion: roof gun (server-validated fire, heat, hit points, safe zones, hit markers, own SFX, muzzle flash, Blender gun model) + armour pass on the body.
- Still open: Nafis's engine take picks, imports (see docs/import-list.md), Tier 2-5 Blender bodies, web-check of Tier 2-5 specs, shop NPC mechanics.

## Audio v2 progress
- ElevenLabs flow "Highway Race - Engines v2 (I4 turbo)" id 1QgfdW4BOPnSSr5BoDxs: I4T_Idle, OnLow (3000), OnMid (5000), OnHigh (7000), OffOverrun (4000 coast), Pops (one-shot), BlowOff; 3 takes each. Waiting for Nafis to listen and pick before upload. Then: wire into CarSounds v2 (on/off-load sets, equal-power crossfade, rpmRef pitch 0.5-2.0, 50-120 ms smoothing), then the other families: I5, V6 NA, V6 SC, I6/V6 TT, V8 NA, V8 TT, V10, V12, W16.

## Stock engine clips (ElevenLabs, 2026-11-12)
Nafis's spec: 4 clips per car (cold start + idle 5 s, rev sweep 4 s, full-throttle pass 6 s, 3,000 rpm cruise loop 4 s), stock only, 2 takes each. Nafis picks takes, then I download, upload to Roblox and wire them into the new CarSounds (pitch from live rpm; Tuning SndLoud/SndRaw/SndPops layer on top).
- Tier 1 (TLX, Elantra N, Civic Type R, C300): https://elevenlabs.io/app/flows/WHTxvxUKUfs53CbqGKv3
- Tier 2 (S5, M440i, Camry TRD, Nissan Z): https://elevenlabs.io/app/flows/l8bZtN5t4F5QXOs8vQZ0
- Tier 3 (Mustang GT, M3 Comp, Supra Mk4, C63 6.2, RS3): https://elevenlabs.io/app/flows/eWYAqjr3Z273VHmpVXdp
- Tier 4 (911 S, Z06, GT-R, R8): https://elevenlabs.io/app/flows/3ANC856EzjvTtrywU3vN
- Tier 5 (Huracan STO, 812, P1, Chiron): https://elevenlabs.io/app/flows/0eT8B7wfCvlcOij0eKpz
- Bastion (armoured SUV, 6.2 SC V8 650-6,200 rpm): added to the Tier 5 flow.
- Runs are capped at 8 nodes x 2 takes (the status viewer allows 20 sessions max).
- Roof gun SFX flow "Highway Race - Roof gun SFX" id hwVSiIiqnOkxb66TmtwE: GunShot (102812252749683, 102444104022099, 76206436920359), BulletImpact (91242112146881, 134348715450494, 124730892433142), Overheat (77021935602261, 106483232549333, 116210593839680). Raw files in audio-raw/elevenlabs/gun (git-ignored).
- Shop SFX (same flow, shop nodes): ShopBed 128544242518759; tools ImpactWrench 84425794402861, 124558192660032; Ratchet 102920725581469, 79997238975409; ToolClank 79255787347543; AirHiss 137601424962005, 83223424100868. Raw in audio-raw/elevenlabs/shop.
