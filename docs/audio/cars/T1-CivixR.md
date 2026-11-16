# Hondo Civix Type-RS — sound spec

- **Real counterpart:** Honda Civic Type R (FL5)
- **Engine:** 2.0 L turbocharged inline-4 (K20C1), 315 hp
- **Aspiration:** single turbo  |  **Gearbox:** 6-speed manual  |  **Exhaust:** centre triple exhaust (middle pipe is a resonator)
- **Idle / redline:** 750 / 7000 rpm
- **Character (what it must sound like):** Muted, mechanical, lots of turbo whoosh and intake noise; a clean rising wail near redline, rev-matched manual downshifts.
- **Tone target:** tight low end, induction-heavy mids, turbo hiss on top

## Firing frequency at each rpm point

Loops are checked against this (rpm / 60 x cylinders / 2).

| Layer | rpm | Firing frequency |
|---|---|---|
| idle | 750 | 25 Hz |
| on-load | 1600 | 53 Hz |
| on-load | 2600 | 87 Hz |
| on-load | 3700 | 123 Hz |
| on-load | 4800 | 160 Hz |
| on-load | 5900 | 197 Hz |
| on-load | 7000 | 233 Hz |
| off-load | 1600 | 53 Hz |
| off-load | 3700 | 123 Hz |
| off-load | 5900 | 197 Hz |
| cruise | 1600 | 53 Hz |
| cruise | 2600 | 87 Hz |
| cruise | 3700 | 123 Hz |

## Mix targets

- **High-pass:** 20 Hz (half the idle firing frequency); sub kept mono.
- **Bass / depth:** keep 25-233 Hz fundamentals and their 2nd harmonics intact.
- **Tone:** tight low end, induction-heavy mids, turbo hiss on top.
- **Rasp / texture / impact / ambience / stereo / loudness:** as in the category list (`docs/audio/exhaust-categories.md`, Engineering table).

## Clips to generate

| # | Category | Clip | Loop | Length | Prompt |
|---|---|---|---|---|---|
| 1 | A Ignition | `starter_crank` | one-shot | 3 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, starter motor cranking two seconds before the engine catches, exterior |
| 2 | A Ignition | `start_catch_flare` | one-shot | 5 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, engine fires and flares to high rpm then settles to fast idle, cold start, exterior rear |
| 3 | A Ignition | `cold_idle` | loop | 6 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, cold-start fast idle around 1250 rpm, steady, exterior rear |
| 4 | A Ignition | `shutdown` | one-shot | 3 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, key off, engine dies with a short shudder, exterior |
| 5 | A Ignition | `stall` | one-shot | 2 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, engine stalls on a bad clutch release, cough and shudder |
| 6 | B Idle | `idle` | loop | 6 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, warm idle at 750 rpm, steady seamless loop, exterior rear |
| 7 | C On-load revs | `on_1600` | loop | 6 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, full throttle under load holding steady 1600 rpm, seamless loop, exterior rear, no gear changes |
| 8 | C On-load revs | `on_2600` | loop | 6 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, full throttle under load holding steady 2600 rpm, seamless loop, exterior rear, no gear changes |
| 9 | C On-load revs | `on_3700` | loop | 6 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, full throttle under load holding steady 3700 rpm, seamless loop, exterior rear, no gear changes |
| 10 | C On-load revs | `on_4800` | loop | 6 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, full throttle under load holding steady 4800 rpm, seamless loop, exterior rear, no gear changes |
| 11 | C On-load revs | `on_5900` | loop | 6 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, full throttle under load holding steady 5900 rpm, seamless loop, exterior rear, no gear changes |
| 12 | C On-load revs | `on_7000` | loop | 6 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, full throttle under load holding steady 7000 rpm, seamless loop, exterior rear, no gear changes |
| 13 | D Off-load revs | `off_1600` | loop | 6 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, off throttle coasting at 1600 rpm, engine braking overrun, seamless loop, exterior rear |
| 14 | D Off-load revs | `off_3700` | loop | 6 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, off throttle coasting at 3700 rpm, engine braking overrun, seamless loop, exterior rear |
| 15 | D Off-load revs | `off_5900` | loop | 6 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, off throttle coasting at 5900 rpm, engine braking overrun, seamless loop, exterior rear |
| 16 | E Cruise (part throttle) | `cruise_1600` | loop | 6 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, light throttle cruising at 1600 rpm, exhaust drone and resonance, seamless loop, interior cabin |
| 17 | E Cruise (part throttle) | `cruise_2600` | loop | 6 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, light throttle cruising at 2600 rpm, exhaust drone and resonance, seamless loop, interior cabin |
| 18 | E Cruise (part throttle) | `cruise_3700` | loop | 6 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, light throttle cruising at 3700 rpm, exhaust drone and resonance, seamless loop, interior cabin |
| 19 | F Throttle transients | `blip` | one-shot | 3 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, single sharp throttle blip in neutral, rev up and fall |
| 20 | F Throttle transients | `rev_hang` | one-shot | 3 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, revs fall slowly after a blip, rev hang decay |
| 21 | F Throttle transients | `tip_in` | one-shot | 2 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, stab the throttle from coasting, sudden load and bark |
| 22 | F Throttle transients | `lift_off` | one-shot | 2 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, sudden lift off the throttle at high rpm, chop |
| 23 | F Throttle transients | `limiter` | one-shot | 3 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, bouncing off the rev limiter at 7000 rpm, rapid brap brap |
| 24 | F Throttle transients | `launch` | one-shot | 4 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, launch control two-step holding revs then launching |
| 25 | F Throttle transients | `full_sweep` | one-shot | 6 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, single full throttle pull from idle to 7000 rpm redline in one gear, exterior rear |
| 26 | G Exhaust character | `pops_light` | one-shot | 3 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, light exhaust crackles and pops on overrun, a few small pops |
| 27 | G Exhaust character | `pops_heavy` | one-shot | 3 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, heavy aggressive overrun crackle and popping, many pops |
| 28 | G Exhaust character | `backfire_single` | one-shot | 1.5 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, single loud exhaust backfire bang |
| 29 | G Exhaust character | `backfire_double` | one-shot | 2 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, two loud exhaust backfire bangs in a row with flame |
| 30 | G Exhaust character | `burble` | loop | 5 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, lift-off exhaust burble and gurgle at low rpm, seamless loop |
| 31 | G Exhaust character | `rasp` | loop | 5 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, high rpm raspy exhaust edge layer, seamless loop |
| 32 | G Exhaust character | `drone` | loop | 6 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, exhaust drone resonance at highway cruise, low hum, seamless loop |
| 33 | G Exhaust character | `valve_closed` | one-shot | 4 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, exhaust valves closed, quiet muffled pass under light throttle |
| 34 | G Exhaust character | `valve_open` | one-shot | 4 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, exhaust valves open, loud pass under light throttle |
| 35 | H Forced induction | `spool` | one-shot | 4 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, turbo spooling up under full throttle, rising whistle, no engine |
| 36 | H Forced induction | `boost_hiss` | loop | 5 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, turbo boost hiss at full boost, seamless loop |
| 37 | H Forced induction | `blowoff` | one-shot | 1.5 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, blow-off valve release on lift, sharp pssh |
| 38 | H Forced induction | `flutter` | one-shot | 1.5 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, compressor surge flutter on lift, stututu |
| 39 | H Forced induction | `wastegate` | one-shot | 2 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, external wastegate chatter and scream at full boost |
| 40 | I Transmission | `upshift` | one-shot | 2 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, manual gearbox upshift at high rpm, ignition cut and the next gear catching |
| 41 | I Transmission | `upshift_crack` | one-shot | 1.5 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, fast upshift with exhaust crack from the ignition cut |
| 42 | I Transmission | `downshift_blip` | one-shot | 2 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, manual downshift with rev-match throttle blip |
| 43 | I Transmission | `gear_whine` | loop | 5 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, drivetrain gear whine rising with speed, seamless loop |
| 44 | I Transmission | `reverse_whine` | loop | 4 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, reverse gear whine while backing up, seamless loop |
| 45 | I Transmission | `clutch` | one-shot | 1.5 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, clutch pedal in and out, mechanical clunk |
| 46 | J Intake & mechanical | `intake_roar` | loop | 5 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, intake roar at full throttle heard from the engine bay, seamless loop |
| 47 | J Intake & mechanical | `throttle_snap` | one-shot | 1 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, throttle body snapping open, intake gulp |
| 48 | J Intake & mechanical | `valvetrain` | loop | 4 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, valvetrain and injector ticking at idle, close mic, seamless loop |
| 49 | J Intake & mechanical | `tick_down` | one-shot | 5 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, hot exhaust and engine ticking and pinging while cooling after shutdown |
| 50 | J Intake & mechanical | `cooling_fan` | loop | 5 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, radiator cooling fan running after shutdown, seamless loop |
| 51 | L Perspective | `interior_wot` | loop | 5 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, heard from inside the cabin at full throttle, muffled, boomy, structural resonance |
| 52 | L Perspective | `exterior_front` | loop | 5 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, heard from the front of the car at full throttle, intake and engine |
| 53 | L Perspective | `flyby` | one-shot | 4 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, high speed flyby past a stationary listener, doppler |
| 54 | L Perspective | `distant` | loop | 5 s | 2.0 litre turbocharged inline-four hot hatch, centre triple-outlet exhaust, distant engine at full throttle far away, thin and echoing |

## Nafis's notes

(keep / change)
