"""Highway roadwork props (Blender 5.x), original designs, for Server/ConstructionZones.

Each piece is its own FBX in art/export/Nafis (import to Assets/Nafis/Roadwork/<Name>):
  TrafficCone     orange cone with two reflective white bands on a black square base
  TrafficBarrel   orange/white striped drum barrel on a black rubber base
  RoadWorkSign    orange diamond on an A-frame stand (the "ROAD WORK" text is a
                  SurfaceGui added in Studio, so it stays sharp)
  ArrowBoard      small trailer with a black board of amber lamps in an arrow shape

Conventions (docs/art-pipeline.md): 1 unit = 1 stud, up = +Z, origin at ground level.
Signs face -Y (toward oncoming traffic).

Run headless:
    blender --background --python tools/blender/roadwork.py -- TrafficCone
(no name = all four)
"""

import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
_fs = {"__name__": "fuelstation", "__file__": os.path.join(HERE, "fuelstation.py")}
exec(compile(open(_fs["__file__"], encoding="utf-8").read(), _fs["__file__"], "exec"), _fs)
clear_scene, material, box, cylinder, make = (
    _fs["clear_scene"],
    _fs["material"],
    _fs["box"],
    _fs["cylinder"],
    _fs["make"],
)

import bmesh  # noqa: E402


def mats():
    return {
        "orange": material("SafetyOrange", (1.0, 0.32, 0.02), rough=0.55),
        "white": material("Reflective", (0.95, 0.95, 0.92), rough=0.25),
        "black": material("Rubber", (0.04, 0.04, 0.045), rough=0.9),
        "metal": material("Galvanized", (0.6, 0.62, 0.64), metallic=0.8, rough=0.4),
        "amber": material("AmberLamp", (1.0, 0.65, 0.1), emission=5.0),
        "yellow": material("TrailerYellow", (0.95, 0.75, 0.05), rough=0.5),
    }


def cone_ring(bm, r_bottom, r_top, z0, z1, segments=20):
    geom = bmesh.ops.create_cone(
        bm, cap_ends=True, segments=segments, radius1=r_bottom, radius2=r_top, depth=z1 - z0
    )
    bmesh.ops.translate(bm, vec=(0, 0, (z0 + z1) / 2), verts=geom["verts"])


def traffic_cone(m):
    make("Base", lambda bm: box(bm, (2.2, 2.2, 0.25), (0, 0, 0.125)), m["black"], 0.05)
    # Body tapers from r=0.85 at z=0.25 to r=0.12 at z=3.6; bands cut out as white rings.
    height, r0, r1, z_base = 3.35, 0.85, 0.12, 0.25

    def radius(z):
        return r0 + (r1 - r0) * (z - z_base) / height

    bands = [(1.55, 1.95), (2.45, 2.75)]
    orange_spans, z = [], z_base
    for b0, b1 in bands:
        orange_spans.append((z, b0))
        z = b1
    orange_spans.append((z, z_base + height))
    make(
        "Body",
        lambda bm: [cone_ring(bm, radius(a) , radius(b), a, b) for a, b in orange_spans],
        m["orange"],
        0,
    )
    make(
        "Bands",
        lambda bm: [cone_ring(bm, radius(a) + 0.01, radius(b) + 0.01, a, b) for a, b in bands],
        m["white"],
        0,
    )


def traffic_barrel(m):
    make("Base", lambda bm: cylinder(bm, 1.45, 0.35, (0, 0, 0.175), 24), m["black"], 0.04)
    stripes = [(0.35, 0.95), (0.95, 1.5), (1.5, 2.05), (2.05, 2.6), (2.6, 3.15)]
    make(
        "Orange",
        lambda bm: [cylinder(bm, 1.15, b - a, (0, 0, (a + b) / 2), 24) for i, (a, b) in enumerate(stripes) if i % 2 == 0],
        m["orange"],
        0,
    )
    make(
        "White",
        lambda bm: [cylinder(bm, 1.15, b - a, (0, 0, (a + b) / 2), 24) for i, (a, b) in enumerate(stripes) if i % 2 == 1],
        m["white"],
        0,
    )
    make("Lid", lambda bm: cylinder(bm, 1.0, 0.2, (0, 0, 3.25), 24), m["orange"], 0.04)


def road_work_sign(m):
    def diamond(bm):
        box(bm, (3.4, 0.12, 3.4), (0, 0, 0))
        bmesh.ops.rotate(
            bm, verts=bm.verts[:], cent=(0, 0, 0), matrix=__import__("mathutils").Matrix.Rotation(math.radians(45), 3, "Y")
        )
        bmesh.ops.translate(bm, vec=(0, -0.2, 5.4), verts=bm.verts[:])

    make("Panel", diamond, m["orange"], 0.03)

    def frame(bm):
        for x in (-1.3, 1.3):
            box(bm, (0.15, 0.15, 4.6), (x, 0.35, 2.3))
            box(bm, (0.15, 0.15, 4.4), (x, 1.4, 2.1))
        box(bm, (2.75, 0.12, 0.12), (0, 0.35, 0.6))
        box(bm, (2.75, 0.12, 0.12), (0, 1.4, 0.5))
        box(bm, (2.75, 1.2, 0.1), (0, 0.85, 4.5))

    make("Frame", frame, m["metal"], 0.02)


def arrow_board(m):
    make("Trailer", lambda bm: (box(bm, (5, 3.4, 0.6), (0, 0.6, 1.6)), box(bm, (0.4, 3, 0.3), (0, -2.4, 1.5))), m["yellow"], 0.05)

    def wheels(bm):
        for x in (-2.7, 2.7):
            cylinder(bm, 0.9, 0.5, (0, 0, 0), 16)
            bmesh.ops.rotate(
                bm,
                verts=bm.verts[-34:],
                cent=(0, 0, 0),
                matrix=__import__("mathutils").Matrix.Rotation(math.radians(90), 3, "Y"),
            )
            bmesh.ops.translate(bm, vec=(x, 0.6, 0.9), verts=bm.verts[-34:])

    make("Wheels", wheels, m["black"], 0)
    make("Mast", lambda bm: box(bm, (0.4, 0.4, 4.5), (0, 1.0, 4.1)), m["metal"], 0.03)
    make("Board", lambda bm: box(bm, (6.5, 0.3, 3.2), (0, 0.8, 7.4)), m["black"], 0.04)

    # Amber lamps in a left-pointing arrow as seen by drivers (keep left, off the shoulder).
    lamps = []
    for x in range(-5, 3):
        lamps.append((x * 0.42, 0))
    for i in range(1, 4):
        lamps.append((0.84 - i * 0.42, i * 0.42))
        lamps.append((0.84 - i * 0.42, -i * 0.42))

    face_y = __import__("mathutils").Matrix.Rotation(math.radians(90), 3, "X")

    def lamp_discs(bm):
        for lx, lz in lamps:
            geom = bmesh.ops.create_cone(bm, cap_ends=True, segments=10, radius1=0.15, radius2=0.15, depth=0.1)
            # Cylinders are Z-up: turn each disc to face -Y, then place it on the board.
            bmesh.ops.rotate(bm, verts=geom["verts"], cent=(0, 0, 0), matrix=face_y)
            bmesh.ops.translate(bm, vec=(-lx, 0.6, 7.4 + lz), verts=geom["verts"])

    make("Lamps", lamp_discs, m["amber"], 0)


BUILDERS = {
    "TrafficCone": traffic_cone,
    "TrafficBarrel": traffic_barrel,
    "RoadWorkSign": road_work_sign,
    "ArrowBoard": arrow_board,
}


def build(name):
    clear_scene()
    BUILDERS[name](mats())
    import bpy

    return {"objects": [o.name for o in bpy.context.scene.objects if o.type == "MESH"]}


def build_and_export(name):
    result = build(name)
    export_path = os.path.join(HERE, "export_fbx.py")
    ns = {"__name__": "export_fbx", "__file__": export_path}
    exec(compile(open(export_path, encoding="utf-8").read(), export_path, "exec"), ns)
    result["export"] = ns["export"]("Nafis", name)
    return result


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    for n in args or list(BUILDERS):
        print("ROADWORK", n, build_and_export(n))
