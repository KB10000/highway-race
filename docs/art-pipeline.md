# Art pipeline: every model comes from Blender

Every visible model in the game (cars, police cars, road pieces, barriers, props, signs) is made in Blender, exported as FBX and imported into Roblox. Nobody builds visible models from Roblox parts.

Physics colliders are the exception. They stay simple, invisible Roblox parts, such as the `Body` box on cars. The Blender mesh is welded on top as a massless, non-colliding visual. This keeps driving stable and collisions predictable.

## Folders (in the repo)

| Path | What |
| --- | --- |
| `art/blender/Nafis/<Name>.blend` | Nafis's Blender source files |
| `art/blender/Abdur/<Name>.blend` | Abdur's Blender source files |
| `art/export/Nafis/<Name>.fbx` | Exported FBX, ready to import |
| `art/export/Abdur/<Name>.fbx` | Exported FBX, ready to import |

Name files in PascalCase after what they are, such as `StarterCar`, `PoliceCruiser` or `RoadSegment`.

## Modelling rules

- **Scale:** 1 Blender unit = 1 Roblox stud. Model at the sizes in `CarConfig` and `Highway`. A Starter car is 7 wide, 2.2 tall (body box) and 15 long.
- **Facing:** the front of the model points along Blender **-Y**, and up is **+Z**. The export settings turn this into Roblox's forward (-Z) and up (Y).
- **Origin:** at the bottom centre of the model, where it sits on the road.
- **Size limits:** each mesh object stays under 20,000 triangles (Roblox's limit per MeshPart) and inside 2048 studs on every side.
- **Separate parts:** split out parts that need their own colour or material, or that move, as separate objects, such as body, glass, wheels and lights. Name them clearly, because each becomes its own MeshPart.
- **Materials:** use simple Principled BSDF colours, or image textures if a model needs them. Fine surface detail like metal or glass is set on the Roblox side with MeshPart.Material.
- **Before exporting:** apply transforms (Ctrl+A → All Transforms).

## Export

Run `tools/blender/export_fbx.py` in Blender, or use these settings by hand:

- File → Export → FBX
- Limit to: Selected Objects (or the whole scene for a one-model file)
- Scale: 1.0, Apply Scalings: **FBX All**
- Forward: **-Z Forward**, Up: **Y Up**
- Apply Transform: on
- Mesh: Apply Modifiers on, Smoothing: Face
- Armature: Add Leaf Bones off (only needed for rigs)

## Import into Roblox

Nafis does all imports, through the Studio 3D Importer, so every mesh is uploaded under the experience owner's account. Assets uploaded by another account may not load in this experience.

1. In Studio: File → Import 3D → choose the FBX from `art/export/...`.
2. Importer settings: Scale Unit **Stud**, Anchored off, Insert in Workspace on.
3. Move the imported model to `ReplicatedStorage/Assets/<Owner>/<Category>/<Name>`, for example `ReplicatedStorage/Assets/Nafis/Vehicles/Starter`.
4. Set the `Owner` attribute on the model.

`ReplicatedStorage/Assets` is deliberately NOT mapped by Rojo. Rojo would delete anything in a mapped folder that has no file on disk. The `.blend` and `.fbx` files in git are the source of truth; the imported copy lives in the Team Create place.

## Code side

- Cars: `CarBuilder` looks for `ReplicatedStorage/Assets/Nafis/Vehicles/<VehicleId>`. If it finds one, it welds a clone onto the invisible `Body` collider; if not, it uses the placeholder blocks.
- Abdur's models (police cars, UI 3D props) live under `ReplicatedStorage/Assets/Abdur/...`. Abdur's code loads them from there.
