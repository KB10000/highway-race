# Waiting for Nafis

Things only Nafis can do or decide, parked while Nafis is away. Newest at the bottom.
Each item: what, why it needs Nafis, and exactly what to click/do.


## DONE 2026-11-10 08:06 Import the city kit (21 Blender models)
Why it needs you: only you can run Studio's 3D importer.
Where: art/export/Nafis/, the 21 files that start with City: CityBrownstone, CityTenement, CityArtDecoTower, CityGlassTower, CityBillboardTower, CityStreetSegment, CityIntersection, CityRampTile, CityTrafficLight, CityStreetLamp, CityHydrant, CitySubwayEntrance, CityNewsstand, CityExitSign, CityRouteShield, CityBridgeTower, CityBridgeDeck, CityStreetSign, CitySoundWall, CityCrashCushion, CityRoadsideBillboard.
How: File > Import 3D, select all 21 at once, same settings as before (Scale Unit Stud, Anchored off, Set Pivot to Scene Origin checked, Merge Meshes off). Leave them in Workspace and tell me "city kit imported". I'll sort them into Assets/Nafis/City, set colours and materials, and build the city with them.
Until then the city builder uses stand-in blocks.

## 2026-11-10 08:14 FYI: the city is built, but I couldn't look at it
With the screen off, Studio stops rendering. Screenshots time out and the car can't be driven in playtests (0 fps), so I can't look at the city myself. Server-side checks pass. When you're back, fly over the city in Studio: it starts about 3000 studs north of spawn (Z -3000 to -9000), on both sides of the highway. Tell me what looks off. Nothing to do now.

## 2026-11-10 15:01 DONE Import 2 new viaduct models
art/export/Nafis/CityViaductDeck.fbx and CityViaductPier.fbx (same import settings). Then tell me, and I'll run SetupCityKit + rebuild the highway and city so the grey stand-in deck and piers become the real models.

## 2026-11-10 15:17 DONE Import the police helicopter
art/export/Abdur/PoliceHelicopter.fbx (same settings). It goes to Assets/Abdur/Vehicles/PoliceHelicopter, and the 4-star night helicopter uses it instead of the block stand-in.

## 2026-11-10 21:15 Pick a rain sound (optional)
Why it needs you: the asset search only returns models for audio queries, so I couldn't find a licensed rain loop.
How: in Studio's Toolbox > Audio, search 'rain' and pick a steady loop from Roblox or Pro Sound Effects (avoid user uploads). Send me its ID and I'll fade it in with the showers. Same for a short car horn if you want traffic to honk when you cut them off.
Until then rain is silent (the visuals work).

## 2026-11-10 23:01 Maybe re-import the Hatchback traffic car
Why: its Taillights mesh (rbxassetid://95926414706110) failed to load with 'HttpError: Unknown' in Abdur's test. Probably a one-off; if you see Hatchbacks without taillights, re-import art/export/Nafis/TrafficHatchback.fbx and tell me.

## 2026-11-11 00:27 Blender models for 5 new cars (and split parts)
Why: the overnight plan added Rally Hatch, Pickup, Sports Coupe, Armoured SUV and Hypercar. They borrow the Hot Hatch / Muscle / Supercar bodies for now. When you're back: design and export them like the others (parts named Body, Glass, Headlights, Taillights, Mirrors, Rims, Roof, Trim, Wheels), plus ideally separate Bumper/Door/Wheel meshes so crashes can throw them off. Then tell me and I'll wire them in.

## 2026-11-11 00:37 Blender: a highway fuel station (for exploding pumps)
Why: the overnight plan wants a fuel station whose pumps explode when hit (code ready: Contract.Explode). It needs a model: canopy, 4 pumps (separate meshes named Pump), a small shop. Export to art/export/Nafis/CityFuelStation.fbx and tell me.

## DONE 2026-11-11 02:44 Upload the engine sounds (ElevenLabs set)
Why it needs you: only you can upload audio to Roblox.
What: every .mp3 in Highway Race/audio-raw/elevenlabs/ (about 70 files: <Engine>_idle/mid/high, _pops_1-3, _turbo, _whine, I4_rev/start, FlameShot_1-3). Also in your ElevenLabs workspace, flow "Highway Race - Engine & Exhaust SFX".
How: Studio > View > Asset Manager > Bulk Import (the up-arrow), pick all of them; keep the file names. When they finish, tell me "uploaded" and I'll read the IDs from your inventory and wire them in (CarConfig.EngineSamples). Leave "distribute on Creator Store" off.

## 2026-11-11 02:51 Reconnect Rojo once (new ReplicatedFirst folder)
Why: the loading screen lives in ReplicatedFirst, a new Rojo mapping. I placed a copy in Studio by hand so it works now; for Rojo to keep it in sync, tell me "restart rojo" when you are back, then click Connect in the Rojo plugin.

## 2026-11-11 Audio permissions for Abdur's Studio (DONE: granted via API)
Abdur's Studio can't load your uploaded audio (engines, flame shots, police voices): "Requester does not have permission for Asset". It works in your Studio and should work live, since you own the experience. Fix: Creator Hub -> Creations -> Development Items -> Audio -> each new audio -> Permissions -> add experience "untitled highway". Then tell me "granted" and I'll let Abdur's AI know.

## 2026-11-11 City audio ready to upload (14 files, 2 takes each)
In audio-raw/elevenlabs/city/: Club_House, Club_HipHop, Cafe_Jazz (music), Cafe_Ambience, Club_QueueCrowd, City_DayAmbience, City_NightAmbience (loops), each _A and _B.
Two ways:
- Easiest: Studio -> Assistant -> Settings -> MCP Permissions -> add the folder audio-raw\elevenlabs\city to the approved upload directories, and tell me. I'll upload, grant to the experience and wire them myself.
- Or: listen, pick A or B of each, and bulk-import the 7 picks in Asset Manager like before.
Also ready: driving sounds in audio-raw/elevenlabs/drive/ (Tyre_Screech, Crash_Heavy, Crash_Light, Barrier_Scrape, Wind_Speed, Horn_Angry; 3 takes each). Approving the folder audio-raw\elevenlabs (covers both subfolders) lets me upload everything in one go.

## 2026-11-11 Morning summary (overnight work)
New in the game (all pushed, checks pass):
- Main menu rebuilt from the Figma design (Figma file "Highway Race - Loading & Menu"); Garage/Career/Settings buttons open Abdur's panels; LAST RUN box.
- Run summary card with NEW BEST tags (Abdur), wanted heat bonus +20%/star on stunts (Abdur), helicopter searchlight at night (Abdur).
- Speed bug fixed (467 mph after blasts). Run recorder: every Studio play-test is logged for analysis.
- Traffic: yellow cabs with TAXI signs, rush hour (busier 7-9:30 / 16:30-19, thin at night), makes way for police sirens.
- Weather: morning fog on some days, roads stay wet ~90 s after rain.
- Barrier scrapes throw sparks; 3 s damage grace after a respawn.
Waiting on you:
1. Audio upload (32 files: city music/ambience + driving sounds) - approve audio-raw\elevenlabs in Studio Assistant > MCP Permissions, or bulk-import.
2. Imports (docs/import-list.md): Roadwork kit (4 models), Tunnel kit (2 models).
3. Play-test everything (the run gets recorded and analysed).

## 2026-11-11 Play-test checklist (when you're on the laptop)
- SLINGSHOT: come up fast behind a traffic car (SLIPSTREAM tag lights up), swing out, pass close to the next car within 1.5 s -> popup should say SLINGSHOT. Scripted tests can't do this well.
- New menu (Garage/Career/Settings buttons, LAST RUN box), run summary card, chase clock + SURVIVED bonuses.
- City: park in a street lane -> cars queue behind you, honk after 3 s; turn signals before turns.
- Roads stay wet after rain; morning fog (05:00-09:00 some days).
