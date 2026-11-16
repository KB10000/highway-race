# Fjord Stallion 5.0 — sound spec

- **Real counterpart:** Ford Mustang GT 5.0
- **Engine:** 5.0 L naturally aspirated cross-plane V8 (Coyote), 480 hp
- **Aspiration:** naturally aspirated  |  **Gearbox:** 6-speed manual / 10AT  |  **Exhaust:** active valve quad exhaust
- **Idle / redline:** 650 / 7500 rpm
- **Character (what it must sound like):** Classic American muscle: deep loping burble at idle, thunder under load, crackles on overrun, big cold-start flare.
- **Tone target:** heavy bass 60-150 Hz, chesty burble 200-400 Hz, open top

## Firing frequency at each rpm point

Loops are checked against this (rpm / 60 x cylinders / 2).

| Layer | rpm | Firing frequency |
|---|---|---|
| idle | 650 | 43 Hz |
| on-load | 1500 | 100 Hz |
| on-load | 2700 | 180 Hz |
| on-load | 3900 | 260 Hz |
| on-load | 5100 | 340 Hz |
| on-load | 6300 | 420 Hz |
| on-load | 7500 | 500 Hz |
| off-load | 1500 | 100 Hz |
| off-load | 3900 | 260 Hz |
| off-load | 6300 | 420 Hz |
| cruise | 1500 | 100 Hz |
| cruise | 2700 | 180 Hz |
| cruise | 3900 | 260 Hz |

## Mix targets

- **High-pass:** 21 Hz (half the idle firing frequency); sub kept mono.
- **Bass / depth:** keep 43-500 Hz fundamentals and their 2nd harmonics intact.
- **Tone:** heavy bass 60-150 Hz, chesty burble 200-400 Hz, open top.
- **Rasp / texture / impact / ambience / stereo / loudness:** as in the category list (`docs/audio/exhaust-categories.md`, Engineering table).

## Clips to generate

| # | Category | Clip | Loop | Length | Prompt |
|---|---|---|---|---|---|
| 1 | A Ignition | `starter_crank` | one-shot | 3 s | 5.0 litre naturally aspirated cross-plane V8 muscle car, active valve quad exhaust, starter motor cranking two seconds before the engine catches, exterior |
| 2 | A Ignition | `start_catch_flare` | one-shot | 5 s | 5.0 litre naturally aspirated cross-plane V8 muscle car, active valve quad exhaust, engine fires and flares to high rpm then settles to fast idle, cold start, exterior rear |
| 3 | A Ignition | `cold_idle` | loop | 6 s | 5.0 litre naturally aspirated cross-plane V8 muscle car, active valve quad exhaust, cold-start fast idle around 1150 rpm, steady, exterior rear |
| 4 | A Ignition | `shutdown` | one-shot | 3 s | 5.0 litre naturally aspirated cross-plane V8 muscle car, active valve quad exhaust, key off, engine dies with a short shudder, exterior |
| 5 | A Ignition | `stall` | one-shot | 2 s | 5.0 litre naturally aspirated cross-plane V8 muscle car, active valve quad exhaust, engine stalls on a bad clutch release, cough and shudder |
| 6 | B Idle | `idle` | loop | 6 s | 5.0 litre naturally aspirated cross-plane V8 muscle car, active valve quad exhaust, warm idle at 650 rpm, steady seamless loop, exterior rear |
| 7 | B Idle | `idle_lope` | loop | 6 s | 5.0 litre naturally aspirated cross-plane V8 muscle car, active valve quad exhaust, idle with uneven cam lope and exhaust burble, seamless loop |
| 8 | C On-load revs | `on_1500` | loop | 6 s | 5.0 litre naturally aspirated cross-plane V8 muscle car, active valve quad exhaust, full throttle under load holding steady 1500 rpm, seamless loop, exterior rear, no gear changes |
| 9 | C On-load revs | `on_2700` | loop | 6 s | 5.0 litre naturally aspirated cross-plane V8 muscle car, active valve quad exhaust, full throttle under load holding steady 2700 rpm, seamless loop, exterior rear, no gear changes |
| 10 | C On-load revs | `on_3900` | loop | 6 s | 5.0 litre naturally aspirated cross-plane V8 muscle car, active valve quad exhaust, full throttle under load holding steady 3900 rpm, seamless loop, exterior rear, no gear changes |
| 11 | C On-load revs | `on_5100` | loop | 6 s | 5.0 litre naturally aspirated cross-plane V8 muscle car, active valve quad exhaust, full throttle under load holding steady 5100 rpm, seamless loop, exterior rear, no gear changes |
| 12 | C On-load revs | `on_6300` | loop | 6 s | 5.0 litre naturally aspirated cross-plane V8 muscle car, active valve quad exhaust, full throttle under load holding steady 6300 rpm, seamless loop, exterior rear, no gear changes |
| 13 | C On-load revs | `on_7500` | loop | 6 s | 5.0 litre naturally aspirated cross-plane V8 muscle car, active valve quad exhaust, full throttle under load holding steady 7500 rpm, seamless loop, exterior rear, no gear changes |
| 14 | D Off-load revs | `off_1500` | loop | 6 s | 5.0 litre naturally aspirated cross-plane V8 muscle car, active valve quad exhaust, off throttle coasting at 1500 rpm, engine braking overrun, seamless loop, exterior rear |
| 15 | D Off-load revs | `off_3900` | loop | 6 s | 5.0 litre naturally aspirated cross-plane V8 muscle car, active valve quad exhaust, off throttle coasting at 3900 rpm, engine braking overrun, seamless loop, exterior rear |
| 16 | D Off-load revs | `off_6300` | loop | 6 s | 5.0 litre naturally aspirated cross-plane V8 muscle car, active valve quad exhaust, off throttle coasting at 6300 rpm, engine braking overrun, seamless loop, exterior rear |
| 17 | E Cruise (part throttle) | `cruise_1500` | loop | 6 s | 5.0 litre naturally aspirated cross-plane V8 muscle car, active valve quad exhaust, light throttle cruising at 1500 rpm, exhaust drone and resonance, seamless loop, interior cabin |
| 18 | E Cruise (part throttle) | `cruise_2700` | loop | 6 s | 5.0 litre naturally aspirated cross-plane V8 muscle car, active valve quad exhaust, light throttle cruising at 2700 rpm, exhaust drone and resonance, seamless loop, interior cabin |
| 19 | E Cruise (part throttle) | `cruise_3900` | loop | 6 s | 5.0 litre naturally aspirated cross-plane V8 muscle car, active valve quad exhaust, light throttle cruising at 3900 rpm, exhaust drone and resonance, seamless loop, interior cabin |
| 20 | F Throttle transients | `blip` | one-shot | 3 s | 5.0 litre naturally aspirated cross-plane V8 muscle car, active valve quad exhaust, single sharp throttle blip in neutral, rev up and fall |
| 21 | F Throttle transients | `rev_hang` | one-shot | 3 s | 5.0 litre naturally aspirated cross-plane V8 muscle car, active valve quad exhaust, revs fall slowly after a blip, rev hang decay |
| 22 | F Throttle transients | `tip_in` | one-shot | 2 s | 5.0 litre naturally aspirated cross-plane V8 muscle car, active valve quad exhaust, stab the throttle from coasting, sudden load and bark |
| 23 | F Throttle transients | `lift_off` | one-shot | 2 s | 5.0 litre naturally aspirated cross-plane V8 muscle car, active valve quad exhaust, sudden lift off the throttle at high rpm, chop |
| 24 | F Throttle transients | `limiter` | one-shot | 3 s | 5.0 litre naturally aspirated cross-plane V8 muscle car, active valve quad exhaust, bouncing off the rev limiter at 7500 rpm, rapid brap brap |
| 25 | F Throttle transients | `launch` | one-shot | 4 s | 5.0 litre naturally aspirated cross-plane V8 muscle car, active valve quad exhaust, launch control two-step holding revs then launching |
| 26 | F Throttle transients | `full_sweep` | one-shot | 6 s | 5.0 litre naturally aspirated cross-plane V8 muscle car, active valve quad exhaust, single full throttle pull from idle to 7500 rpm redline in one gear, exterior rear |
| 27 | G Exhaust character | `pops_light` | one-shot | 3 s | 5.0 litre naturally aspirated cross-plane V8 muscle car, active valve quad exhaust, light exhaust crackles and pops on overrun, a few small pops |
| 28 | G Exhaust character | `pops_heavy` | one-shot | 3 s | 5.0 litre naturally aspirated cross-plane V8 muscle car, active valve quad exhaust, heavy aggressive overrun crackle and popping, many pops |
| 29 | G Exhaust character | `backfire_single` | one-shot | 1.5 s | 5.0 litre naturally aspirated cross-plane V8 muscle car, active valve quad exhaust, single loud exhaust backfire bang |
| 30 | G Exhaust character | `backfire_double` | one-shot | 2 s | 5.0 litre naturally aspirated cross-plane V8 muscle car, active valve quad exhaust, two loud exhaust backfire bangs in a row with flame |
| 31 | G Exhaust character | `burble` | loop | 5 s | 5.0 litre naturally aspirated cross-plane V8 muscle car, active valve quad exhaust, lift-off exhaust burble and gurgle at low rpm, seamless loop |
| 32 | G Exhaust character | `rasp` | loop | 5 s | 5.0 litre naturally aspirated cross-plane V8 muscle car, active valve quad exhaust, high rpm raspy exhaust edge layer, seamless loop |
| 33 | G Exhaust character | `drone` | loop | 6 s | 5.0 litre naturally aspirated cross-plane V8 muscle car, active valve quad exhaust, exhaust drone resonance at highway cruise, low hum, seamless loop |
| 34 | G Exhaust character | `valve_closed` | one-shot | 4 s | 5.0 litre naturally aspirated cross-plane V8 muscle car, active valve quad exhaust, exhaust valves closed, quiet muffled pass under light throttle |
| 35 | G Exhaust character | `valve_open` | one-shot | 4 s | 5.0 litre naturally aspirated cross-plane V8 muscle car, active valve quad exhaust, exhaust valves open, loud pass under light throttle |
| 36 | I Transmission | `upshift` | one-shot | 2 s | 5.0 litre naturally aspirated cross-plane V8 muscle car, active valve quad exhaust, manual gearbox upshift at high rpm, ignition cut and the next gear catching |
| 37 | I Transmission | `upshift_crack` | one-shot | 1.5 s | 5.0 litre naturally aspirated cross-plane V8 muscle car, active valve quad exhaust, fast upshift with exhaust crack from the ignition cut |
| 38 | I Transmission | `downshift_blip` | one-shot | 2 s | 5.0 litre naturally aspirated cross-plane V8 muscle car, active valve quad exhaust, manual downshift with rev-match throttle blip |
| 39 | I Transmission | `gear_whine` | loop | 5 s | 5.0 litre naturally aspirated cross-plane V8 muscle car, active valve quad exhaust, drivetrain gear whine rising with speed, seamless loop |
| 40 | I Transmission | `reverse_whine` | loop | 4 s | 5.0 litre naturally aspirated cross-plane V8 muscle car, active valve quad exhaust, reverse gear whine while backing up, seamless loop |
| 41 | I Transmission | `clutch` | one-shot | 1.5 s | 5.0 litre naturally aspirated cross-plane V8 muscle car, active valve quad exhaust, clutch pedal in and out, mechanical clunk |
| 42 | J Intake & mechanical | `intake_roar` | loop | 5 s | 5.0 litre naturally aspirated cross-plane V8 muscle car, active valve quad exhaust, intake roar at full throttle heard from the engine bay, seamless loop |
| 43 | J Intake & mechanical | `throttle_snap` | one-shot | 1 s | 5.0 litre naturally aspirated cross-plane V8 muscle car, active valve quad exhaust, throttle body snapping open, intake gulp |
| 44 | J Intake & mechanical | `valvetrain` | loop | 4 s | 5.0 litre naturally aspirated cross-plane V8 muscle car, active valve quad exhaust, valvetrain and injector ticking at idle, close mic, seamless loop |
| 45 | J Intake & mechanical | `tick_down` | one-shot | 5 s | 5.0 litre naturally aspirated cross-plane V8 muscle car, active valve quad exhaust, hot exhaust and engine ticking and pinging while cooling after shutdown |
| 46 | J Intake & mechanical | `cooling_fan` | loop | 5 s | 5.0 litre naturally aspirated cross-plane V8 muscle car, active valve quad exhaust, radiator cooling fan running after shutdown, seamless loop |
| 47 | L Perspective | `interior_wot` | loop | 5 s | 5.0 litre naturally aspirated cross-plane V8 muscle car, active valve quad exhaust, heard from inside the cabin at full throttle, muffled, boomy, structural resonance |
| 48 | L Perspective | `exterior_front` | loop | 5 s | 5.0 litre naturally aspirated cross-plane V8 muscle car, active valve quad exhaust, heard from the front of the car at full throttle, intake and engine |
| 49 | L Perspective | `flyby` | one-shot | 4 s | 5.0 litre naturally aspirated cross-plane V8 muscle car, active valve quad exhaust, high speed flyby past a stationary listener, doppler |
| 50 | L Perspective | `distant` | loop | 5 s | 5.0 litre naturally aspirated cross-plane V8 muscle car, active valve quad exhaust, distant engine at full throttle far away, thin and echoing |

## Nafis's notes

(keep / change)
