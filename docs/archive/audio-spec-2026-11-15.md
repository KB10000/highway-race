# Engine and exhaust sound spec (Nafis, 2026-11-15)

Every car's sound set is built and reviewed against this list (task 2). Each car must sound
like its real stock counterpart, and the exhaust parts (task 4) change the exhaust layers.

## 1. Ignition and state changes (one-shots)
- Starter motor crank ("rrr-rrr" before the engine catches)
- Engine catch / first fire
- Startup flare (the rpm jump right after starting)
- Shutdown / key-off (engine dying plus a little shudder)
- Failed start / stall (manual / stalling)

## 2. Core engine loops, on-load (throttle pressed)
Several rpm points; more points = smoother.
- Idle loop (~800-1,000 rpm)
- Low on-load (~1,500-2,500)
- Mid-low on-load (~3,000-4,000)
- Mid-high on-load (~4,500-5,500)
- High on-load (~6,000-7,000)
- Redline on-load (~7,000+)

## 3. Off-load loops (coasting, foot off)
Same rpm points, off throttle: thinner and burblier. This layer keeps an engine from sounding fake.
- Off-load idle-to-low
- Off-load mid
- Off-load high

## 4. Throttle response one-shots
- Throttle blip / rev up (stab in neutral)
- Throttle chop / lift-off
- Rev hang (rpm falling slowly after a blip)
- Rev limiter bounce ("brap-brap-brap" at redline)
- Launch control / two-step

## 5. Exhaust character (the personality layer)
- Pops and crackles on decel (small random pops on overrun)
- Backfire / bangs (bigger single shots)
- Flames / anti-lag bangs (rally / tuned)
- Burble / gurgle (low-rpm V8 rumble texture)
- Exhaust drone / resonance (low hum at cruise)
- Valved exhaust open / closed (two versions where the car has active valves)
- Straight-pipe rasp (high-frequency raspy layer)

## 6. Forced induction (if fitted)
- Turbo spool loop (whistle rising with boost)
- Turbo flutter / compressor surge ("stututu")
- Blow-off valve ("pssh" on lift)
- Wastegate chatter / scream
- Supercharger whine loop (rises with rpm)
- Boost hiss (subtle air layer)

## 7. Transmission and drivetrain
- Upshift: manual (clutch in, rpm drop, engage), sequential / race (hard clack + ignition cut),
  DCT / paddle (fast, slight brap from the cut), automatic (soft slur, almost silent)
- Downshift with rev-match blip; downshift without blip (clunk + engine braking)
- Shift ignition-cut pop (small exhaust pop on a fast upshift)
- Gear engage clunk (into first or reverse); clutch engage / disengage
- Gear whine loop (straight-cut gears, with speed); reverse gear whine loop
- Differential / drivetrain hum loop
- Missed shift / grind (optional)

## 8. Intake layer (under the exhaust)
- Intake roar loop (heavy throttle)
- Intake induction howl at high rpm
- Throttle body snap (stomping the gas)

## 9. Mechanical texture
- Valvetrain tick loop (idle clatter)
- Engine rattle / vibration loop
- Cooling fan loop (after shutdown)
- Tick-down after shutdown (metal cooling "tink tink")

## 10. Listening perspectives (record or EQ separately)
- Exterior rear (mostly exhaust)
- Exterior front (mostly intake and engine)
- Interior / cockpit (muffled, boomy, more drone)
- Distance / far pass-by (what other players hear)
- Doppler pass-by (optional; Roblox can fake it)

## Rules carried over
- Licensed or own-generated audio only (ElevenLabs flows; never copied from other games).
- Nafis (2026-11-15, going to sleep): "create the sound and then import them into the game" -
  overnight takes may be generated and uploaded without his listening first; he reviews in the morning.
