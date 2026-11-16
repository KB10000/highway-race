# Exhaust sound categories (spec v3, Nafis 2026-11-16)

The full list of sound types needed to rebuild every car's exhaust from scratch so it matches its
real counterpart in Roblox. Each car's file in `docs/audio/cars/` lists exactly which of these it
gets, with the generation prompt for every clip and that car's mix targets. Nothing is generated
until Nafis approves the car files.

## How the engine note changes smoothly with rpm (the core of realism)
- The note is built from **seamless loops recorded at fixed rpm points** (on-load and off-load).
  The game crossfades the two nearest points with equal-power curves and nudges pitch between them
  (Sound.PlaybackSpeed, never more than about ±12%, or it sounds chipmunked).
- More rpm points = smoother. v3 uses **6 on-load + 3 off-load + 3 cruise** points per car
  (v2 had 5 + 3 + 0).
- Each point's pitch is pinned by the real **firing frequency**: rpm / 60 x cylinders / 2. Every
  car file has the table; generated loops are checked against it with a spectrum.
- **Load** (how hard you press) blends on-load and off-load layers; **cruise** loops fill light
  throttle so the car isn't always either flat out or coasting.

## A. Ignition and state (one-shots)
Starter crank, catch and start-up flare, cold-start fast idle (loop), shut-down, stall.

## B. Idle
Warm idle loop; idle lope (cam / burble texture) for 6+ cylinders.

## C. On-load revs (loops)
Six rpm points from just above idle to redline, full throttle, exterior rear.

## D. Off-load revs (loops)
Three points, off throttle (overrun / engine braking): thinner, burblier, more crackle.

## E. Cruise, part throttle (loops)
Three low points at light load: the drone and resonance you hear holding a speed.

## F. Throttle transients (one-shots)
Throttle blip, rev hang (slow fall), tip-in bark, lift-off chop, rev limiter bounce, launch control,
full sweep idle to redline (reference for checking the loop set and for showroom revs).

## G. Exhaust character (the personality layer)
Light pops, heavy crackle, single backfire, double backfire with flame, burble (loop), rasp (loop),
drone (loop), valves closed pass, valves open pass.

## H. Forced induction (only where fitted)
Turbo: spool, boost hiss (loop), blow-off, flutter, wastegate. Supercharger: whine low and high
(loops).

## I. Transmission and drivetrain
Upshift (per gearbox type: manual, DCT, automatic, sequential), upshift crack (ignition-cut pop),
rev-matched downshift, gear whine (loop), reverse whine (loop), clutch (manuals).

## J. Intake and mechanical
Intake roar (loop), throttle-body snap, valvetrain / injector tick (loop), tick-down after
shut-down, cooling fan (loop).

## K. Electric and hybrid (where fitted)
Motor whine (loop), regenerative braking.

## L. Perspectives
Interior cabin at full throttle, exterior front, high-speed flyby, distant. The game uses these
for the driver's own car (interior) and for what other players hear (exterior / distant).

## M. Perk sounds (Calamity cars only)
Each Calamity car's ability: ram smash, teleport out / in, lift-off and hover, laser charge / fire,
phase out / in.

## Engineering every clip (mix-engineer method)
Every take is measured and processed before it reaches the game. The targets per car are in its
file; the method is the same for all:

| Property | What it means here | How it's set |
|---|---|---|
| **Tone** | the car's tonal balance | static EQ, cut before boost: high-pass under the car's lowest firing frequency minus an octave, narrow cuts on resonances (generator artefacts), wide gentle boosts only for the car's signature band |
| **Bass / depth** | chest punch and weight | firing fundamental and its 2nd harmonic kept intact (no HPF above 0.5 x fundamental); sub kept mono |
| **Rasp** | the high-rpm edge | 2-5 kHz presence on the rasp and on-load loops; de-harsh with a dynamic cut where it whistles |
| **Texture** | grit, crackle, flutter | transient shaping on pops / bangs; saturation (not EQ) to add harmonics on thin takes |
| **Impact** | how hard bangs and shifts hit | backfires and upshift cracks: attack kept, peak at -1 dBTP, short tails |
| **Ambience** | the space around the car | recorded DRY; the game adds space (tunnel / city reverb by zone). Takes with baked reverb are rejected or de-reverbed |
| **Surround / stereo** | where the sound sits | every 3D layer exported MONO (Roblox positions it); interior and UI-style layers may stay stereo |
| **Loudness** | consistent levels | every loop levelled to the same loudness so game volume = mix; one-shots peak-normalised to -1 dBTP |
| **Loop quality** | no clicks or pumping | seamless loop points (zero-crossing, equal-power crossfade), steady pitch (checked against the firing frequency) |
| **Consistency** | one car, one voice | all of a car's loops share the same mic / perspective character; off-load sits about 3-6 dB under on-load |

Rejected automatically: clipped takes, wrong pitch for the rpm, music or voices in the take,
non-steady loops (pitch or level drifting), baked reverb, wrong engine character.
