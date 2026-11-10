"""Builds the RoadFlare (burning fusee laid on the road) in the current scene.

A red flare stick lying on the road on a little wire stand, with a bright burning tip.
In game the tip gets a flickering PointLight and smoke (code, not mesh).
Front = -Y, up = +Z, origin = bottom centre. Objects:

  Stick (red paper tube)   Cap (black striker end)   Stand (wire)   Flame (glowing tip)

About 0.4 x 1.5 x 0.45 studs. Export: export("Abdur", "RoadFlare").
"""

import os
import sys

sys.dont_write_bytecode = True  # no __pycache__ in the repo
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bmesh  # noqa: E402

import abdur_blender as ab  # noqa: E402

COLORS = {
    "Stick": (0.8, 0.05, 0.04, 1.0),
    "Cap": (0.05, 0.05, 0.05, 1.0),
    "Stand": (0.55, 0.55, 0.58, 1.0),
    "Flame": (1.0, 0.25, 0.1, 1.0),
}

RADIUS = 0.13
Z = 0.25  # stick centre height (on its stand)


def build_stick():
    bm = bmesh.new()
    ab.add_cylinder(bm, (0.0, 0.05, Z), RADIUS, 1.1, axis="Y", segments=10)
    return ab.finish("Stick", bm, COLORS["Stick"], roughness=0.6)


def build_cap():
    bm = bmesh.new()
    ab.add_cylinder(bm, (0.0, 0.65, Z), RADIUS + 0.01, 0.12, axis="Y", segments=10)
    return ab.finish("Cap", bm, COLORS["Cap"], roughness=0.5)


def build_stand():
    bm = bmesh.new()
    for y in (-0.2, 0.4):
        ab.add_box(bm, (-0.18, y - 0.02, 0.0), (0.18, y + 0.02, Z - RADIUS + 0.02))
    return ab.finish("Stand", bm, COLORS["Stand"], roughness=0.3)


def build_flame():
    bm = bmesh.new()
    # Burning end: a short glowing cylinder plus a small cone of flame.
    ab.add_cylinder(bm, (0.0, -0.55, Z), RADIUS + 0.02, 0.12, axis="Y", segments=10)
    result = bmesh.ops.create_cone(bm, cap_ends=True, segments=8, radius1=0.12, radius2=0.0, depth=0.25)
    bmesh.ops.translate(bm, vec=(0.0, -0.62, Z + 0.15), verts=result["verts"])
    return ab.finish("Flame", bm, COLORS["Flame"], roughness=0.2)


def build():
    ab.clear_scene()
    return [build_stick(), build_cap(), build_stand(), build_flame()]


if __name__ == "__main__":
    print(ab.report(build()))
