"""Builds the TERRORIZER (Calamity monster truck) in the current Blender scene.

About twice a normal car: 11 wide, 22 long, cab roof ~10 up, 3-stud-radius tyres. A
steel ram cage on the nose, roof spikes, twin exhaust stacks, a glowing red grille and
red accent strips (Calamity look). Part names follow Nafis's cars so CarBuilder,
PaintShop and PaintFX work on it:

  Body (painted)   Roof (painted)   Mirrors (painted)   Glass   Headlights   Taillights
  Wheels   Rims   Cage (ram cage + spikes)   Exhaust   Glow (neon red accents)

Export: tools/blender/export_fbx.py -> export("Abdur", "Terrorizer").
Import as ReplicatedStorage/Assets/Nafis/Vehicles/Terrorizer (CarBuilder finds it).
"""

import os
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bmesh  # noqa: E402

import abdur_blender as ab  # noqa: E402

COLORS = {
    "Body": (0.03, 0.03, 0.035, 1.0),
    "Roof": (0.03, 0.03, 0.035, 1.0),
    "Mirrors": (0.03, 0.03, 0.035, 1.0),
    "Glass": (0.02, 0.03, 0.05, 1.0),
    "Headlights": (1.0, 0.96, 0.85, 1.0),
    "Taillights": (0.9, 0.02, 0.02, 1.0),
    "Wheels": (0.012, 0.012, 0.012, 1.0),
    "Rims": (0.55, 0.05, 0.06, 1.0),
    "Cage": (0.16, 0.16, 0.18, 1.0),
    "Exhaust": (0.35, 0.35, 0.37, 1.0),
    "Glow": (1.0, 0.05, 0.08, 1.0),
}

HALF_W = 5.0
FRONT, REAR = -10.5, 10.8
CHASSIS_Z = 4.2  # bottom of the body (high off the ground)
BED_TOP = 6.6
HOOD_TOP = 7.0
CAB_FRONT, CAB_REAR = -3.2, 2.6
ROOF_Z = 10.2
WHEEL_R = 3.2
WHEEL_W = 2.4
WHEEL_X = 5.4
WHEEL_Y = 6.9


def build_body():
    bm = bmesh.new()
    # Lower tub (whole length) with a raised hood.
    tub = ab.add_box(bm, (-HALF_W, FRONT, CHASSIS_Z), (HALF_W, REAR, BED_TOP))
    for v in tub:
        if v.co.z > BED_TOP - 0.01 and v.co.y < CAB_FRONT:
            v.co.z = HOOD_TOP
    ab.bevel_all(bm, 0.35)
    # Fender flares over each wheel.
    for x in (-1, 1):
        for y in (-WHEEL_Y, WHEEL_Y):
            xa, xb = sorted((x * (HALF_W - 0.2), x * (HALF_W + 1.4)))
            ab.add_box(bm, (xa, y - 3.6, CHASSIS_Z + 1.6), (xb, y + 3.6, CHASSIS_Z + 2.3))
    # Hood scoop.
    ab.add_box(bm, (-1.6, -8.4, HOOD_TOP), (1.6, -5.0, HOOD_TOP + 0.9))
    # Bed walls (open bed behind the cab).
    for x in (-1, 1):
        xa, xb = sorted((x * (HALF_W - 0.4), x * HALF_W))
        ab.add_box(bm, (xa, CAB_REAR, BED_TOP), (xb, REAR, BED_TOP + 1.1))
    ab.add_box(bm, (-HALF_W, REAR - 0.4, BED_TOP), (HALF_W, REAR, BED_TOP + 1.1))
    return ab.finish("Body", bm, COLORS["Body"], roughness=0.35)


def build_roof():
    bm = bmesh.new()
    ab.add_frustum(bm, (HALF_W - 0.4, CAB_FRONT, CAB_REAR, BED_TOP), (HALF_W - 1.0, CAB_FRONT + 1.2, CAB_REAR - 0.3, ROOF_Z))
    ab.bevel_all(bm, 0.25)
    return ab.finish("Roof", bm, COLORS["Roof"], roughness=0.35)


def build_glass():
    bm = bmesh.new()
    # Windscreen band around the cab, a little proud of the cab walls.
    ab.add_frustum(bm, (HALF_W - 0.35, CAB_FRONT - 0.05, CAB_REAR + 0.05, BED_TOP + 1.2), (HALF_W - 0.85, CAB_FRONT + 1.0, CAB_REAR - 0.25, ROOF_Z - 0.7))
    return ab.finish("Glass", bm, COLORS["Glass"], roughness=0.08)


def build_mirrors():
    bm = bmesh.new()
    for x in (-1, 1):
        xa, xb = sorted((x * (HALF_W - 0.2), x * (HALF_W + 1.1)))
        ab.add_box(bm, (xa, CAB_FRONT + 0.4, BED_TOP + 1.8), (xb, CAB_FRONT + 0.9, BED_TOP + 2.7))
    return ab.finish("Mirrors", bm, COLORS["Mirrors"])


def build_wheels():
    tyres, rims = bmesh.new(), bmesh.new()
    for x in (-WHEEL_X, WHEEL_X):
        for y in (-WHEEL_Y, WHEEL_Y):
            ab.add_cylinder(tyres, (x, y, WHEEL_R), WHEEL_R, WHEEL_W, segments=24)
            # Chunky tread blocks.
            for i in range(12):
                import math

                a = i / 12 * math.tau
                cy, cz = y + math.cos(a) * (WHEEL_R + 0.12), WHEEL_R + math.sin(a) * (WHEEL_R + 0.12)
                ab.add_box(tyres, (x - WHEEL_W / 2, cy - 0.35, cz - 0.35), (x + WHEEL_W / 2, cy + 0.35, cz + 0.35))
            ab.add_cylinder(rims, (x, y, WHEEL_R), 1.7, WHEEL_W + 0.1, segments=8)
    return ab.finish("Wheels", tyres, COLORS["Wheels"], roughness=0.9), ab.finish("Rims", rims, COLORS["Rims"], roughness=0.2)


def build_cage():
    bm = bmesh.new()
    front = FRONT - 1.6
    # Ram cage: two big horizontal bars + uprights + ram plate.
    for z in (CHASSIS_Z + 0.4, CHASSIS_Z + 2.0):
        ab.add_box(bm, (-HALF_W - 0.4, front, z), (HALF_W + 0.4, front + 0.5, z + 0.5))
    for x in (-4.0, -1.3, 1.3, 4.0):
        ab.add_box(bm, (x - 0.25, front, CHASSIS_Z), (x + 0.25, FRONT + 0.2, CHASSIS_Z + 3.0))
    # Spikes along the ram.
    for x in (-3.4, -1.7, 0.0, 1.7, 3.4):
        ab.add_frustum(bm, (0.35, front - 1.6, front - 1.5, CHASSIS_Z + 1.25), (0.02, front - 0.02, front, CHASSIS_Z + 1.3))
        bm.verts.ensure_lookup_table()
        for v in bm.verts[-8:]:
            v.co.x += x
    # Roof spikes and a light bar frame.
    ab.add_box(bm, (-3.6, CAB_FRONT + 1.4, ROOF_Z), (3.6, CAB_FRONT + 1.8, ROOF_Z + 0.5))
    for x in (-2.8, -1.4, 0.0, 1.4, 2.8):
        ab.add_frustum(bm, (0.3, CAB_FRONT + 2.4, CAB_FRONT + 2.8, ROOF_Z), (0.02, CAB_FRONT + 2.58, CAB_FRONT + 2.62, ROOF_Z + 1.6))
        bm.verts.ensure_lookup_table()
        for v in bm.verts[-8:]:
            v.co.x += x
    # Roll bar over the bed.
    for x in (-HALF_W + 0.3, HALF_W - 0.6):
        ab.add_box(bm, (x, CAB_REAR + 0.6, BED_TOP), (x + 0.3, CAB_REAR + 0.9, ROOF_Z - 0.6))
    ab.add_box(bm, (-HALF_W + 0.3, CAB_REAR + 0.6, ROOF_Z - 0.9), (HALF_W - 0.3, CAB_REAR + 0.9, ROOF_Z - 0.6))
    return ab.finish("Cage", bm, COLORS["Cage"], roughness=0.3)


def build_exhaust():
    bm = bmesh.new()
    for x in (-HALF_W + 0.8, HALF_W - 0.8):
        ab.add_cylinder(bm, (x, CAB_REAR + 0.2, (BED_TOP + ROOF_Z + 2.5) / 2), 0.45, ROOF_Z + 2.5 - BED_TOP, axis="Z", segments=12)
    return ab.finish("Exhaust", bm, COLORS["Exhaust"], roughness=0.25)


def build_lights():
    head, tail, glow = bmesh.new(), bmesh.new(), bmesh.new()
    for side in (-1, 1):
        xa, xb = sorted((side * 2.6, side * 4.4))
        ab.add_box(head, (xa, FRONT - 0.06, CHASSIS_Z + 1.4), (xb, FRONT + 0.1, CHASSIS_Z + 2.1))
        xa, xb = sorted((side * 2.8, side * 4.6))
        ab.add_box(tail, (xa, REAR - 0.05, BED_TOP - 1.2), (xb, REAR + 0.12, BED_TOP - 0.5))
        # Red accent strip along each side.
        xa, xb = sorted((side * (HALF_W - 0.02), side * (HALF_W + 0.06)))
        ab.add_box(glow, (xa, FRONT + 1.0, CHASSIS_Z + 0.6), (xb, REAR - 1.0, CHASSIS_Z + 0.85))
    # Roof light bar (glowing red) and the grille.
    ab.add_box(glow, (-3.4, CAB_FRONT + 1.45, ROOF_Z + 0.5), (3.4, CAB_FRONT + 1.75, ROOF_Z + 0.85))
    ab.add_box(glow, (-2.2, FRONT - 0.05, CHASSIS_Z + 0.4), (2.2, FRONT + 0.05, CHASSIS_Z + 1.3))
    return (
        ab.finish("Headlights", head, COLORS["Headlights"]),
        ab.finish("Taillights", tail, COLORS["Taillights"]),
        ab.finish("Glow", glow, COLORS["Glow"]),
    )


def build():
    ab.clear_scene()
    parts = [
        build_body(),
        build_roof(),
        build_glass(),
        build_mirrors(),
        *build_wheels(),
        build_cage(),
        build_exhaust(),
        *build_lights(),
    ]
    return [p for p in parts if p is not None]


if __name__ == "__main__":
    print(ab.report(build()))
