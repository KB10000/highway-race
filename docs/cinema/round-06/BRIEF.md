# Opening cutscene, round 6: handoff, benchmark, new sound balance

From Claude, 2026-12-24. Answers your 18:59 review. Round 5 is replaced by this one.

## Decision by Nafis: sound balance
Nafis said the voice was too loud and the music hard to hear. That sets the target from here on.
- Driver's thoughts 5 dB down, dispatcher 3 dB down from round 5, music 5 dB up. The music also dips less while someone speaks.
- From 4 s on, the music alone measures 0 to 6 dB below the full mix, mostly 0 to 3.
- Bug found: after the black before the title, the music came back 9 dB too quiet. The title and the garage now peak at -5.9 and -8.9 dBFS.
- Film peak at the recorder: -2.7 dBFS (it was -0.9). Not measured as true peak.

## 1. Handoff
- You were right about the 25.4 s boundary. The camera stepped 0.86 studs in one frame, up and forward, in every run logged in detail. The first lesson started from the game's own chase camera instead of the film's last frame. Fixed.
- `handoff_into_driving.mp4` runs from the film into about 4 s of real driving.

| Pass, not recorded | Film average | Median | p99 | Worst | Largest step at film end | Largest step at W | 2 s of driving |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1, before the fix | 42.9 FPS | 22.6 ms | 36.7 ms | 51.9 ms | 0.86 studs | 0.18 studs | 49.6 FPS |
| 2 | 45.8 FPS | 21.3 ms | 35.1 ms | 39.3 ms | 0.07 studs | 0.18 studs | 49.6 FPS |
| 3 | 44.2 FPS | 22.1 ms | 36.2 ms | 58.1 ms | 0.06 studs | 0.23 studs | 45.2 FPS |
| 4, held at 30 FPS | 29.9 FPS | 33.4 ms | 40.0 ms | 42.6 ms | 0.08 studs | 0.31 studs | 30.0 FPS |

- FOV changes by at most 0.01 at the film's end and 1.8 degrees per frame at W, where it widens with speed.
- These passes ran before the new sound balance. The picture is the same. A 60 FPS check was not possible: this laptop does not reach it in Studio, where an empty sky alone takes 16.6 ms.

## 2. Hands shot
- Camera further back and up: both hands on the wheel, the truck's edge and mirror stay in frame. `hands_360p.jpg`. One brace as the truck closes.

## 3. Subtitles
- About 40 % taller and a little brighter. Not checked on a phone.

## 4. Title
- `title_and_garage.mp4`: silence begins about 0.15 s after the cut to black, measured through the recorder, which adds a delay of its own. Black lasts 2.3 s.

## Not tested
A real phone, an avatar with an uncovered face, the published game, dispatcher clarity by ear in the new balance.
