# Mersedez C63 rebuild, id MercK63Coupe (2026-12-26)
Scripts that build the car headless in Blender 5.3: `./mk.sh`, `./bl.sh rigsplit.py open`, `./postrig.sh`, `./prescan.sh` (all checks, also exports), `gen_rig.py`, `mirrorfit.py`, `pivcheck.py`. `replace_k63_rig.luau` installs it in Studio after Import 3D (first install only). `Rigs_MercK63Coupe.luau` is the settings script at `ReplicatedStorage.Nafis.Rigs.MercK63Coupe`.
The measured reference, its caches and the FBX are not in the repo: the reference is for measuring only. 178,286 triangles, 88 meshes, 4 studs per metre. In the game as `MercK63Coupe-v2rig-20261226`.
The unseen `Roof` marker sets how tall the seated avatar may be. It is at 4.8 studs: at 5.36 the driver's arm came through the door.
DoubleSided in the game: RearGlass, Hatch, HatchDark, TrimFront.
