"""Procedural highway pieces for Highway Race (Blender 5.x).

Modular pieces that tile along the road (front = -Y, the direction of travel;
1 unit = 1 stud; origin at the bottom centre). Sizes match Shared.Highway:
4 lanes x 14 studs + 10-stud shoulders = 76 studs wide.

  RoadTile     asphalt slab 76 x 1 x 256 (top at z=1) + Markings (edge lines, lane dashes)
  Barrier      concrete Jersey barrier, 256 long
  LightPole    street light, ~30 tall, arm reaching over the road
  SignGantry   overhead sign bridge spanning the road + green sign panels

Run from Blender MCP:
    path = r"<repo>/tools/blender/highway.py"
    ns = {"__name__": "highway", "__file__": path}
    exec(compile(open(path, encoding="utf-8").read(), path, "exec"), ns)
    result = ns["build_and_export_all"]()
"""

import math
import os

import bmesh
import bpy
from mathutils import Matrix

HERE = os.path.dirname(__file__)
cars_path = os.path.join(HERE, "cars.py")
_cars = {"__name__": "cars", "__file__": cars_path}
exec(compile(open(cars_path, encoding="utf-8").read(), cars_path, "exec"), _cars)

clear_scene = _cars["clear_scene"]
material = _cars["material"]
link_mesh = _cars["link_mesh"]
add_box = _cars["add_box"]
bevel = _cars["bevel"]
smooth = _cars["smooth"]
stats = _cars["stats"]

LANES = 4
LANE_WIDTH = 14
SHOULDER = 10
ROAD_WIDTH = LANES * LANE_WIDTH
FULL_WIDTH = ROAD_WIDTH + 2 * SHOULDER
TILE = 256
DASH_LENGTH = 10
DASH_SPACING = 32  # 8 dashes per tile, so the pattern tiles seamlessly


def add_prism(bm, profile_xz, y0, y1):
    """Extrude a closed (x, z) profile from y0 to y1."""
    verts0 = [bm.verts.new((x, y0, z)) for x, z in profile_xz]
    verts1 = [bm.verts.new((x, y1, z)) for x, z in profile_xz]
    n = len(profile_xz)
    bm.faces.new(list(reversed(verts0)))
    bm.faces.new(verts1)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((verts0[i], verts0[j], verts1[j], verts1[i]))


def add_cylinder_z(bm, radius, height, base, segments=16, top_radius=None):
    res = bmesh.ops.create_cone(
        bm, cap_ends=True, segments=segments, radius1=radius, radius2=top_radius or radius, depth=height
    )
    bmesh.ops.translate(bm, verts=res["verts"], vec=(base[0], base[1], base[2] + height / 2))


def build_road_tile():
    clear_scene()
    asphalt = material("Asphalt", (0.09, 0.09, 0.1), rough=0.9)
    paint = material("LinePaint", (0.92, 0.92, 0.9), rough=0.6)

    bm = bmesh.new()
    add_box(bm, (FULL_WIDTH, TILE, 1.0), (0, 0, 0.5))
    link_mesh("Road", bm, asphalt)

    marks = bmesh.new()
    top = 1.0 + 0.03
    for side in (-1, 1):
        add_box(marks, (0.6, TILE, 0.06), (side * (ROAD_WIDTH / 2 - 0.5), 0, top))
    for k in range(1, LANES):
        x = -ROAD_WIDTH / 2 + k * LANE_WIDTH
        for i in range(TILE // DASH_SPACING):
            y = -TILE / 2 + DASH_SPACING / 2 + i * DASH_SPACING
            add_box(marks, (0.5, DASH_LENGTH, 0.06), (x, y, top))
    link_mesh("Markings", marks, paint)
    return stats()


def build_barrier():
    clear_scene()
    concrete = material("Concrete", (0.62, 0.62, 0.6), rough=0.95)
    profile = [(-1.0, 0.0), (1.0, 0.0), (1.0, 0.25), (0.55, 0.9), (0.25, 3.2), (-0.25, 3.2), (-0.55, 0.9), (-1.0, 0.25)]
    bm = bmesh.new()
    add_prism(bm, profile, -TILE / 2, TILE / 2)
    barrier = link_mesh("Barrier", bm, concrete)
    bevel(barrier, 0.05, 1, angle=30)
    return stats()


def build_light_pole():
    clear_scene()
    steel = material("Steel", (0.5, 0.52, 0.55), metallic=0.8, rough=0.4)
    lamp = material("Lamp", (1.0, 0.85, 0.55), emission=6.0)

    bm = bmesh.new()
    add_cylinder_z(bm, 0.45, 28, (0, 0, 0), segments=16, top_radius=0.3)  # tapered pole
    add_cylinder_z(bm, 0.9, 0.6, (0, 0, 0), segments=16)  # base plate
    arm_length = 10
    add_box(bm, (arm_length, 0.35, 0.35), (arm_length / 2, 0, 27.6), Matrix.Rotation(-0.08, 3, "Y"))  # arm over the road (+X)
    add_box(bm, (2.4, 1.0, 0.45), (arm_length + 0.4, 0, 26.9))  # lamp housing
    pole = link_mesh("Pole", bm, steel)
    smooth(pole, 40)

    lens = bmesh.new()
    add_box(lens, (2.0, 0.8, 0.12), (arm_length + 0.4, 0, 26.62))
    link_mesh("Lamp", lens, lamp)
    return stats()


def build_sign_gantry():
    clear_scene()
    steel = material("Steel", (0.55, 0.57, 0.6), metallic=0.8, rough=0.4)
    green = material("SignGreen", (0.02, 0.32, 0.12), rough=0.5)
    white = material("SignWhite", (0.95, 0.95, 0.95), rough=0.5)

    span = FULL_WIDTH + 6
    height = 22
    frame = bmesh.new()
    for side in (-1, 1):
        x = side * span / 2
        add_box(frame, (1.2, 1.2, height), (x, 0, height / 2))  # posts
        add_box(frame, (2.4, 2.4, 0.6), (x, 0, 0.3))  # footings
    for z in (height - 0.4, height - 4.4):
        add_box(frame, (span, 0.8, 0.8), (0, 0, z))  # top and bottom chords
    bays = 16
    for i in range(bays):
        x0 = -span / 2 + span * i / bays
        x1 = -span / 2 + span * (i + 1) / bays
        mid_x = (x0 + x1) / 2
        diag = math.hypot(x1 - x0, 4.0)
        angle = math.atan2(4.0, x1 - x0) * (1 if i % 2 == 0 else -1)
        add_box(frame, (diag, 0.4, 0.4), (mid_x, 0, height - 2.4), Matrix.Rotation(-angle, 3, "Y"))  # truss diagonals
    gantry = link_mesh("Frame", frame, steel)

    panels, borders = bmesh.new(), bmesh.new()
    for x, w in ((-ROAD_WIDTH / 4, 24), (ROAD_WIDTH / 4, 24)):
        # Drivers travel toward -Y, so they see the +Y side: hang the panels there.
        add_box(panels, (w, 0.3, 8), (x, 0.8, height - 6.5))
        add_box(borders, (w + 0.6, 0.2, 8.6), (x, 0.62, height - 6.5))
    link_mesh("Sign", panels, green)
    link_mesh("SignBorder", borders, white)
    del gantry
    return stats()


PIECES = {
    "RoadTile": build_road_tile,
    "Barrier": build_barrier,
    "LightPole": build_light_pole,
    "SignGantry": build_sign_gantry,
}


def build(name):
    return PIECES[name]()


def build_and_export_all(owner="Nafis"):
    export_path = os.path.join(HERE, "export_fbx.py")
    ns = {"__name__": "export_fbx", "__file__": export_path}
    exec(compile(open(export_path, encoding="utf-8").read(), export_path, "exec"), ns)
    results = {}
    for name, builder in PIECES.items():
        result = builder()
        exported = ns["export"](owner, "Highway" + name)
        results[name] = {"size": result["size"], "total": result["total"], "over": exported["over_limit"]}
    return results
