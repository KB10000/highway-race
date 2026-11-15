# Task 5 plan: skyscrapers in the central city (started 2026-11-15)

Nafis's spec (todo-order-2026-11-15):
- The city moves to the centre of the beltway, with a radius about a quarter of the way out.
- Rings out from the centre: dense skyscraper core, then industrial, then hoods / ghettos /
  gangs, then towns / suburbs, then rural near the beltway.
- NPCs everywhere, lively.
- Every building can be entered and is unique inside and out, lit with ads and lighting, with a
  distinct atmosphere.
- Packed interiors with elevators; every floor has its own atmosphere.
- A decent share of buildings are unique or abstract designs; the rest can be basic.
- Cut some skyscrapers.
- The 5 straight-A exits get added once the city has moved.

The approved world plan is https://claude.ai/artifact/WNFXaRjmAb2vZGCsXLR2Du ("yes that should
work").

## Geometry (world x = lateral from straight A, a = along)
- The beltway encloses x 0..12000 and a 0..30000, plus the two curve ends (radius 6000).
- The network centre is CENTRE = (x 6000, a 15000), from tools/roblox/BuildInterchanges.luau.
- INNER ring half-lengths: 6100 along x 1950 across. The core sits inside it.
- MIDDLE ring half-lengths: 11800 along x 3850 across.
- Zones by normalised ellipse distance d, where d = 1 is at the inner ring:
  - d < 0.8: downtown core (supertalls, hero / office / tech buildings)
  - 0.8 - 1.4: industrial
  - 1.4 - 2.0 (to the middle ring): hoods
  - beyond the middle ring: suburbs / towns
  - next to the beltway: rural

## Steps (small commits, each play-tested)
1. CityLayout: make the city origin a parameter. The grid is centred on CENTRE with the
   avenues along a; the old frontage-road grid at a 3000-9000 goes. Update all users found by
   `grep -rln CityLayout src`:
   - Abdur: CityLife, CityDressing (mail Abdur's AI about the move)
   - Nafis: Ambience, MapGui, CityTraffic, ConstructionZones, HeroTower, OfficeTower,
     PlayerCars, Roadside, Signals, TechStore
   - Shared: CityTraffic, Roads
2. Connect the grid's edge streets to the inner ring (junctions at grade, like the radials).
3. Skyline.server: supertalls only inside d < 0.8, with fewer of them. Mid-rises, then the zone
   kits (industrial sheds, hood blocks, suburban houses, farms) placed per zone. New Blender
   kits are needed for the industrial, hood, suburb and rural buildings.
4. Enterable buildings: a lobby + elevator + floors system, reusing the OfficeTower elevators
   and InteriorKit.fbx (48 props, still to import). Each floor gets a theme from a list
   (offices, club, gym, restaurant, apartments, arcade, garage...) so floors differ.
5. NPCs: CityLife (Abdur) spawns per zone at density by zone.
6. The 5 straight-A exits, once the old city strip at a 3000-9000 is cleared.
7. Map (MapGui) and the traffic road graph follow from the data automatically. Check both.

## Step 1 design notes (read CityLayout, 2026-11-15)
- CityLayout today is built around straight A:
  - avenue 0 is a one-way frontage beside each carriageway;
  - the ramps (RampCorridor, ExitLead, RampSwing, RampClimb) drop from the highway onto the
    frontage;
  - the E side (x > 0) is already inside the loop, the W side outside it.
- Plan: replace the highway as the grid's spine with a central boulevard at the city centre.
  - Add CityLayout.Origin (x, a) = CENTRE (6000, 15000); AvenueX(side, k) measures from the
    boulevard instead of the carriageway edge.
  - StreetAlong(j) runs from Origin.a - span/2 to + span/2 (about 10 cross streets each way
    inside INNER).
  - Frontage avenue 0 becomes the boulevard's two sides, so it is no longer one-way. Drop the
    ramp-corridor lanes from AddRoads; the city joins the network where the radials meet the
    inner ring.
  - Keep CityLayout.Point(x, along) as the one place that maps to world space, so callers mostly
    follow the move automatically. Grep the callers for hard-coded alongs (3000..9000, 5000-5600,
    PlazaAlong 6000, Rivers 2360-2872 / 9272-9784) and re-base them on CityLayout.Origin.
- BuildCity.luau (tools/roblox) rebuilds the visible city from Get(). It needs re-running after
  the move, and the old strip at a 3000-9000 must be cleared (it frees straight A for the 5 exits).

## Step 1 progress
- [x] CityLayout.OffsetX / OffsetAlong (0 for now), Point() applies them, ToLocal() inverts,
  Moved(), and Exits() returns {} while moved (no ramps). Commit with the offset at 0, so nothing
  moves yet.
- [x] Switch every city caller that inverts world -> city through Highway.GetDistanceAlong /
  GetLateralOffset / Locate to CityLayout.ToLocal:
  - HeroTower 55-56, TechStore 50-51, OfficeTower (check)
  - Ambience 71-93, Abdur CityDressing 58-70, Abdur CityLife 172-173 (mail Abdur's AI)
  - PlayerCars 98-126 (city spawn slots), Roadside (only its city parts)
  - Sidewalk heights use Highway.Origin.Y: fine
- [ ] Set OffsetX = 6041 and OffsetAlong = 9000, re-run tools/roblox/BuildCity, clear the old
  strip, play-test the city (traffic, signals, buildings, NPCs, map), then save the place.

## Step 1c sequence (next)
BuildCity.luau edits the highway map by along position: it removes grass, trees and buildings
inside the city / river ranges, cuts barrier gaps for the ramps, and lays bridge decks + water
over the rivers. So:
1. [x] In BuildCity, skip all highway edits when City.Moved() (hwA / hwB empty range; Exits() and Rivers empty): no grass removal, no ramp gaps, no
   bridges. Place the rivers and the plaza by City.Point (they move with the city), or drop the
   rivers.
2. Set CityLayout.OffsetX = 6041, OffsetAlong = 9000.
3. In Studio Edit: require(NafisTools.BuildHighway:Clone()) (restores grass / barriers on
   straight A), then require(NafisTools.BuildInterchanges:Clone()), then
   require(NafisTools.BuildCity:Clone()).
4. Check that nothing in the city overlaps the inner ring or the radials. CENTRE (6000, 15000);
   the inner ring has half-lengths 6100 along x 1950 across, and the city spans x about
   +-1400 (5 avenues x 260 + frontage) and along +-3000 (31 streets x 200). The across extent
   (+-1400) fits inside the ring's 1950.
5. Skyline.server: re-check the district placement (supertalls should now sit inside the moved
   city); HeroTower / OfficeTower / TechStore move automatically.
6. Play-test: spawn in the city (PlayerCars city slots), traffic, signals, NPCs, map, ambience.
   Restore Nafis's save after; save the place.

## Step 3 progress
- [x] 3a Shared/ZonePlan (6da7b1d): zone by ellipse distance + beltway depth, neighbourhood sites
  (700 cap) clear of roads; lune test tools/tests/zoneplan.luau.
- [ ] 3b Server/ZoneBuildings.server.luau places ZoneKit models at the sites (roads from
  InterchangePathData) into workspace.Nafis.Zones/<Zone>; Interiors also scans Zones. Written +
  linted, NOT committed: needs the ZoneKit import and a Studio test (facing, ground height, count,
  frame rate with 700 buildings).
- [x] 3c Skyline: supertalls only in the core bands beyond the city grid ends when Moved() (inert at offset 0; check in Studio after the move).

## Step 4 progress
- [x] 4a Shared/FloorThemes (c5de06d): 13 themes, Plan() lays out walls, a feature and clusters
  with no overlaps and clear of the core (lune test tools/tests/floorthemes.luau); ThemeFor()
  gives the lobby on floor 0, a penthouse theme on top and no repeats between neighbours.
- [ ] 4b Client/TowerInterior furnishes the floor you stand on (parts tagged "Enterable" carry
  Seed / FloorH / Walkable / Width / Depth / CoreMin / CoreMax). OfficeTower is tagged and names its
  elevator floors after the themes. Written + linted, NOT committed: needs the InteriorKit import
  and a Studio test (prop facing: front should face -Z after import).
- [ ] 4c Skyline / zone buildings: a door prompt on each building takes you into a stack of shared
  shells (tools/blender/interiorshell.py -> InteriorShells.fbx: InteriorFloor + InteriorLobby, 88 x 68,
  core x -15..15 / y 24..34) placed away from the map, with an Enterable marker so TowerInterior
  furnishes them. [x] shells modelled + exported (0baa8ba); [ ] Server/Interiors.server.luau written +
  linted, NOT committed (needs the shell import + a Studio test: shell pivot = floor centre at slab
  top, the door sits on each building's bounding-box -Z face, so check it faces a street).

## Step 6 progress
- [ ] BuildInterchanges: when CityLayout.Moved(), 5 more specs on straight A (along 3500 / 9000 /
  15000 / 21000 / 26500, the mirror of straight B) and 4 mirrored links at x 1400 / 4600.
  Written + linted (same 7 old selene warnings), NOT committed: goes in with the city-move commit
  after a Studio rebuild (re-run BuildInterchanges, then check the A bridges cross the right way,
  the radials reach the inner / middle ring on the west side, and the map + traffic follow).

## Found while blocked (uncommitted, test in Studio)
- CarController onGridRoad used the old city rect in world coordinates; now CityLayout.ToLocal, so
  the straighten assist follows the moved city (same result at offset 0).
- Barrier dead-stop bug (play test): the scrape path multiplied speed by 0.985 on EVERY Touched
  event (every barrier piece, every contact frame), with no cooldown, so a long grind ground the
  car to a halt with no crash. Now at most 10 scrapes a second (lastScrape). Test: grind the
  median barrier at 80 mph and check you keep most of your speed.

## Status
- [ ] 1 ... [ ] 7 (update as steps land)

## Live state (2026-11-15 12:45 UTC)
- CityLayout OffsetX = 6041 / OffsetAlong = 9000 are set in the working tree. NOT committed:
  commit only once the rebuild checks out.
- In Studio Edit: BuildHighway rebuilt (825 pieces); BuildInterchanges rebuilt (7 interchanges,
  50 roads, 0 HD: Nafis's new HD import is still pending).
- BuildCity was started; the MCP call timed out and Studio disconnected while it ran. Next:
  reconnect, check workspace.Nafis.City sits around x 6000 / along 15000 (world z = -15000),
  then go on with step 1c.4 (overlap check with the inner ring and radials).
- If the rebuild went wrong: set the offsets back to 0 and re-run BuildHighway,
  BuildInterchanges, BuildCity. The last saved place (v271) has the old city.
