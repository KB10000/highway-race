# Avdi S5 rebuild (2026-12-25)
Scripts that build the car headless in Blender 5.3 (`BLENDER=path ./bl.sh asm.py`), split it for the rig (`rigsplit.py`), export it (`finalrig.py`) and install it in Studio after Import 3D (`replace_s5_rig.luau`). `Rigs_AvdiS5.luau` is the settings script at `ReplicatedStorage.Nafis.Rigs.AvdiS5`.
The measured reference, its caches and the FBX are not in the repo: the reference is for measuring only. 133,435 triangles, 86 meshes, 4 studs per metre.
Two unseen marker parts, `Glass` and `Roof`, tell the game where the driver sits and how much headroom there is; the visible pane is `GlassRear`.
