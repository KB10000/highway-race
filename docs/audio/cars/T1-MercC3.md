# Mersedez C3 — sound spec

- **Real counterpart:** Mercedes-Benz C300 (W206)
- **Engine:** 2.0 L turbocharged inline-4 (M254) with 48 V mild hybrid, 255 hp
- **Aspiration:** single turbo + mild hybrid  |  **Gearbox:** 9-speed automatic  |  **Exhaust:** quiet luxury exhaust
- **Idle / redline:** 650 / 6200 rpm
- **Character (what it must sound like):** Quiet and refined, a soft hum; smooth automatic shifts, faint mild-hybrid electric whine on pull-away.
- **Tone target:** soft, muffled, low rasp

## Firing frequency at each rpm point

Loops are checked against this (rpm / 60 x cylinders / 2).

| Layer | rpm | Firing frequency |
|---|---|---|
| idle | 650 | 22 Hz |
| on-load | 1500 | 50 Hz |
| on-load | 2400 | 80 Hz |
| on-load | 3400 | 113 Hz |
| on-load | 4300 | 143 Hz |
| on-load | 5300 | 177 Hz |
| on-load | 6200 | 207 Hz |
| off-load | 1500 | 50 Hz |
| off-load | 3400 | 113 Hz |
| off-load | 5300 | 177 Hz |
| cruise | 1500 | 50 Hz |
| cruise | 2400 | 80 Hz |
| cruise | 3400 | 113 Hz |

## Mix targets

- **High-pass:** 20 Hz (half the idle firing frequency); sub kept mono.
- **Bass / depth:** keep 21-206 Hz fundamentals and their 2nd harmonics intact.
- **Tone:** soft, muffled, low rasp.
- **Rasp / texture / impact / ambience / stereo / loudness:** as in the category list (`docs/audio/exhaust-categories.md`, Engineering table).

## Clips to generate

| # | Category | Clip | Loop | Length | Prompt |
|---|---|---|---|---|---|
| 1 | A Ignition | `starter_crank` | one-shot | 3 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, starter motor cranking two seconds before the engine catches, exterior |
| 2 | A Ignition | `start_catch_flare` | one-shot | 5 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, engine fires and flares to high rpm then settles to fast idle, cold start, exterior rear |
| 3 | A Ignition | `cold_idle` | loop | 6 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, cold-start fast idle around 1150 rpm, steady, exterior rear |
| 4 | A Ignition | `shutdown` | one-shot | 3 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, key off, engine dies with a short shudder, exterior |
| 5 | A Ignition | `stall` | one-shot | 2 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, engine stalls on a bad clutch release, cough and shudder |
| 6 | B Idle | `idle` | loop | 6 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, warm idle at 650 rpm, steady seamless loop, exterior rear |
| 7 | C On-load revs | `on_1500` | loop | 6 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, full throttle under load holding steady 1500 rpm, seamless loop, exterior rear, no gear changes |
| 8 | C On-load revs | `on_2400` | loop | 6 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, full throttle under load holding steady 2400 rpm, seamless loop, exterior rear, no gear changes |
| 9 | C On-load revs | `on_3400` | loop | 6 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, full throttle under load holding steady 3400 rpm, seamless loop, exterior rear, no gear changes |
| 10 | C On-load revs | `on_4300` | loop | 6 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, full throttle under load holding steady 4300 rpm, seamless loop, exterior rear, no gear changes |
| 11 | C On-load revs | `on_5300` | loop | 6 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, full throttle under load holding steady 5300 rpm, seamless loop, exterior rear, no gear changes |
| 12 | C On-load revs | `on_6200` | loop | 6 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, full throttle under load holding steady 6200 rpm, seamless loop, exterior rear, no gear changes |
| 13 | D Off-load revs | `off_1500` | loop | 6 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, off throttle coasting at 1500 rpm, engine braking overrun, seamless loop, exterior rear |
| 14 | D Off-load revs | `off_3400` | loop | 6 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, off throttle coasting at 3400 rpm, engine braking overrun, seamless loop, exterior rear |
| 15 | D Off-load revs | `off_5300` | loop | 6 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, off throttle coasting at 5300 rpm, engine braking overrun, seamless loop, exterior rear |
| 16 | E Cruise (part throttle) | `cruise_1500` | loop | 6 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, light throttle cruising at 1500 rpm, exhaust drone and resonance, seamless loop, interior cabin |
| 17 | E Cruise (part throttle) | `cruise_2400` | loop | 6 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, light throttle cruising at 2400 rpm, exhaust drone and resonance, seamless loop, interior cabin |
| 18 | E Cruise (part throttle) | `cruise_3400` | loop | 6 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, light throttle cruising at 3400 rpm, exhaust drone and resonance, seamless loop, interior cabin |
| 19 | F Throttle transients | `blip` | one-shot | 3 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, single sharp throttle blip in neutral, rev up and fall |
| 20 | F Throttle transients | `rev_hang` | one-shot | 3 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, revs fall slowly after a blip, rev hang decay |
| 21 | F Throttle transients | `tip_in` | one-shot | 2 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, stab the throttle from coasting, sudden load and bark |
| 22 | F Throttle transients | `lift_off` | one-shot | 2 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, sudden lift off the throttle at high rpm, chop |
| 23 | F Throttle transients | `limiter` | one-shot | 3 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, bouncing off the rev limiter at 6200 rpm, rapid brap brap |
| 24 | F Throttle transients | `launch` | one-shot | 4 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, launch control two-step holding revs then launching |
| 25 | F Throttle transients | `full_sweep` | one-shot | 6 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, single full throttle pull from idle to 6200 rpm redline in one gear, exterior rear |
| 26 | G Exhaust character | `pops_light` | one-shot | 3 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, light exhaust crackles and pops on overrun, a few small pops |
| 27 | G Exhaust character | `pops_heavy` | one-shot | 3 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, heavy aggressive overrun crackle and popping, many pops |
| 28 | G Exhaust character | `backfire_single` | one-shot | 1.5 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, single loud exhaust backfire bang |
| 29 | G Exhaust character | `backfire_double` | one-shot | 2 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, two loud exhaust backfire bangs in a row with flame |
| 30 | G Exhaust character | `burble` | loop | 5 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, lift-off exhaust burble and gurgle at low rpm, seamless loop |
| 31 | G Exhaust character | `rasp` | loop | 5 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, high rpm raspy exhaust edge layer, seamless loop |
| 32 | G Exhaust character | `drone` | loop | 6 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, exhaust drone resonance at highway cruise, low hum, seamless loop |
| 33 | G Exhaust character | `valve_closed` | one-shot | 4 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, exhaust valves closed, quiet muffled pass under light throttle |
| 34 | G Exhaust character | `valve_open` | one-shot | 4 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, exhaust valves open, loud pass under light throttle |
| 35 | H Forced induction | `spool` | one-shot | 4 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, turbo spooling up under full throttle, rising whistle, no engine |
| 36 | H Forced induction | `boost_hiss` | loop | 5 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, turbo boost hiss at full boost, seamless loop |
| 37 | H Forced induction | `blowoff` | one-shot | 1.5 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, blow-off valve release on lift, sharp pssh |
| 38 | H Forced induction | `flutter` | one-shot | 1.5 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, compressor surge flutter on lift, stututu |
| 39 | H Forced induction | `wastegate` | one-shot | 2 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, external wastegate chatter and scream at full boost |
| 40 | I Transmission | `upshift` | one-shot | 2 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, automatic gearbox upshift at high rpm, ignition cut and the next gear catching |
| 41 | I Transmission | `upshift_crack` | one-shot | 1.5 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, fast upshift with exhaust crack from the ignition cut |
| 42 | I Transmission | `downshift_blip` | one-shot | 2 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, automatic downshift with rev-match throttle blip |
| 43 | I Transmission | `gear_whine` | loop | 5 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, drivetrain gear whine rising with speed, seamless loop |
| 44 | I Transmission | `reverse_whine` | loop | 4 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, reverse gear whine while backing up, seamless loop |
| 45 | J Intake & mechanical | `intake_roar` | loop | 5 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, intake roar at full throttle heard from the engine bay, seamless loop |
| 46 | J Intake & mechanical | `throttle_snap` | one-shot | 1 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, throttle body snapping open, intake gulp |
| 47 | J Intake & mechanical | `valvetrain` | loop | 4 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, valvetrain and injector ticking at idle, close mic, seamless loop |
| 48 | J Intake & mechanical | `tick_down` | one-shot | 5 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, hot exhaust and engine ticking and pinging while cooling after shutdown |
| 49 | J Intake & mechanical | `cooling_fan` | loop | 5 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, radiator cooling fan running after shutdown, seamless loop |
| 50 | K Electric & hybrid | `motor_whine` | loop | 5 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, electric motor whine rising with speed, seamless loop |
| 51 | K Electric & hybrid | `regen` | one-shot | 3 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, regenerative braking whine falling |
| 52 | L Perspective | `interior_wot` | loop | 5 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, heard from inside the cabin at full throttle, muffled, boomy, structural resonance |
| 53 | L Perspective | `exterior_front` | loop | 5 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, heard from the front of the car at full throttle, intake and engine |
| 54 | L Perspective | `flyby` | one-shot | 4 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, high speed flyby past a stationary listener, doppler |
| 55 | L Perspective | `distant` | loop | 5 s | 2.0 litre turbocharged inline-four luxury sedan, quiet refined exhaust, distant engine at full throttle far away, thin and echoing |

## Nafis's notes

(keep / change)
