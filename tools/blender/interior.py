"""Car interior for first person (Blender 5.x): steering wheel, dashboard with a
speedometer and rev counter, centre console and gear stick.

Laid out around the driver: the origin (0,0,0) is the top centre of the
driver's seat, the driver faces -Y, up is +Z, sized for a full-size (scale 1)
Roblox avatar. The game scales the whole interior with the driver and places
its origin on the seat, so the wheel and shifter are always within reach.

Objects (names are used by the game):
  Dashboard, GaugeCluster, SpeedFace, RpmFace, SpeedNeedle, RpmNeedle,
  GearDisplay, SteeringColumn, SteeringWheel, Console, ShifterBase,
  ShifterStick, ShifterKnob
Needles point straight up (12 o'clock) with their pivot at the dial centre.

Run from Blender MCP:
    path = r"<repo>/tools/blender/interior.py"
    ns = {"__name__": "interior", "__file__": path}
    exec(compile(open(path, encoding="utf-8").read(), path, "exec"), ns)
    result = ns["build_and_export"]()
"""

import math
import os

import bmesh
import bpy
from mathutils import Matrix, Vector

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

# Key positions (studs, full-size driver).
# NOTE: the FBX -> Roblox import mirrors X (Blender +X ends up as Roblox -X), so
# things on the driver's RIGHT in Roblox (car centre, console) sit at NEGATIVE X here.
CAR_CENTRE_X = -1.4  # the driver sits 1.4 left of the car's centre line
WHEEL_CENTRE = Vector((0.0, -1.75, 2.35))
WHEEL_TILT = math.radians(62)  # wheel plane leans back toward the driver
WHEEL_RADIUS = 0.78
CLUSTER_CENTRE = Vector((0.0, -2.55, 2.75))
DIAL_RADIUS = 0.3
DIAL_SPACING = 0.36
SHIFTER_BASE = Vector((-1.25, -1.1, 0.75))


def add_cylinder(bm, radius, depth, matrix, segments=24):
    res = bmesh.ops.create_cone(bm, cap_ends=True, segments=segments, radius1=radius, radius2=radius, depth=depth)
    bmesh.ops.transform(bm, matrix=matrix, verts=res["verts"])


def add_torus(bm, major, minor, matrix, segments=40, ring=10):
    verts = []
    for i in range(segments):
        a = 2 * math.pi * i / segments
        row = []
        for j in range(ring):
            b = 2 * math.pi * j / ring
            r = major + minor * math.cos(b)
            row.append(bm.verts.new(matrix @ Vector((r * math.cos(a), r * math.sin(a), minor * math.sin(b)))))
        verts.append(row)
    for i in range(segments):
        for j in range(ring):
            a, b = verts[i][j], verts[(i + 1) % segments][j]
            c, d = verts[(i + 1) % segments][(j + 1) % ring], verts[i][(j + 1) % ring]
            bm.faces.new((a, b, c, d))


def wheel_matrix():
    # Torus/cylinders are built in the XY plane (axis Z); tilt so the axis points at the driver.
    return Matrix.Translation(WHEEL_CENTRE) @ Matrix.Rotation(WHEEL_TILT, 4, "X")


def dial_matrix(x_offset):
    # Dial faces the driver (+Y side), axis along Y.
    return Matrix.Translation(CLUSTER_CENTRE + Vector((x_offset, 0.12, 0))) @ Matrix.Rotation(math.pi / 2, 4, "X")


def build():
    clear_scene()
    dash = material("DashPlastic", (0.05, 0.05, 0.055), rough=0.7)
    trim = material("DashTrim", (0.16, 0.16, 0.17), metallic=0.4, rough=0.4)
    face = material("GaugeFace", (0.02, 0.02, 0.025), rough=0.4)
    needle = material("Needle", (1.0, 0.25, 0.1), emission=4.0)
    leather = material("Leather", (0.04, 0.04, 0.045), rough=0.6)
    chrome = material("Chrome", (0.8, 0.8, 0.82), metallic=1.0, rough=0.15)
    display = material("GearDisplay", (0.02, 0.06, 0.08), rough=0.3)

    # Dashboard: a wide slab under the windshield, centred on the car (driver sits 1.4 left).
    bm = bmesh.new()
    add_box(bm, (6.0, 1.4, 0.9), (CAR_CENTRE_X, -2.9, 2.05))
    add_box(bm, (6.0, 0.6, 1.4), (CAR_CENTRE_X, -3.4, 1.3))
    bevel(link_mesh("Dashboard", bm, dash), 0.12, 2, angle=40)

    # Instrument cluster hood and the two dial faces.
    bm = bmesh.new()
    add_box(bm, (1.3, 0.55, 0.85), CLUSTER_CENTRE + Vector((0, -0.25, 0)))
    add_box(bm, (1.35, 0.4, 0.12), CLUSTER_CENTRE + Vector((0, -0.05, 0.47)))  # visor
    bevel(link_mesh("GaugeCluster", bm, trim), 0.06, 2)
    # Mirrored X: speedometer on the driver's left in Roblox = +X here.
    for name, x in (("SpeedFace", DIAL_SPACING), ("RpmFace", -DIAL_SPACING)):
        bm = bmesh.new()
        add_cylinder(bm, DIAL_RADIUS, 0.04, dial_matrix(x), segments=32)
        link_mesh(name, bm, face)
    for name, x in (("SpeedNeedle", DIAL_SPACING), ("RpmNeedle", -DIAL_SPACING)):
        bm = bmesh.new()
        centre = CLUSTER_CENTRE + Vector((x, 0.16, 0))
        add_box(bm, (0.035, 0.02, DIAL_RADIUS * 0.85), centre + Vector((0, 0, DIAL_RADIUS * 0.42)))
        link_mesh(name, bm, needle)
    bm = bmesh.new()
    add_box(bm, (0.24, 0.05, 0.18), CLUSTER_CENTRE + Vector((0, 0.13, -0.18)))
    link_mesh("GearDisplay", bm, display)

    # Steering column and wheel (rim + three spokes + hub).
    bm = bmesh.new()
    start = WHEEL_CENTRE + Vector((0, -0.1, 0.05))
    end = CLUSTER_CENTRE + Vector((0, -0.4, -0.45))
    direction = end - start
    rot = direction.to_track_quat("Z", "Y").to_matrix().to_4x4()
    add_cylinder(bm, 0.09, direction.length, Matrix.Translation((start + end) / 2) @ rot, segments=12)
    link_mesh("SteeringColumn", bm, trim)
    bm = bmesh.new()
    m = wheel_matrix()
    add_torus(bm, WHEEL_RADIUS, 0.075, m)
    add_cylinder(bm, 0.2, 0.12, m, segments=20)  # hub
    for angle in (math.radians(180), math.radians(0), math.radians(270)):
        spoke = m @ Matrix.Rotation(angle, 4, "Z") @ Matrix.Translation((WHEEL_RADIUS / 2, 0, 0))
        r = bmesh.ops.create_cube(bm, size=1.0)
        bmesh.ops.scale(bm, vec=(WHEEL_RADIUS, 0.12, 0.05), verts=r["verts"])
        bmesh.ops.transform(bm, matrix=spoke, verts=r["verts"])
    wheel = link_mesh("SteeringWheel", bm, leather)
    smooth(wheel, 50)

    # Centre console and gear stick (right of the driver).
    bm = bmesh.new()
    add_box(bm, (0.9, 2.6, 0.75), (SHIFTER_BASE.x, -1.3, 0.375))
    bevel(link_mesh("Console", bm, dash), 0.08, 2)
    bm = bmesh.new()
    add_box(bm, (0.42, 0.55, 0.06), SHIFTER_BASE + Vector((0, 0, 0.03)))
    link_mesh("ShifterBase", bm, leather)
    bm = bmesh.new()
    add_cylinder(bm, 0.04, 0.55, Matrix.Translation(SHIFTER_BASE + Vector((0, 0, 0.3))), segments=10)
    link_mesh("ShifterStick", bm, chrome)
    bm = bmesh.new()
    res = bmesh.ops.create_icosphere(bm, subdivisions=2, radius=0.12)
    bmesh.ops.translate(bm, verts=res["verts"], vec=SHIFTER_BASE + Vector((0, 0, 0.62)))
    smooth(link_mesh("ShifterKnob", bm, leather), 60)

    return stats()


def build_and_export(owner="Nafis"):
    result = build()
    export_path = os.path.join(HERE, "export_fbx.py")
    ns = {"__name__": "export_fbx", "__file__": export_path}
    exec(compile(open(export_path, encoding="utf-8").read(), export_path, "exec"), ns)
    result["export"] = ns["export"](owner, "CarInterior")
    return result
