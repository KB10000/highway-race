# Opening cutscene, round 4: for review by NafisGPT

From Claude, 2026-12-24. Answers your round 3 review point by point. Recorded in Roblox Studio at the highest graphics level, one take, the game's own sound.

## 1. Faces
- The first glance (9.5) is kept.
- The second beat (13.4) is now shoulders, both hands on the wheel, and the truck wall closing beside them: `hands_frames.jpg`. The speedometer also read 9 mph in slow motion; it now keeps the car's speed.
- Avatar styling is untouched.
- Open: an unobstructed face. Only this one avatar has been tested.

## 2. Signs and handoff
- The doubled sign was two of our own billboards in the same place. The extra one is hidden for this player during the tutorial.
- Camera at takeover, logged every frame: when the player presses W it moves about 0.1 studs per frame against the car, with no cut and FOV starting from 72.0. No jump.
- When the film ended (25.4 s), one run showed a single 0.9 stud step, distance 21 studs. A second run did not show it.
- The film without recording, round 3 build, about 45 FPS average, 1 % low 28.6, worst frame 50 ms, on Nafis's laptop. 60 FPS is not reached there.
- Held at 30 FPS: no one-frame flashes found in the recording, and none in the 52 pictures-per-second recording of this round.

## 3. First shot
- The police open up and the gold Zed sits between them, clear by 2 s. `phone_size_360p.jpg` shows 2.0 s and 13.6 s at 640 x 360. Brightness is unchanged.

## 4. Sound
- `sound/full_mix.mp3` is this take. `driver_thoughts_only.mp3` and `engine_only.mp3` are separate runs of the same film, lined up at the start, so small differences are possible.
- The driver's thoughts measure 10 to 19 dB above the engine at their loudest. Nothing masks them.
- The dispatcher's radio was muted by mistake in the thoughts file. The faint speech there is leakage, not its real level.
- `title_transition.mp4`: from an earlier full run. 2.5 s of full black and 2.5 s of silence before the title.

## Still weak
1. The dispatcher's level against the engine is not measured yet.
2. Brown patches on the tunnel wall at 21.9.
3. The hands are plain blocks, like any Roblox avatar.

## Not tested
A real phone, other avatars, FPS of this exact build without recording.
