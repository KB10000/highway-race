# Exhaust sound categories (spec v4, Nafis 2026-11-16)

Nafis's ten-section list. Every car except the three finished on spec v3 (Fjord Stallion, Akura
TL-S, Hyundra Elantis N) is built to it. Each car's file in `docs/audio/cars/` lists its clips
with the exact generation prompt.

## How it is built (what fixed the Fjord)
- **No rpm numbers in prompts.** The generator ignores them; it makes everything at ~1,700 rpm.
  Each rpm band is described in words (low rpm after a gear change ... near the rev limiter) and
  generated natively.
- **No animal words.** Engine names like Coyote and verbs like howl / scream made the generator
  add real animals. Prompts use plain car and exhaust words and end with "no animals".
- **Layers, not stretching.** The game plays continuous layers whose volume and pitch follow
  smooth rpm curves (foundation from the low band, mid roar from the mid bands, high scream from
  the high and redline bands, coasting and cruise sets picked by the throttle). Pitch moves at
  most 0.8-1.6x, so nothing warbles.
- **Mix-engineer pass on every clip** (measured: high-pass, cuts only on measured resonances,
  cabin / distant depth, -18 LUFS loops, -1 dBTP), three takes per clip, best one picked by
  measurement unless Nafis picks.

## 1. Ignition and state changes (one-shots)
Starter crank; engine catch / first fire; startup flare; shutdown / key-off with shudder; stall.

## 2. Core engine loops, on-load
Idle; low (~1,500-2,500); mid-low (~3,000-4,000); mid-high (~4,500-5,500); high (~6,000-7,000);
redline (7,000+), scaled to each car's idle and redline. Plus a light-throttle cruise loop.

## 3. Off-load loops (coasting)
Idle-to-low, mid, high: thinner and burblier; what keeps the engine from sounding fake.

## 4. Throttle response one-shots
Throttle blip; throttle chop / lift-off; rev hang; rev limiter bounce; launch control / two-step.

## 5. Exhaust character
Pops and crackles on decel; backfire / bang; flames / anti-lag bangs; burble / gurgle (loop);
drone / resonance (loop); valved exhaust open / closed (cars with active valves or flaps);
straight-pipe rasp (loop).

## 6. Forced induction (cars that have it)
Turbo spool (loop); compressor surge flutter; blow-off valve; wastegate chatter; supercharger whine
(loop); boost hiss (loop).

## 7. Transmission and drivetrain
Upshift manual / sequential / dual-clutch / automatic (all four, for gearbox swaps); downshift with
rev-match blip; downshift without blip; shift ignition-cut pop; gear engage clunk; clutch; gear
whine (loop); reverse whine (loop); differential / drivetrain hum (loop); missed shift / grind.

## 8. Intake (under the exhaust)
Intake roar (loop); high-rpm intake induction (loop); throttle body snap.

## 9. Mechanical texture
Valvetrain tick (loop); engine rattle / vibration (loop); cooling fan after shutdown (loop);
tick-down after shutdown.

## 10. Listening perspectives
Exterior rear (every engine loop above); exterior front; interior / cabin; distant; doppler
pass-by.
