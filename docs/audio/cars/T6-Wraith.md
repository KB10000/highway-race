# Wraith — sound spec

- **Real counterpart:** (original) phasing ghost car
- **Engine:** fictional phantom engine
- **Aspiration:** fictional  |  **Gearbox:** seamless  |  **Exhaust:** spectral vents
- **Idle / redline:** 600 / 7000 rpm
- **Character (what it must sound like):** Low muffled V8 heard through a haze, eerie whooshes when it phases (Phase perk).
- **Tone target:** dark, filtered, wide reverb tail

## Firing frequency at each rpm point

Loops are checked against this (rpm / 60 x cylinders / 2).

| Layer | rpm | Firing frequency |
|---|---|---|
| idle | 600 | 40 Hz |
| on-load | 1500 | 100 Hz |
| on-load | 2600 | 173 Hz |
| on-load | 3700 | 247 Hz |
| on-load | 4800 | 320 Hz |
| on-load | 5900 | 393 Hz |
| on-load | 7000 | 467 Hz |
| off-load | 1500 | 100 Hz |
| off-load | 3700 | 247 Hz |
| off-load | 5900 | 393 Hz |
| cruise | 1500 | 100 Hz |
| cruise | 2600 | 173 Hz |
| cruise | 3700 | 247 Hz |

## Mix targets

- **High-pass:** 20 Hz (half the idle firing frequency); sub kept mono.
- **Bass / depth:** keep 40-466 Hz fundamentals and their 2nd harmonics intact.
- **Tone:** dark, filtered, wide reverb tail.
- **Rasp / texture / impact / ambience / stereo / loudness:** as in the category list (`docs/audio/exhaust-categories.md`, Engineering table).

## Clips to generate

| # | Category | Clip | Loop | Length | Prompt |
|---|---|---|---|---|---|
| 1 | A Ignition | `starter_crank` | one-shot | 3 s | ghostly dark muscle car engine with eerie spectral whooshes, starter motor cranking two seconds before the engine catches, exterior |
| 2 | A Ignition | `start_catch_flare` | one-shot | 5 s | ghostly dark muscle car engine with eerie spectral whooshes, engine fires and flares to high rpm then settles to fast idle, cold start, exterior rear |
| 3 | A Ignition | `cold_idle` | loop | 6 s | ghostly dark muscle car engine with eerie spectral whooshes, cold-start fast idle around 1100 rpm, steady, exterior rear |
| 4 | A Ignition | `shutdown` | one-shot | 3 s | ghostly dark muscle car engine with eerie spectral whooshes, key off, engine dies with a short shudder, exterior |
| 5 | A Ignition | `stall` | one-shot | 2 s | ghostly dark muscle car engine with eerie spectral whooshes, engine stalls on a bad clutch release, cough and shudder |
| 6 | B Idle | `idle` | loop | 6 s | ghostly dark muscle car engine with eerie spectral whooshes, warm idle at 600 rpm, steady seamless loop, exterior rear |
| 7 | B Idle | `idle_lope` | loop | 6 s | ghostly dark muscle car engine with eerie spectral whooshes, idle with uneven cam lope and exhaust burble, seamless loop |
| 8 | C On-load revs | `on_1500` | loop | 6 s | ghostly dark muscle car engine with eerie spectral whooshes, full throttle under load holding steady 1500 rpm, seamless loop, exterior rear, no gear changes |
| 9 | C On-load revs | `on_2600` | loop | 6 s | ghostly dark muscle car engine with eerie spectral whooshes, full throttle under load holding steady 2600 rpm, seamless loop, exterior rear, no gear changes |
| 10 | C On-load revs | `on_3700` | loop | 6 s | ghostly dark muscle car engine with eerie spectral whooshes, full throttle under load holding steady 3700 rpm, seamless loop, exterior rear, no gear changes |
| 11 | C On-load revs | `on_4800` | loop | 6 s | ghostly dark muscle car engine with eerie spectral whooshes, full throttle under load holding steady 4800 rpm, seamless loop, exterior rear, no gear changes |
| 12 | C On-load revs | `on_5900` | loop | 6 s | ghostly dark muscle car engine with eerie spectral whooshes, full throttle under load holding steady 5900 rpm, seamless loop, exterior rear, no gear changes |
| 13 | C On-load revs | `on_7000` | loop | 6 s | ghostly dark muscle car engine with eerie spectral whooshes, full throttle under load holding steady 7000 rpm, seamless loop, exterior rear, no gear changes |
| 14 | D Off-load revs | `off_1500` | loop | 6 s | ghostly dark muscle car engine with eerie spectral whooshes, off throttle coasting at 1500 rpm, engine braking overrun, seamless loop, exterior rear |
| 15 | D Off-load revs | `off_3700` | loop | 6 s | ghostly dark muscle car engine with eerie spectral whooshes, off throttle coasting at 3700 rpm, engine braking overrun, seamless loop, exterior rear |
| 16 | D Off-load revs | `off_5900` | loop | 6 s | ghostly dark muscle car engine with eerie spectral whooshes, off throttle coasting at 5900 rpm, engine braking overrun, seamless loop, exterior rear |
| 17 | E Cruise (part throttle) | `cruise_1500` | loop | 6 s | ghostly dark muscle car engine with eerie spectral whooshes, light throttle cruising at 1500 rpm, exhaust drone and resonance, seamless loop, interior cabin |
| 18 | E Cruise (part throttle) | `cruise_2600` | loop | 6 s | ghostly dark muscle car engine with eerie spectral whooshes, light throttle cruising at 2600 rpm, exhaust drone and resonance, seamless loop, interior cabin |
| 19 | E Cruise (part throttle) | `cruise_3700` | loop | 6 s | ghostly dark muscle car engine with eerie spectral whooshes, light throttle cruising at 3700 rpm, exhaust drone and resonance, seamless loop, interior cabin |
| 20 | F Throttle transients | `blip` | one-shot | 3 s | ghostly dark muscle car engine with eerie spectral whooshes, single sharp throttle blip in neutral, rev up and fall |
| 21 | F Throttle transients | `rev_hang` | one-shot | 3 s | ghostly dark muscle car engine with eerie spectral whooshes, revs fall slowly after a blip, rev hang decay |
| 22 | F Throttle transients | `tip_in` | one-shot | 2 s | ghostly dark muscle car engine with eerie spectral whooshes, stab the throttle from coasting, sudden load and bark |
| 23 | F Throttle transients | `lift_off` | one-shot | 2 s | ghostly dark muscle car engine with eerie spectral whooshes, sudden lift off the throttle at high rpm, chop |
| 24 | F Throttle transients | `limiter` | one-shot | 3 s | ghostly dark muscle car engine with eerie spectral whooshes, bouncing off the rev limiter at 7000 rpm, rapid brap brap |
| 25 | F Throttle transients | `launch` | one-shot | 4 s | ghostly dark muscle car engine with eerie spectral whooshes, launch control two-step holding revs then launching |
| 26 | F Throttle transients | `full_sweep` | one-shot | 6 s | ghostly dark muscle car engine with eerie spectral whooshes, single full throttle pull from idle to 7000 rpm redline in one gear, exterior rear |
| 27 | G Exhaust character | `pops_light` | one-shot | 3 s | ghostly dark muscle car engine with eerie spectral whooshes, light exhaust crackles and pops on overrun, a few small pops |
| 28 | G Exhaust character | `pops_heavy` | one-shot | 3 s | ghostly dark muscle car engine with eerie spectral whooshes, heavy aggressive overrun crackle and popping, many pops |
| 29 | G Exhaust character | `backfire_single` | one-shot | 1.5 s | ghostly dark muscle car engine with eerie spectral whooshes, single loud exhaust backfire bang |
| 30 | G Exhaust character | `backfire_double` | one-shot | 2 s | ghostly dark muscle car engine with eerie spectral whooshes, two loud exhaust backfire bangs in a row with flame |
| 31 | G Exhaust character | `burble` | loop | 5 s | ghostly dark muscle car engine with eerie spectral whooshes, lift-off exhaust burble and gurgle at low rpm, seamless loop |
| 32 | G Exhaust character | `rasp` | loop | 5 s | ghostly dark muscle car engine with eerie spectral whooshes, high rpm raspy exhaust edge layer, seamless loop |
| 33 | G Exhaust character | `drone` | loop | 6 s | ghostly dark muscle car engine with eerie spectral whooshes, exhaust drone resonance at highway cruise, low hum, seamless loop |
| 34 | G Exhaust character | `valve_closed` | one-shot | 4 s | ghostly dark muscle car engine with eerie spectral whooshes, exhaust valves closed, quiet muffled pass under light throttle |
| 35 | G Exhaust character | `valve_open` | one-shot | 4 s | ghostly dark muscle car engine with eerie spectral whooshes, exhaust valves open, loud pass under light throttle |
| 36 | I Transmission | `upshift` | one-shot | 2 s | ghostly dark muscle car engine with eerie spectral whooshes, automatic gearbox upshift at high rpm, ignition cut and the next gear catching |
| 37 | I Transmission | `upshift_crack` | one-shot | 1.5 s | ghostly dark muscle car engine with eerie spectral whooshes, fast upshift with exhaust crack from the ignition cut |
| 38 | I Transmission | `downshift_blip` | one-shot | 2 s | ghostly dark muscle car engine with eerie spectral whooshes, automatic downshift with rev-match throttle blip |
| 39 | I Transmission | `gear_whine` | loop | 5 s | ghostly dark muscle car engine with eerie spectral whooshes, drivetrain gear whine rising with speed, seamless loop |
| 40 | I Transmission | `reverse_whine` | loop | 4 s | ghostly dark muscle car engine with eerie spectral whooshes, reverse gear whine while backing up, seamless loop |
| 41 | J Intake & mechanical | `intake_roar` | loop | 5 s | ghostly dark muscle car engine with eerie spectral whooshes, intake roar at full throttle heard from the engine bay, seamless loop |
| 42 | J Intake & mechanical | `throttle_snap` | one-shot | 1 s | ghostly dark muscle car engine with eerie spectral whooshes, throttle body snapping open, intake gulp |
| 43 | J Intake & mechanical | `valvetrain` | loop | 4 s | ghostly dark muscle car engine with eerie spectral whooshes, valvetrain and injector ticking at idle, close mic, seamless loop |
| 44 | J Intake & mechanical | `tick_down` | one-shot | 5 s | ghostly dark muscle car engine with eerie spectral whooshes, hot exhaust and engine ticking and pinging while cooling after shutdown |
| 45 | J Intake & mechanical | `cooling_fan` | loop | 5 s | ghostly dark muscle car engine with eerie spectral whooshes, radiator cooling fan running after shutdown, seamless loop |
| 46 | L Perspective | `interior_wot` | loop | 5 s | ghostly dark muscle car engine with eerie spectral whooshes, heard from inside the cabin at full throttle, muffled, boomy, structural resonance |
| 47 | L Perspective | `exterior_front` | loop | 5 s | ghostly dark muscle car engine with eerie spectral whooshes, heard from the front of the car at full throttle, intake and engine |
| 48 | L Perspective | `flyby` | one-shot | 4 s | ghostly dark muscle car engine with eerie spectral whooshes, high speed flyby past a stationary listener, doppler |
| 49 | L Perspective | `distant` | loop | 5 s | ghostly dark muscle car engine with eerie spectral whooshes, distant engine at full throttle far away, thin and echoing |
| 50 | M Perk sounds | `phase_out` | one-shot | 2 s | ghostly phase-out whoosh, car fading into a spirit |
| 51 | M Perk sounds | `phase_in` | one-shot | 2 s | ghostly phase-in, spectral rush materialising |

## Nafis's notes

(keep / change)
