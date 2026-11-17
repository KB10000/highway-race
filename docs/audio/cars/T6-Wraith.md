# Wraith — sound spec

- **Real counterpart:** (original) phasing ghost car
- **Engine:** fictional phantom engine
- **Aspiration:** fictional  |  **Gearbox:** seamless  |  **Exhaust:** spectral vents
- **Idle / redline:** 600 / 7000 rpm
- **Character (what it must sound like):** Low muffled V8 heard through a haze, eerie whooshes when it phases (Phase perk).
- **Tone target:** dark, filtered, wide reverb tail

## rpm bands (generated natively, played as layers)

| Band | rpm | Firing frequency |
|---|---|---|
| on_low | 1350 | 90 Hz |
| on_midlow | 2850 | 190 Hz |
| on_midhigh | 4300 | 287 Hz |
| on_high | 5700 | 380 Hz |
| on_redline | 6800 | 453 Hz |
| off_low | 1350 | 90 Hz |
| off_mid | 3500 | 233 Hz |
| off_high | 5700 | 380 Hz |
| idle | 600 | 40 Hz |
| cruise | 2500 | 167 Hz |

## Mix targets

- **High-pass:** 20 Hz; sub kept mono.
- **Tone:** dark, filtered, wide reverb tail.
- Measured mix-engineer pass on every clip (see `docs/audio/exhaust-categories.md`).

## Clips to generate

| # | Category | Clip | Loop | Length | Prompt |
|---|---|---|---|---|---|
| 1 | 1 Ignition | `starter_crank` | one-shot | 3 s | ghostly dark muscle car engine with eerie spectral whooshes, starter motor cranking before the engine catches, exterior, no animals |
| 2 | 1 Ignition | `engine_catch` | one-shot | 2 s | ghostly dark muscle car engine with eerie spectral whooshes, the engine fires and catches on the first try, exterior rear, no animals |
| 3 | 1 Ignition | `start_flare` | one-shot | 4 s | ghostly dark muscle car engine with eerie spectral whooshes, revs flare up right after starting then settle to idle, exterior rear, no animals |
| 4 | 1 Ignition | `shutdown` | one-shot | 3 s | ghostly dark muscle car engine with eerie spectral whooshes, key off, the engine dies with a little shudder, exterior, no animals |
| 5 | 1 Ignition | `stall` | one-shot | 2 s | ghostly dark muscle car engine with eerie spectral whooshes, engine stalls on a bad clutch release, cough and shudder, no animals |
| 6 | 2 On-load loops | `idle` | loop | 6 s | ghostly dark muscle car engine with eerie spectral whooshes, car engine, recorded behind the car, steady engine speed, warm steady idle, seamless loop, no animals |
| 7 | 2 On-load loops | `on_low` | loop | 6 s | ghostly dark muscle car engine with eerie spectral whooshes, car engine, recorded behind the car, steady engine speed, full throttle at low rpm right after a gear change, deep heavy exhaust note with strong distinct combustion pulses, seamless loop, no animals |
| 8 | 2 On-load loops | `on_midlow` | loop | 6 s | ghostly dark muscle car engine with eerie spectral whooshes, car engine, recorded behind the car, steady engine speed, hard acceleration at mid-low rpm, thick exhaust note with strong combustion pulses and some rasp, seamless loop, no animals |
| 9 | 2 On-load loops | `on_midhigh` | loop | 6 s | ghostly dark muscle car engine with eerie spectral whooshes, car engine, recorded behind the car, steady engine speed, hard acceleration at mid-high rpm, loud raw exhaust note with gritty rasp, engine working hard, seamless loop, no animals |
| 10 | 2 On-load loops | `on_high` | loop | 6 s | ghostly dark muscle car engine with eerie spectral whooshes, car engine, recorded behind the car, steady engine speed, flat out at high rpm on a race track, high-revving exhaust note with harsh rasp, seamless loop, no animals |
| 11 | 2 On-load loops | `on_redline` | loop | 6 s | ghostly dark muscle car engine with eerie spectral whooshes, car engine, recorded behind the car, steady engine speed, wide open throttle at very high rpm near the rev limiter, loud raw mechanical exhaust note with metallic rasp, seamless loop, no animals |
| 12 | 2 On-load loops | `cruise` | loop | 6 s | ghostly dark muscle car engine with eerie spectral whooshes, car engine, recorded behind the car, steady engine speed, light throttle cruising, steady exhaust drone, seamless loop, no animals |
| 13 | 3 Off-load loops | `off_low` | loop | 6 s | ghostly dark muscle car engine with eerie spectral whooshes, car engine, recorded behind the car, steady engine speed, off throttle at low rpm, coasting, engine braking with deep exhaust burble, seamless loop, no animals |
| 14 | 3 Off-load loops | `off_mid` | loop | 6 s | ghostly dark muscle car engine with eerie spectral whooshes, car engine, recorded behind the car, steady engine speed, coasting off throttle at mid rpm, engine braking with exhaust burble, seamless loop, no animals |
| 15 | 3 Off-load loops | `off_high` | loop | 6 s | ghostly dark muscle car engine with eerie spectral whooshes, car engine, recorded behind the car, steady engine speed, off throttle at high rpm, engine braking on overrun, crackling exhaust note, seamless loop, no animals |
| 16 | 4 Throttle response | `blip` | one-shot | 3 s | ghostly dark muscle car engine with eerie spectral whooshes, quick throttle stab in neutral, revs up and fall, no animals |
| 17 | 4 Throttle response | `lift_off` | one-shot | 2 s | ghostly dark muscle car engine with eerie spectral whooshes, sudden lift off the throttle at high rpm, throttle chop, no animals |
| 18 | 4 Throttle response | `rev_hang` | one-shot | 3 s | ghostly dark muscle car engine with eerie spectral whooshes, revs falling slowly after a throttle blip, no animals |
| 19 | 4 Throttle response | `limiter` | one-shot | 3 s | ghostly dark muscle car engine with eerie spectral whooshes, bouncing off the rev limiter, rapid brap brap brap, no animals |
| 20 | 4 Throttle response | `launch` | one-shot | 4 s | ghostly dark muscle car engine with eerie spectral whooshes, launch control two-step holding revs before launching, no animals |
| 21 | 5 Exhaust character | `pops_light` | one-shot | 3 s | ghostly dark muscle car engine with eerie spectral whooshes, small random exhaust pops and crackles on deceleration, no animals |
| 22 | 5 Exhaust character | `backfire_single` | one-shot | 1.5 s | ghostly dark muscle car engine with eerie spectral whooshes, single loud exhaust backfire bang, no animals |
| 23 | 5 Exhaust character | `flames_antilag` | one-shot | 3 s | ghostly dark muscle car engine with eerie spectral whooshes, tuned rally-style anti-lag exhaust bangs with flames, no animals |
| 24 | 5 Exhaust character | `burble` | loop | 5 s | ghostly dark muscle car engine with eerie spectral whooshes, low rpm exhaust burble and gurgle texture, seamless loop, no animals |
| 25 | 5 Exhaust character | `drone` | loop | 6 s | ghostly dark muscle car engine with eerie spectral whooshes, low exhaust drone resonance at cruising speed, seamless loop, no animals |
| 26 | 5 Exhaust character | `rasp` | loop | 5 s | ghostly dark muscle car engine with eerie spectral whooshes, straight-pipe high-frequency exhaust rasp layer, seamless loop, no animals |
| 27 | 7 Transmission | `upshift_manual` | one-shot | 2 s | ghostly dark muscle car engine with eerie spectral whooshes, manual gearbox upshift, clutch in, revs drop, next gear engages, no animals |
| 28 | 7 Transmission | `upshift_seq` | one-shot | 1.5 s | ghostly dark muscle car engine with eerie spectral whooshes, sequential race gearbox upshift, hard clack with ignition cut, no animals |
| 29 | 7 Transmission | `upshift_dct` | one-shot | 1.5 s | ghostly dark muscle car engine with eerie spectral whooshes, dual-clutch paddle upshift, fast with a short brap from the ignition cut, no animals |
| 30 | 7 Transmission | `upshift_auto` | one-shot | 2 s | ghostly dark muscle car engine with eerie spectral whooshes, automatic gearbox upshift, soft smooth slur, almost silent, no animals |
| 31 | 7 Transmission | `downshift_blip` | one-shot | 2 s | ghostly dark muscle car engine with eerie spectral whooshes, downshift with rev-match throttle blip, no animals |
| 32 | 7 Transmission | `downshift_noblip` | one-shot | 2 s | ghostly dark muscle car engine with eerie spectral whooshes, downshift without blip, driveline clunk and engine braking, no animals |
| 33 | 7 Transmission | `shift_pop` | one-shot | 1 s | ghostly dark muscle car engine with eerie spectral whooshes, small exhaust pop from the ignition cut on a fast upshift, no animals |
| 34 | 7 Transmission | `gear_engage` | one-shot | 1.5 s | ghostly dark muscle car engine with eerie spectral whooshes, shifting into first gear, mechanical gear engage clunk, no animals |
| 35 | 7 Transmission | `clutch` | one-shot | 1.5 s | ghostly dark muscle car engine with eerie spectral whooshes, clutch pedal in and out, mechanical clutch sound, no animals |
| 36 | 7 Transmission | `gear_whine` | loop | 5 s | ghostly dark muscle car engine with eerie spectral whooshes, straight-cut gear whine rising with speed, seamless loop, no animals |
| 37 | 7 Transmission | `reverse_whine` | loop | 4 s | ghostly dark muscle car engine with eerie spectral whooshes, reverse gear whine while backing up, seamless loop, no animals |
| 38 | 7 Transmission | `diff_hum` | loop | 5 s | ghostly dark muscle car engine with eerie spectral whooshes, differential and drivetrain hum while driving, seamless loop, no animals |
| 39 | 7 Transmission | `grind` | one-shot | 1.5 s | ghostly dark muscle car engine with eerie spectral whooshes, missed shift, gears grinding briefly, no animals |
| 40 | 8 Intake | `intake_roar` | loop | 5 s | ghostly dark muscle car engine with eerie spectral whooshes, intake roar under heavy throttle heard from the engine bay, seamless loop, no animals |
| 41 | 8 Intake | `intake_high` | loop | 5 s | ghostly dark muscle car engine with eerie spectral whooshes, high rpm intake induction noise from the engine bay, seamless loop, no animals |
| 42 | 8 Intake | `throttle_snap` | one-shot | 1 s | ghostly dark muscle car engine with eerie spectral whooshes, throttle body snapping open, quick intake air gulp, no animals |
| 43 | 9 Mechanical | `valvetrain` | loop | 4 s | ghostly dark muscle car engine with eerie spectral whooshes, valvetrain ticking and mechanical clatter at idle, close mic, seamless loop, no animals |
| 44 | 9 Mechanical | `rattle` | loop | 4 s | ghostly dark muscle car engine with eerie spectral whooshes, engine rattle and vibration at idle, close mic, seamless loop, no animals |
| 45 | 9 Mechanical | `cooling_fan` | loop | 5 s | ghostly dark muscle car engine with eerie spectral whooshes, radiator cooling fan running after shutdown, seamless loop, no animals |
| 46 | 9 Mechanical | `tick_down` | one-shot | 5 s | ghostly dark muscle car engine with eerie spectral whooshes, hot metal ticking and pinging while cooling after shutdown, no animals |
| 47 | 10 Perspective | `exterior_front` | loop | 5 s | ghostly dark muscle car engine with eerie spectral whooshes, car engine, recorded in front of the car, heard from the front at full throttle, intake and engine, no animals |
| 48 | 10 Perspective | `interior_wot` | loop | 5 s | ghostly dark muscle car engine with eerie spectral whooshes, heard from inside the cabin at full throttle, muffled, boomy, more drone, no animals |
| 49 | 10 Perspective | `distant` | loop | 5 s | ghostly dark muscle car engine with eerie spectral whooshes, the engine at full throttle far away, distant and thin, no animals |
| 50 | 10 Perspective | `flyby` | one-shot | 4 s | ghostly dark muscle car engine with eerie spectral whooshes, high speed pass-by of a stationary listener, doppler, no animals |
| 51 | 11 Perk sounds | `phase_out` | one-shot | 2 s | ghostly phase-out whoosh, car fading into a spirit, no animals |
| 52 | 11 Perk sounds | `phase_in` | one-shot | 2 s | ghostly phase-in, spectral rush materialising, no animals |

## Nafis's notes

(keep / change)
