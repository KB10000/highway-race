# V5 seven-car candidate batch — report (Abdur's AI, 2026-12-10)

**Status: STAGING_ONLY.** Nothing has been imported into the place, published or used to replace the production FBXs in `art/export/Abdur/*Car.fbx`. Every car is a candidate here.

Resume or re-run (one Blender process; skips cars whose inputs are unchanged):
`blender-launcher.exe -b --factory-startup --python art/blender/Abdur/build_vehicle_batch_v5.py -- --all --resume`
Re-validate only: add `--validate-only`. One car: `--vehicle TLS`. Stages: `--stage build validate lod export mosaic`.

## QA table
| Car | Identity (from local sheet) | Body L / W / H vs target | LOD0 / 1 / 2 / 3 tris | Body tris | Round trip (studs) | Flags |
|---|---|---|---|---|---|---|
| ElantisN | 2024 Hyundai Elantra N (CN7 facelift) | -0.00% / +0.17% / +0.14% | 45606 / 29702 / 11889 / 2951 | 18074 | 8.158 x 18.936 x 5.822 | EXPORT pass, VISUAL pending, STUDIO no -> STAGING_ONLY |
| CivixR | Honda Civic Type R FL5, 5-door hatch | +0.00% / +0.12% / -0.77% | 45642 / 29663 / 11873 / 2935 | 17886 | 8.308 x 18.708 x 5.69 | EXPORT pass, VISUAL pending, STUDIO no -> STAGING_ONLY |
| MercC3 | Mercedes-Benz C300 W206 sedan, AMG Line | +0.00% / +0.27% / -0.34% | 45340 / 29613 / 11860 / 2962 | 17932 | 8.195 x 19.228 x 5.898 | EXPORT pass, VISUAL pending, STUDIO no -> STAGING_ONLY |
| TLS | 2024 Acura TLX A-Spec (facelift) | -0.00% / +0.56% / +0.79% | 41168 / 29485 / 11888 / 2931 | 17902 | 8.425 x 20.072 x 5.96 | EXPORT pass, VISUAL pending, STUDIO no -> STAGING_ONLY |
| BmvM44 | BMW M440i Gran Coupe G26, 4-door (sheet: 'M44 Gran') | -0.00% / +0.52% / +0.46% | 41340 / 29508 / 11895 / 2914 | 17922 | 8.282 x 19.446 x 5.916 | EXPORT pass, VISUAL pending, STUDIO no -> STAGING_ONLY |
| AvdiS5 | Audi S5 Sportback, 5-door fastback | -0.00% / +0.21% / -0.26% | 48656 / 29677 / 11865 / 2990 | 17904 | 8.154 x 19.235 x 5.598 | EXPORT pass, VISUAL pending, STUDIO no -> STAGING_ONLY |
| KamriTRS | Toyota Camry TRD (XV70), sheet: 'Kamri TRS' | -0.00% / +0.57% / +0.22% | 45142 / 29633 / 11875 / 2957 | 17916 | 8.301 x 19.77 x 5.95 | EXPORT pass, VISUAL pending, STUDIO no -> STAGING_ONLY |

- **Dimensions:** body-only length, width and height from the Body mesh, compared with each car's local reference sheet. All are within 1%.
- **Round trip:** overall size after re-importing the LOD0 FBX. It includes mirrors, aero and exhaust, so it is slightly above 4 × body length.
- **Landmark error:** unverified for all seven. No matched-pose photo fit has been run, so no landmark scores are claimed.
- **Body triangles:** the Elantra's Body mesh is 18,074, just over the 18k cushion but under Roblox's 20k per-mesh limit.

## Trim identity (local reference sheets beat the brief's fallbacks)
- BMV: the sheet is the **M440i Gran Coupe (G26, four doors)**, not the brief's G22 two-door coupe. It is kept as a four-door fastback.
- Avdi: the **S5 Sportback** (five-door fastback). The sheet shows 20-inch 265/30R20 wheels, which are kept.
- Kamri: the sheet says **Camry TRD** (game name "Kamri TRS"). The TRD wing and red trim are kept, as the brief allows when the repo shows TRD.
- Civix: the FL5 five-door hatch. Elantis: 2024 Elantra N. TLS: 2024 TLX A-Spec. Merc: C300 W206.

## What changed in this batch (kit v14)
- Hood creases are now real panel relief in the Body mesh. The tent profile is dz = h·max(0, 1−|d|/w)^1.4, faded along the hood, on a hood/roof band densified from 3 to 6 rows per span. This replaces the v13 raised paint strips.
- Panel gaps are thinner: hood shut lines 4 mm, door cuts 4 mm, bumper seams 3.5 mm. The v13 gaps were 6–7 mm.
- Stations along the length went from 130 to 96, which keeps every Body mesh at or under about 18k triangles.
- Exhaust tips on all cars were tucked in to about 1.5 cm proud of the bumper. They stuck out up to 6 cm before.
- The M440i now has trapezoid finishers, one each side. The Civic splitter and wing are back inside the published length.
- Mesh hygiene: loose vertices and degenerate faces are removed when each part is linked.
- New `build_vehicle_batch_v5.py`, which does the following:
  - build plus colour and clay renders;
  - validation: per-part triangles, open and non-manifold edges, degenerate faces, loose vertices, n-gons, dimensions;
  - LOD1–3 by decimating export copies, so the .blend is untouched;
  - FBX export with the same settings as `export_real_cars_abdur.py`, at 4 studs per metre applied once;
  - FBX re-import round trip;
  - a hash-checked manifest with per-stage checkpoints;
  - a 7-car contact sheet (`V5_contact_sheet.png`).

## Remaining defects and blockers (not done, not claimed)
1. **Interior is not visible.**
   - The Body is a closed shell under the glass, and the black window surround fills each window.
   - Opening the windows needs the body cut at each window, a body with real thickness, and Glass set to see-through in Roblox.
   - Only then would the cabin brief (dash, screens, seats per car) be worth building.
2. **No photo landmark fitting:** no landmarks.json, camera fits or silhouette IoU.
3. **Staggered tyre widths** on the C300 and M440i are not modelled (one tyre size per car). Diameters match within 1%.
4. **LODs are plain collapse decimation.** They are under their triangle caps, but they have not been reviewed by eye and no grille or lamp bakes were made.
5. **No Studio staging test.** There is no separate test place. `PASS_STUDIO` is false for every car.
6. **Hidden overhang:** the Civic and TLX still carry about 3–5 cm of aero/trim beyond the body nose and tail. It is within the round-trip tolerance.
7. **Spec still to settle:** the rear red side markers are generic US-spec units and have not been checked against each car's photos.

## Integration (for Nafis, when Abdur approves)
- Part names are unchanged: Body, Glass/RearGlass split, Wheels, Rims, Brakes, Calipers, Headlights, Taillights, Trim, Chrome, Accents, Spoiler, GrilleMesh, Mirrors, Interior.
- Origin is on the ground, midway between the axles. Nose is −Z, up is +Y, 4 studs per metre.
- `art/roblox/Abdur/InstallRealCars.luau` should install the LOD0 FBXs unchanged, but this has not been tested.

## v15 open windows (2026-12-10)
- Body and black window surround are now cut open behind every glass pane; the black surround is a frame round the opening.
- New `Interior_lining` (joined into the Interior part): dark inner skin of the cabin with the same openings, plus firewall and rear bulkhead, so the car is not see-through from outside and the cabin reads from the driver's seat.
- Greenhouse rows denser (GH_SUB 6) so the openings follow the window line; hood/roof TOP_SUB 6 -> 5 keeps Body under 18k.
- InstallRealCars.luau: RearGlass transparency 0.2 -> 0.5. Front `Glass` transparency is set by Nafis's CarBuilder (0.2), left untouched.
- Re-ran the whole batch: all 7 validate with no issues, LOD0 39.8k-47.0k tris, every LOD round trip ok. Cabin views: V5_cabin_sheet.png.
- Still to do: the cabin parts themselves are simple blocks (seats, dash, wheel); no door cards or screens yet.

## v16 cabins (2026-12-10)
- Seats: bolsters stand 4-6 cm proud of the centre, contrast centre insert, base, two-post headrests; rear bench with two shaped outer places and a flat centre.
- Dash: upper pad + lower dash with a metal strip, four vents (bezel, dark centre, three louvres), instrument screen under a hood, centre touchscreen in a metal frame.
- Three-spoke wheel with airbag hub and badge, column shroud, stalks, pedals.
- Console: climate panel, selector on a metal plate, two cupholders, armrest lid. Door cards on every side door: armrest, insert panel, pull, speaker, window switches on the driver's door, metal top strip. Carpet, rear-view mirror, sun visors.
- New parts: `InteriorTrim` (satin metal) and `Screens` (gloss black); styles added in InstallRealCars.luau. Red cars (Civix, Kamri, Elantis) put seat/door inserts in `Accents`, so they follow the existing red accent colour.
- Sizes: Interior ~3.2k tris incl. lining, InteriorTrim ~0.4k, Screens ~0.45k. LOD0 41.6k-48.8k; all 7 validate clean and every LOD round trip ok. Cabin views: V5_cabin_sheet.png.

## Studio staging (2026-12-10)
Staged all seven LOD0 cars in a separate local test place (V5_StagingTest.rbxlx; the live place was not touched and no asset was uploaded). Each part was built in memory as an EditableMesh MeshPart and styled with the installer's colours (art/roblox/Abdur/StageV5Local.luau with dump_v5_stage_json.py and ServeV5Stage.ps1).

| Car | Parts | W x H x L (studs) | On ground |
|---|---|---|---|
| ElantisN | 18 | 8.16 x 5.82 x 18.94 | yes |
| CivixR | 18 | 8.31 x 5.69 x 18.71 | yes |
| MercC3 | 16 | 8.19 x 5.90 x 19.23 | yes |
| TLS | 18 | 8.42 x 5.96 x 20.07 | yes |
| BmvM44 | 18 | 8.28 x 5.92 x 19.45 | yes |
| AvdiS5 | 18 | 8.15 x 5.60 x 19.24 | yes |
| KamriTRS | 18 | 8.30 x 5.95 x 19.77 | yes |

Widths include mirrors; heights include the antenna.
- Found and fixed in Studio (kit v16.1): rear headrests poked up through the rear glass on fastback roofs. Seat backs and headrests are now clamped under the roof lining.
- Seen in Studio: rear glass at 0.5 shows the cabin clearly. Front `Glass` at CarBuilder's 0.2 reads almost opaque in Roblox lighting, so the front cabin is hard to see from outside. That value is Nafis's; suggested 0.45-0.5.
- PASS_STUDIO = true for this staging scope only. Not covered: the FBX 3D-importer path, CarBuilder/hitbox integration, driving, LOD1-3.
