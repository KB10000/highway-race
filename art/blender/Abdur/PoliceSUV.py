"""Builds the PoliceSUV (heavier 4-star pursuit unit) in the current Blender scene.

Same 7 x 15 footprint as PoliceCruiser so it fits the same collider, but tall and boxy:
high clearance, upright cabin, full-length roof with a wide light bar, chunky push bar
and a spare wheel on the tailgate. Objects (one MeshPart each):

  Body (navy)   Doors (white panels)   Glass   Wheels   Rims
  LightLeft (red)   LightRight (blue)   PushBar   Headlights   Taillights

Export: tools/blender/export_fbx.py -> export("Abdur", "PoliceSUV").
"""

import os
import sys

sys.dont_write_bytecode = True  # no __pycache__ in the repo
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bmesh  # noqa: E402

import abdur_blender as ab  # noqa: E402

COLORS = {
    "Body": (0.03, 0.06, 0.16, 1.0),
    "Doors": (0.9, 0.9, 0.92, 1.0),
    "Glass": (0.04, 0.06, 0.09, 1.0),
    "Wheels": (0.015, 0.015, 0.015, 1.0),
    "Rims": (0.5, 0.5, 0.53, 1.0),
    "LightLeft": (1.0, 0.04, 0.04, 1.0),
    "LightRight": (0.04, 0.15, 1.0, 1.0),
    "PushBar": (0.07, 0.07, 0.08, 1.0),
    "Headlights": (1.0, 0.97, 0.85, 1.0),
    "Taillights": (0.75, 0.02, 0.02, 1.0),
}

HALF_WIDTH = 3.3
BODY_FRONT, BODY_REAR = -7.0, 7.1
CLEARANCE = 0.8
BODY_TOP = 3.0
HOOD_TOP = 2.85
ROOF_Z = 4.9
WHEEL_RADIUS = 1.3
WHEEL_WIDTH = 1.1
WHEEL_X = 2.92  # rim caps (width + 0.06) end at 3.5
WHEEL_Y = 4.6


def build_body():
    bm = bmesh.new()
    shell = ab.add_box(bm, (-HALF_WIDTH, BODY_FRONT, CLEARANCE), (HALF_WIDTH, BODY_REAR, BODY_TOP))
    for vert in shell:
        if vert.co.z > BODY_TOP - 0.01 and vert.co.y < 0:
            vert.co.z = HOOD_TOP
    ab.bevel_all(bm, 0.25)
    # Roof over the cabin (nearly the full length: SUV), and the light bar base.
    ab.add_box(bm, (-3.05, -2.4, ROOF_Z), (3.05, 6.9, ROOF_Z + 0.14))
    ab.add_box(bm, (-2.6, -1.6, ROOF_Z + 0.14), (2.6, -0.8, ROOF_Z + 0.26))
    # Spare wheel cover on the tailgate.
    ab.add_cylinder(bm, (0.0, BODY_REAR + 0.15, 2.0), 0.95, 0.3, axis="Y", segments=14)
    return ab.finish("Body", bm, COLORS["Body"], roughness=0.35)


def build_glass():
    bm = bmesh.new()
    ab.add_frustum(bm, (3.2, -2.9, 6.95, BODY_TOP - 0.05), (3.0, -2.3, 6.85, ROOF_Z + 0.01))
    return ab.finish("Glass", bm, COLORS["Glass"], roughness=0.1)


def build_doors():
    bm = bmesh.new()
    for side in (-1, 1):
        xa, xb = sorted((side * (HALF_WIDTH - 0.02), side * (HALF_WIDTH + 0.05)))
        ab.add_box(bm, (xa, -2.6, 1.3), (xb, 3.6, 2.7))
    return ab.finish("Doors", bm, COLORS["Doors"])


def build_wheels():
    tyres, rims = bmesh.new(), bmesh.new()
    for x in (-WHEEL_X, WHEEL_X):
        for y in (-WHEEL_Y, WHEEL_Y):
            ab.add_cylinder(tyres, (x, y, WHEEL_RADIUS), WHEEL_RADIUS, WHEEL_WIDTH)
            ab.add_cylinder(rims, (x, y, WHEEL_RADIUS), 0.7, WHEEL_WIDTH + 0.06, segments=12)
    return ab.finish("Wheels", tyres, COLORS["Wheels"]), ab.finish("Rims", rims, COLORS["Rims"], roughness=0.25)


def build_lights():
    left, right = bmesh.new(), bmesh.new()
    z0, z1 = ROOF_Z + 0.26, ROOF_Z + 0.6
    ab.add_box(left, (-2.5, -1.55, z0), (-0.05, -0.85, z1))
    ab.add_box(right, (0.05, -1.55, z0), (2.5, -0.85, z1))
    head, tail = bmesh.new(), bmesh.new()
    for side in (-1, 1):
        xa, xb = sorted((side * 1.8, side * 2.95))
        ab.add_box(head, (xa, BODY_FRONT - 0.04, 2.2), (xb, BODY_FRONT + 0.1, 2.6))
        ta, tb = sorted((side * 2.6, side * 3.1))
        ab.add_box(tail, (ta, BODY_REAR - 0.1, 1.6), (tb, BODY_REAR + 0.04, 2.9))
    return (
        ab.finish("LightLeft", left, COLORS["LightLeft"]),
        ab.finish("LightRight", right, COLORS["LightRight"]),
        ab.finish("Headlights", head, COLORS["Headlights"]),
        ab.finish("Taillights", tail, COLORS["Taillights"]),
    )


def build_push_bar():
    bm = bmesh.new()
    front = -7.5
    ab.add_box(bm, (-3.0, front, 1.0), (3.0, front + 0.35, 1.45))
    ab.add_box(bm, (-2.2, front, 2.1), (2.2, front + 0.35, 2.45))
    for x in (-2.0, 2.0):
        ab.add_box(bm, (x - 0.2, front, 0.8), (x + 0.2, BODY_FRONT + 0.05, 2.6))
    return ab.finish("PushBar", bm, COLORS["PushBar"])


def build():
    ab.clear_scene()
    return [
        build_body(),
        build_glass(),
        build_doors(),
        *build_wheels(),
        *build_lights(),
        build_push_bar(),
    ]


if __name__ == "__main__":
    print(ab.report(build()))
