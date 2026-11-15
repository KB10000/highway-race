"""Interior floor shells for the enterable city buildings (task 5 step 4c, docs/plan-task5-city.md).
Original design. Every building outside the hero towers shares these shells: walking through
a building's door takes you into a stack of them (Server/Interiors), and Client/TowerInterior
furnishes each floor from Shared/FloorThemes.

Two models, both in the FloorThemes frame (1 unit = 1 stud, up = +Z, front = -Y = the windows /
entrance side, origin = floor centre at slab top):
  InteriorFloor  88 x 68 floor, 14 storey: carpet, ceiling with light panels, three walls,
                 a full-height window wall at the front, the elevator core at the back
                 (x -15..15, y 24..34) with two lit door sets facing the floor
  InteriorLobby  the same with marble, a double-height look (taller window band) and a glass
                 entrance in the middle of the window wall (gap x -6..6)
Every object is named "<Shell>__<Material>"; after import group them into
Assets/Nafis/InteriorShells/<Shell> (pivot = floor centre, slab top).

Run headless:
    blender --background --factory-startup --python tools/blender/interiorshell.py
"""

import os

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
path = os.path.join(HERE, "propkit.py")
kit = {"__name__": "propkit", "__file__": path}
exec(compile(open(path, encoding="utf-8").read(), path, "exec"), kit)
kit["COLORS"].update(
    {
        "Carpet": ((0.18, 0.19, 0.22), 0.0, 0.95, 0.0),
        "Ceiling": ((0.82, 0.82, 0.8), 0.0, 0.8, 0.0),
        "Wall": ((0.72, 0.7, 0.66), 0.0, 0.85, 0.0),
        "Panel": ((1.0, 0.97, 0.9), 0.0, 0.3, 4.0),
        "Window": ((0.25, 0.35, 0.45), 0.2, 0.05, 0.25),
        "Mullion": ((0.15, 0.16, 0.18), 0.8, 0.35, 0.0),
        "Steel": ((0.7, 0.72, 0.75), 1.0, 0.2, 0.0),
    }
)
Prop = kit["Prop"]

W, D, H = 88.0, 68.0, 14.0
SLAB = 0.6
CORE = (-15.0, 15.0, 24.0, 34.0)  # x0, x1, y0, y1


def shell(p, lobby):
    hw, hd = W / 2, D / 2
    floor = "Marble" if lobby else "Carpet"
    p.box(floor, (W, D, SLAB), (0, 0, -SLAB / 2))
    p.box("Ceiling", (W, D, 0.5), (0, 0, H - 0.25))
    # Light panels on a 13 x 11 grid, skipping the core.
    for ix in range(-3, 4):
        for iy in range(-2, 3):
            x, y = ix * 12.0, iy * 12.0
            if CORE[0] - 3 < x < CORE[1] + 3 and y > CORE[2] - 3:
                continue
            p.box("Panel", (5.0, 2.0, 0.1), (x, y, H - 0.55))
    # Side and back walls.
    p.box("Wall", (0.6, D, H), (-hw - 0.3, 0, H / 2))
    p.box("Wall", (0.6, D, H), (hw + 0.3, 0, H / 2))
    p.box("Wall", (W + 1.2, 0.6, H), (0, hd + 0.3, H / 2))
    # Window wall at the front: sill, glass, head, mullions every 8 studs.
    sill, head = (0.0, H) if lobby else (2.2, H - 1.2)
    if sill > 0:
        p.box("Wall", (W + 1.2, 0.6, sill), (0, -hd - 0.3, sill / 2))
    if head < H:
        p.box("Wall", (W + 1.2, 0.6, H - head), (0, -hd - 0.3, (H + head) / 2))
    gap = 6.0 if lobby else 0.0
    for x0, x1 in ((-hw, -gap), (gap, hw)) if lobby else ((-hw, hw),):
        p.box("Window", (x1 - x0, 0.2, head - sill), ((x0 + x1) / 2, -hd - 0.3, (sill + head) / 2))
    x = -hw
    while x <= hw + 0.01:
        if not (lobby and -gap - 0.1 < x < gap + 0.1):
            p.box("Mullion", (0.35, 0.5, head - sill), (x, -hd - 0.3, (sill + head) / 2))
        x += 8.0
    if lobby:
        # Entrance: steel frame round the gap, a lit canopy strip above it.
        for sx in (-1, 1):
            p.box("Steel", (0.5, 0.8, 11.0), (sx * gap, -hd - 0.3, 5.5))
        p.box("Steel", (gap * 2 + 0.5, 0.8, 0.6), (0, -hd - 0.3, 11.2))
        p.box("Panel", (gap * 2, 0.3, 0.2), (0, -hd - 0.8, 10.8))
    # Elevator core: walls round it, two door sets on its front face (facing -Y).
    x0, x1, y0, y1 = CORE
    p.box("Wall", (x1 - x0, y1 - y0, H), ((x0 + x1) / 2, (y0 + y1) / 2, H / 2))
    for dx in (-7.0, 7.0):
        p.box("Steel", (4.4, 0.25, 9.0), (dx - 2.25, y0 - 0.12, 4.5))
        p.box("Steel", (4.4, 0.25, 9.0), (dx + 2.25, y0 - 0.12, 4.5))
        p.box("Mullion", (9.6, 0.3, 0.6), (dx, y0 - 0.15, 9.3))
        p.box("Panel", (1.2, 0.2, 0.4), (dx, y0 - 0.3, 10.0))  # floor indicator
    p.box("Black", (0.5, 0.2, 1.0), (0, y0 - 0.2, 4.2))  # call buttons


def preview():
    """Workbench render from inside each shell, looking at the core: art/preview/interiorshells/."""
    import math

    out = os.path.join(HERE, "..", "..", "art", "preview", "interiorshells")
    os.makedirs(out, exist_ok=True)
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "MATERIAL"
    scene.render.resolution_x, scene.render.resolution_y = 1280, 720
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    scene.collection.objects.link(cam)
    scene.camera = cam
    cam.data.lens = 16
    for slot, name in enumerate(("InteriorFloor", "InteriorLobby")):
        for view, (loc, rot) in {
            "core": ((slot * 120.0 - 20, -30, 6), (math.radians(88), 0, math.radians(-20))),
            "windows": ((slot * 120.0 + 20, 28, 6), (math.radians(88), 0, math.radians(160))),
        }.items():
            cam.location = loc
            cam.rotation_euler = rot
            scene.render.filepath = os.path.join(out, f"{name}_{view}.png")
            bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(cam, do_unlink=True)


def build_all():
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for slot, (name, lobby) in enumerate((("InteriorFloor", False), ("InteriorLobby", True))):
        p = Prop(name, 0)
        p.ox = slot * 120.0
        shell(p, lobby)
        p.link()
    path = os.path.join(HERE, "export_fbx.py")
    ns = {"__name__": "export_fbx", "__file__": path}
    exec(compile(open(path, encoding="utf-8").read(), path, "exec"), ns)
    e = ns["export"]("Nafis", "InteriorShells")
    preview()
    return {"objects": len(e["triangles"]), "tris": sum(e["triangles"].values()), "over": e["over_limit"]}


if __name__ == "__main__":
    print("SHELLS", build_all())
