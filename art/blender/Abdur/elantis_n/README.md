# Elantis N rebuild (2026-12-24)
Scripts that build the car headless in Blender 5.3 (`BLENDER=path ./bl.sh asm.py`), check it, export it (`final.py`) and install it in Studio after Import 3D (`replace_elantis.luau`).
The measured reference, its caches and the FBX are not in the repo: the reference is for measuring only. 63,801 triangles, 32 meshes, 4 studs per metre.
`cull.py` renders with back faces hidden, like Roblox: run it before every import, holes show magenta.

- `lidfix.py` cleans the boot lid edges; `seams.py` brings every body seam to an even 3 mm gap.
