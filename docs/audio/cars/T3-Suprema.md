# Toyoda Suprema Mk4 — sound spec

- **Real counterpart:** Toyota Supra Mk4 (A80)
- **Engine:** 3.0 L sequential twin-turbo inline-6 (2JZ-GTE), 320 hp
- **Aspiration:** sequential twin turbo  |  **Gearbox:** 6-speed manual  |  **Exhaust:** aftermarket-style big-bore single exhaust (tuner icon)
- **Idle / redline:** 750 / 6800 rpm
- **Character (what it must sound like):** Iconic tuner inline-6: smooth howl, loud turbo spool, big blow-off and flutter, raspy at the top.
- **Tone target:** smooth howl, strong turbo whistle 3-6 kHz

## Firing frequency at each rpm point

Loops are checked against this (rpm / 60 x cylinders / 2).

| Layer | rpm | Firing frequency |
|---|---|---|
| idle | 750 | 38 Hz |
| on-load | 1600 | 80 Hz |
| on-load | 2600 | 130 Hz |
| on-load | 3600 | 180 Hz |
| on-load | 4700 | 235 Hz |
| on-load | 5800 | 290 Hz |
| on-load | 6800 | 340 Hz |
| off-load | 1600 | 80 Hz |
| off-load | 3600 | 180 Hz |
| off-load | 5800 | 290 Hz |
| cruise | 1600 | 80 Hz |
| cruise | 2600 | 130 Hz |
| cruise | 3600 | 180 Hz |

## Mix targets

- **High-pass:** 20 Hz (half the idle firing frequency); sub kept mono.
- **Bass / depth:** keep 37-340 Hz fundamentals and their 2nd harmonics intact.
- **Tone:** smooth howl, strong turbo whistle 3-6 kHz.
- **Rasp / texture / impact / ambience / stereo / loudness:** as in the category list (`docs/audio/exhaust-categories.md`, Engineering table).

## Clips to generate

| # | Category | Clip | Loop | Length | Prompt |
|---|---|---|---|---|---|
| 1 | A Ignition | `starter_crank` | one-shot | 3 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, starter motor cranking two seconds before the engine catches, exterior |
| 2 | A Ignition | `start_catch_flare` | one-shot | 5 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, engine fires and flares to high rpm then settles to fast idle, cold start, exterior rear |
| 3 | A Ignition | `cold_idle` | loop | 6 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, cold-start fast idle around 1250 rpm, steady, exterior rear |
| 4 | A Ignition | `shutdown` | one-shot | 3 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, key off, engine dies with a short shudder, exterior |
| 5 | A Ignition | `stall` | one-shot | 2 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, engine stalls on a bad clutch release, cough and shudder |
| 6 | B Idle | `idle` | loop | 6 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, warm idle at 750 rpm, steady seamless loop, exterior rear |
| 7 | B Idle | `idle_lope` | loop | 6 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, idle with uneven cam lope and exhaust burble, seamless loop |
| 8 | C On-load revs | `on_1600` | loop | 6 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, full throttle under load holding steady 1600 rpm, seamless loop, exterior rear, no gear changes |
| 9 | C On-load revs | `on_2600` | loop | 6 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, full throttle under load holding steady 2600 rpm, seamless loop, exterior rear, no gear changes |
| 10 | C On-load revs | `on_3600` | loop | 6 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, full throttle under load holding steady 3600 rpm, seamless loop, exterior rear, no gear changes |
| 11 | C On-load revs | `on_4700` | loop | 6 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, full throttle under load holding steady 4700 rpm, seamless loop, exterior rear, no gear changes |
| 12 | C On-load revs | `on_5800` | loop | 6 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, full throttle under load holding steady 5800 rpm, seamless loop, exterior rear, no gear changes |
| 13 | C On-load revs | `on_6800` | loop | 6 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, full throttle under load holding steady 6800 rpm, seamless loop, exterior rear, no gear changes |
| 14 | D Off-load revs | `off_1600` | loop | 6 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, off throttle coasting at 1600 rpm, engine braking overrun, seamless loop, exterior rear |
| 15 | D Off-load revs | `off_3600` | loop | 6 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, off throttle coasting at 3600 rpm, engine braking overrun, seamless loop, exterior rear |
| 16 | D Off-load revs | `off_5800` | loop | 6 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, off throttle coasting at 5800 rpm, engine braking overrun, seamless loop, exterior rear |
| 17 | E Cruise (part throttle) | `cruise_1600` | loop | 6 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, light throttle cruising at 1600 rpm, exhaust drone and resonance, seamless loop, interior cabin |
| 18 | E Cruise (part throttle) | `cruise_2600` | loop | 6 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, light throttle cruising at 2600 rpm, exhaust drone and resonance, seamless loop, interior cabin |
| 19 | E Cruise (part throttle) | `cruise_3600` | loop | 6 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, light throttle cruising at 3600 rpm, exhaust drone and resonance, seamless loop, interior cabin |
| 20 | F Throttle transients | `blip` | one-shot | 3 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, single sharp throttle blip in neutral, rev up and fall |
| 21 | F Throttle transients | `rev_hang` | one-shot | 3 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, revs fall slowly after a blip, rev hang decay |
| 22 | F Throttle transients | `tip_in` | one-shot | 2 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, stab the throttle from coasting, sudden load and bark |
| 23 | F Throttle transients | `lift_off` | one-shot | 2 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, sudden lift off the throttle at high rpm, chop |
| 24 | F Throttle transients | `limiter` | one-shot | 3 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, bouncing off the rev limiter at 6800 rpm, rapid brap brap |
| 25 | F Throttle transients | `launch` | one-shot | 4 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, launch control two-step holding revs then launching |
| 26 | F Throttle transients | `full_sweep` | one-shot | 6 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, single full throttle pull from idle to 6800 rpm redline in one gear, exterior rear |
| 27 | G Exhaust character | `pops_light` | one-shot | 3 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, light exhaust crackles and pops on overrun, a few small pops |
| 28 | G Exhaust character | `pops_heavy` | one-shot | 3 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, heavy aggressive overrun crackle and popping, many pops |
| 29 | G Exhaust character | `backfire_single` | one-shot | 1.5 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, single loud exhaust backfire bang |
| 30 | G Exhaust character | `backfire_double` | one-shot | 2 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, two loud exhaust backfire bangs in a row with flame |
| 31 | G Exhaust character | `burble` | loop | 5 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, lift-off exhaust burble and gurgle at low rpm, seamless loop |
| 32 | G Exhaust character | `rasp` | loop | 5 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, high rpm raspy exhaust edge layer, seamless loop |
| 33 | G Exhaust character | `drone` | loop | 6 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, exhaust drone resonance at highway cruise, low hum, seamless loop |
| 34 | G Exhaust character | `valve_closed` | one-shot | 4 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, exhaust valves closed, quiet muffled pass under light throttle |
| 35 | G Exhaust character | `valve_open` | one-shot | 4 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, exhaust valves open, loud pass under light throttle |
| 36 | H Forced induction | `spool` | one-shot | 4 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, turbo spooling up under full throttle, rising whistle, no engine |
| 37 | H Forced induction | `boost_hiss` | loop | 5 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, turbo boost hiss at full boost, seamless loop |
| 38 | H Forced induction | `blowoff` | one-shot | 1.5 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, blow-off valve release on lift, sharp pssh |
| 39 | H Forced induction | `flutter` | one-shot | 1.5 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, compressor surge flutter on lift, stututu |
| 40 | H Forced induction | `wastegate` | one-shot | 2 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, external wastegate chatter and scream at full boost |
| 41 | I Transmission | `upshift` | one-shot | 2 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, manual gearbox upshift at high rpm, ignition cut and the next gear catching |
| 42 | I Transmission | `upshift_crack` | one-shot | 1.5 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, fast upshift with exhaust crack from the ignition cut |
| 43 | I Transmission | `downshift_blip` | one-shot | 2 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, manual downshift with rev-match throttle blip |
| 44 | I Transmission | `gear_whine` | loop | 5 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, drivetrain gear whine rising with speed, seamless loop |
| 45 | I Transmission | `reverse_whine` | loop | 4 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, reverse gear whine while backing up, seamless loop |
| 46 | I Transmission | `clutch` | one-shot | 1.5 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, clutch pedal in and out, mechanical clunk |
| 47 | J Intake & mechanical | `intake_roar` | loop | 5 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, intake roar at full throttle heard from the engine bay, seamless loop |
| 48 | J Intake & mechanical | `throttle_snap` | one-shot | 1 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, throttle body snapping open, intake gulp |
| 49 | J Intake & mechanical | `valvetrain` | loop | 4 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, valvetrain and injector ticking at idle, close mic, seamless loop |
| 50 | J Intake & mechanical | `tick_down` | one-shot | 5 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, hot exhaust and engine ticking and pinging while cooling after shutdown |
| 51 | J Intake & mechanical | `cooling_fan` | loop | 5 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, radiator cooling fan running after shutdown, seamless loop |
| 52 | L Perspective | `interior_wot` | loop | 5 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, heard from inside the cabin at full throttle, muffled, boomy, structural resonance |
| 53 | L Perspective | `exterior_front` | loop | 5 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, heard from the front of the car at full throttle, intake and engine |
| 54 | L Perspective | `flyby` | one-shot | 4 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, high speed flyby past a stationary listener, doppler |
| 55 | L Perspective | `distant` | loop | 5 s | 3.0 litre sequential twin-turbo inline-six 90s sports car, big-bore exhaust, distant engine at full throttle far away, thin and echoing |

## Nafis's notes

(keep / change)
