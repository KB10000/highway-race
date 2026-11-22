"""Builds the SwatVan (6-star SWAT pursuit unit) in the current Blender scene.

SUPERSEDED 2026-11-19: the exported model now comes from art/blender/Abdur/HeavyForces.py (kept for reference).

Same 7 x 15 footprint as PoliceCruiser / PoliceSUV so it fits the same collider: a tall
armoured box van with a short sloped nose, slit windows, a heavy ram plate, roof rails and
a compact light bar. Front = -Y, up = +Z, origin = bottom centre. Objects:

  Body (near-black)   Doors (dark grey panels for the SWAT livery)   Glass   Wheels   Rims
  LightLeft (red)   LightRight (blue)   PushBar (ram plate)   Headlights   Taillights

Export: export("Abdur", "SwatVan").
"""

import os
import sys

sys.dont_write_bytecode = True  # no __pycache__ in the repo
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bmesh  # noqa: E402

import abdur_blender as ab  # noqa: E402

COLORS = {
    "Body": (0.025, 0.03, 0.04, 1.0),
    "Doors": (0.12, 0.13, 0.15, 1.0),
    "Glass": (0.03, 0.04, 0.06, 1.0),
    "Wheels": (0.015, 0.015, 0.015, 1.0),
    "Rims": (0.18, 0.18, 0.2, 1.0),
    "LightLeft": (1.0, 0.04, 0.04, 1.0),
    "LightRight": (0.04, 0.15, 1.0, 1.0),
    "PushBar": (0.06, 0.06, 0.07, 1.0),
    "Headlights": (1.0, 0.97, 0.85, 1.0),
    "Taillights": (0.75, 0.02, 0.02, 1.0),
}

HALF_WIDTH = 3.35
BODY_FRONT, BODY_REAR = -7.0, 7.2
CLEARANCE = 0.9
NOSE_TOP = 3.1  # top of the short hood
ROOF_Z = 6.2
WHEEL_RADIUS = 1.35
WHEEL_WIDTH = 1.15
WHEEL_X = 2.9
WHEEL_Y = 4.7


def build_body():
    bm = bmesh.new()
    # Main box (cab + rear module), then cut the nose down to the hood line.
    shell = ab.add_box(bm, (-HALF_WIDTH, BODY_FRONT + 2.2, CLEARANCE), (HALF_WIDTH, BODY_REAR, ROOF_Z))
    nose = ab.add_box(bm, (-HALF_WIDTH + 0.1, BODY_FRONT, CLEARANCE), (HALF_WIDTH - 0.1, BODY_FRONT + 2.3, NOSE_TOP))
    for vert in nose:
        if vert.co.z > NOSE_TOP - 0.01 and vert.co.y < BODY_FRONT + 0.5:
            vert.co.z = NOSE_TOP - 0.35
    del shell
    ab.bevel_all(bm, 0.18, segments=1)
    # Roof rails and the light bar base.
    for x in (-2.9, 2.9):
        ab.add_box(bm, (x - 0.12, -3.5, ROOF_Z), (x + 0.12, 6.6, ROOF_Z + 0.3))
    ab.add_box(bm, (-2.2, -4.1, ROOF_Z), (2.2, -3.5, ROOF_Z + 0.12))
    return ab.finish("Body", bm, COLORS["Body"], roughness=0.55)


def build_glass():
    bm = bmesh.new()
    # Upright windscreen and narrow armoured side slits.
    ab.add_box(bm, (-2.9, BODY_FRONT + 2.15, 3.9), (2.9, BODY_FRONT + 2.25, 5.4))
    for side in (-1, 1):
        xa, xb = sorted((side * (HALF_WIDTH - 0.02), side * (HALF_WIDTH + 0.04)))
        ab.add_box(bm, (xa, -4.3, 4.3), (xb, -2.5, 5.1))
        ab.add_box(bm, (xa, 0.5, 4.6), (xb, 5.5, 5.0))
    return ab.finish("Glass", bm, COLORS["Glass"], roughness=0.1)


def build_doors():
    bm = bmesh.new()
    for side in (-1, 1):
        xa, xb = sorted((side * (HALF_WIDTH - 0.02), side * (HALF_WIDTH + 0.06)))
        ab.add_box(bm, (xa, -2.2, 1.6), (xb, 4.2, 4.1))
    return ab.finish("Doors", bm, COLORS["Doors"])


def build_wheels():
    tyres, rims = bmesh.new(), bmesh.new()
    for x in (-WHEEL_X, WHEEL_X):
        for y in (-WHEEL_Y, WHEEL_Y):
            ab.add_cylinder(tyres, (x, y, WHEEL_RADIUS), WHEEL_RADIUS, WHEEL_WIDTH)
            ab.add_cylinder(rims, (x, y, WHEEL_RADIUS), 0.75, WHEEL_WIDTH + 0.06, segments=10)
    return ab.finish("Wheels", tyres, COLORS["Wheels"]), ab.finish("Rims", rims, COLORS["Rims"], roughness=0.3)


def build_lights():
    left, right = bmesh.new(), bmesh.new()
    z0, z1 = ROOF_Z + 0.12, ROOF_Z + 0.45
    ab.add_box(left, (-2.1, -4.05, z0), (-0.05, -3.55, z1))
    ab.add_box(right, (0.05, -4.05, z0), (2.1, -3.55, z1))
    head, tail = bmesh.new(), bmesh.new()
    for side in (-1, 1):
        xa, xb = sorted((side * 1.9, side * 3.0))
        ab.add_box(head, (xa, BODY_FRONT - 0.04, 2.1), (xb, BODY_FRONT + 0.1, 2.5))
        ta, tb = sorted((side * 2.7, side * 3.2))
        ab.add_box(tail, (ta, BODY_REAR - 0.1, 1.5), (tb, BODY_REAR + 0.04, 3.2))
    return (
        ab.finish("LightLeft", left, COLORS["LightLeft"]),
        ab.finish("LightRight", right, COLORS["LightRight"]),
        ab.finish("Headlights", head, COLORS["Headlights"]),
        ab.finish("Taillights", tail, COLORS["Taillights"]),
    )


def build_ram():
    bm = bmesh.new()
    front = -7.6
    ab.add_box(bm, (-3.2, front, 0.8), (3.2, front + 0.45, 2.0))  # ram plate
    for x in (-2.2, 2.2):
        ab.add_box(bm, (x - 0.22, front, 0.8), (x + 0.22, BODY_FRONT + 0.05, 1.9))
    return ab.finish("PushBar", bm, COLORS["PushBar"])


def build():
    ab.clear_scene()
    return [build_body(), build_glass(), build_doors(), *build_wheels(), *build_lights(), build_ram()]


if __name__ == "__main__":
    print(ab.report(build()))
