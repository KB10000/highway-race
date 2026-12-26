# Toyoda Suprema R91 rebuild (2026-12-26)
Scripts that build the car headless in Blender 5.3 (`BLENDER=path ./mk.sh` for the car, `./rig.sh` for the car and the split), export it (`./bl.sh finalrig.py`) and install it in Studio after Import 3D (`replace_suprema_rig.luau`, first install only). `Rigs_Suprema.luau` is the settings script at `ReplicatedStorage.Nafis.Rigs.Suprema`. `prescan.sh` runs all checks.
The measured reference, its caches and the FBX are not in the repo: the reference is for measuring only. 149,193 triangles, 87 meshes, 4 studs per metre. In the game as `Suprema-R91-v1rig-20261226`.
The unseen `Roof` marker sets how tall the seated avatar may be. It is at 4.74 studs: at 5.1 a big avatar's sleeve came through the door.
`dump.luau` and `prev.py` give a rough Blender preview of the menu showroom.
