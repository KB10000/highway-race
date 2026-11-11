"""Highway roadside kit (Blender 5.x), original designs, for Server/Roadside.

Each piece is its own FBX in art/export/Nafis (import to Assets/Nafis/Roadside/<Name>):
  SignGantry   steel truss spanning one carriageway (posts at X = +-42) carrying two
               green sign panels ("SignLeft", "SignRight": text is a SurfaceGui added at
               runtime) with small lamp hoods above them
  Billboard    a roadside billboard on a single steel pole with a catwalk and three
               lamp arms; the face ("Face") gets an ad SurfaceGui at runtime
  Overpass     a concrete road bridge crossing the whole highway (both carriageways,
               X = -130..50 when placed with its origin at the median): deck, parapets,
               two piers in the median and the verges, abutments at the ends

Conventions (docs/art-pipeline.md): 1 unit = 1 stud, up = +Z, origin at road level.
Signs / faces point -Y (toward oncoming traffic). The gantry and overpass span X.

Run headless:
    blender --background --python tools/blender/roadside.py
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


def mats():
    return {
        "steel": material("Steel", (0.55, 0.57, 0.6), metallic=0.85, rough=0.35),
        "green": material("SignGreen", (0.02, 0.32, 0.16), rough=0.4),
        "white": material("SignBorder", (0.95, 0.95, 0.95), rough=0.3),
        "lamp": material("Lamp", (1.0, 0.95, 0.85), emission=4.0),
        "concrete": material("Concrete", (0.5, 0.5, 0.48), rough=0.9),
        "dark": material("BillboardBack", (0.08, 0.08, 0.09), rough=0.6),
        "face": material("BillboardFace", (0.9, 0.9, 0.9), rough=0.5),
        "rail": material("Rail", (0.7, 0.72, 0.74), metallic=0.7, rough=0.4),
    }


def gantry(m):
    span, height = 42, 22

    def frame(bm):
        for x in (-span, span):
            box(bm, (1.4, 1.4, height + 4), (x, 0, (height + 4) / 2))  # posts
            box(bm, (3, 3, 0.6), (x, 0, 0.3))  # base plates
        # Box truss: four chords with diagonals.
        for y in (-1.2, 1.2):
            for z in (height, height + 3):
                box(bm, (2 * span + 1.4, 0.35, 0.35), (0, y, z))
        n = 16
        for i in range(n + 1):
            x = -span + i * (2 * span / n)
            box(bm, (0.25, 2.4, 0.25), (x, 0, height))
            box(bm, (0.25, 2.4, 0.25), (x, 0, height + 3))
            box(bm, (0.25, 0.25, 3), (x, -1.2, height + 1.5))
            box(bm, (0.25, 0.25, 3), (x, 1.2, height + 1.5))

    make("Frame", frame, m["steel"], 0)
    for name, x in (("SignLeft", -18), ("SignRight", 18)):
        make(name, lambda bm, x=x: box(bm, (30, 0.4, 9), (x, -1.8, height - 3)), m["green"], 0.05)
        make(name + "Border", lambda bm, x=x: box(bm, (30.6, 0.3, 9.6), (x, -1.6, height - 3)), m["white"], 0.05)
    make(
        "Lamps",
        lambda bm: [box(bm, (2, 1.2, 0.4), (x, -3.2, height + 1.7)) for x in (-28, -18, -8, 8, 18, 28)],
        m["lamp"],
        0,
    )


def billboard(m):
    make("Pole", lambda bm: cylinder(bm, 1.3, 30, (0, 0, 15), 18), m["steel"], 0)
    make("Back", lambda bm: box(bm, (40, 2, 14), (0, 0.6, 37)), m["dark"], 0.05)
    make("Face", lambda bm: box(bm, (39, 0.3, 13), (0, -0.55, 37)), m["face"], 0)

    def catwalk(bm):
        box(bm, (40, 3, 0.3), (0, -2, 29.6))
        box(bm, (40, 0.15, 0.15), (0, -3.4, 31))
        for x in range(-20, 21, 5):
            box(bm, (0.15, 0.15, 1.4), (x, -3.4, 30.3))

    make("Catwalk", catwalk, m["rail"], 0)

    def arms(bm):
        for x in (-13, 0, 13):
            box(bm, (0.3, 4, 0.3), (x, -2.5, 44.5))

    make("LampArms", arms, m["steel"], 0)
    make("Lamps", lambda bm: [box(bm, (1.6, 1, 0.5), (x, -4.4, 44.3)) for x in (-13, 0, 13)], m["lamp"], 0)


def overpass(m):
    # Placed with the origin at lateral -41 (the median between carriageways) it spans
    # both: -90..90 here covers -131..49 there. Clearance 26 over the road.
    half, clear, width = 92, 26, 28

    def deck(bm):
        box(bm, (2 * half, width, 3), (0, 0, clear + 1.5))
        # Girders under the deck.
        for y in (-10, 0, 10):
            box(bm, (2 * half, 2, 2.5), (y * 0 + 0, y, clear - 1.2))

    make("Deck", deck, m["concrete"], 0.1)

    def supports(bm):
        for x in (0, -half + 4, half - 4):
            box(bm, (4, width - 4, clear - 2.5), (x, 0, (clear - 2.5) / 2))  # piers / abutment walls
            box(bm, (6, width, 2), (x, 0, clear - 3.5))  # pier caps

    make("Supports", supports, m["concrete"], 0.08)

    def parapets(bm):
        for y in (-width / 2 + 0.6, width / 2 - 0.6):
            box(bm, (2 * half, 1.2, 3.5), (0, y, clear + 4.75))

    make("Parapets", parapets, m["concrete"], 0.05)
    make(
        "Railing",
        lambda bm: [box(bm, (2 * half, 0.3, 0.3), (0, y, clear + 7)) for y in (-width / 2 + 0.6, width / 2 - 0.6)],
        m["rail"],
        0,
    )
    _ = math


BUILDERS = {"SignGantry": gantry, "Billboard": billboard, "Overpass": overpass}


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
        print("ROADSIDE", n, build_and_export(n))
