"""Builds the Sawhorse roadblock barricade in the current Blender scene.

A two-board A-frame barricade: white boards with orange diagonal stripes on both faces,
steel legs splayed front-to-back, and an amber warning lamp on the top-left corner.
The boards face -Y (towards oncoming players when placed facing them). Objects:

  Boards (white)   Stripes (orange)   Legs (grey steel)   Lamp (amber)

About 6 wide, 1.8 deep, 3.4 tall; origin at the bottom centre.
Export: tools/blender/export_fbx.py -> export("Abdur", "Sawhorse").
"""

import os
import sys

sys.dont_write_bytecode = True  # no __pycache__ in the repo
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bmesh  # noqa: E402

import abdur_blender as ab  # noqa: E402

COLORS = {
    "Boards": (0.92, 0.92, 0.9, 1.0),
    "Stripes": (1.0, 0.32, 0.02, 1.0),
    "Legs": (0.35, 0.36, 0.38, 1.0),
    "Lamp": (1.0, 0.62, 0.05, 1.0),
}

HALF_WIDTH = 3.0
BOARD_DEPTH = 0.12  # half thickness in Y
BOARDS = [(1.35, 1.95), (2.35, 2.95)]  # (z bottom, z top)
LEG_X = 2.4
LEG_SPREAD = 0.9  # foot offset in Y from the centre
STRIPE_WIDTH = 0.45
STRIPE_STARTS = [-2.85, -1.65, -0.45, 0.75, 1.95]


def build_boards():
    bm = bmesh.new()
    for z0, z1 in BOARDS:
        ab.add_box(bm, (-HALF_WIDTH, -BOARD_DEPTH, z0), (HALF_WIDTH, BOARD_DEPTH, z1))
    return ab.finish("Boards", bm, COLORS["Boards"])


def build_stripes():
    """Diagonal (45 degree) orange bands on both faces of both boards."""
    bm = bmesh.new()
    for z0, z1 in BOARDS:
        rise = z1 - z0
        for x0 in STRIPE_STARTS:
            profile = [
                (x0, z0),
                (x0 + STRIPE_WIDTH, z0),
                (min(x0 + STRIPE_WIDTH + rise, HALF_WIDTH), z1),
                (min(x0 + rise, HALF_WIDTH), z1),
            ]
            ab.add_prism_y(bm, profile, -BOARD_DEPTH - 0.03, -BOARD_DEPTH)  # front face
            ab.add_prism_y(bm, profile, BOARD_DEPTH, BOARD_DEPTH + 0.03)  # back face
    return ab.finish("Stripes", bm, COLORS["Stripes"])


def build_legs():
    bm = bmesh.new()
    top = BOARDS[-1][1] + 0.05
    for x in (-LEG_X, LEG_X):
        for side in (-1, 1):
            verts = ab.add_box(bm, (x - 0.1, -0.09, 0.0), (x + 0.1, 0.09, top))
            for vert in verts:
                if vert.co.z < 0.01:
                    vert.co.y += side * LEG_SPREAD  # splay the foot out
        # Cross brace between each pair of legs, just above the ground.
        ab.add_box(bm, (x - 0.08, -LEG_SPREAD * 0.75, 0.55), (x + 0.08, LEG_SPREAD * 0.75, 0.7))
    return ab.finish("Legs", bm, COLORS["Legs"], roughness=0.35)


def build_lamp():
    bm = bmesh.new()
    top = BOARDS[-1][1]
    ab.add_box(bm, (-LEG_X - 0.08, -0.08, top), (-LEG_X + 0.08, 0.08, top + 0.15))
    ab.add_cylinder(bm, (-LEG_X, 0.0, top + 0.32), 0.24, 0.34, axis="Z", segments=12)
    return ab.finish("Lamp", bm, COLORS["Lamp"])


def build():
    ab.clear_scene()
    return [build_boards(), build_stripes(), build_legs(), build_lamp()]


if __name__ == "__main__":
    print(ab.report(build()))
