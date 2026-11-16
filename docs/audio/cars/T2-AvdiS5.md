# Avdi S5 — sound spec

- **Real counterpart:** Audi S5 (B8.5)
- **Engine:** 3.0 L supercharged V6 (3.0 TFSI, roots-type blower), 333 hp
- **Aspiration:** supercharger  |  **Gearbox:** 7-speed S tronic DCT  |  **Exhaust:** dual-branch quad exhaust with flaps
- **Idle / redline:** 700 / 6800 rpm
- **Character (what it must sound like):** Raspy V6 with a constant supercharger whine that climbs with revs; crisp DCT shifts, some lift-off burble.
- **Tone target:** raspy mids, supercharger whine 4-8 kHz

## Firing frequency at each rpm point

Loops are checked against this (rpm / 60 x cylinders / 2).

| Layer | rpm | Firing frequency |
|---|---|---|
| idle | 700 | 35 Hz |
| on-load | 1500 | 75 Hz |
| on-load | 2600 | 130 Hz |
| on-load | 3600 | 180 Hz |
| on-load | 4700 | 235 Hz |
| on-load | 5700 | 285 Hz |
| on-load | 6800 | 340 Hz |
| off-load | 1500 | 75 Hz |
| off-load | 3600 | 180 Hz |
| off-load | 5700 | 285 Hz |
| cruise | 1500 | 75 Hz |
| cruise | 2600 | 130 Hz |
| cruise | 3600 | 180 Hz |

## Mix targets

- **High-pass:** 20 Hz (half the idle firing frequency); sub kept mono.
- **Bass / depth:** keep 35-340 Hz fundamentals and their 2nd harmonics intact.
- **Tone:** raspy mids, supercharger whine 4-8 kHz.
- **Rasp / texture / impact / ambience / stereo / loudness:** as in the category list (`docs/audio/exhaust-categories.md`, Engineering table).

## Clips to generate

| # | Category | Clip | Loop | Length | Prompt |
|---|---|---|---|---|---|
| 1 | A Ignition | `starter_crank` | one-shot | 3 s | 3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust, starter motor cranking two seconds before the engine catches, exterior |
| 2 | A Ignition | `start_catch_flare` | one-shot | 5 s | 3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust, engine fires and flares to high rpm then settles to fast idle, cold start, exterior rear |
| 3 | A Ignition | `cold_idle` | loop | 6 s | 3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust, cold-start fast idle around 1200 rpm, steady, exterior rear |
| 4 | A Ignition | `shutdown` | one-shot | 3 s | 3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust, key off, engine dies with a short shudder, exterior |
| 5 | A Ignition | `stall` | one-shot | 2 s | 3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust, engine stalls on a bad clutch release, cough and shudder |
| 6 | B Idle | `idle` | loop | 6 s | 3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust, warm idle at 700 rpm, steady seamless loop, exterior rear |
| 7 | B Idle | `idle_lope` | loop | 6 s | 3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust, idle with uneven cam lope and exhaust burble, seamless loop |
| 8 | C On-load revs | `on_1500` | loop | 6 s | 3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust, full throttle under load holding steady 1500 rpm, seamless loop, exterior rear, no gear changes |
| 9 | C On-load revs | `on_2600` | loop | 6 s | 3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust, full throttle under load holding steady 2600 rpm, seamless loop, exterior rear, no gear changes |
| 10 | C On-load revs | `on_3600` | loop | 6 s | 3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust, full throttle under load holding steady 3600 rpm, seamless loop, exterior rear, no gear changes |
| 11 | C On-load revs | `on_4700` | loop | 6 s | 3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust, full throttle under load holding steady 4700 rpm, seamless loop, exterior rear, no gear changes |
| 12 | C On-load revs | `on_5700` | loop | 6 s | 3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust, full throttle under load holding steady 5700 rpm, seamless loop, exterior rear, no gear changes |
| 13 | C On-load revs | `on_6800` | loop | 6 s | 3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust, full throttle under load holding steady 6800 rpm, seamless loop, exterior rear, no gear changes |
| 14 | D Off-load revs | `off_1500` | loop | 6 s | 3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust, off throttle coasting at 1500 rpm, engine braking overrun, seamless loop, exterior rear |
| 15 | D Off-load revs | `off_3600` | loop | 6 s | 3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust, off throttle coasting at 3600 rpm, engine braking overrun, seamless loop, exterior rear |
| 16 | D Off-load revs | `off_5700` | loop | 6 s | 3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust, off throttle coasting at 5700 rpm, engine braking overrun, seamless loop, exterior rear |
| 17 | E Cruise (part throttle) | `cruise_1500` | loop | 6 s | 3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust, light throttle cruising at 1500 rpm, exhaust drone and resonance, seamless loop, interior cabin |
| 18 | E Cruise (part throttle) | `cruise_2600` | loop | 6 s | 3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust, light throttle cruising at 2600 rpm, exhaust drone and resonance, seamless loop, interior cabin |
| 19 | E Cruise (part throttle) | `cruise_3600` | loop | 6 s | 3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust, light throttle cruising at 3600 rpm, exhaust drone and resonance, seamless loop, interior cabin |
| 20 | F Throttle transients | `blip` | one-shot | 3 s | 3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust, single sharp throttle blip in neutral, rev up and fall |
| 21 | F Throttle transients | `rev_hang` | one-shot | 3 s | 3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust, revs fall slowly after a blip, rev hang decay |
| 22 | F Throttle transients | `tip_in` | one-shot | 2 s | 3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust, stab the throttle from coasting, sudden load and bark |
| 23 | F Throttle transients | `lift_off` | one-shot | 2 s | 3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust, sudden lift off the throttle at high rpm, chop |
| 24 | F Throttle transients | `limiter` | one-shot | 3 s | 3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust, bouncing off the rev limiter at 6800 rpm, rapid brap brap |
| 25 | F Throttle transients | `launch` | one-shot | 4 s | 3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust, launch control two-step holding revs then launching |
| 26 | F Throttle transients | `full_sweep` | one-shot | 6 s | 3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust, single full throttle pull from idle to 6800 rpm redline in one gear, exterior rear |
| 27 | G Exhaust character | `pops_light` | one-shot | 3 s | 3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust, light exhaust crackles and pops on overrun, a few small pops |
| 28 | G Exhaust character | `pops_heavy` | one-shot | 3 s | 3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust, heavy aggressive overrun crackle and popping, many pops |
| 29 | G Exhaust character | `backfire_single` | one-shot | 1.5 s | 3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust, single loud exhaust backfire bang |
| 30 | G Exhaust character | `backfire_double` | one-shot | 2 s | 3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust, two loud exhaust backfire bangs in a row with flame |
| 31 | G Exhaust character | `burble` | loop | 5 s | 3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust, lift-off exhaust burble and gurgle at low rpm, seamless loop |
| 32 | G Exhaust character | `rasp` | loop | 5 s | 3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust, high rpm raspy exhaust edge layer, seamless loop |
| 33 | G Exhaust character | `drone` | loop | 6 s | 3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust, exhaust drone resonance at highway cruise, low hum, seamless loop |
| 34 | G Exhaust character | `valve_closed` | one-shot | 4 s | 3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust, exhaust valves closed, quiet muffled pass under light throttle |
| 35 | G Exhaust character | `valve_open` | one-shot | 4 s | 3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust, exhaust valves open, loud pass under light throttle |
| 36 | H Forced induction | `sc_whine_low` | loop | 5 s | 3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust, supercharger whine at low rpm, seamless loop |
| 37 | H Forced induction | `sc_whine_high` | loop | 5 s | 3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust, supercharger whine screaming at high rpm, seamless loop |
| 38 | I Transmission | `upshift` | one-shot | 2 s | 3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust, dual-clutch paddle gearbox upshift at high rpm, ignition cut and the next gear catching |
| 39 | I Transmission | `upshift_crack` | one-shot | 1.5 s | 3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust, fast upshift with exhaust crack from the ignition cut |
| 40 | I Transmission | `downshift_blip` | one-shot | 2 s | 3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust, dual-clutch paddle downshift with rev-match throttle blip |
| 41 | I Transmission | `gear_whine` | loop | 5 s | 3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust, drivetrain gear whine rising with speed, seamless loop |
| 42 | I Transmission | `reverse_whine` | loop | 4 s | 3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust, reverse gear whine while backing up, seamless loop |
| 43 | J Intake & mechanical | `intake_roar` | loop | 5 s | 3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust, intake roar at full throttle heard from the engine bay, seamless loop |
| 44 | J Intake & mechanical | `throttle_snap` | one-shot | 1 s | 3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust, throttle body snapping open, intake gulp |
| 45 | J Intake & mechanical | `valvetrain` | loop | 4 s | 3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust, valvetrain and injector ticking at idle, close mic, seamless loop |
| 46 | J Intake & mechanical | `tick_down` | one-shot | 5 s | 3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust, hot exhaust and engine ticking and pinging while cooling after shutdown |
| 47 | J Intake & mechanical | `cooling_fan` | loop | 5 s | 3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust, radiator cooling fan running after shutdown, seamless loop |
| 48 | L Perspective | `interior_wot` | loop | 5 s | 3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust, heard from inside the cabin at full throttle, muffled, boomy, structural resonance |
| 49 | L Perspective | `exterior_front` | loop | 5 s | 3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust, heard from the front of the car at full throttle, intake and engine |
| 50 | L Perspective | `flyby` | one-shot | 4 s | 3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust, high speed flyby past a stationary listener, doppler |
| 51 | L Perspective | `distant` | loop | 5 s | 3.0 litre supercharged V6 sport coupe, roots blower, quad-tip exhaust, distant engine at full throttle far away, thin and echoing |

## Nafis's notes

(keep / change)
