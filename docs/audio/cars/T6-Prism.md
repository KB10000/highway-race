# Prism — sound spec

- **Real counterpart:** (original) laser car
- **Engine:** fictional electric crystal drive
- **Aspiration:** electric  |  **Gearbox:** single speed  |  **Exhaust:** none (light vents)
- **Idle / redline:** 0 / 12000 rpm
- **Character (what it must sound like):** Electric whine with glassy crystal shimmer; laser charge and fire (Laser perk).
- **Tone target:** clean electric whine, glassy highs

## Mix targets

- **Tone:** clean electric whine, glassy highs.
- Electric: no firing frequency; whine pitch follows speed.

## Clips to generate

| # | Category | Clip | Loop | Length | Prompt |
|---|---|---|---|---|---|
| 1 | 1 Ignition | `power_on` | one-shot | 3 s | futuristic electric hypercar with a crystalline high-voltage hum, power-on chime and rising high-voltage hum, no animals |
| 2 | 1 Ignition | `power_off` | one-shot | 3 s | futuristic electric hypercar with a crystalline high-voltage hum, power-down falling hum and relay click, no animals |
| 3 | 2 On-load loops | `idle` | loop | 6 s | futuristic electric hypercar with a crystalline high-voltage hum, standing still, quiet steady high-voltage hum, seamless loop, no animals |
| 4 | 2 On-load loops | `on_low` | loop | 6 s | futuristic electric hypercar with a crystalline high-voltage hum, car engine, recorded behind the car, steady engine speed, full throttle at low rpm right after a gear change, deep heavy exhaust note with strong distinct combustion pulses, seamless loop, no animals |
| 5 | 2 On-load loops | `on_midlow` | loop | 6 s | futuristic electric hypercar with a crystalline high-voltage hum, car engine, recorded behind the car, steady engine speed, hard acceleration at mid-low rpm, thick exhaust note with strong combustion pulses and some rasp, seamless loop, no animals |
| 6 | 2 On-load loops | `on_midhigh` | loop | 6 s | futuristic electric hypercar with a crystalline high-voltage hum, car engine, recorded behind the car, steady engine speed, hard acceleration at mid-high rpm, loud raw exhaust note with gritty rasp, engine working hard, seamless loop, no animals |
| 7 | 2 On-load loops | `on_high` | loop | 6 s | futuristic electric hypercar with a crystalline high-voltage hum, car engine, recorded behind the car, steady engine speed, flat out at high rpm on a race track, high-revving exhaust note with harsh rasp, seamless loop, no animals |
| 8 | 2 On-load loops | `on_redline` | loop | 6 s | futuristic electric hypercar with a crystalline high-voltage hum, car engine, recorded behind the car, steady engine speed, wide open throttle at very high rpm near the rev limiter, loud raw mechanical exhaust note with metallic rasp, seamless loop, no animals |
| 9 | 2 On-load loops | `cruise` | loop | 6 s | futuristic electric hypercar with a crystalline high-voltage hum, car engine, recorded behind the car, steady engine speed, light throttle cruising, steady exhaust drone, seamless loop, no animals |
| 10 | 3 Off-load loops | `off_low` | loop | 6 s | futuristic electric hypercar with a crystalline high-voltage hum, car engine, recorded behind the car, steady engine speed, off throttle at low rpm, coasting, engine braking with deep exhaust burble, seamless loop, no animals |
| 11 | 3 Off-load loops | `off_mid` | loop | 6 s | futuristic electric hypercar with a crystalline high-voltage hum, car engine, recorded behind the car, steady engine speed, coasting off throttle at mid rpm, engine braking with exhaust burble, seamless loop, no animals |
| 12 | 3 Off-load loops | `off_high` | loop | 6 s | futuristic electric hypercar with a crystalline high-voltage hum, car engine, recorded behind the car, steady engine speed, off throttle at high rpm, engine braking on overrun, crackling exhaust note, seamless loop, no animals |
| 13 | 4 Throttle response | `blip` | one-shot | 3 s | futuristic electric hypercar with a crystalline high-voltage hum, quick throttle stab in neutral, revs up and fall, no animals |
| 14 | 4 Throttle response | `lift_off` | one-shot | 2 s | futuristic electric hypercar with a crystalline high-voltage hum, sudden lift off the throttle at high rpm, throttle chop, no animals |
| 15 | 4 Throttle response | `rev_hang` | one-shot | 3 s | futuristic electric hypercar with a crystalline high-voltage hum, revs falling slowly after a throttle blip, no animals |
| 16 | 4 Throttle response | `limiter` | one-shot | 3 s | futuristic electric hypercar with a crystalline high-voltage hum, bouncing off the rev limiter, rapid brap brap brap, no animals |
| 17 | 4 Throttle response | `launch` | one-shot | 4 s | futuristic electric hypercar with a crystalline high-voltage hum, launch control two-step holding revs before launching, no animals |
| 18 | 5 Exhaust character | `pops_light` | one-shot | 3 s | futuristic electric hypercar with a crystalline high-voltage hum, small random exhaust pops and crackles on deceleration, no animals |
| 19 | 5 Exhaust character | `backfire_single` | one-shot | 1.5 s | futuristic electric hypercar with a crystalline high-voltage hum, single loud exhaust backfire bang, no animals |
| 20 | 5 Exhaust character | `flames_antilag` | one-shot | 3 s | futuristic electric hypercar with a crystalline high-voltage hum, tuned rally-style anti-lag exhaust bangs with flames, no animals |
| 21 | 5 Exhaust character | `burble` | loop | 5 s | futuristic electric hypercar with a crystalline high-voltage hum, low rpm exhaust burble and gurgle texture, seamless loop, no animals |
| 22 | 5 Exhaust character | `drone` | loop | 6 s | futuristic electric hypercar with a crystalline high-voltage hum, low exhaust drone resonance at cruising speed, seamless loop, no animals |
| 23 | 5 Exhaust character | `rasp` | loop | 5 s | futuristic electric hypercar with a crystalline high-voltage hum, straight-pipe high-frequency exhaust rasp layer, seamless loop, no animals |
| 24 | 7 Transmission | `upshift_manual` | one-shot | 2 s | futuristic electric hypercar with a crystalline high-voltage hum, manual gearbox upshift, clutch in, revs drop, next gear engages, no animals |
| 25 | 7 Transmission | `upshift_seq` | one-shot | 1.5 s | futuristic electric hypercar with a crystalline high-voltage hum, sequential race gearbox upshift, hard clack with ignition cut, no animals |
| 26 | 7 Transmission | `upshift_dct` | one-shot | 1.5 s | futuristic electric hypercar with a crystalline high-voltage hum, dual-clutch paddle upshift, fast with a short brap from the ignition cut, no animals |
| 27 | 7 Transmission | `upshift_auto` | one-shot | 2 s | futuristic electric hypercar with a crystalline high-voltage hum, automatic gearbox upshift, soft smooth slur, almost silent, no animals |
| 28 | 7 Transmission | `downshift_blip` | one-shot | 2 s | futuristic electric hypercar with a crystalline high-voltage hum, downshift with rev-match throttle blip, no animals |
| 29 | 7 Transmission | `downshift_noblip` | one-shot | 2 s | futuristic electric hypercar with a crystalline high-voltage hum, downshift without blip, driveline clunk and engine braking, no animals |
| 30 | 7 Transmission | `shift_pop` | one-shot | 1 s | futuristic electric hypercar with a crystalline high-voltage hum, small exhaust pop from the ignition cut on a fast upshift, no animals |
| 31 | 7 Transmission | `gear_engage` | one-shot | 1.5 s | futuristic electric hypercar with a crystalline high-voltage hum, shifting into first gear, mechanical gear engage clunk, no animals |
| 32 | 7 Transmission | `clutch` | one-shot | 1.5 s | futuristic electric hypercar with a crystalline high-voltage hum, clutch pedal in and out, mechanical clutch sound, no animals |
| 33 | 7 Transmission | `gear_whine` | loop | 5 s | futuristic electric hypercar with a crystalline high-voltage hum, straight-cut gear whine rising with speed, seamless loop, no animals |
| 34 | 7 Transmission | `reverse_whine` | loop | 4 s | futuristic electric hypercar with a crystalline high-voltage hum, reverse gear whine while backing up, seamless loop, no animals |
| 35 | 7 Transmission | `diff_hum` | loop | 5 s | futuristic electric hypercar with a crystalline high-voltage hum, differential and drivetrain hum while driving, seamless loop, no animals |
| 36 | 7 Transmission | `grind` | one-shot | 1.5 s | futuristic electric hypercar with a crystalline high-voltage hum, missed shift, gears grinding briefly, no animals |
| 37 | 8 Intake | `intake_roar` | loop | 5 s | futuristic electric hypercar with a crystalline high-voltage hum, intake roar under heavy throttle heard from the engine bay, seamless loop, no animals |
| 38 | 8 Intake | `intake_high` | loop | 5 s | futuristic electric hypercar with a crystalline high-voltage hum, high rpm intake induction noise from the engine bay, seamless loop, no animals |
| 39 | 8 Intake | `throttle_snap` | one-shot | 1 s | futuristic electric hypercar with a crystalline high-voltage hum, throttle body snapping open, quick intake air gulp, no animals |
| 40 | 9 Mechanical | `valvetrain` | loop | 4 s | futuristic electric hypercar with a crystalline high-voltage hum, valvetrain ticking and mechanical clatter at idle, close mic, seamless loop, no animals |
| 41 | 9 Mechanical | `rattle` | loop | 4 s | futuristic electric hypercar with a crystalline high-voltage hum, engine rattle and vibration at idle, close mic, seamless loop, no animals |
| 42 | 9 Mechanical | `cooling_fan` | loop | 5 s | futuristic electric hypercar with a crystalline high-voltage hum, radiator cooling fan running after shutdown, seamless loop, no animals |
| 43 | 9 Mechanical | `tick_down` | one-shot | 5 s | futuristic electric hypercar with a crystalline high-voltage hum, hot metal ticking and pinging while cooling after shutdown, no animals |
| 44 | 10 Perspective | `exterior_front` | loop | 5 s | futuristic electric hypercar with a crystalline high-voltage hum, car engine, recorded in front of the car, heard from the front at full throttle, intake and engine, no animals |
| 45 | 10 Perspective | `interior_wot` | loop | 5 s | futuristic electric hypercar with a crystalline high-voltage hum, heard from inside the cabin at full throttle, muffled, boomy, more drone, no animals |
| 46 | 10 Perspective | `distant` | loop | 5 s | futuristic electric hypercar with a crystalline high-voltage hum, the engine at full throttle far away, distant and thin, no animals |
| 47 | 10 Perspective | `flyby` | one-shot | 4 s | futuristic electric hypercar with a crystalline high-voltage hum, high speed pass-by of a stationary listener, doppler, no animals |
| 48 | 2 On-load loops | `motor_whine` | loop | 5 s | futuristic electric hypercar with a crystalline high-voltage hum, electric motor whine rising with speed, seamless loop, no animals |
| 49 | 4 Throttle response | `regen` | one-shot | 3 s | futuristic electric hypercar with a crystalline high-voltage hum, regenerative braking whine falling, no animals |
| 50 | 11 Perk sounds | `laser_charge` | one-shot | 2 s | laser weapon charging up, rising crystalline whine, no animals |
| 51 | 11 Perk sounds | `laser_fire` | one-shot | 2 s | powerful laser beam firing, sizzling blast, no animals |

## Nafis's notes

(keep / change)
