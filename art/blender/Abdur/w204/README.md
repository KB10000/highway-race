# Mersedez C3 v2 (W204 shape)

Built part by part. A W204 reference was used for measuring only; it is NOT in this repo and none of its mesh is in the car.

1. `load_ref.py`, `norm.py`, `scan2.py`: load the local reference, scale to the published W204 size, scan distances. Needs the reference on disk.
2. `panelkit.py`, `panels.py`, `build_part.py`: build each body panel as its own trimmed, smooth surface (cached per panel).
   `zebra.py` renders reflection stripes that show up any waviness in the paint.
3. `assemble.py` with `details.py`, `bars.py`, `cabin.py`: lamps, grille, wheels, brakes, mirrors, handles, exhausts, cabin.
4. `check.py`: fit against the scan and crossing parts. `final.py`: validate and export LOD0-3. `beauty.py`: renders.

All scripts take a work folder as first argument; it holds the scans and a `repo.txt` with the repo path.
Axes: 1 unit = 1 m, nose -Y, Z up, origin midway between the axles. FBX is 4 studs per metre.
