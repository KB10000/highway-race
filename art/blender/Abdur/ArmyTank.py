"""Builds the ArmyTank (7-star army pursuit: parks in a lane ahead and shells the road).

SUPERSEDED 2026-11-19: the exported model now comes from art/blender/Abdur/HeavyForces.py (kept for reference).

An original main battle tank: sloped olive hull, two tracks with road wheels and side
skirts, a low angular turret with a commander's hatch, and a long gun. Front = -Y,
up = +Z, origin = bottom centre (same as the other Abdur models). Objects:

  Hull (olive)   Turret (olive)   Tracks (dark rubber)   Wheels (dark metal)
  Barrel (dark metal; Server/ArmyTank puts the muzzle flash on the part named "Barrel")
  Details (hatch, lights frame, exhausts; dark)

About 10.4 x 26 (with gun) x 7.4 studs. Export: export("Abdur", "ArmyTank").
"""

import os
import sys

sys.dont_write_bytecode = True  # no __pycache__ in the repo
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bmesh  # noqa: E402

import abdur_blender as ab  # noqa: E402

COLORS = {
    "Hull": (0.17, 0.2, 0.1, 1.0),
    "Turret": (0.19, 0.22, 0.11, 1.0),
    "Tracks": (0.03, 0.03, 0.03, 1.0),
    "Wheels": (0.08, 0.08, 0.07, 1.0),
    "Barrel": (0.07, 0.08, 0.05, 1.0),
    "Details": (0.05, 0.05, 0.05, 1.0),
}

HALF_LENGTH = 8.5  # hull, along Y
TRACK_X = 4.0  # track centre line
TRACK_W = 2.4
WHEEL_R = 0.95


def build_hull():
    bm = bmesh.new()
    # Lower hull between the tracks, then a sloped upper hull (glacis at the front).
    ab.add_box(bm, (-2.9, -HALF_LENGTH + 0.6, 0.9), (2.9, HALF_LENGTH - 0.4, 2.6))
    ab.add_frustum(
        bm,
        (5.2, -HALF_LENGTH, HALF_LENGTH - 0.2, 2.6),
        (4.4, -HALF_LENGTH + 3.2, HALF_LENGTH - 0.8, 4.0),
    )
    return ab.finish("Hull", bm, COLORS["Hull"], roughness=0.75)


def build_tracks():
    bm = bmesh.new()
    for side in (-1, 1):
        x = side * TRACK_X
        # Track belt: a long box with rounded-off ends from two half cylinders.
        ab.add_box(bm, (x - TRACK_W / 2, -HALF_LENGTH + 1.1, 0.0), (x + TRACK_W / 2, HALF_LENGTH - 1.1, 2.2))
        for y in (-HALF_LENGTH + 1.1, HALF_LENGTH - 1.1):
            ab.add_cylinder(bm, (x, y, 1.1), 1.1, TRACK_W, axis="X", segments=14)
        # Side skirt over the top run.
        ab.add_box(bm, (x - TRACK_W / 2 - 0.05, -HALF_LENGTH + 0.4, 1.9), (x + TRACK_W / 2 + 0.05, HALF_LENGTH - 0.4, 2.7))
    return ab.finish("Tracks", bm, COLORS["Tracks"], roughness=0.95)


def build_wheels():
    bm = bmesh.new()
    for side in (-1, 1):
        x = side * (TRACK_X + TRACK_W / 2 + 0.02)
        for i in range(6):
            y = -HALF_LENGTH + 2.2 + i * (2 * HALF_LENGTH - 4.4) / 5
            ab.add_cylinder(bm, (x, y, 1.0), WHEEL_R * 0.8, 0.25, axis="X", segments=12)
    return ab.finish("Wheels", bm, COLORS["Wheels"], roughness=0.6)


def build_turret():
    bm = bmesh.new()
    # Low, wedge-fronted turret sitting slightly behind centre.
    ab.add_frustum(bm, (3.3, -3.6, 3.6, 4.0), (2.6, -2.6, 3.2, 6.1))
    ab.add_box(bm, (-2.4, 3.2, 4.4), (2.4, 4.6, 5.8))  # bustle at the back
    ab.bevel_all(bm, 0.12, segments=1)
    return ab.finish("Turret", bm, COLORS["Turret"], roughness=0.75)


def build_barrel():
    bm = bmesh.new()
    ab.add_cylinder(bm, (0.0, -8.2, 5.1), 0.42, 9.6, axis="Y", segments=14)  # gun tube
    ab.add_cylinder(bm, (0.0, -3.9, 5.1), 0.75, 1.4, axis="Y", segments=14)  # mantlet collar
    ab.add_cylinder(bm, (0.0, -12.6, 5.1), 0.55, 0.9, axis="Y", segments=14)  # muzzle brake
    return ab.finish("Barrel", bm, COLORS["Barrel"], roughness=0.5)


def build_details():
    bm = bmesh.new()
    ab.add_cylinder(bm, (1.2, 1.0, 6.25), 0.8, 0.3, axis="Z", segments=14)  # commander's hatch
    ab.add_cylinder(bm, (-1.3, 0.2, 6.2), 0.5, 0.2, axis="Z", segments=12)  # loader's hatch
    ab.add_box(bm, (-0.3, 0.6, 6.1), (0.3, 1.4, 7.4))  # antenna base / sight box
    for side in (-1, 1):
        ab.add_box(bm, (side * 2.0 - 0.35, HALF_LENGTH - 0.6, 2.9), (side * 2.0 + 0.35, HALF_LENGTH + 0.1, 3.5))  # exhausts
        ab.add_box(bm, (side * 3.6 - 0.4, -HALF_LENGTH - 0.05, 2.7), (side * 3.6 + 0.4, -HALF_LENGTH + 0.3, 3.2))  # light frames
    return ab.finish("Details", bm, COLORS["Details"], roughness=0.8)


def build():
    ab.clear_scene()
    return [build_hull(), build_tracks(), build_wheels(), build_turret(), build_barrel(), build_details()]


if __name__ == "__main__":
    print(ab.report(build()))
