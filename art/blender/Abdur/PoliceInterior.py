"""Builds the PoliceInterior (cabin contents for every police car) in the current scene.

One shared interior, fitted at runtime into each police skin's cabin (PoliceCruiser,
PoliceSUV, PoliceInterceptor) by src/Abdur/Server/PoliceCarBuilder.luau using the car's
Glass part as the cabin box. Front = -Y, up = +Z, origin = bottom centre of the cabin
floor. Objects (one MeshPart each):

  Floor (dark)   Dash (dark grey dashboard + centre console)   Wheel (steering wheel)
  Seats (front seats)   Cage (prisoner partition)   Laptop (MDT body + mount)
  Screen (lit MDT screen)   Controls (radio + light-bar control panel)   Buttons (lit)

About 5.6 wide, 4.6 deep, 2.3 tall (fits the cruiser cabin; scaled per car at runtime).
Export: tools/blender/export_fbx.py -> export("Abdur", "PoliceInterior").
"""

import math
import os
import sys

sys.dont_write_bytecode = True  # no __pycache__ in the repo
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bmesh  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import abdur_blender as ab  # noqa: E402

COLORS = {
    "Floor": (0.03, 0.03, 0.035, 1.0),
    "Dash": (0.06, 0.06, 0.07, 1.0),
    "Wheel": (0.02, 0.02, 0.02, 1.0),
    "Seats": (0.04, 0.04, 0.05, 1.0),
    "Cage": (0.42, 0.43, 0.46, 1.0),
    "Laptop": (0.1, 0.1, 0.11, 1.0),
    "Screen": (0.25, 0.6, 1.0, 1.0),
    "Controls": (0.12, 0.12, 0.13, 1.0),
    "Buttons": (1.0, 0.2, 0.15, 1.0),
}

HALF_WIDTH = 2.8
FRONT, BACK = -2.4, 2.2  # dash face .. behind the cage
DRIVER_X = -1.35  # US: driver on the left


def build_floor():
    bm = bmesh.new()
    ab.add_box(bm, (-HALF_WIDTH, FRONT, 0.0), (HALF_WIDTH, BACK, 0.1))
    # Transmission tunnel down the middle.
    ab.add_box(bm, (-0.35, FRONT, 0.1), (0.35, 0.6, 0.35))
    return ab.finish("Floor", bm, COLORS["Floor"], roughness=0.8)


def build_dash():
    bm = bmesh.new()
    # Main dashboard, sloping back towards the windscreen.
    verts = ab.add_box(bm, (-HALF_WIDTH, FRONT, 0.9), (HALF_WIDTH, FRONT + 0.9, 1.55))
    for vert in verts:
        if vert.co.z > 1.5 and vert.co.y < FRONT + 0.1:
            vert.co.y += 0.25
    ab.bevel_all(bm, 0.06, segments=1)
    # Centre console between the seats.
    ab.add_box(bm, (-0.4, FRONT + 0.8, 0.35), (0.4, 0.3, 0.75))
    # Instrument binnacle in front of the driver.
    ab.add_box(bm, (DRIVER_X - 0.55, FRONT + 0.5, 1.5), (DRIVER_X + 0.55, FRONT + 0.95, 1.7))
    return ab.finish("Dash", bm, COLORS["Dash"], roughness=0.6)


def build_wheel():
    bm = bmesh.new()
    result = bmesh.ops.create_circle(bm, cap_ends=False, radius=0.42, segments=16)
    ring = result["verts"]
    # Thicken the ring into a tube-ish band by extruding a little inward.
    edges = [e for e in bm.edges if all(v in ring for v in e.verts)]
    extruded = bmesh.ops.extrude_edge_only(bm, edges=edges)
    inner = [v for v in extruded["geom"] if isinstance(v, bmesh.types.BMVert)]
    bmesh.ops.scale(bm, vec=(0.8, 0.8, 1.0), verts=inner)
    faces = [f for f in bm.faces]
    bmesh.ops.solidify(bm, geom=faces, thickness=0.09)
    # Hub + column.
    ab.add_cylinder(bm, (0.0, 0.0, 0.0), 0.12, 0.12, axis="Z", segments=10)
    ab.add_cylinder(bm, (0.0, 0.0, -0.35), 0.06, 0.6, axis="Z", segments=8)
    # Tilt towards the driver and place it.
    tilt = Matrix.Rotation(math.radians(62), 4, "X")
    bmesh.ops.transform(bm, matrix=Matrix.Translation(Vector((DRIVER_X, FRONT + 1.05, 1.35))) @ tilt, verts=bm.verts)
    return ab.finish("Wheel", bm, COLORS["Wheel"], roughness=0.5)


def build_seats():
    bm = bmesh.new()
    for x in (DRIVER_X, -DRIVER_X):
        ab.add_box(bm, (x - 0.55, -0.4, 0.45), (x + 0.55, 0.6, 0.85))  # cushion
        back = ab.add_box(bm, (x - 0.55, 0.45, 0.85), (x + 0.55, 0.75, 2.0))  # backrest
        for vert in back:
            if vert.co.z > 1.9:
                vert.co.y += 0.2  # recline
        ab.add_box(bm, (x - 0.3, 0.55, 2.0), (x + 0.3, 0.95, 2.3))  # headrest
    return ab.finish("Seats", bm, COLORS["Seats"], roughness=0.7)


def build_cage():
    bm = bmesh.new()
    y0, y1 = 1.2, 1.28
    # Frame.
    ab.add_box(bm, (-HALF_WIDTH + 0.1, y0, 0.35), (HALF_WIDTH - 0.1, y1, 0.45))
    ab.add_box(bm, (-HALF_WIDTH + 0.1, y0, 2.15), (HALF_WIDTH - 0.1, y1, 2.25))
    for x in (-HALF_WIDTH + 0.1, HALF_WIDTH - 0.2):
        ab.add_box(bm, (x, y0, 0.35), (x + 0.1, y1, 2.25))
    # Vertical bars on the upper half, solid panel below.
    ab.add_box(bm, (-HALF_WIDTH + 0.1, y0, 0.45), (HALF_WIDTH - 0.1, y1 - 0.03, 1.2))
    x = -HALF_WIDTH + 0.4
    while x < HALF_WIDTH - 0.3:
        ab.add_box(bm, (x - 0.03, y0, 1.2), (x + 0.03, y1, 2.15))
        x += 0.32
    return ab.finish("Cage", bm, COLORS["Cage"], roughness=0.35)


def build_laptop():
    body, screen = bmesh.new(), bmesh.new()
    # Mount pole from the console, keyboard base, then the angled screen.
    ab.add_box(body, (0.05, -1.25, 0.75), (0.15, -1.15, 1.45))
    ab.add_box(body, (-0.35, -1.45, 1.45), (0.55, -1.0, 1.52))
    lid = ab.add_box(body, (-0.35, -1.5, 1.52), (0.55, -1.44, 2.1))
    face = ab.add_box(screen, (-0.3, -1.442, 1.57), (0.5, -1.43, 2.05))
    # Tilt the lid and screen back towards the driver.
    pivot = Vector((0.1, -1.47, 1.52))
    tilt = Matrix.Translation(pivot) @ Matrix.Rotation(math.radians(-18), 4, "X") @ Matrix.Translation(-pivot)
    bmesh.ops.transform(body, matrix=tilt, verts=lid)
    bmesh.ops.transform(screen, matrix=tilt, verts=face)
    return ab.finish("Laptop", body, COLORS["Laptop"], roughness=0.4), ab.finish(
        "Screen", screen, COLORS["Screen"], roughness=0.2
    )


def build_controls():
    panel, buttons = bmesh.new(), bmesh.new()
    # Radio + siren/light-bar controller stacked in the console, angled up.
    ab.add_box(panel, (-0.35, FRONT + 0.85, 0.75), (0.35, FRONT + 1.15, 1.2))
    for row in range(2):
        for col in range(4):
            x = -0.27 + col * 0.18
            z = 0.88 + row * 0.18
            ab.add_box(buttons, (x - 0.05, FRONT + 1.15, z - 0.05), (x + 0.05, FRONT + 1.18, z + 0.05))
    return ab.finish("Controls", panel, COLORS["Controls"]), ab.finish("Buttons", buttons, COLORS["Buttons"])


def build():
    ab.clear_scene()
    return [build_floor(), build_dash(), build_wheel(), build_seats(), build_cage(), *build_laptop(), *build_controls()]


if __name__ == "__main__":
    print(ab.report(build()))
