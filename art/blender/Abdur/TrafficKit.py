"""Builds new traffic vehicles (play-test 2026-11-16: "more kinds of vehicles on the road:
oil truck, bus, dumpster truck, school bus, and any more you think are good").

Each sits on the ground (z = 0), front = -Y, 1 unit = 1 stud, sizes in Config comments:
  OilTanker     7.6 x 4.6 x 26  cab + silver tank, hazard diamonds, red stripe (explodes:
                                Abdur's Server/Hazards, give it attribute Hazard = "Explosive")
  CityBus       8.0 x 5.4 x 28  white/blue, long window band, destination sign
  SchoolBus     7.6 x 5.0 x 24  yellow, black rub rails, red STOP arm, warning lights
  GarbageTruck  7.8 x 5.0 x 22  green compactor body, lifting arms, rear hopper
  CementMixer   7.8 x 5.2 x 22  orange cab, tilted striped drum, chute
Parts: Body (main paint), Cab, Glass, Headlights, Taillights, Wheels, Rims, Trim (dark),
Detail (accent colour), Glow (lamps).

Run: build(name) then tools/blender/export_fbx.py export("Abdur", name).
"""

import math
import os
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bmesh  # noqa: E402
from mathutils import Matrix  # noqa: E402

import abdur_blender as ab  # noqa: E402

TYRE = (0.015, 0.015, 0.015, 1.0)
RIM = (0.55, 0.56, 0.58, 1.0)
GLASS = (0.05, 0.08, 0.12, 1.0)
HEAD = (0.95, 0.96, 0.9, 1.0)
TAIL = (0.85, 0.03, 0.03, 1.0)
TRIM = (0.05, 0.05, 0.055, 1.0)


def box(bm, x0, x1, y0, y1, z0, z1):
    ab.add_box(bm, (min(x0, x1), min(y0, y1), min(z0, z1)), (max(x0, x1), max(y0, y1), max(z0, z1)))


def wheels(axles, half_x, radius=1.25, width=1.0):
    tyres, rims = bmesh.new(), bmesh.new()
    for y in axles:
        for x in (-half_x, half_x):
            ab.add_cylinder(tyres, (x, y, radius), radius, width, segments=18)
            ab.add_cylinder(rims, (x, y, radius), radius * 0.55, width + 0.06, segments=10)
    return ab.finish("Wheels", tyres, TYRE, roughness=0.9), ab.finish("Rims", rims, RIM, roughness=0.3)


def lamps(front, rear, head_z, tail_z, half):
    head, tail = bmesh.new(), bmesh.new()
    for side in (-1, 1):
        box(head, side * (half - 0.4), side * (half - 1.5), front - 0.05, front + 0.1, head_z, head_z + 0.45)
        box(tail, side * (half - 0.3), side * (half - 1.2), rear - 0.1, rear + 0.05, tail_z, tail_z + 0.5)
    return ab.finish("Headlights", head, HEAD), ab.finish("Taillights", tail, TAIL)


def cab(front, length, half, top, color, name="Cab"):
    """Truck cab at the front with a windscreen and side windows."""
    bm, glass = bmesh.new(), bmesh.new()
    box(bm, -half, half, front, front + length, 1.0, top)
    ab.bevel_all(bm, 0.25)
    box(glass, -half + 0.3, half - 0.3, front - 0.05, front + 0.1, top - 1.9, top - 0.3)
    for side in (-1, 1):
        box(glass, side * (half - 0.05), side * (half + 0.05), front + 0.6, front + length - 0.6, top - 1.8, top - 0.4)
    return ab.finish(name, bm, color, roughness=0.35), ab.finish("Glass", glass, GLASS, roughness=0.05)


def oil_tanker():
    half, front, rear = 3.8, -13.0, 13.0
    parts = list(cab(front, 6.0, half, 4.6, (0.75, 0.05, 0.05, 1.0)))
    tank, trim, detail = bmesh.new(), bmesh.new(), bmesh.new()
    # Chassis rails and the tank (a long cylinder) with end caps.
    box(trim, -2.6, 2.6, front + 5.6, rear, 1.0, 1.6)
    ab.add_cylinder(tank, (0, (front + 6.6 + rear) / 2, 3.4), 2.1, rear - front - 6.8, axis="Y", segments=24)
    for y in (front + 6.6, rear - 0.2):
        ab.add_cylinder(tank, (0, y, 3.4), 2.0, 0.3, axis="Y", segments=24)
    # Red stripe down each side, ladder + walkway on top, hazard diamonds.
    for side in (-1, 1):
        box(detail, side * 2.05, side * 2.12, front + 7.0, rear - 0.6, 2.9, 3.3)
        diamond = ab.add_box(detail, (side * 2.13 - 0.03, -0.6, 2.6), (side * 2.13 + 0.03, 0.6, 3.8))
        bmesh.ops.rotate(detail, verts=diamond, cent=(side * 2.13, 0, 3.2), matrix=Matrix.Rotation(math.radians(45), 3, "X"))
    box(trim, -0.6, 0.6, front + 8, rear - 1, 5.5, 5.6)
    for x in (-0.55, 0.55):
        box(trim, x - 0.05, x + 0.05, front + 8, rear - 1, 5.6, 6.0)
    box(trim, 1.2, 1.4, rear - 0.1, rear + 0.1, 1.6, 5.5)
    parts += [
        ab.finish("Body", tank, (0.78, 0.8, 0.83, 1.0), roughness=0.15),
        ab.finish("Trim", trim, TRIM),
        ab.finish("Detail", detail, (0.9, 0.1, 0.05, 1.0)),
        *wheels((front + 2.4, rear - 6.5, rear - 3.2), 3.0),
        *lamps(front, rear, 1.4, 1.2, half),
    ]
    return parts


def bus(school):
    if school:
        half, front, rear, top = 3.8, -12.0, 12.0, 5.0
        paint, accent = (1.0, 0.72, 0.0, 1.0), TRIM
    else:
        half, front, rear, top = 4.0, -14.0, 14.0, 5.4
        paint, accent = (0.95, 0.96, 0.97, 1.0), (0.05, 0.3, 0.85, 1.0)
    body, glass, detail, glow = bmesh.new(), bmesh.new(), bmesh.new(), bmesh.new()
    box(body, -half, half, front + (2.6 if school else 0), rear, 0.8, top)
    if school:
        box(body, -half + 0.2, half - 0.2, front, front + 2.8, 0.8, 2.6)  # the school bus nose
    ab.bevel_all(body, 0.3)
    # Window band along both sides + windscreen.
    for side in (-1, 1):
        y = front + (3.6 if school else 1.5)
        while y < rear - 2.2:
            box(glass, side * (half - 0.05), side * (half + 0.05), y, y + 2.1, top - 2.3, top - 0.5)
            y += 2.5
    box(glass, -half + 0.3, half - 0.3, front + (2.55 if school else -0.05), front + (2.7 if school else 0.1), 2.6, top - 0.4)
    if school:
        # Black rub rails, STOP arm, red/amber warning lamps on the roof edge.
        for side in (-1, 1):
            for z in (1.5, 2.3):
                box(detail, side * (half + 0.0), side * (half + 0.08), front + 3, rear - 0.5, z, z + 0.15)
        box(detail, -half - 1.2, -half - 0.1, front + 4.0, front + 4.15, 2.6, 3.6)
        for x in (-2.6, -1.4, 1.4, 2.6):
            box(glow, x - 0.3, x + 0.3, front + 2.55, front + 2.75, top - 0.4, top - 0.05)
        parts_extra = [ab.finish("StopArm", bmesh_stop(half, front), (0.85, 0.05, 0.05, 1.0))]
    else:
        # Blue skirt band, destination sign, roof AC unit.
        for side in (-1, 1):
            box(detail, side * half, side * (half + 0.06), front + 0.5, rear - 0.5, 0.9, 1.6)
        box(glow, -2.4, 2.4, front - 0.06, front + 0.05, top - 0.5, top - 0.1)
        box(body, -2.0, 2.0, 2.0, 6.0, top, top + 0.6)
        parts_extra = []
    return [
        ab.finish("Body", body, paint, roughness=0.3),
        ab.finish("Glass", glass, GLASS, roughness=0.05),
        ab.finish("Detail", detail, accent),
        ab.finish("Glow", glow, (1.0, 0.55, 0.05, 1.0)),
        *parts_extra,
        *wheels((front + (4.5 if school else 4.0), rear - 4.0), half - 0.6, radius=1.2),
        *lamps(front, rear, 1.3, 1.6, half),
    ]


def bmesh_stop(half, front):
    bm = bmesh.new()
    ab.add_cylinder(bm, (-half - 1.4, front + 4.1, 3.1), 0.7, 0.08, axis="Y", segments=8)
    return bm


def garbage_truck():
    half, front, rear = 3.9, -11.0, 11.0
    parts = list(cab(front, 5.0, half, 4.8, (0.95, 0.95, 0.95, 1.0)))
    body, trim, detail = bmesh.new(), bmesh.new(), bmesh.new()
    box(body, -half, half, front + 5.2, rear - 1.0, 1.0, 5.0)
    ab.bevel_all(body, 0.2)
    # Rear hopper sloping down, side ribs, lifting arms in front of the cab.
    box(trim, -half + 0.2, half - 0.2, rear - 1.2, rear + 0.6, 0.9, 3.4)
    for y in range(int(front + 6), int(rear - 1), 2):
        for side in (-1, 1):
            box(detail, side * half, side * (half + 0.12), y, y + 0.3, 1.2, 4.8)
    for side in (-1, 1):
        box(trim, side * (half - 0.3), side * (half + 0.1), front - 1.4, front + 0.6, 2.0, 2.4)
    box(trim, -half, half, front - 1.6, front - 1.2, 1.2, 2.4)
    parts += [
        ab.finish("Body", body, (0.1, 0.45, 0.15, 1.0), roughness=0.4),
        ab.finish("Trim", trim, TRIM),
        ab.finish("Detail", detail, (0.08, 0.32, 0.1, 1.0)),
        *wheels((front + 2.3, rear - 5.5, rear - 2.5), 3.1),
        *lamps(front, rear, 1.4, 1.2, half),
    ]
    return parts


def cement_mixer():
    half, front, rear = 3.9, -11.0, 11.0
    parts = list(cab(front, 5.0, half, 4.6, (1.0, 0.45, 0.05, 1.0)))
    drum, trim, detail = bmesh.new(), bmesh.new(), bmesh.new()
    box(trim, -2.6, 2.6, front + 5.0, rear, 1.0, 1.7)
    # Tilted drum (a frustum-ish stack of cylinders), stripes on it, a chute at the back.
    tilt = Matrix.Rotation(math.radians(-12), 4, "X")
    for i, (radius, length) in enumerate([(2.4, 3.0), (2.7, 3.0), (2.4, 3.0), (1.6, 2.0)]):
        y = front + 7.0 + i * 3.0
        verts = ab.add_cylinder(drum, (0, y, 3.7), radius, length, axis="Y", segments=20)
        bmesh.ops.transform(drum, matrix=tilt, verts=verts, space=Matrix.Translation((0, -(front + 12), -3.7)))
        stripe = ab.add_cylinder(detail, (0, y + 0.8, 3.7), radius + 0.05, 0.5, axis="Y", segments=20)
        bmesh.ops.transform(detail, matrix=tilt, verts=stripe, space=Matrix.Translation((0, -(front + 12), -3.7)))
    box(trim, -0.5, 0.5, rear - 0.5, rear + 1.6, 2.6, 3.0)
    parts += [
        ab.finish("Body", drum, (0.85, 0.85, 0.82, 1.0), roughness=0.4),
        ab.finish("Trim", trim, TRIM),
        ab.finish("Detail", detail, (1.0, 0.45, 0.05, 1.0)),
        *wheels((front + 2.3, rear - 5.5, rear - 2.5), 3.1),
        *lamps(front, rear, 1.4, 1.2, half),
    ]
    return parts


BUILDERS = {
    "OilTanker": oil_tanker,
    "CityBus": lambda: bus(False),
    "SchoolBus": lambda: bus(True),
    "GarbageTruck": garbage_truck,
    "CementMixer": cement_mixer,
}


def build(name):
    ab.clear_scene()
    return BUILDERS[name]()
