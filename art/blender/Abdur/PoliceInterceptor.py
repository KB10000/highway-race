"""Builds the PoliceInterceptor (5-star pursuit car) in the current Blender scene.

Same footprint as PoliceCruiser (7 wide, 15 long) so it fits the same collider, but
sleeker: lower body, raked cabin set back, low-profile light bar, rear wing and a
single-bar push bumper. Objects (one MeshPart each):

  Body (black, roof, wing)   Stripe (side flash)   Glass   Wheels   Rims
  LightLeft (red)   LightRight (blue)   PushBar   Headlights   Taillights

Export: tools/blender/export_fbx.py -> export("Abdur", "PoliceInterceptor").
"""

import os
import sys

sys.dont_write_bytecode = True  # no __pycache__ in the repo
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bmesh  # noqa: E402

import abdur_blender as ab  # noqa: E402

COLORS = {
    "Body": (0.012, 0.012, 0.016, 1.0),
    "Stripe": (0.2, 0.45, 1.0, 1.0),
    "Glass": (0.03, 0.05, 0.08, 1.0),
    "Wheels": (0.015, 0.015, 0.015, 1.0),
    "Rims": (0.12, 0.12, 0.13, 1.0),
    "LightLeft": (1.0, 0.04, 0.04, 1.0),
    "LightRight": (0.04, 0.15, 1.0, 1.0),
    "PushBar": (0.06, 0.06, 0.07, 1.0),
    "Headlights": (0.92, 0.95, 1.0, 1.0),
    "Taillights": (0.8, 0.02, 0.02, 1.0),
}

HALF_WIDTH = 3.3
BODY_FRONT, BODY_REAR = -7.3, 7.42
CLEARANCE = 0.45
BODY_TOP = 2.2
HOOD_TOP, TRUNK_TOP = 1.95, 2.1
ROOF_Z = 3.35
WHEEL_RADIUS = 1.1
WHEEL_WIDTH = 1.05
WHEEL_X = 2.945  # rim caps (width + 0.06) end at 3.5
WHEEL_Y = 4.7


def build_body():
    bm = bmesh.new()
    shell = ab.add_box(bm, (-HALF_WIDTH, BODY_FRONT, CLEARANCE), (HALF_WIDTH, BODY_REAR, BODY_TOP))
    for vert in shell:
        if vert.co.z > BODY_TOP - 0.01:
            vert.co.z = HOOD_TOP if vert.co.y < 0 else TRUNK_TOP
        # Pinch the nose a little so it reads as a sports sedan.
        if vert.co.y < 0 and vert.co.z > CLEARANCE + 0.01:
            vert.co.x *= 0.96
    ab.bevel_all(bm, 0.3)
    ab.add_box(bm, (-2.5, -0.5, ROOF_Z), (2.5, 2.7, ROOF_Z + 0.12))
    # Rear wing on two posts.
    ab.add_box(bm, (-3.0, 6.4, 2.45), (3.0, 7.3, 2.6))
    for x in (-2.2, 2.2):
        ab.add_box(bm, (x - 0.12, 6.7, TRUNK_TOP - 0.05), (x + 0.12, 7.0, 2.45))
    return ab.finish("Body", bm, COLORS["Body"], roughness=0.3)


def build_glass():
    bm = bmesh.new()
    ab.add_frustum(bm, (3.0, -2.2, 3.4, HOOD_TOP - 0.05), (2.4, -0.4, 2.6, ROOF_Z + 0.01))
    return ab.finish("Glass", bm, COLORS["Glass"], roughness=0.1)


def build_stripe():
    bm = bmesh.new()
    for side in (-1, 1):
        xa, xb = sorted((side * (HALF_WIDTH - 0.02), side * (HALF_WIDTH + 0.04)))
        ab.add_box(bm, (xa, -6.2, 1.3), (xb, 6.6, 1.6))
    return ab.finish("Stripe", bm, COLORS["Stripe"])


def build_wheels():
    tyres, rims = bmesh.new(), bmesh.new()
    for x in (-WHEEL_X, WHEEL_X):
        for y in (-WHEEL_Y, WHEEL_Y):
            ab.add_cylinder(tyres, (x, y, WHEEL_RADIUS), WHEEL_RADIUS, WHEEL_WIDTH)
            ab.add_cylinder(rims, (x, y, WHEEL_RADIUS), 0.65, WHEEL_WIDTH + 0.06, segments=12)
    return ab.finish("Wheels", tyres, COLORS["Wheels"]), ab.finish("Rims", rims, COLORS["Rims"], roughness=0.25)


def build_lights():
    left, right = bmesh.new(), bmesh.new()
    z0, z1 = ROOF_Z + 0.12, ROOF_Z + 0.36
    ab.add_box(left, (-1.8, 0.6, z0), (-0.05, 1.2, z1))
    ab.add_box(right, (0.05, 0.6, z0), (1.8, 1.2, z1))
    head, tail = bmesh.new(), bmesh.new()
    for side in (-1, 1):
        xa, xb = sorted((side * 1.5, side * 2.85))
        ab.add_box(head, (xa, BODY_FRONT - 0.04, 1.4), (xb, BODY_FRONT + 0.12, 1.68))
    ab.add_box(tail, (-2.9, BODY_REAR - 0.1, 1.6), (2.9, BODY_REAR + 0.08, 1.85))
    return (
        ab.finish("LightLeft", left, COLORS["LightLeft"]),
        ab.finish("LightRight", right, COLORS["LightRight"]),
        ab.finish("Headlights", head, COLORS["Headlights"]),
        ab.finish("Taillights", tail, COLORS["Taillights"]),
    )


def build_push_bar():
    bm = bmesh.new()
    front = -7.5
    ab.add_box(bm, (-2.2, front, 0.8), (2.2, front + 0.25, 1.2))
    for x in (-1.4, 1.4):
        ab.add_box(bm, (x - 0.14, front, 0.6), (x + 0.14, BODY_FRONT + 0.05, 1.6))
    return ab.finish("PushBar", bm, COLORS["PushBar"])


def build():
    ab.clear_scene()
    return [
        build_body(),
        build_glass(),
        build_stripe(),
        *build_wheels(),
        *build_lights(),
        build_push_bar(),
    ]


if __name__ == "__main__":
    print(ab.report(build()))
