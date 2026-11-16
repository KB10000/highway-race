# Skybreaker — sound spec

- **Real counterpart:** (original) flying car
- **Engine:** fictional jet-turbine hybrid
- **Aspiration:** turbine  |  **Gearbox:** seamless  |  **Exhaust:** turbine thrust nozzles
- **Idle / redline:** 1000 / 9000 rpm
- **Character (what it must sound like):** Turbine spool and thrust roar mixed with an engine note; lift-off whoosh (Flight perk).
- **Tone target:** turbine whine 3-8 kHz, thrust roar

## Firing frequency at each rpm point

Loops are checked against this (rpm / 60 x cylinders / 2).

| Layer | rpm | Firing frequency |
|---|---|---|
| idle | 1000 | 67 Hz |
| on-load | 1800 | 120 Hz |
| on-load | 3200 | 213 Hz |
| on-load | 4700 | 313 Hz |
| on-load | 6100 | 407 Hz |
| on-load | 7600 | 507 Hz |
| on-load | 9000 | 600 Hz |
| off-load | 1800 | 120 Hz |
| off-load | 4700 | 313 Hz |
| off-load | 7600 | 507 Hz |
| cruise | 1800 | 120 Hz |
| cruise | 3200 | 213 Hz |
| cruise | 4700 | 313 Hz |

## Mix targets

- **High-pass:** 33 Hz (half the idle firing frequency); sub kept mono.
- **Bass / depth:** keep 66-600 Hz fundamentals and their 2nd harmonics intact.
- **Tone:** turbine whine 3-8 kHz, thrust roar.
- **Rasp / texture / impact / ambience / stereo / loudness:** as in the category list (`docs/audio/exhaust-categories.md`, Engineering table).

## Clips to generate

| # | Category | Clip | Loop | Length | Prompt |
|---|---|---|---|---|---|
| 1 | A Ignition | `starter_crank` | one-shot | 3 s | futuristic sports car with a jet turbine and thrust nozzles, starter motor cranking two seconds before the engine catches, exterior |
| 2 | A Ignition | `start_catch_flare` | one-shot | 5 s | futuristic sports car with a jet turbine and thrust nozzles, engine fires and flares to high rpm then settles to fast idle, cold start, exterior rear |
| 3 | A Ignition | `cold_idle` | loop | 6 s | futuristic sports car with a jet turbine and thrust nozzles, cold-start fast idle around 1500 rpm, steady, exterior rear |
| 4 | A Ignition | `shutdown` | one-shot | 3 s | futuristic sports car with a jet turbine and thrust nozzles, key off, engine dies with a short shudder, exterior |
| 5 | A Ignition | `stall` | one-shot | 2 s | futuristic sports car with a jet turbine and thrust nozzles, engine stalls on a bad clutch release, cough and shudder |
| 6 | B Idle | `idle` | loop | 6 s | futuristic sports car with a jet turbine and thrust nozzles, warm idle at 1000 rpm, steady seamless loop, exterior rear |
| 7 | B Idle | `idle_lope` | loop | 6 s | futuristic sports car with a jet turbine and thrust nozzles, idle with uneven cam lope and exhaust burble, seamless loop |
| 8 | C On-load revs | `on_1800` | loop | 6 s | futuristic sports car with a jet turbine and thrust nozzles, full throttle under load holding steady 1800 rpm, seamless loop, exterior rear, no gear changes |
| 9 | C On-load revs | `on_3200` | loop | 6 s | futuristic sports car with a jet turbine and thrust nozzles, full throttle under load holding steady 3200 rpm, seamless loop, exterior rear, no gear changes |
| 10 | C On-load revs | `on_4700` | loop | 6 s | futuristic sports car with a jet turbine and thrust nozzles, full throttle under load holding steady 4700 rpm, seamless loop, exterior rear, no gear changes |
| 11 | C On-load revs | `on_6100` | loop | 6 s | futuristic sports car with a jet turbine and thrust nozzles, full throttle under load holding steady 6100 rpm, seamless loop, exterior rear, no gear changes |
| 12 | C On-load revs | `on_7600` | loop | 6 s | futuristic sports car with a jet turbine and thrust nozzles, full throttle under load holding steady 7600 rpm, seamless loop, exterior rear, no gear changes |
| 13 | C On-load revs | `on_9000` | loop | 6 s | futuristic sports car with a jet turbine and thrust nozzles, full throttle under load holding steady 9000 rpm, seamless loop, exterior rear, no gear changes |
| 14 | D Off-load revs | `off_1800` | loop | 6 s | futuristic sports car with a jet turbine and thrust nozzles, off throttle coasting at 1800 rpm, engine braking overrun, seamless loop, exterior rear |
| 15 | D Off-load revs | `off_4700` | loop | 6 s | futuristic sports car with a jet turbine and thrust nozzles, off throttle coasting at 4700 rpm, engine braking overrun, seamless loop, exterior rear |
| 16 | D Off-load revs | `off_7600` | loop | 6 s | futuristic sports car with a jet turbine and thrust nozzles, off throttle coasting at 7600 rpm, engine braking overrun, seamless loop, exterior rear |
| 17 | E Cruise (part throttle) | `cruise_1800` | loop | 6 s | futuristic sports car with a jet turbine and thrust nozzles, light throttle cruising at 1800 rpm, exhaust drone and resonance, seamless loop, interior cabin |
| 18 | E Cruise (part throttle) | `cruise_3200` | loop | 6 s | futuristic sports car with a jet turbine and thrust nozzles, light throttle cruising at 3200 rpm, exhaust drone and resonance, seamless loop, interior cabin |
| 19 | E Cruise (part throttle) | `cruise_4700` | loop | 6 s | futuristic sports car with a jet turbine and thrust nozzles, light throttle cruising at 4700 rpm, exhaust drone and resonance, seamless loop, interior cabin |
| 20 | F Throttle transients | `blip` | one-shot | 3 s | futuristic sports car with a jet turbine and thrust nozzles, single sharp throttle blip in neutral, rev up and fall |
| 21 | F Throttle transients | `rev_hang` | one-shot | 3 s | futuristic sports car with a jet turbine and thrust nozzles, revs fall slowly after a blip, rev hang decay |
| 22 | F Throttle transients | `tip_in` | one-shot | 2 s | futuristic sports car with a jet turbine and thrust nozzles, stab the throttle from coasting, sudden load and bark |
| 23 | F Throttle transients | `lift_off` | one-shot | 2 s | futuristic sports car with a jet turbine and thrust nozzles, sudden lift off the throttle at high rpm, chop |
| 24 | F Throttle transients | `limiter` | one-shot | 3 s | futuristic sports car with a jet turbine and thrust nozzles, bouncing off the rev limiter at 9000 rpm, rapid brap brap |
| 25 | F Throttle transients | `launch` | one-shot | 4 s | futuristic sports car with a jet turbine and thrust nozzles, launch control two-step holding revs then launching |
| 26 | F Throttle transients | `full_sweep` | one-shot | 6 s | futuristic sports car with a jet turbine and thrust nozzles, single full throttle pull from idle to 9000 rpm redline in one gear, exterior rear |
| 27 | G Exhaust character | `pops_light` | one-shot | 3 s | futuristic sports car with a jet turbine and thrust nozzles, light exhaust crackles and pops on overrun, a few small pops |
| 28 | G Exhaust character | `pops_heavy` | one-shot | 3 s | futuristic sports car with a jet turbine and thrust nozzles, heavy aggressive overrun crackle and popping, many pops |
| 29 | G Exhaust character | `backfire_single` | one-shot | 1.5 s | futuristic sports car with a jet turbine and thrust nozzles, single loud exhaust backfire bang |
| 30 | G Exhaust character | `backfire_double` | one-shot | 2 s | futuristic sports car with a jet turbine and thrust nozzles, two loud exhaust backfire bangs in a row with flame |
| 31 | G Exhaust character | `burble` | loop | 5 s | futuristic sports car with a jet turbine and thrust nozzles, lift-off exhaust burble and gurgle at low rpm, seamless loop |
| 32 | G Exhaust character | `rasp` | loop | 5 s | futuristic sports car with a jet turbine and thrust nozzles, high rpm raspy exhaust edge layer, seamless loop |
| 33 | G Exhaust character | `drone` | loop | 6 s | futuristic sports car with a jet turbine and thrust nozzles, exhaust drone resonance at highway cruise, low hum, seamless loop |
| 34 | G Exhaust character | `valve_closed` | one-shot | 4 s | futuristic sports car with a jet turbine and thrust nozzles, exhaust valves closed, quiet muffled pass under light throttle |
| 35 | G Exhaust character | `valve_open` | one-shot | 4 s | futuristic sports car with a jet turbine and thrust nozzles, exhaust valves open, loud pass under light throttle |
| 36 | I Transmission | `upshift` | one-shot | 2 s | futuristic sports car with a jet turbine and thrust nozzles, automatic gearbox upshift at high rpm, ignition cut and the next gear catching |
| 37 | I Transmission | `upshift_crack` | one-shot | 1.5 s | futuristic sports car with a jet turbine and thrust nozzles, fast upshift with exhaust crack from the ignition cut |
| 38 | I Transmission | `downshift_blip` | one-shot | 2 s | futuristic sports car with a jet turbine and thrust nozzles, automatic downshift with rev-match throttle blip |
| 39 | I Transmission | `gear_whine` | loop | 5 s | futuristic sports car with a jet turbine and thrust nozzles, drivetrain gear whine rising with speed, seamless loop |
| 40 | I Transmission | `reverse_whine` | loop | 4 s | futuristic sports car with a jet turbine and thrust nozzles, reverse gear whine while backing up, seamless loop |
| 41 | J Intake & mechanical | `intake_roar` | loop | 5 s | futuristic sports car with a jet turbine and thrust nozzles, intake roar at full throttle heard from the engine bay, seamless loop |
| 42 | J Intake & mechanical | `throttle_snap` | one-shot | 1 s | futuristic sports car with a jet turbine and thrust nozzles, throttle body snapping open, intake gulp |
| 43 | J Intake & mechanical | `valvetrain` | loop | 4 s | futuristic sports car with a jet turbine and thrust nozzles, valvetrain and injector ticking at idle, close mic, seamless loop |
| 44 | J Intake & mechanical | `tick_down` | one-shot | 5 s | futuristic sports car with a jet turbine and thrust nozzles, hot exhaust and engine ticking and pinging while cooling after shutdown |
| 45 | J Intake & mechanical | `cooling_fan` | loop | 5 s | futuristic sports car with a jet turbine and thrust nozzles, radiator cooling fan running after shutdown, seamless loop |
| 46 | L Perspective | `interior_wot` | loop | 5 s | futuristic sports car with a jet turbine and thrust nozzles, heard from inside the cabin at full throttle, muffled, boomy, structural resonance |
| 47 | L Perspective | `exterior_front` | loop | 5 s | futuristic sports car with a jet turbine and thrust nozzles, heard from the front of the car at full throttle, intake and engine |
| 48 | L Perspective | `flyby` | one-shot | 4 s | futuristic sports car with a jet turbine and thrust nozzles, high speed flyby past a stationary listener, doppler |
| 49 | L Perspective | `distant` | loop | 5 s | futuristic sports car with a jet turbine and thrust nozzles, distant engine at full throttle far away, thin and echoing |
| 50 | M Perk sounds | `liftoff` | one-shot | 3 s | jet thrusters igniting and a car lifting off the ground |
| 51 | M Perk sounds | `hover` | loop | 5 s | jet thrust hover hum, seamless loop |

## Nafis's notes

(keep / change)
