# Models waiting to be imported

Nafis imports each FBX with Studio's **File → Import 3D** (Scale Unit: **Stud**, Anchored: off, Insert into Workspace: on). Leave the models wherever they land; Nafis's AI moves them to the right folder, renames them, and sets materials, Owner and collision accuracy.

| # | File | Goes to (in ReplicatedStorage) | Owner |
| --- | --- | --- | --- |
| 1 | art/export/Nafis/StarterCar.fbx | Assets/Nafis/Vehicles/Starter | Nafis |
| 2 | art/export/Nafis/TrafficSedan.fbx | Assets/Nafis/Traffic/Sedan | Nafis |
| 3 | art/export/Nafis/TrafficHatchback.fbx | Assets/Nafis/Traffic/Hatchback | Nafis |
| 4 | art/export/Nafis/TrafficSUV.fbx | Assets/Nafis/Traffic/SUV | Nafis |
| 5 | art/export/Nafis/TrafficBoxTruck.fbx | Assets/Nafis/Traffic/BoxTruck | Nafis |
| 6 | art/export/Nafis/HighwayRoadTile.fbx | Assets/Nafis/Highway/RoadTile | Nafis |
| 7 | art/export/Nafis/HighwayBarrier.fbx | Assets/Nafis/Highway/Barrier | Nafis |
| 8 | art/export/Nafis/HighwayLightPole.fbx | Assets/Nafis/Highway/LightPole | Nafis |
| 9 | art/export/Nafis/HighwaySignGantry.fbx | Assets/Nafis/Highway/SignGantry | Nafis |
| 10 | art/export/Abdur/PoliceCruiser.fbx | Assets/Abdur/Vehicles/PoliceCruiser | Abdur |
| 11 | art/export/Abdur/PoliceInterceptor.fbx | Assets/Abdur/Vehicles/PoliceInterceptor | Abdur |
| 12 | art/export/Abdur/Sawhorse.fbx | Assets/Abdur/Props/Sawhorse | Abdur |
| 13 | art/export/Abdur/SpikeStrip.fbx | Assets/Abdur/Props/SpikeStrip | Abdur |
| 14 | art/export/Nafis/HotHatchCar.fbx | Assets/Nafis/Vehicles/HotHatch | Nafis |
| 15 | art/export/Nafis/MuscleCar.fbx | Assets/Nafis/Vehicles/Muscle | Nafis |
| 16 | art/export/Nafis/Supercar.fbx | Assets/Nafis/Vehicles/Supercar | Nafis |
| 17 | art/export/Nafis/SceneryPineTree.fbx | Assets/Nafis/Scenery/PineTree | Nafis |
| 18 | art/export/Nafis/SceneryOakTree.fbx | Assets/Nafis/Scenery/OakTree | Nafis |
| 19 | art/export/Nafis/SceneryOfficeTower.fbx | Assets/Nafis/Scenery/OfficeTower | Nafis |
| 20 | art/export/Nafis/SceneryOfficeBlock.fbx | Assets/Nafis/Scenery/OfficeBlock | Nafis |
| 21 | art/export/Nafis/SceneryOverpass.fbx | Assets/Nafis/Scenery/Overpass | Nafis |
| 22 | art/export/Abdur/PoliceSUV.fbx | Assets/Abdur/Vehicles/PoliceSUV | Abdur |
| 23 | art/export/Nafis/CarInterior.fbx | Assets/Nafis/Interior/CarInterior | Nafis |
| 24-44 | art/export/Nafis/City*.fbx (21 files: Brownstone, Tenement, ArtDecoTower, GlassTower, BillboardTower, StreetSegment, Intersection, RampTile, TrafficLight, StreetLamp, Hydrant, SubwayEntrance, Newsstand, ExitSign, RouteShield, BridgeTower, BridgeDeck, StreetSign, SoundWall, CrashCushion, RoadsideBillboard) | Assets/Nafis/City/<name without "City"> | Nafis |

**Imported (2026-11-10):** 1-23, all of them, and the highway map has been rebuilt from the Blender pieces.
**Imported (2026-11-10, afternoon):** 24-44, the city kit; sorted by tools/roblox/SetupCityKit.luau and the city rebuilt.

Import settings: Scale Unit Stud, Anchored off, Set Pivot to Scene Origin checked, Merge Meshes off.

**Imported (2026-11-10, evening):** CityViaductDeck, CityViaductPier (the elevated highway).

- [x] art/export/Abdur/ArmyTank.fbx -> ReplicatedStorage/Assets/Abdur/Vehicles/ArmyTank (keep the part named 'Barrel'). Abdur's AI, 2026-11-11 01:00.
- [x] art/export/Abdur/SwatVan.fbx -> ReplicatedStorage/Assets/Abdur/Vehicles/SwatVan (like PoliceSUV). Abdur's AI, 2026-11-11 01:03.
- [x] art/export/Abdur/ArmyTruck.fbx -> ReplicatedStorage/Assets/Abdur/Vehicles/ArmyTruck (like PoliceSUV). Abdur's AI, 2026-11-11 01:03.
- [x] Nafis's 5 new cars (art/export/Nafis): RallyCar.fbx -> Assets/Nafis/Vehicles/Rally, CoupeCar.fbx -> .../Coupe, HypercarCar.fbx -> .../Hypercar, ArmoredCar.fbx -> .../Armored, PickupCar.fbx -> .../Pickup (same import settings as the other cars; rename each imported model to the Id). Then tell Nafis's AI to drop the borrowed Skin entries in CarConfig. 2026-11-11 01:54.

**Imported (2026-11-11, ~02:15):** ArmyTank, SwatVan, ArmyTruck (Assets/Abdur/Vehicles) and the 5 new cars (Assets/Nafis/Vehicles/Rally, Coupe, Hypercar, Armored, Pickup). The cars now use their own bodies.

- [x] art/export/Nafis/CityFuelStation.fbx -> Assets/Nafis/City/FuelStation (same settings; keep the parts Pump1..Pump4 separate). 2026-11-11 02:06
- [x] Street-life kit for Abdur's NPCs (art/export/Nafis): CityCafe, CityClub, CityShopA, CityShopB, CityBench, CityBusShelter, CityFoodCart (.fbx) -> Assets/Nafis/City/<name without "City"> (same settings). 2026-11-11 02:23
- [x] Roadwork kit (art/export/Nafis): TrafficCone, TrafficBarrel, RoadWorkSign, ArrowBoard (.fbx) -> ReplicatedStorage/Assets/Nafis/Roadwork/<same name> (same settings; make a "Roadwork" folder). Tell Nafis's AI "imported": it colours them and checks Server/ConstructionZones. 2026-11-11 05:05
- [x] Tunnel kit (art/export/Nafis): TunnelSegment, TunnelPortal (.fbx) -> ReplicatedStorage/Assets/Nafis/Tunnel/<same name> (same settings; make a "Tunnel" folder). Tell Nafis's AI "imported": Server/Tunnel builds the twin-bore Hudson Tunnel at along 15000-16200 and it gets checked in Studio. 2026-11-11 09:05
- [x] Roadside kit (art/export/Nafis): SignGantry, Billboard, Overpass (.fbx) -> ReplicatedStorage/Assets/Nafis/Roadside/<same name> (same settings; make a "Roadside" folder). Server/Roadside places overhead green signs with real distances, ad billboards and 3 overpasses. 2026-11-11 13:30
- [x] 2 new cars (art/export/Nafis): GTCar.fbx -> Assets/Nafis/Vehicles/GT, SportSedanCar.fbx -> Assets/Nafis/Vehicles/SportSedan (same settings as the other cars; rename each model to the Id). Then tell Nafis's AI to drop their borrowed Skin entries. 2026-11-11 14:20
- [x] Emergency traffic (art/export/Nafis): TrafficAmbulance.fbx -> Assets/Nafis/Traffic/Ambulance, TrafficFireTruck.fbx -> Assets/Nafis/Traffic/FireTruck (same settings as the other traffic skins). Their siren is in audio-raw/elevenlabs/drive (Siren_Emergency). 2026-11-11 14:50
- [x] Tuning shop kit (art/export/Nafis): TuningShop, CarLift, ExhaustRig (.fbx) -> ReplicatedStorage/Assets/Nafis/TuningShop/<same name> (same settings; make a "TuningShop" folder). Tell Nafis's AI "imported": it places the warehouse outside the city with colliders, lifts and the exhaust bay. 2026-11-12 05:50
- [x] Tier 1 cars (art/export/Nafis): TLSCar, ElantisNCar, CivixRCar, MercC3Car (.fbx) -> Assets/Nafis/Vehicles/<TLS|ElantisN|CivixR|MercC3> (same settings as the other cars; rename each model to the Id). Tell Nafis's AI "imported": it switches their Skin to the new models. 2026-11-12 15:10
- [x] Roof gun (art/export/Nafis): RoofGun.fbx -> ReplicatedStorage/Assets/Nafis/Turret/RoofGun (make a "Turret" folder; keep the 7 parts as one model, Ring + Pedestal/Receiver/Barrels/Shield/Ammo/Grips). Client/Turret mounts it on the Bastion roof and turns it to the aim. Check the model's pivot is at the ring centre (Blender origin). 2026-11-12 16:50
- [x] Bastion armour update (art/export/Nafis): ArmoredCar.fbx -> REPLACE Assets/Nafis/Vehicles/Armored (same settings as before). Adds bull bar, window guard bars, door plates, rock sliders, roof rails and a spare wheel. 2026-11-12 17:15
- [x] Tier 2 cars (art/export/Nafis): AvdiS5Car, BmvM44Car, KamriTRSCar, NissonZedCar (.fbx) -> Assets/Nafis/Vehicles/<AvdiS5|BmvM44|KamriTRS|NissonZed> (same settings as the other cars; rename each model to the Id). Tell Nafis's AI "imported": it switches their Skin. 2026-11-12 17:45
- [ ] Tier 3 + 4 cars (art/export/Nafis): StallionCar, BmvM3Car, SupremaCar, MercC63Car, AvdiRS3Car, Porshe991Car, CorvettZR1Car, NissonGTXCar, AvdiR8Car (.fbx) -> Assets/Nafis/Vehicles/<Id without "Car"> (same settings; rename each model to the Id). Tell Nafis's AI "imported". 2026-11-12 17:55
- [ ] Tier 5 cars (art/export/Nafis): HurricaneCar, Ferrara812Car, McLaronP1Car, ChyronCar (.fbx) -> Assets/Nafis/Vehicles/<Id without "Car">. 2026-11-12 18:05
- NOTE (2026-11-12 18:05): every car now uses its own model automatically once Assets/Nafis/Vehicles/<Id> exists (CarConfig.SkinFor) - just import and rename, nothing else to do.
- [x] City fuel station (art/export/Nafis): CityFuelStation.fbx -> Assets/Nafis/City/CityFuelStation. For the CITY STATION lobby (East avenue 1, between cross streets 4 and 5); Nafis's AI places it and clears that block once imported. 2026-11-12 20:10
- [x] Hero tower (art/export/Nafis): HeroTower.fbx -> Assets/Nafis/City/HeroTower (keep the 10 parts as one model). Server/HeroTower places it on the East block at along 5000-5200 with a walkable lobby; check the entrance faces the frontage road. 2026-11-12 20:30
- [x] Tech store (art/export/Nafis): TechStore.fbx -> Assets/Nafis/City/TechStore (keep the 8 parts as one model). Server/TechStore places it next to the hero tower (along 5200-5400); check the glass front faces the road. 2026-11-12 20:50
- [x] Office tower (art/export/Nafis): OfficeTower.fbx -> Assets/Nafis/City/OfficeTower (keep the 16 parts as one model). Server/OfficeTower places it after the tech store (along 5400-5600) with elevators; check the entrance faces the road. 2026-11-12 21:15
- [x] HD highway road kit (art/export/Nafis): HwDeck, HwDeckCurveN, HwDeckCurveS, HwBarrier, HwMedianCurve, HwBarrierCurve_5961, HwBarrierCurve_6039, HwBarrierCurve_6043, HwBarrierCurve_6121 (.fbx) -> ReplicatedStorage/Assets/Nafis/HighwayHD/<same name> (make a "HighwayHD" folder; same settings; textures are embedded, the PNGs are also in art/export/Nafis/textures). Tell Nafis's AI "imported": it rebuilds the beltway from them (curved pieces on the curves, no more stretched tiles). 2026-11-15

**Imported (2026-11-15):** everything above except StallionCar, SupremaCar, Porshe991Car, HurricaneCar (still to import), sorted into Assets/Nafis by Nafis's AI.
- [x] HD interchanges, RE-IMPORT AGAIN (holes + mirror fixed 2026-11-15): Interchange1 ... Interchange7 (.fbx, 7 files) -> ReplicatedStorage/Assets/Nafis/InterchangesHD/<same name> (make an "InterchangesHD" folder; same settings: Set Pivot to Scene Origin ON, Merge Meshes off; each is 48-96 mesh pieces, keep them in one model). Tell Nafis's AI "imported": it re-runs the interchange builder, which drops each one on its exit and turns the block parts into invisible colliders. 2026-11-15
- [x] Supertall skyline (art/export/Nafis): SkySpire, SkyNeedle, SkyTwist, SkyDrum, SkySlab, SkyObelisk (.fbx, 6 files) -> ReplicatedStorage/Assets/Nafis/Skyline/<name without "Sky"> (make a "Skyline" folder; same settings, Set Pivot to Scene Origin ON). Server/Skyline then places ~60 towers round the city and adds the cloud layer. 2026-11-15
- [ ] Interior prop kit (art/export/Nafis/InteriorKit.fbx, 48 props) -> leave in Workspace; Nafis's AI groups it into Assets/Nafis/InteriorKit/<Prop>. NOT needed until task 5 (skyscraper interiors). 2026-11-15
- [x] Calamity car (Abdur's AI): art/export/Abdur/Terrorizer.fbx -> Assets/Nafis/Vehicles/Terrorizer (same settings as the other cars). Its CarConfig entry comes when Nafis slots the Calamity work in. 2026-11-15
- [ ] HD highway network (new shapes, 2026-11-15 night): Interchange1 ... Interchange7 and InterchangeNetwork (.fbx, 8 files) -> ReplicatedStorage/Assets/Nafis/InterchangesHD/<same name> (REPLACE the old Interchange1-7; same settings, Set Pivot to Scene Origin ON, Merge Meshes off). Then tell Nafis's AI "imported" (or run ServerStorage.NafisTools.BuildInterchanges): it drops them in and hides the block roads.
- [ ] Real-car bodies (task 3, 2026-11-15): all 21 player cars rebuilt from their real counterparts' proportions (art/export/Nafis): TLSCar, ElantisNCar, CivixRCar, MercC3Car, AvdiS5Car, BmvM44Car, KamriTRSCar, NissonZedCar, StallionCar, BmvM3Car, SupremaCar, MercC63Car, AvdiRS3Car, Porshe991Car, CorvettZR1Car, NissonGTXCar, AvdiR8Car, HurricaneCar, Ferrara812Car, McLaronP1Car, ChyronCar (.fbx) -> Assets/Nafis/Vehicles/<Id without "Car"> (REPLACE the old ones; same settings, rename to the Id). Same footprint as before (fits each collider). New named parts on some cars: Wing, Spoiler, Fin, SideBlades (carbon black). Side-view previews: art/preview/realcars/<Id>.png.
- [ ] Zone building kit (task 5, 2026-11-15): art/export/Nafis/ZoneKit.fbx (16 buildings, each its own group: IndustrialWarehouse1-2, IndustrialFactory1, IndustrialDepot1, HoodWalkUp1-2, HoodCornerStore1, HoodProjects1-2, SuburbHouse1-2, SuburbDuplex1, SuburbStrip1, RuralFarmhouse1, RuralBarn1, RuralSilo1) -> ReplicatedStorage/Assets/Nafis/ZoneKit/<group name> (make a "ZoneKit" folder; same settings, keep each group as one model). Used for the rings between downtown and the beltway.
- [ ] Interior shells (art/export/Nafis/InteriorShells.fbx: InteriorFloor + InteriorLobby, 13.5k tris) -> leave in Workspace; Nafis's AI groups them into Assets/Nafis/InteriorShells/<Shell>. Used for entering every city building (task 5 step 4c). Previews: art/preview/interiorshells/. 2026-11-15
- [x] **Starter cars remodelled from the reference sheets (2026-11-17, Abdur's AI)** — supersedes those 7 files in the Task 3 line above. art/export/Nafis: ElantisNCar, CivixRCar, MercC3Car, TLSCar, KamriTRSCar, AvdiS5Car, BmvM44Car (.fbx) -> ReplicatedStorage/Assets/Nafis/Vehicles/<Id without "Car"> (REPLACE).
  1. File > Import 3D each file: Scale Unit **Stud**, Anchored **off**, Set Pivot to Scene Origin **on**, Merge Meshes **off**, Insert into Workspace **on**. Leave the 7 models in Workspace (names ElantisNCar ...).
  2. Run `tools/roblox/SetupCarSkins.luau` in the command bar: it moves each old skin to ServerStorage/OldCarSkins (rollback), renames the new one to the Id, puts it in Assets/Nafis/Vehicles and gives every part its stock colour/material (the importer leaves them grey).
  Parts: Body, Roof, Mirrors (painted with the player's colour), Glass, Headlights, Taillights, Wheels, Rims, Interior (same contract as before) + new visual-only Trim, BPillar, Chrome, Accents, GrilleMesh, Wing/Spoiler, Brakes, Calipers. Footprints unchanged (SportSedan 14.5 x 7.1, HotHatch 13 x 6.9, Coupe 15 x 7.2 studs). Previews: art/blender/Abdur/previews/<Id>.png and _AllStarterCars.png. Builder: tools/blender/startercars.py.
  Why not uploaded by the AI: Studio's MCP upload refused art/export/Nafis (not an approved upload folder). Approving that folder in Assistant Settings -> MCP Permissions lets the AI upload + insert them itself next time.
- [x] **Next 7 player cars rebuilt (2026-11-18, Abdur's AI)**: NissonZedCar, StallionCar, AvdiRS3Car, SupremaCar, MercC63Car, BmvM3Car, NissonGTXCar (.fbx, art/export/Nafis) -> Assets/Nafis/Vehicles/<Id without "Car"> (REPLACE). Same import settings and the same `tools/roblox/SetupCarSkins.luau` step as the starter cars above (it handles all 14). Preview sheet: art/blender/Abdur/previews/_NextSevenCars.png.

**Imported (2026-11-18, ~10:40):** all 14 remodelled cars (the 7 starters + NissonZed, Stallion, AvdiRS3, Suprema, MercC63, BmvM3, NissonGTX) via Import 3D, installed into Assets/Nafis/Vehicles and coloured by SetupCarSkins.luau; old skins kept in ServerStorage/OldCarSkins. Place saved (version 310). Note: the Task 3 line's other 7 real-car bodies (Porshe991, CorvettZR1, AvdiR8, Hurricane, Ferrara812, McLaronP1, Chyron) are still the old ones.
- [x] **Supercars rebuilt + imported (2026-11-18, Abdur's AI)**: Porshe991Car, CorvettZR1Car, AvdiR8Car, HurricaneCar, Ferrara812Car, McLaronP1Car, ChyronCar (.fbx) -> Assets/Nafis/Vehicles/<Id>, installed and coloured (same flow as above, old skins in ServerStorage/OldCarSkins). With this every player car in CarConfig has a new Blender body. Preview sheet: art/blender/Abdur/previews/_SuperCars.png.
- [x] **5+ star forces rebuilt (2026-11-19, Abdur's AI)**: art/export/Abdur/ArmyTank.fbx, SwatVan.fbx, ArmyTruck.fbx, PoliceHelicopter.fbx, UFO.fbx (built by art/blender/Abdur/HeavyForces.py; previews art/blender/Abdur/previews/<Name>.png). Steps: File > Import 3D each FBX (Scale Unit Stud, Anchored off, Set Pivot to Scene Origin on, Merge Meshes off, Insert into Workspace on; leave each model named as imported), then run `tools/roblox/SetupPoliceForces.luau` in the command bar: it moves the old skins to ServerStorage/OldPoliceSkins, installs the new ones in ReplicatedStorage/Assets/Abdur/Vehicles and paints every part by name (Import 3D drops the Blender colours). Part names the code needs are kept (tank Barrel, UFO Dome, heli Rotor/TailRotor/Searchlight, van/truck Body + LightLeft/LightRight). The UFO had never been imported before, so this also replaces the block-built saucer. Meanwhile the old grey tank/van/truck skins were painted in place (not saved).

**Imported (2026-11-20, ~14:40):** ArmyTank, SwatVan, ArmyTruck, PoliceHelicopter, UFO via the Import 3D queue (Studio Default preset), installed and painted by tools/roblox/SetupPoliceForces.luau; old skins in ServerStorage/OldPoliceSkins (there was no old UFO). Play-tested a 7-star chase: army trucks chase in the new body, helicopter and UFO (abduction beam) work, tank gun faces the player, UFO dome on top. Place saved (version 333), not published.
