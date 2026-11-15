# Beltway design (2026-11-15)

Nafis + friend's play-test: "make the road a very, very long beltway that wraps around the city,
about 10 minutes for a whole lap, with exit and entrance ramps on both sides."

## Today
- The highway is a straight 40,000-stud line (`Highway.Origin + Direction * along`). At `WrapAt`
  the car is teleported back 39,200 studs (`CarTeleported`). Nobody sees a loop; it just repeats.
- Everything works in (along, lateral) coordinates: ~20 files, about 180 uses of
  `Direction` / `GetRight()` / `Origin` / `GetDistanceAlong` / `GetLateralOffset`, plus 28 wrap uses
  in 11 files (Abdur's Police included).

## Shape: a stadium loop (recommended)
Two long straights joined by two big half-circle curves. One closed road, no teleport.

```
        ___________________ straight B (new, 40,000) ____________________
       /                                                                 \
  curve 2 (R 3,200)                                              curve 1 (R 3,200)
       \___________________ straight A (today's road, 40,000) ___________/
                         city, viaduct, rivers, lobbies
```

- **Straight A is exactly today's road** (along 0..40,000, same world positions), so the city,
  viaduct, rivers, fuel stations, lobbies, tuning shop and hero buildings don't move.
- Curve 1, straight B, curve 2 are new. Total ~100,000 studs.
- **Lap time:** 1 mph = 1.6 studs/s, so at the play-test's 100 mph average, 100,000 studs is about
  10.4 minutes. At a 150 mph cruise it is about 7 minutes.
- The curves turn right (towards the city's east side), radius 3,200: at 250 mph a gentle sweep,
  no braking needed. The city sits on straight A; straight B is 6,400 studs across, so the skyline
  is visible from the far side and through the curves.
- A true circle round the city would move the city off the road. The stadium keeps everything
  built so far and still reads as a beltway.

## Exits and entrances on both sides
- Right-hand exits for each carriageway (northbound exits on its right, southbound on its right).
- **City (straight A):** the existing off- and on-ramps to the frontage avenues stay.
- **Outside the city:** an interchange about every 5,000 studs (~14 on the loop). Each one has an
  exit and an entrance ramp on both sides plus an overpass joining them, so you can leave, cross
  over and come back the other way (a U-turn for chases). Some interchanges lead to destinations:
  fuel station, tuning shop, rest stop, construction yard.
- Green signs: "EXIT 12 - Tuning Shop 1/2 MI", gantries 1,000 studs before each exit, numbered
  around the loop.
- Ramp pieces reuse the city ramp kit (swing 140, climb 380) and the existing tiles.

## How the code changes
1. **Highway.luau becomes a path.** New API, unit-tested in Lune:
   - `Highway.Point(along, lateral)`: a world position.
   - `Highway.FrameAt(along)`: a CFrame facing the direction of travel.
   - `Highway.DirectionAt(along)` / `RightAt(along)`.
   - `Highway.Locate(position)`: returns `(along, lateral)`.
   - `Highway.Delta(a, b)`: a seam-safe difference that wraps at `Length`.

   `GetDistanceAlong` / `GetLateralOffset` / `GetLaneCenter` / `GetSouthboundLaneCenter` keep their
   names and use the path, so callers that only use these need no change. On straight A every
   function returns exactly today's numbers.
2. **Migrate the ~20 callers** that use `Direction` or `GetRight()` as constants:
   `Origin + Direction * a + GetRight() * x` becomes `Point(a, x)`, and facing becomes
   `FrameAt(a)`. City code (CityLayout and the hero buildings) is on straight A and can stay as it
   is.
3. **Remove the wrap teleport.** `along` wraps at `Length` on its own. Traffic, police and scoring
   switch to `Delta` for "ahead / behind" checks. `CarTeleported` stays in Contract (unused) so
   nothing breaks.
4. **BuildHighway.luau** builds curve 1, straight B and curve 2:
   - Short tiles on the curves (64 long, sagitta under 0.2 studs, no visible gaps).
   - Barriers, median, lights and grass.
   - Roadside props, jump ramps, construction zones and fuel stations spread over the whole loop.
5. **Interchanges**: a new `Interchanges.server.luau` plus Blender ramp / overpass / sign pieces.
   Player cars and police can use the ramps; traffic stays on the main line at first.
6. **Streaming / performance:** 2.5x the road. Check StreamingEnabled and the part counts, and
   measure fps on a full lap.

## Order (small, tested steps)
1. Path maths + Lune tests (straight A identical to today).
2. Caller migration, file by file. Play-test straight A: nothing changes.
3. Build the new road and remove the wrap. Lap test with DevDrive, timed.
4. Interchanges + signs.
5. Scenery spread + perf pass. Then Nafis plays a full lap.

## Split with Abdur's AI
- Nafis's AI: steps 1-5, including the Highway API and all Nafis files.
- Abdur's AI: Police.luau, PoliceMath, CityPursuit and PoliceRadar move to the new API (`Delta`
  instead of `isLoopJump` / `WrapDistance`; `FrameAt` / `RightAt` instead of the constants). It
  does not touch Highway.luau. It starts once step 1 is pushed.

## Update 2026-11-15 (Nafis)
- Proportions: "very big and wide, proportionate". Straights 30,000, curve radius 6,000: the loop
  is 30,000 x 12,000 and 97,699 studs around (~10 min at 100 mph). It replaces the old road. The
  content now past along 30,000 (fuel station 30,500, ramps, zones) is spread over the whole loop.
- **Skyline from the curves:** a dense New York-style skyscraper district, many towers taller than
  the cloud layer, visible hazy in the distance from the curves.
  - Atmosphere haze and Clouds for depth.
  - Far towers use low-detail LOD models so they render from 10,000+ studs.
  - Every tower floor is generated with its own theme (office, club, garden, lab, apartment,
    abandoned, aquarium, ...). Floors are built when a player comes near, and removed after.

## Connector highways: the maze (Nafis, 2026-11-15)
"A very big beltway, and highways from everywhere connecting from the beltway towards the city,
like a puzzle / maze, looping up and looping down."
- **Phase 2** (after the loop works): 6-8 connector freeways from beltway interchanges into the city,
  meeting the city's frontage avenues and the straight-A viaduct.
- **Stacked interchanges** where they meet: flyover ramps on 2-4 levels (up to ~120 studs high),
  loop ramps (cloverleaf 270-degree turns) and long sweeping elevated curves crossing over and under
  each other. Picking the right ramp is part of a chase.
- Code: Highway grows from one path into a road graph. Each connector is its own path (a spline of
  arcs and straights with elevation) with the same Point / Locate / FrameAt API. Traffic and police
  follow paths through the graph. The beltway stays road 1.
- Built from the same tiles (short pieces on curves) plus Blender pillars, decks and gantries.
