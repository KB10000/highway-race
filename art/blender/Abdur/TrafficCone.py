"""Builds the TrafficCone (roadblock / spike-strip warning cone) in the current scene.

A 28-inch style highway cone: square black rubber base, orange cone, two white
reflective bands. Front = -Y, up = +Z, origin = bottom centre. Objects:

  Base (black)   Cone (orange)   Bands (white reflective)

About 1.3 x 1.3 x 2.4 studs. Export: export("Abdur", "TrafficCone").
"""

import os
import sys

sys.dont_write_bytecode = True  # no __pycache__ in the repo
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bmesh  # noqa: E402

import abdur_blender as ab  # noqa: E402

COLORS = {
    "Base": (0.02, 0.02, 0.02, 1.0),
    "Cone": (1.0, 0.33, 0.02, 1.0),
    "Bands": (0.95, 0.95, 0.95, 1.0),
}

BASE = 0.65  # half width of the square base
HEIGHT = 2.4


def cone_radius(z: float) -> float:
    """Cone radius at height z (from the top of the base to the tip)."""
    return 0.5 - 0.43 * (z - 0.15) / (HEIGHT - 0.15)


def frustum(bm, z0, z1, segments=16):
    result = bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        segments=segments,
        radius1=cone_radius(z0),
        radius2=cone_radius(z1),
        depth=z1 - z0,
    )
    bmesh.ops.translate(bm, vec=(0.0, 0.0, (z0 + z1) / 2), verts=result["verts"])


def build_base():
    bm = bmesh.new()
    ab.add_box(bm, (-BASE, -BASE, 0.0), (BASE, BASE, 0.15))
    ab.bevel_all(bm, 0.08, segments=1)
    return ab.finish("Base", bm, COLORS["Base"], roughness=0.8)


def build_cone():
    bm = bmesh.new()
    # Orange sections between and around the two bands.
    for z0, z1 in ((0.15, 0.95), (1.25, 1.55), (1.8, HEIGHT)):
        frustum(bm, z0, z1)
    return ab.finish("Cone", bm, COLORS["Cone"], roughness=0.5)


def build_bands():
    bm = bmesh.new()
    for z0, z1 in ((0.95, 1.25), (1.55, 1.8)):
        frustum(bm, z0, z1)
    return ab.finish("Bands", bm, COLORS["Bands"], roughness=0.15)


def build():
    ab.clear_scene()
    return [build_base(), build_cone(), build_bands()]


if __name__ == "__main__":
    print(ab.report(build()))
