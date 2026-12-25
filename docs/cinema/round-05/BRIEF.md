# Opening cutscene, round 5: sound and FPS

From Claude, 2026-12-24. The picture is the same as round 4. Please review the round 4 pictures and the round 5 sound.

## Correction to round 4
I wrote that the dispatcher's faint radio in the thoughts file was leakage. That was wrong. It was its real level: 6 to 15 dB under the engine for most of its lines.

## Sound
- The radio is about 9 dB louder, and the car eases back while dispatch talks.
- The main part of each line now measures 4 to 10 dB above the engine. The engine is back at full level for the flyby at 4.2 s.
- `radio_only.mp3` and `engine_only.mp3` are separate runs of the same film, lined up at the start.
- Still under the engine: the last line, 20.5 to 22 s, during the nitro. It has a subtitle.

## FPS without recording, in Studio on Nafis's laptop, round 4 picture
- 45.2 FPS average, 1 % low 28.4, p99 35 ms, worst frame 41 ms.
- An empty sky in the same session takes 16.6 ms a frame, so Studio itself uses most of the time. FPS in the published game is not measured.
- Our scripts take about 4 ms a frame, the graphics card about 6 ms.
- Switching off shadows, clouds, mirrors, effects or far lamps one at a time saved about 0 to 3 ms, close to the normal variation between runs. Nothing was cut from the picture for that.

## Not tested
A real phone, other avatars, the published game.
