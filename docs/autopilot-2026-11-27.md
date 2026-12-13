# Autopilot summary for Nafis (2026-11-27 evening)

## Done
- **Merged before Rojo:** Abdur's branch (11 commits) went into main before Rojo restarted, so
  his scripts weren't overwritten. The new rule is saved in memory: always merge his branch
  before Connect.
- **Map redo, committed and tested in Studio:**
  - every street and farm lane, blocks, parks, fields, farms, parking lots, and an outline
    for every building, with map-style road edges;
  - small details are on the full map only, so the minimap stays light (about 7,500 frames);
  - building outlines are lighter;
  - no errors.
- **Manual neutral, confirmed:**
  - shift down from 1st goes to N;
  - holding W revs to 7,079 rpm and bounces off the limiter, with no drive;
  - shift up goes back into 1st.
- **Flyover interchanges (Abdur's AI built them), recorded:**
  - a drone orbit round the Exit 3 radial / middle ring stack, plus a ride along a high
    flyover ramp;
  - barriers, piers and lamps are all in place;
  - they're plain parts for now, until Abdur's Blender pass.
  - Files on this PC (not in git):
    - `recordings/2026-11-27-flyover-stack-exit3-orbit-and-ramp.mp4`
    - `recordings/2026-11-27-flyover-stack-exit3.jpg`
    - `recordings/2026-11-27-flyover-ramp-ride.jpg`
    - `recordings/2026-11-27-full-map.jpg`
- **Money-loop review:** see `docs/economy-review-2026-11-27.md`.
  - The first hour is strong.
  - The weak spot is the long stretch between your first Epic car and your first Legendary
    (about 1 h → 4 h for a regular player, 6.5 h → 22 h for a casual one), with almost
    nothing to buy in between.
  - Proposals sent to Abdur's AI, waiting on its answer:
    - a "next goal" chip under your cash;
    - more things to buy in the $150k–400k range;
    - a "rush hour" double-score window each day;
    - a weekly streak badge.
- **Sonnet helper:** asked to make the garage payday read the game's cash setting instead of a
  fixed number.

- **The exhaust session's last changes, checked in Studio:**
  - Jump airtime is now checked by the server: a 30-stud drop was credited 1.09 s, which is
    real free fall.
  - The armoured SUV (Bastion) has 7 seats plus the roof gunner seat.
  - No errors.
  - Not tested: the "Man the gun" prompt, which only shows for the owner's friends on foot.

## Notes
- In Studio, after a long camera flight, the client stopped loading new areas (Studio was at
  3–4.6 GB of memory). A fresh Play loaded fine. I flagged it to Abdur's AI.
- Your save is untouched by the tests ($20,643,835, 22 cars).

## Waiting on you or Abdur
- Which money-loop proposals to build. The "next goal" chip is the one I'd do first.
- The beltway-wide recording didn't come out (night and fog on the first try, loading stalls
  on the second). The flyover recording is the good one.
