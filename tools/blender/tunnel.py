"""Highway tunnel kit (Blender 5.x), original design, for Server/Tunnel.

Each piece is its own FBX in art/export/Nafis (import to Assets/Nafis/Tunnel/<Name>):
  TunnelSegment   one 100-stud bore over one carriageway: concrete walls and a flat
                  ceiling with chamfered corners, a pale tiled band on the lower walls,
                  two continuous light strips, jet fans every segment, a kerb walkway
  TunnelPortal    the concrete entrance facade for one bore, with a recessed header band
                  (the name sign is a SurfaceGui added at runtime)

Conventions (docs/art-pipeline.md): 1 unit = 1 stud, up = +Z, origin at road level.
The bore runs along Y (segment spans Y = -50..50) and is centred on X = 0.
Inner width 84 (X = -42..42, room for 4 lanes + both shoulders), clear height 24.

Run headless:
    blender --background --python tools/blender/tunnel.py
"""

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

HALF, HEIGHT, LENGTH, WALL = 42, 24, 100, 3


def mats():
    return {
        "concrete": material("Concrete", (0.42, 0.42, 0.4), rough=0.9),
        "tile": material("Tile", (0.82, 0.82, 0.78), rough=0.35),
        "light": material("LightStrip", (1.0, 0.92, 0.75), emission=6.0),
        "metal": material("FanMetal", (0.35, 0.37, 0.4), metallic=0.8, rough=0.4),
        "kerb": material("Kerb", (0.6, 0.6, 0.58), rough=0.8),
        "header": material("Header", (0.12, 0.13, 0.15), rough=0.6),
    }


def segment(m):
    def shell(bm):
        # Side walls.
        for side in (-1, 1):
            box(bm, (WALL, LENGTH, HEIGHT + WALL), (side * (HALF + WALL / 2), 0, (HEIGHT + WALL) / 2))
        # Ceiling slab.
        box(bm, (2 * HALF + 2 * WALL, LENGTH, WALL), (0, 0, HEIGHT + WALL / 2))
        # Chamfers where the ceiling meets the walls (a long wedge approximated by steps).
        for side in (-1, 1):
            for i in range(3):
                size = 3 - i
                box(bm, (size, LENGTH, size), (side * (HALF - size / 2), 0, HEIGHT - size / 2 - i * 0.2))

    make("Shell", shell, m["concrete"], 0)
    make(
        "Tiles",
        lambda bm: [box(bm, (0.3, LENGTH, 9), (side * (HALF - 0.15), 0, 5.5)) for side in (-1, 1)],
        m["tile"],
        0,
    )
    make(
        "Lights",
        lambda bm: [box(bm, (1.2, LENGTH, 0.4), (x, 0, HEIGHT - 0.2)) for x in (-14, 14)],
        m["light"],
        0,
    )
    make(
        "Walkway",
        lambda bm: [box(bm, (3, LENGTH, 1.2), (side * (HALF - 1.5), 0, 0.6)) for side in (-1, 1)],
        m["kerb"],
        0.05,
    )

    def fans(bm):
        for x in (-6, 6):
            cylinder(bm, 1.6, 7, (0, 0, 0), 16)
            import bmesh
            import math

            import mathutils

            verts = bm.verts[-34:]
            bmesh.ops.rotate(bm, verts=verts, cent=(0, 0, 0), matrix=mathutils.Matrix.Rotation(math.radians(90), 3, "X"))
            bmesh.ops.translate(bm, vec=(x, 0, HEIGHT - 2.4), verts=verts)
            box(bm, (0.4, 0.4, 0.8), (x, -2, HEIGHT - 0.6))
            box(bm, (0.4, 0.4, 0.8), (x, 2, HEIGHT - 0.6))

    make("Fans", fans, m["metal"], 0)


def portal(m):
    def facade(bm):
        # A thick frame around the bore opening, standing at Y = 0, facing -Y.
        box(bm, (2 * HALF + 16, 4, 8), (0, 0, HEIGHT + 4))  # lintel
        for side in (-1, 1):
            box(bm, (8, 4, HEIGHT), (side * (HALF + 4), 0, HEIGHT / 2))  # piers
        # Wing walls stepping down and back, holding the hillside.
        for side in (-1, 1):
            for i in range(3):
                box(bm, (8, 4, HEIGHT + 8 - i * 7), (side * (HALF + 12 + i * 8), 2 + i * 3, (HEIGHT + 8 - i * 7) / 2))

    make("Facade", facade, m["concrete"], 0.1)
    make("HeaderBand", lambda bm: box(bm, (40, 0.5, 4), (0, -2.1, HEIGHT + 4)), m["header"], 0.02)


BUILDERS = {"TunnelSegment": segment, "TunnelPortal": portal}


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
        print("TUNNEL", n, build_and_export(n))
