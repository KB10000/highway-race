# Mersedez C3 rebuild, id MercC3 (2026-12-26)
W204 sedan with AMG bumpers. Scripts that build it headless in Blender 5.3: `./full.sh` (build, split, tidy), `./prescan.sh` (all checks, also exports), `gen_rig.py` (writes the settings), `pivcheck.py`. `replace_c3_rig.luau` puts a new build in place of the installed one. `Rigs_MercC3.luau` is the live `ReplicatedStorage.Nafis.Rigs.MercC3`.
The measured reference, its caches and the FBX are not in the repo: the reference is for measuring only. 172,160 triangles, 86 meshes, 4 studs per metre. In the game as `MercC3-v2rig-20261226`; the old car is `ServerStorage.OldCarSkins.MercC3_before_rebuild`.
Front doors and boot open. The rear doors are one fixed mesh, `RearDoors`, because CarRig swings two doors and a hatch.
Known small things: the exhaust tips stand out a little further than on the real car, two tiny light nicks in the windscreen pillar lining (not seen from the driver's seat), door rubber grazes at two angles.
