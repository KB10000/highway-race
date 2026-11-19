"""Builds the ArmyTruck (7-star army pursuit unit) in the current Blender scene.

SUPERSEDED 2026-11-19: the exported model now comes from art/blender/Abdur/HeavyForces.py (kept for reference).

Same 7 x 15 footprint as the police cars so it fits the same collider: a military
utility truck with a flat-fronted cab, a canvas-covered cargo bed, big off-road tyres,
a brush guard and two amber beacons on the cab. Front = -Y, up = +Z, origin = bottom
centre. Objects:

  Body (olive cab + bed)   Canvas (tan cover)   Doors (lighter olive, for the ARMY livery)
  Glass   Wheels   Rims   LightLeft / LightRight (beacons)   PushBar (brush guard)
  Headlights   Taillights

Export: export("Abdur", "ArmyTruck").
"""

import os
import sys

sys.dont_write_bytecode = True  # no __pycache__ in the repo
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bmesh  # noqa: E402

import abdur_blender as ab  # noqa: E402

COLORS = {
    "Body": (0.16, 0.19, 0.09, 1.0),
    "Canvas": (0.33, 0.3, 0.19, 1.0),
    "Doors": (0.24, 0.27, 0.14, 1.0),
    "Glass": (0.04, 0.05, 0.05, 1.0),
    "Wheels": (0.02, 0.02, 0.02, 1.0),
    "Rims": (0.12, 0.14, 0.07, 1.0),
    "LightLeft": (1.0, 0.45, 0.02, 1.0),
    "LightRight": (1.0, 0.45, 0.02, 1.0),
    "PushBar": (0.05, 0.05, 0.05, 1.0),
    "Headlights": (1.0, 0.97, 0.85, 1.0),
    "Taillights": (0.75, 0.02, 0.02, 1.0),
}

HALF_WIDTH = 3.35
BODY_FRONT, BODY_REAR = -7.0, 7.3
CLEARANCE = 1.2
CAB_REAR = -1.4
CAB_TOP = 5.4
BED_TOP = 2.9
CANVAS_TOP = 6.0
WHEEL_RADIUS = 1.5
WHEEL_WIDTH = 1.25
WHEEL_X = 2.85
WHEEL_Y = 4.6


def build_body():
    bm = bmesh.new()
    # Cab (flat front, square) and the cargo bed floor + side boards.
    ab.add_box(bm, (-HALF_WIDTH, BODY_FRONT, CLEARANCE), (HALF_WIDTH, CAB_REAR, CAB_TOP))
    ab.add_box(bm, (-HALF_WIDTH, CAB_REAR + 0.1, CLEARANCE), (HALF_WIDTH, BODY_REAR, BED_TOP))
    ab.bevel_all(bm, 0.12, segments=1)
    # Front fenders over the wheels.
    for x in (-WHEEL_X, WHEEL_X):
        ab.add_box(bm, (x - 0.8, -WHEEL_Y - 1.6, 2.7), (x + 0.8, -WHEEL_Y + 1.6, 3.0))
    return ab.finish("Body", bm, COLORS["Body"], roughness=0.8)


def build_canvas():
    bm = bmesh.new()
    # Arched-looking cover: a box with a narrower top.
    ab.add_frustum(bm, (HALF_WIDTH - 0.1, CAB_REAR + 0.3, BODY_REAR - 0.1, BED_TOP), (2.9, CAB_REAR + 0.5, BODY_REAR - 0.3, CANVAS_TOP))
    return ab.finish("Canvas", bm, COLORS["Canvas"], roughness=0.95)


def build_glass():
    bm = bmesh.new()
    ab.add_box(bm, (-3.0, BODY_FRONT - 0.03, 3.6), (3.0, BODY_FRONT + 0.05, 4.9))
    for side in (-1, 1):
        xa, xb = sorted((side * (HALF_WIDTH - 0.02), side * (HALF_WIDTH + 0.04)))
        ab.add_box(bm, (xa, -6.2, 3.6), (xb, -3.4, 4.9))
    return ab.finish("Glass", bm, COLORS["Glass"], roughness=0.1)


def build_doors():
    bm = bmesh.new()
    for side in (-1, 1):
        xa, xb = sorted((side * (HALF_WIDTH - 0.02), side * (HALF_WIDTH + 0.06)))
        ab.add_box(bm, (xa, -6.4, 1.6), (xb, -1.8, 3.4))
    return ab.finish("Doors", bm, COLORS["Doors"], roughness=0.8)


def build_wheels():
    tyres, rims = bmesh.new(), bmesh.new()
    for x in (-WHEEL_X, WHEEL_X):
        for y in (-WHEEL_Y, WHEEL_Y):
            ab.add_cylinder(tyres, (x, y, WHEEL_RADIUS), WHEEL_RADIUS, WHEEL_WIDTH, segments=14)
            ab.add_cylinder(rims, (x, y, WHEEL_RADIUS), 0.8, WHEEL_WIDTH + 0.06, segments=8)
    return ab.finish("Wheels", tyres, COLORS["Wheels"], roughness=0.95), ab.finish("Rims", rims, COLORS["Rims"])


def build_lights():
    left, right = bmesh.new(), bmesh.new()
    ab.add_cylinder(left, (-2.4, -2.2, CAB_TOP + 0.3), 0.3, 0.6, axis="Z", segments=10)
    ab.add_cylinder(right, (2.4, -2.2, CAB_TOP + 0.3), 0.3, 0.6, axis="Z", segments=10)
    head, tail = bmesh.new(), bmesh.new()
    for side in (-1, 1):
        ab.add_cylinder(head, (side * 2.4, BODY_FRONT - 0.05, 2.6), 0.4, 0.2, axis="Y", segments=10)
        ta, tb = sorted((side * 2.6, side * 3.1))
        ab.add_box(tail, (ta, BODY_REAR - 0.1, 1.6), (tb, BODY_REAR + 0.04, 2.3))
    return (
        ab.finish("LightLeft", left, COLORS["LightLeft"]),
        ab.finish("LightRight", right, COLORS["LightRight"]),
        ab.finish("Headlights", head, COLORS["Headlights"]),
        ab.finish("Taillights", tail, COLORS["Taillights"]),
    )


def build_guard():
    bm = bmesh.new()
    front = -7.6
    ab.add_box(bm, (-3.1, front, 1.0), (3.1, front + 0.3, 1.4))
    ab.add_box(bm, (-2.6, front, 3.0), (2.6, front + 0.3, 3.3))
    for x in (-2.6, -0.9, 0.9, 2.6):
        ab.add_box(bm, (x - 0.15, front, 1.0), (x + 0.15, front + 0.3, 3.3))
    for x in (-2.6, 2.6):
        ab.add_box(bm, (x - 0.15, front, 1.1), (x + 0.15, BODY_FRONT + 0.05, 1.4))
    return ab.finish("PushBar", bm, COLORS["PushBar"])


def build():
    ab.clear_scene()
    return [
        build_body(),
        build_canvas(),
        build_glass(),
        build_doors(),
        *build_wheels(),
        *build_lights(),
        build_guard(),
    ]


if __name__ == "__main__":
    print(ab.report(build()))
