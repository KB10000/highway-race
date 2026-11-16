# Porshe 991 S — sound spec

- **Real counterpart:** Porsche 911 Carrera S (991.1)
- **Engine:** 3.8 L naturally aspirated flat-6, 400 hp
- **Aspiration:** naturally aspirated  |  **Gearbox:** 7-speed PDK  |  **Exhaust:** sport exhaust (PSE) with flaps, rear engine
- **Idle / redline:** 750 / 7800 rpm
- **Character (what it must sound like):** Flat-6 metallic growl that turns into a hard-edged wail at the top; PDK cracks.
- **Tone target:** metallic flat-six bark, clean high-rpm wail

## Firing frequency at each rpm point

Loops are checked against this (rpm / 60 x cylinders / 2).

| Layer | rpm | Firing frequency |
|---|---|---|
| idle | 750 | 38 Hz |
| on-load | 1600 | 80 Hz |
| on-load | 2800 | 140 Hz |
| on-load | 4000 | 200 Hz |
| on-load | 5300 | 265 Hz |
| on-load | 6600 | 330 Hz |
| on-load | 7800 | 390 Hz |
| off-load | 1600 | 80 Hz |
| off-load | 4000 | 200 Hz |
| off-load | 6600 | 330 Hz |
| cruise | 1600 | 80 Hz |
| cruise | 2800 | 140 Hz |
| cruise | 4000 | 200 Hz |

## Mix targets

- **High-pass:** 20 Hz (half the idle firing frequency); sub kept mono.
- **Bass / depth:** keep 37-390 Hz fundamentals and their 2nd harmonics intact.
- **Tone:** metallic flat-six bark, clean high-rpm wail.
- **Rasp / texture / impact / ambience / stereo / loudness:** as in the category list (`docs/audio/exhaust-categories.md`, Engineering table).

## Clips to generate

| # | Category | Clip | Loop | Length | Prompt |
|---|---|---|---|---|---|
| 1 | A Ignition | `starter_crank` | one-shot | 3 s | 3.8 litre naturally aspirated flat-six rear-engine sports car, valved sport exhaust, starter motor cranking two seconds before the engine catches, exterior |
| 2 | A Ignition | `start_catch_flare` | one-shot | 5 s | 3.8 litre naturally aspirated flat-six rear-engine sports car, valved sport exhaust, engine fires and flares to high rpm then settles to fast idle, cold start, exterior rear |
| 3 | A Ignition | `cold_idle` | loop | 6 s | 3.8 litre naturally aspirated flat-six rear-engine sports car, valved sport exhaust, cold-start fast idle around 1250 rpm, steady, exterior rear |
| 4 | A Ignition | `shutdown` | one-shot | 3 s | 3.8 litre naturally aspirated flat-six rear-engine sports car, valved sport exhaust, key off, engine dies with a short shudder, exterior |
| 5 | A Ignition | `stall` | one-shot | 2 s | 3.8 litre naturally aspirated flat-six rear-engine sports car, valved sport exhaust, engine stalls on a bad clutch release, cough and shudder |
| 6 | B Idle | `idle` | loop | 6 s | 3.8 litre naturally aspirated flat-six rear-engine sports car, valved sport exhaust, warm idle at 750 rpm, steady seamless loop, exterior rear |
| 7 | B Idle | `idle_lope` | loop | 6 s | 3.8 litre naturally aspirated flat-six rear-engine sports car, valved sport exhaust, idle with uneven cam lope and exhaust burble, seamless loop |
| 8 | C On-load revs | `on_1600` | loop | 6 s | 3.8 litre naturally aspirated flat-six rear-engine sports car, valved sport exhaust, full throttle under load holding steady 1600 rpm, seamless loop, exterior rear, no gear changes |
| 9 | C On-load revs | `on_2800` | loop | 6 s | 3.8 litre naturally aspirated flat-six rear-engine sports car, valved sport exhaust, full throttle under load holding steady 2800 rpm, seamless loop, exterior rear, no gear changes |
| 10 | C On-load revs | `on_4000` | loop | 6 s | 3.8 litre naturally aspirated flat-six rear-engine sports car, valved sport exhaust, full throttle under load holding steady 4000 rpm, seamless loop, exterior rear, no gear changes |
| 11 | C On-load revs | `on_5300` | loop | 6 s | 3.8 litre naturally aspirated flat-six rear-engine sports car, valved sport exhaust, full throttle under load holding steady 5300 rpm, seamless loop, exterior rear, no gear changes |
| 12 | C On-load revs | `on_6600` | loop | 6 s | 3.8 litre naturally aspirated flat-six rear-engine sports car, valved sport exhaust, full throttle under load holding steady 6600 rpm, seamless loop, exterior rear, no gear changes |
| 13 | C On-load revs | `on_7800` | loop | 6 s | 3.8 litre naturally aspirated flat-six rear-engine sports car, valved sport exhaust, full throttle under load holding steady 7800 rpm, seamless loop, exterior rear, no gear changes |
| 14 | D Off-load revs | `off_1600` | loop | 6 s | 3.8 litre naturally aspirated flat-six rear-engine sports car, valved sport exhaust, off throttle coasting at 1600 rpm, engine braking overrun, seamless loop, exterior rear |
| 15 | D Off-load revs | `off_4000` | loop | 6 s | 3.8 litre naturally aspirated flat-six rear-engine sports car, valved sport exhaust, off throttle coasting at 4000 rpm, engine braking overrun, seamless loop, exterior rear |
| 16 | D Off-load revs | `off_6600` | loop | 6 s | 3.8 litre naturally aspirated flat-six rear-engine sports car, valved sport exhaust, off throttle coasting at 6600 rpm, engine braking overrun, seamless loop, exterior rear |
| 17 | E Cruise (part throttle) | `cruise_1600` | loop | 6 s | 3.8 litre naturally aspirated flat-six rear-engine sports car, valved sport exhaust, light throttle cruising at 1600 rpm, exhaust drone and resonance, seamless loop, interior cabin |
| 18 | E Cruise (part throttle) | `cruise_2800` | loop | 6 s | 3.8 litre naturally aspirated flat-six rear-engine sports car, valved sport exhaust, light throttle cruising at 2800 rpm, exhaust drone and resonance, seamless loop, interior cabin |
| 19 | E Cruise (part throttle) | `cruise_4000` | loop | 6 s | 3.8 litre naturally aspirated flat-six rear-engine sports car, valved sport exhaust, light throttle cruising at 4000 rpm, exhaust drone and resonance, seamless loop, interior cabin |
| 20 | F Throttle transients | `blip` | one-shot | 3 s | 3.8 litre naturally aspirated flat-six rear-engine sports car, valved sport exhaust, single sharp throttle blip in neutral, rev up and fall |
| 21 | F Throttle transients | `rev_hang` | one-shot | 3 s | 3.8 litre naturally aspirated flat-six rear-engine sports car, valved sport exhaust, revs fall slowly after a blip, rev hang decay |
| 22 | F Throttle transients | `tip_in` | one-shot | 2 s | 3.8 litre naturally aspirated flat-six rear-engine sports car, valved sport exhaust, stab the throttle from coasting, sudden load and bark |
| 23 | F Throttle transients | `lift_off` | one-shot | 2 s | 3.8 litre naturally aspirated flat-six rear-engine sports car, valved sport exhaust, sudden lift off the throttle at high rpm, chop |
| 24 | F Throttle transients | `limiter` | one-shot | 3 s | 3.8 litre naturally aspirated flat-six rear-engine sports car, valved sport exhaust, bouncing off the rev limiter at 7800 rpm, rapid brap brap |
| 25 | F Throttle transients | `launch` | one-shot | 4 s | 3.8 litre naturally aspirated flat-six rear-engine sports car, valved sport exhaust, launch control two-step holding revs then launching |
| 26 | F Throttle transients | `full_sweep` | one-shot | 6 s | 3.8 litre naturally aspirated flat-six rear-engine sports car, valved sport exhaust, single full throttle pull from idle to 7800 rpm redline in one gear, exterior rear |
| 27 | G Exhaust character | `pops_light` | one-shot | 3 s | 3.8 litre naturally aspirated flat-six rear-engine sports car, valved sport exhaust, light exhaust crackles and pops on overrun, a few small pops |
| 28 | G Exhaust character | `pops_heavy` | one-shot | 3 s | 3.8 litre naturally aspirated flat-six rear-engine sports car, valved sport exhaust, heavy aggressive overrun crackle and popping, many pops |
| 29 | G Exhaust character | `backfire_single` | one-shot | 1.5 s | 3.8 litre naturally aspirated flat-six rear-engine sports car, valved sport exhaust, single loud exhaust backfire bang |
| 30 | G Exhaust character | `backfire_double` | one-shot | 2 s | 3.8 litre naturally aspirated flat-six rear-engine sports car, valved sport exhaust, two loud exhaust backfire bangs in a row with flame |
| 31 | G Exhaust character | `burble` | loop | 5 s | 3.8 litre naturally aspirated flat-six rear-engine sports car, valved sport exhaust, lift-off exhaust burble and gurgle at low rpm, seamless loop |
| 32 | G Exhaust character | `rasp` | loop | 5 s | 3.8 litre naturally aspirated flat-six rear-engine sports car, valved sport exhaust, high rpm raspy exhaust edge layer, seamless loop |
| 33 | G Exhaust character | `drone` | loop | 6 s | 3.8 litre naturally aspirated flat-six rear-engine sports car, valved sport exhaust, exhaust drone resonance at highway cruise, low hum, seamless loop |
| 34 | G Exhaust character | `valve_closed` | one-shot | 4 s | 3.8 litre naturally aspirated flat-six rear-engine sports car, valved sport exhaust, exhaust valves closed, quiet muffled pass under light throttle |
| 35 | G Exhaust character | `valve_open` | one-shot | 4 s | 3.8 litre naturally aspirated flat-six rear-engine sports car, valved sport exhaust, exhaust valves open, loud pass under light throttle |
| 36 | I Transmission | `upshift` | one-shot | 2 s | 3.8 litre naturally aspirated flat-six rear-engine sports car, valved sport exhaust, dual-clutch paddle gearbox upshift at high rpm, ignition cut and the next gear catching |
| 37 | I Transmission | `upshift_crack` | one-shot | 1.5 s | 3.8 litre naturally aspirated flat-six rear-engine sports car, valved sport exhaust, fast upshift with exhaust crack from the ignition cut |
| 38 | I Transmission | `downshift_blip` | one-shot | 2 s | 3.8 litre naturally aspirated flat-six rear-engine sports car, valved sport exhaust, dual-clutch paddle downshift with rev-match throttle blip |
| 39 | I Transmission | `gear_whine` | loop | 5 s | 3.8 litre naturally aspirated flat-six rear-engine sports car, valved sport exhaust, drivetrain gear whine rising with speed, seamless loop |
| 40 | I Transmission | `reverse_whine` | loop | 4 s | 3.8 litre naturally aspirated flat-six rear-engine sports car, valved sport exhaust, reverse gear whine while backing up, seamless loop |
| 41 | J Intake & mechanical | `intake_roar` | loop | 5 s | 3.8 litre naturally aspirated flat-six rear-engine sports car, valved sport exhaust, intake roar at full throttle heard from the engine bay, seamless loop |
| 42 | J Intake & mechanical | `throttle_snap` | one-shot | 1 s | 3.8 litre naturally aspirated flat-six rear-engine sports car, valved sport exhaust, throttle body snapping open, intake gulp |
| 43 | J Intake & mechanical | `valvetrain` | loop | 4 s | 3.8 litre naturally aspirated flat-six rear-engine sports car, valved sport exhaust, valvetrain and injector ticking at idle, close mic, seamless loop |
| 44 | J Intake & mechanical | `tick_down` | one-shot | 5 s | 3.8 litre naturally aspirated flat-six rear-engine sports car, valved sport exhaust, hot exhaust and engine ticking and pinging while cooling after shutdown |
| 45 | J Intake & mechanical | `cooling_fan` | loop | 5 s | 3.8 litre naturally aspirated flat-six rear-engine sports car, valved sport exhaust, radiator cooling fan running after shutdown, seamless loop |
| 46 | L Perspective | `interior_wot` | loop | 5 s | 3.8 litre naturally aspirated flat-six rear-engine sports car, valved sport exhaust, heard from inside the cabin at full throttle, muffled, boomy, structural resonance |
| 47 | L Perspective | `exterior_front` | loop | 5 s | 3.8 litre naturally aspirated flat-six rear-engine sports car, valved sport exhaust, heard from the front of the car at full throttle, intake and engine |
| 48 | L Perspective | `flyby` | one-shot | 4 s | 3.8 litre naturally aspirated flat-six rear-engine sports car, valved sport exhaust, high speed flyby past a stationary listener, doppler |
| 49 | L Perspective | `distant` | loop | 5 s | 3.8 litre naturally aspirated flat-six rear-engine sports car, valved sport exhaust, distant engine at full throttle far away, thin and echoing |

## Nafis's notes

(keep / change)
