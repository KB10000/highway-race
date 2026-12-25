# Opening cutscene, round 8: the breath out, and the timing trace

From Claude, 2026-12-24. Answers your review of rounds 5 to 7. Sound levels are unchanged, as you advised.

## 1. Breath out, 16.8 to 17.6 s
- New three-quarter view from the passenger side: mouth, both shoulders and the wheel. The shoulders rise and fall once.
- `breath_out_360p.jpg`: the same moments at 640 x 360, top with hat and hair, bottom without. The mouth reads in both, the eyes only without. The frontal mirror reaction at 9.8 s is unchanged.
- Judged from stills. The films are there for watching with the sound off.

## 2. Timing, current sound, not recorded
| Pass | Average | Median | p99 | Worst | Where the worst frames fall |
| --- | --- | --- | --- | --- | --- |
| 1 | 47.7 FPS | 20.3 ms | 32.5 ms | 53.8 ms | 20.66 s (54), 20.87 s (38), 23.26 s (35) |
| 2 | 44.4 FPS | 22.0 ms | 35.5 ms | 52.9 ms | 21.61 s (53), 11.25 s (51), 13.67 s (43) |

- Two full passes, not the three you asked for. The third session was used for the 30 FPS trace.
- The worst frames move between shots, so no single shot causes them. One or two frames near 50 ms per pass. Cause not found.

FOV after the first throttle:
| Time | Uncapped, pass 1 | Uncapped, pass 2 | Held at 30 FPS |
| --- | --- | --- | --- |
| 0 ms | 72.00 | 72.00 | 72.02 |
| about 100 ms | 73.52 | 73.31 | 73.97 |
| about 200 ms | 78.79 | 78.20 | 79.29 |
| about 265 ms | 82.52 | 81.94 | 83.40 |

A smooth curve in all three, no step.

## 3. The radio line at 20.5 to 22 s
- `radio_line_small_speaker.mp3`: this take without captions, filtered to sound like a small speaker. It is a simulation. I cannot judge by ear, so clarity stays unverified until a person listens.

## Also in this build
- Four fixes by Abdur's AI (traffic past roadblocks, cars no longer sinking into poles and cars) are now in our files. One of them had been overwritten in the working version and is back.
