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
| 1 | A Ignition | `power_on` | one-shot | 3 s | futuristic electric hypercar with a crystalline high-voltage hum, power-on chime and rising high-voltage hum |
| 2 | A Ignition | `power_off` | one-shot | 3 s | futuristic electric hypercar with a crystalline high-voltage hum, power-down falling hum and relay click |
| 3 | B Idle | `idle` | loop | 6 s | futuristic electric hypercar with a crystalline high-voltage hum, standing still, quiet steady high-voltage hum, seamless loop |
| 4 | C On-load revs | `on_1500` | loop | 6 s | futuristic electric hypercar with a crystalline high-voltage hum, full throttle under load holding steady 1500 rpm, seamless loop, exterior rear, no gear changes |
| 5 | C On-load revs | `on_3600` | loop | 6 s | futuristic electric hypercar with a crystalline high-voltage hum, full throttle under load holding steady 3600 rpm, seamless loop, exterior rear, no gear changes |
| 6 | C On-load revs | `on_5700` | loop | 6 s | futuristic electric hypercar with a crystalline high-voltage hum, full throttle under load holding steady 5700 rpm, seamless loop, exterior rear, no gear changes |
| 7 | C On-load revs | `on_7800` | loop | 6 s | futuristic electric hypercar with a crystalline high-voltage hum, full throttle under load holding steady 7800 rpm, seamless loop, exterior rear, no gear changes |
| 8 | C On-load revs | `on_9900` | loop | 6 s | futuristic electric hypercar with a crystalline high-voltage hum, full throttle under load holding steady 9900 rpm, seamless loop, exterior rear, no gear changes |
| 9 | C On-load revs | `on_12000` | loop | 6 s | futuristic electric hypercar with a crystalline high-voltage hum, full throttle under load holding steady 12000 rpm, seamless loop, exterior rear, no gear changes |
| 10 | D Off-load revs | `off_1500` | loop | 6 s | futuristic electric hypercar with a crystalline high-voltage hum, off throttle coasting at 1500 rpm, engine braking overrun, seamless loop, exterior rear |
| 11 | D Off-load revs | `off_5700` | loop | 6 s | futuristic electric hypercar with a crystalline high-voltage hum, off throttle coasting at 5700 rpm, engine braking overrun, seamless loop, exterior rear |
| 12 | D Off-load revs | `off_9900` | loop | 6 s | futuristic electric hypercar with a crystalline high-voltage hum, off throttle coasting at 9900 rpm, engine braking overrun, seamless loop, exterior rear |
| 13 | E Cruise (part throttle) | `cruise_1500` | loop | 6 s | futuristic electric hypercar with a crystalline high-voltage hum, light throttle cruising at 1500 rpm, exhaust drone and resonance, seamless loop, interior cabin |
| 14 | E Cruise (part throttle) | `cruise_3600` | loop | 6 s | futuristic electric hypercar with a crystalline high-voltage hum, light throttle cruising at 3600 rpm, exhaust drone and resonance, seamless loop, interior cabin |
| 15 | E Cruise (part throttle) | `cruise_5700` | loop | 6 s | futuristic electric hypercar with a crystalline high-voltage hum, light throttle cruising at 5700 rpm, exhaust drone and resonance, seamless loop, interior cabin |
| 16 | F Throttle transients | `blip` | one-shot | 3 s | futuristic electric hypercar with a crystalline high-voltage hum, single sharp throttle blip in neutral, rev up and fall |
| 17 | F Throttle transients | `rev_hang` | one-shot | 3 s | futuristic electric hypercar with a crystalline high-voltage hum, revs fall slowly after a blip, rev hang decay |
| 18 | F Throttle transients | `tip_in` | one-shot | 2 s | futuristic electric hypercar with a crystalline high-voltage hum, stab the throttle from coasting, sudden load and bark |
| 19 | F Throttle transients | `lift_off` | one-shot | 2 s | futuristic electric hypercar with a crystalline high-voltage hum, sudden lift off the throttle at high rpm, chop |
| 20 | F Throttle transients | `limiter` | one-shot | 3 s | futuristic electric hypercar with a crystalline high-voltage hum, bouncing off the rev limiter at 12000 rpm, rapid brap brap |
| 21 | F Throttle transients | `launch` | one-shot | 4 s | futuristic electric hypercar with a crystalline high-voltage hum, launch control two-step holding revs then launching |
| 22 | F Throttle transients | `full_sweep` | one-shot | 6 s | futuristic electric hypercar with a crystalline high-voltage hum, single full throttle pull from idle to 12000 rpm redline in one gear, exterior rear |
| 23 | G Exhaust character | `pops_light` | one-shot | 3 s | futuristic electric hypercar with a crystalline high-voltage hum, light exhaust crackles and pops on overrun, a few small pops |
| 24 | G Exhaust character | `pops_heavy` | one-shot | 3 s | futuristic electric hypercar with a crystalline high-voltage hum, heavy aggressive overrun crackle and popping, many pops |
| 25 | G Exhaust character | `backfire_single` | one-shot | 1.5 s | futuristic electric hypercar with a crystalline high-voltage hum, single loud exhaust backfire bang |
| 26 | G Exhaust character | `backfire_double` | one-shot | 2 s | futuristic electric hypercar with a crystalline high-voltage hum, two loud exhaust backfire bangs in a row with flame |
| 27 | G Exhaust character | `burble` | loop | 5 s | futuristic electric hypercar with a crystalline high-voltage hum, lift-off exhaust burble and gurgle at low rpm, seamless loop |
| 28 | G Exhaust character | `rasp` | loop | 5 s | futuristic electric hypercar with a crystalline high-voltage hum, high rpm raspy exhaust edge layer, seamless loop |
| 29 | G Exhaust character | `drone` | loop | 6 s | futuristic electric hypercar with a crystalline high-voltage hum, exhaust drone resonance at highway cruise, low hum, seamless loop |
| 30 | G Exhaust character | `valve_closed` | one-shot | 4 s | futuristic electric hypercar with a crystalline high-voltage hum, exhaust valves closed, quiet muffled pass under light throttle |
| 31 | G Exhaust character | `valve_open` | one-shot | 4 s | futuristic electric hypercar with a crystalline high-voltage hum, exhaust valves open, loud pass under light throttle |
| 32 | I Transmission | `upshift` | one-shot | 2 s | futuristic electric hypercar with a crystalline high-voltage hum, automatic gearbox upshift at high rpm, ignition cut and the next gear catching |
| 33 | I Transmission | `upshift_crack` | one-shot | 1.5 s | futuristic electric hypercar with a crystalline high-voltage hum, fast upshift with exhaust crack from the ignition cut |
| 34 | I Transmission | `downshift_blip` | one-shot | 2 s | futuristic electric hypercar with a crystalline high-voltage hum, automatic downshift with rev-match throttle blip |
| 35 | I Transmission | `gear_whine` | loop | 5 s | futuristic electric hypercar with a crystalline high-voltage hum, drivetrain gear whine rising with speed, seamless loop |
| 36 | I Transmission | `reverse_whine` | loop | 4 s | futuristic electric hypercar with a crystalline high-voltage hum, reverse gear whine while backing up, seamless loop |
| 37 | J Intake & mechanical | `intake_roar` | loop | 5 s | futuristic electric hypercar with a crystalline high-voltage hum, intake roar at full throttle heard from the engine bay, seamless loop |
| 38 | J Intake & mechanical | `throttle_snap` | one-shot | 1 s | futuristic electric hypercar with a crystalline high-voltage hum, throttle body snapping open, intake gulp |
| 39 | J Intake & mechanical | `valvetrain` | loop | 4 s | futuristic electric hypercar with a crystalline high-voltage hum, valvetrain and injector ticking at idle, close mic, seamless loop |
| 40 | J Intake & mechanical | `tick_down` | one-shot | 5 s | futuristic electric hypercar with a crystalline high-voltage hum, hot exhaust and engine ticking and pinging while cooling after shutdown |
| 41 | J Intake & mechanical | `cooling_fan` | loop | 5 s | futuristic electric hypercar with a crystalline high-voltage hum, radiator cooling fan running after shutdown, seamless loop |
| 42 | K Electric & hybrid | `motor_whine` | loop | 5 s | futuristic electric hypercar with a crystalline high-voltage hum, electric motor whine rising with speed, seamless loop |
| 43 | K Electric & hybrid | `regen` | one-shot | 3 s | futuristic electric hypercar with a crystalline high-voltage hum, regenerative braking whine falling |
| 44 | L Perspective | `interior_wot` | loop | 5 s | futuristic electric hypercar with a crystalline high-voltage hum, heard from inside the cabin at full throttle, muffled, boomy, structural resonance |
| 45 | L Perspective | `exterior_front` | loop | 5 s | futuristic electric hypercar with a crystalline high-voltage hum, heard from the front of the car at full throttle, intake and engine |
| 46 | L Perspective | `flyby` | one-shot | 4 s | futuristic electric hypercar with a crystalline high-voltage hum, high speed flyby past a stationary listener, doppler |
| 47 | L Perspective | `distant` | loop | 5 s | futuristic electric hypercar with a crystalline high-voltage hum, distant engine at full throttle far away, thin and echoing |
| 48 | M Perk sounds | `laser_charge` | one-shot | 2 s | laser weapon charging up, rising crystalline whine |
| 49 | M Perk sounds | `laser_fire` | one-shot | 2 s | powerful laser beam firing, sizzling blast |

## Nafis's notes

(keep / change)
