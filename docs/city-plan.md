# City + two-way highway plan (Nafis's decisions, 2026-11-10 ~04:55)

Nafis wants a very realistic, very big highway and city map, inspired by Manhattan / NYC.
His answers:
- The highway is endless and two-way: two carriageways with a median, traffic going opposite ways.
- A huge Manhattan-style island city that the highway runs straight through, with a busy
  Times Square-style plaza on the route.
- A river on each side of the island, with bridges carrying the highway across.
- Many exits and entrances (ramps) into and out of the city.
- Full free roam: city streets with intersections, traffic lights and city traffic; you can
  drive anywhere.
- Police chases and cut-up scoring work everywhere: highway and city streets.
- Billboards and screens use made-up brands (no real brands or logos).
- NPC pedestrians use each player's own friends' avatars, walking the sidewalks and chatting
  in pairs. They only exist on that player's screen.
- Real highway signs: green overhead exit signs and exit numbers, using New York City's real
  highway numbers: the main highway is I-495, and the signs point to I-95, I-278, I-87, I-678,
  NY 9A and FDR Drive, plus street exits (e.g. "42 St"). The shields are the generic US
  interstate / state route shapes, with no agency logos.

## Feel: arcade driving, very realistic world
The driving stays arcade (fast, forgiving, snappy lane changes). The theme and atmosphere
should be REALLY realistic, with lots of depth:
- Detailed Blender buildings: window grids, ledges, fire escapes, rooftop water tanks, AC
  units, storefronts with awnings and lit shop windows. Varied heights so the skyline reads
  as Manhattan.
- Street depth: worn asphalt, manhole covers with steam, crosswalk paint, kerbs, hydrants,
  newsstands, subway entrances, trash bags, scaffolding, parked cars, yellow-taxi style cabs
  in traffic.
- Highway depth: real lane paint, rumble strips, reflectors, concrete joints, sound walls,
  overhead lights, exit gore areas with crash cushions, green signs with real NYC numbers.
- Lighting: realistic Future lighting, haze over the river, glowing Times Square screens,
  later a day/night cycle with lit windows and streetlights.
- Sound: city ambience (horns, sirens far off, crowd chatter near the plaza), highway roar.

## Layout (first pass, all sizes in studs)
- Highway axis stays along -Z (northbound). The southbound carriageway sits at -X across a
  6-stud median with a Jersey barrier. Each side has 4 lanes of 14 and a 10 shoulder.
- City island: about 6000 long (along the highway) x 2400 wide. Avenues run parallel to the
  highway, every ~260; cross streets every ~90 (Manhattan-like long blocks). Streets are
  2 lanes each way plus sidewalks.
- Highway through the city: at grade, with a Times Square plaza at the middle where the
  highway passes between billboard towers. Interchanges (on and off ramps both ways) about
  every 800 along the city, so there are about 7 exits per direction. Exit numbers count up
  northbound.
- Rivers: about 500 wide on both ends of the island, made with Roblox terrain water. The
  highway crosses each one on a suspension bridge built in Blender.
- Outside the island, the highway carries on endlessly (the wrap stays). Small towns with one
  exit each sit every few km.

## Code (mine unless noted)
- Shared/Roads.luau (new contract): a road graph with nodes (intersections, ramp ends) and
  edges (lanes with a centre-line polyline, direction and speed limit). It has nearest-lane
  lookup, the next lane at a junction, and lane-centre-at-distance. Highway.luau stays and
  covers only the straight highway, so existing code keeps working.
- Traffic: highway traffic both directions, plus city traffic that follows the graph and stops
  at red lights. Traffic lights are a server cycle with client visuals.
- Near misses / crashes already work off the car skins, so they carry over to the city.
- Pedestrians (client): Players:GetFriendsAsync, then HumanoidDescription per friend (cached).
  Up to ~30 walk sidewalk paths near the player, and pairs stop to chat with bubble lines.
  Falls back to random outfits when the player has few friends. Streamed by distance for
  performance.
- Map builder: a procedural city from Blender kit pieces with a fixed seed. StreamingEnabled
  goes on.
- Police in the city (Abdur): needs Roads.luau to follow streets; he gets the API first.

## Blender kit (mine; Nafis imports)
Road pieces (street, intersection with crosswalks, sidewalk kerb, ramp curve, median barrier),
buildings (brownstone, pre-war apartment, art deco skyscraper, glass tower, billboard tower
with screen faces for Times Square), street props (traffic light, street lamp, fire hydrant,
bench, subway entrance), a suspension bridge section + tower, and highway signs (overhead exit
gantry with sign faces, exit number tab, 495 shield, mile marker).

## Order
1. Roads.luau contract + mail Abdur (he needs it for police).
2. Two-way highway (southbound carriageway, median, opposite traffic).
3. Blender city kit (export, park the import for Nafis).
4. City builder + interchanges + bridges + rivers.
5. City traffic + traffic lights.
6. Friend NPC pedestrians.
7. Signs: 495 shields, exit gantries, street name signs.
8. Performance pass (streaming, part counts) and long cut-up playtests.
