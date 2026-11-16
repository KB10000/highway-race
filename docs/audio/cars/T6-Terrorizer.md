# Terrorizer — sound spec

- **Real counterpart:** (original) monster demolition machine
- **Engine:** giant supercharged V16-style monster engine (fictional)
- **Aspiration:** twin superchargers  |  **Gearbox:** sequential  |  **Exhaust:** huge upright stacks
- **Idle / redline:** 500 / 6000 rpm
- **Character (what it must sound like):** Earth-shaking idle, supercharger howl, flame-throwing bangs; sounds like it eats cars (Nitro Demolition perk).
- **Tone target:** extreme sub-bass, distorted grind

## Firing frequency at each rpm point

Loops are checked against this (rpm / 60 x cylinders / 2).

| Layer | rpm | Firing frequency |
|---|---|---|
| idle | 500 | 67 Hz |
| on-load | 1500 | 200 Hz |
| on-load | 2400 | 320 Hz |
| on-load | 3300 | 440 Hz |
| on-load | 4200 | 560 Hz |
| on-load | 5100 | 680 Hz |
| on-load | 6000 | 800 Hz |
| off-load | 1500 | 200 Hz |
| off-load | 3300 | 440 Hz |
| off-load | 5100 | 680 Hz |
| cruise | 1500 | 200 Hz |
| cruise | 2400 | 320 Hz |
| cruise | 3300 | 440 Hz |

## Mix targets

- **High-pass:** 33 Hz (half the idle firing frequency); sub kept mono.
- **Bass / depth:** keep 66-800 Hz fundamentals and their 2nd harmonics intact.
- **Tone:** extreme sub-bass, distorted grind.
- **Rasp / texture / impact / ambience / stereo / loudness:** as in the category list (`docs/audio/exhaust-categories.md`, Engineering table).

## Clips to generate

| # | Category | Clip | Loop | Length | Prompt |
|---|---|---|---|---|---|
| 1 | A Ignition | `starter_crank` | one-shot | 3 s | monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks, starter motor cranking two seconds before the engine catches, exterior |
| 2 | A Ignition | `start_catch_flare` | one-shot | 5 s | monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks, engine fires and flares to high rpm then settles to fast idle, cold start, exterior rear |
| 3 | A Ignition | `cold_idle` | loop | 6 s | monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks, cold-start fast idle around 1000 rpm, steady, exterior rear |
| 4 | A Ignition | `shutdown` | one-shot | 3 s | monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks, key off, engine dies with a short shudder, exterior |
| 5 | A Ignition | `stall` | one-shot | 2 s | monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks, engine stalls on a bad clutch release, cough and shudder |
| 6 | B Idle | `idle` | loop | 6 s | monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks, warm idle at 500 rpm, steady seamless loop, exterior rear |
| 7 | B Idle | `idle_lope` | loop | 6 s | monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks, idle with uneven cam lope and exhaust burble, seamless loop |
| 8 | C On-load revs | `on_1500` | loop | 6 s | monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks, full throttle under load holding steady 1500 rpm, seamless loop, exterior rear, no gear changes |
| 9 | C On-load revs | `on_2400` | loop | 6 s | monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks, full throttle under load holding steady 2400 rpm, seamless loop, exterior rear, no gear changes |
| 10 | C On-load revs | `on_3300` | loop | 6 s | monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks, full throttle under load holding steady 3300 rpm, seamless loop, exterior rear, no gear changes |
| 11 | C On-load revs | `on_4200` | loop | 6 s | monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks, full throttle under load holding steady 4200 rpm, seamless loop, exterior rear, no gear changes |
| 12 | C On-load revs | `on_5100` | loop | 6 s | monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks, full throttle under load holding steady 5100 rpm, seamless loop, exterior rear, no gear changes |
| 13 | C On-load revs | `on_6000` | loop | 6 s | monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks, full throttle under load holding steady 6000 rpm, seamless loop, exterior rear, no gear changes |
| 14 | D Off-load revs | `off_1500` | loop | 6 s | monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks, off throttle coasting at 1500 rpm, engine braking overrun, seamless loop, exterior rear |
| 15 | D Off-load revs | `off_3300` | loop | 6 s | monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks, off throttle coasting at 3300 rpm, engine braking overrun, seamless loop, exterior rear |
| 16 | D Off-load revs | `off_5100` | loop | 6 s | monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks, off throttle coasting at 5100 rpm, engine braking overrun, seamless loop, exterior rear |
| 17 | E Cruise (part throttle) | `cruise_1500` | loop | 6 s | monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks, light throttle cruising at 1500 rpm, exhaust drone and resonance, seamless loop, interior cabin |
| 18 | E Cruise (part throttle) | `cruise_2400` | loop | 6 s | monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks, light throttle cruising at 2400 rpm, exhaust drone and resonance, seamless loop, interior cabin |
| 19 | E Cruise (part throttle) | `cruise_3300` | loop | 6 s | monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks, light throttle cruising at 3300 rpm, exhaust drone and resonance, seamless loop, interior cabin |
| 20 | F Throttle transients | `blip` | one-shot | 3 s | monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks, single sharp throttle blip in neutral, rev up and fall |
| 21 | F Throttle transients | `rev_hang` | one-shot | 3 s | monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks, revs fall slowly after a blip, rev hang decay |
| 22 | F Throttle transients | `tip_in` | one-shot | 2 s | monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks, stab the throttle from coasting, sudden load and bark |
| 23 | F Throttle transients | `lift_off` | one-shot | 2 s | monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks, sudden lift off the throttle at high rpm, chop |
| 24 | F Throttle transients | `limiter` | one-shot | 3 s | monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks, bouncing off the rev limiter at 6000 rpm, rapid brap brap |
| 25 | F Throttle transients | `launch` | one-shot | 4 s | monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks, launch control two-step holding revs then launching |
| 26 | F Throttle transients | `full_sweep` | one-shot | 6 s | monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks, single full throttle pull from idle to 6000 rpm redline in one gear, exterior rear |
| 27 | G Exhaust character | `pops_light` | one-shot | 3 s | monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks, light exhaust crackles and pops on overrun, a few small pops |
| 28 | G Exhaust character | `pops_heavy` | one-shot | 3 s | monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks, heavy aggressive overrun crackle and popping, many pops |
| 29 | G Exhaust character | `backfire_single` | one-shot | 1.5 s | monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks, single loud exhaust backfire bang |
| 30 | G Exhaust character | `backfire_double` | one-shot | 2 s | monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks, two loud exhaust backfire bangs in a row with flame |
| 31 | G Exhaust character | `burble` | loop | 5 s | monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks, lift-off exhaust burble and gurgle at low rpm, seamless loop |
| 32 | G Exhaust character | `rasp` | loop | 5 s | monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks, high rpm raspy exhaust edge layer, seamless loop |
| 33 | G Exhaust character | `drone` | loop | 6 s | monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks, exhaust drone resonance at highway cruise, low hum, seamless loop |
| 34 | G Exhaust character | `valve_closed` | one-shot | 4 s | monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks, exhaust valves closed, quiet muffled pass under light throttle |
| 35 | G Exhaust character | `valve_open` | one-shot | 4 s | monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks, exhaust valves open, loud pass under light throttle |
| 36 | H Forced induction | `sc_whine_low` | loop | 5 s | monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks, supercharger whine at low rpm, seamless loop |
| 37 | H Forced induction | `sc_whine_high` | loop | 5 s | monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks, supercharger whine screaming at high rpm, seamless loop |
| 38 | I Transmission | `upshift` | one-shot | 2 s | monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks, sequential race gearbox upshift at high rpm, ignition cut and the next gear catching |
| 39 | I Transmission | `upshift_crack` | one-shot | 1.5 s | monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks, fast upshift with exhaust crack from the ignition cut |
| 40 | I Transmission | `downshift_blip` | one-shot | 2 s | monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks, sequential race downshift with rev-match throttle blip |
| 41 | I Transmission | `gear_whine` | loop | 5 s | monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks, drivetrain gear whine rising with speed, seamless loop |
| 42 | I Transmission | `reverse_whine` | loop | 4 s | monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks, reverse gear whine while backing up, seamless loop |
| 43 | J Intake & mechanical | `intake_roar` | loop | 5 s | monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks, intake roar at full throttle heard from the engine bay, seamless loop |
| 44 | J Intake & mechanical | `throttle_snap` | one-shot | 1 s | monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks, throttle body snapping open, intake gulp |
| 45 | J Intake & mechanical | `valvetrain` | loop | 4 s | monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks, valvetrain and injector ticking at idle, close mic, seamless loop |
| 46 | J Intake & mechanical | `tick_down` | one-shot | 5 s | monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks, hot exhaust and engine ticking and pinging while cooling after shutdown |
| 47 | J Intake & mechanical | `cooling_fan` | loop | 5 s | monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks, radiator cooling fan running after shutdown, seamless loop |
| 48 | L Perspective | `interior_wot` | loop | 5 s | monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks, heard from inside the cabin at full throttle, muffled, boomy, structural resonance |
| 49 | L Perspective | `exterior_front` | loop | 5 s | monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks, heard from the front of the car at full throttle, intake and engine |
| 50 | L Perspective | `flyby` | one-shot | 4 s | monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks, high speed flyby past a stationary listener, doppler |
| 51 | L Perspective | `distant` | loop | 5 s | monstrous supercharged sixteen-cylinder demolition truck engine, huge upright exhaust stacks, distant engine at full throttle far away, thin and echoing |
| 52 | M Perk sounds | `ram_smash` | one-shot | 3 s | monstrous demolition engine roaring as it smashes through cars, metal crunch |

## Nafis's notes

(keep / change)
