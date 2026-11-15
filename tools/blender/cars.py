"""Procedural car models for Highway Race (Blender 5.x).

Builds a car from a spec: a lofted, rounded body with cut wheel arches, a glass
cabin that narrows toward the roof, a painted roof, mirrors, lights, trim and
five-spoke wheels. Objects are named for the Roblox side: Body, Glass, Roof,
Mirrors, Headlights, Taillights, Trim, Wheels, Rims.

Follows docs/art-pipeline.md: 1 unit = 1 stud, front = -Y, up = +Z, origin at
the bottom centre. Run from Blender MCP:

    path = r"<repo>/tools/blender/cars.py"
    ns = {"__name__": "cars", "__file__": path}
    exec(compile(open(path, encoding="utf-8").read(), path, "exec"), ns)
    result = ns["build"]("Starter")          # build into the current scene
    result = ns["build_and_export"]("Starter")  # build + export art/export/Nafis/StarterCar.fbx
"""

import math
import os

import bmesh
import bpy
from mathutils import Matrix, Vector

KEEP_OBJECTS = {"PreviewCam", "PreviewSun"}


# ---------------------------------------------------------------- helpers


def clear_scene():
    for obj in list(bpy.data.objects):
        if obj.name not in KEEP_OBJECTS:
            bpy.data.objects.remove(obj, do_unlink=True)
    for mesh in list(bpy.data.meshes):
        if mesh.users == 0:
            bpy.data.meshes.remove(mesh)
    for mat in list(bpy.data.materials):
        if mat.users == 0:
            bpy.data.materials.remove(mat)


def material(name, rgb, metallic=0.0, rough=0.5, emission=0.0):
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*rgb, 1)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = rough
    if emission:
        bsdf.inputs["Emission Color"].default_value = (*rgb, 1)
        bsdf.inputs["Emission Strength"].default_value = emission
    return mat


def lerp(a, b, t):
    return a + (b - a) * t


def sample(curve, y):
    """Smooth lookup on a list of (y, value) keys."""
    if y <= curve[0][0]:
        return curve[0][1]
    for (y0, v0), (y1, v1) in zip(curve, curve[1:]):
        if y <= y1:
            t = (y - y0) / (y1 - y0)
            return lerp(v0, v1, t * t * (3 - 2 * t))
    return curve[-1][1]


def cosine_spacing(a, b, count):
    """`count` values from a to b, packed tighter near both ends (rounder noses)."""
    return [a + (b - a) * (0.5 - 0.5 * math.cos(math.pi * i / (count - 1))) for i in range(count)]


def link_mesh(name, bm, mat):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.materials.append(mat)
    return obj


def loft(name, ys, bottom, top, half_bottom, half_top, mat, ring=40, power=4.0):
    """Rounded cross-sections lofted along Y. Each section is a superellipse
    whose half-width goes from half_bottom (its bottom) to half_top (its top)."""
    bm = bmesh.new()
    rings = []
    for y in ys:
        zb, zt = sample(bottom, y), sample(top, y)
        wb, wt = sample(half_bottom, y), sample(half_top, y)
        zc, hh = (zb + zt) / 2, (zt - zb) / 2
        verts = []
        for i in range(ring):
            a = 2 * math.pi * i / ring
            c, s = math.cos(a), math.sin(a)
            u = math.copysign(abs(c) ** (2 / power), c)
            v = math.copysign(abs(s) ** (2 / power), s)
            verts.append(bm.verts.new((u * lerp(wb, wt, (v + 1) / 2), y, zc + v * hh)))
        rings.append(verts)
    for r0, r1 in zip(rings, rings[1:]):
        for i in range(ring):
            j = (i + 1) % ring
            bm.faces.new((r0[i], r0[j], r1[j], r1[i]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    return link_mesh(name, bm, mat)


def add_box(bm, size, center, rot=None):
    res = bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=size, verts=res["verts"])
    if rot is not None:
        bmesh.ops.rotate(bm, verts=res["verts"], cent=(0, 0, 0), matrix=rot)
    bmesh.ops.translate(bm, vec=center, verts=res["verts"])


def add_wheel_cylinder(bm, radius, depth, center, segments):
    res = bmesh.ops.create_cone(bm, cap_ends=True, segments=segments, radius1=radius, radius2=radius, depth=depth)
    bmesh.ops.rotate(bm, verts=res["verts"], cent=(0, 0, 0), matrix=Matrix.Rotation(math.pi / 2, 3, "Y"))
    bmesh.ops.translate(bm, verts=res["verts"], vec=center)


def select_only(obj):
    for other in bpy.context.selected_objects:
        other.select_set(False)
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj


def apply_modifiers(obj):
    select_only(obj)
    for mod in list(obj.modifiers):
        bpy.ops.object.modifier_apply(modifier=mod.name)


def bevel(obj, width, segments=2, angle=None):
    mod = obj.modifiers.new("Bevel", "BEVEL")
    mod.width = width
    mod.segments = segments
    if angle is not None:
        mod.limit_method = "ANGLE"
        mod.angle_limit = math.radians(angle)
    apply_modifiers(obj)


def smooth(obj, angle=35):
    select_only(obj)
    try:
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(angle))
    except Exception:  # older Blender
        bpy.ops.object.shade_smooth()


def cut_arches(body, axles, radius, height, width, well_depth=1.25):
    """Wheel wells: short cutters on each side only, so the hood and boot stay whole."""
    cutters = []
    for y in axles:
        for side in (-1, 1):
            bm = bmesh.new()
            add_wheel_cylinder(bm, radius, 2 * well_depth, (side * width / 2, y, height), 40)
            cutters.append(link_mesh("ArchCutter", bm, body.data.materials[0]))
    for cutter in cutters:
        mod = body.modifiers.new("Arch", "BOOLEAN")
        mod.operation = "DIFFERENCE"
        mod.object = cutter
        mod.solver = "EXACT"
    apply_modifiers(body)
    for cutter in cutters:
        bpy.data.objects.remove(cutter, do_unlink=True)


# ---------------------------------------------------------------- the car


def build_from_spec(s):
    clear_scene()
    paint = material("Paint", s["paint"], metallic=0.5, rough=0.3)
    glass = material("Glass", (0.04, 0.06, 0.09), metallic=0.2, rough=0.05)
    rubber = material("Rubber", (0.025, 0.025, 0.025), rough=0.85)
    rim = material("Rim", (0.72, 0.72, 0.75), metallic=0.95, rough=0.2)
    head = material("Headlight", (1.0, 0.97, 0.88), emission=3.0)
    tail = material("Taillight", (0.85, 0.03, 0.03), emission=3.0)
    trim = material("Trim", (0.05, 0.05, 0.055), rough=0.55)
    L, W = s["length"], s["width"]
    half = s["body_half"]

    # Body shell with wheel arches.
    body = loft(
        "Body",
        cosine_spacing(-L / 2, L / 2, 48),
        s["body_bottom"],
        s["body_top"],
        half,
        s["body_half_top"],
        paint,
        ring=44,
        power=4.5,
    )
    cut_arches(body, s["axles"], s["wheel_r"] + 0.25, s["wheel_r"] + 0.05, W)
    smooth(body)

    # Glass cabin, narrowing toward the roof, sunk slightly into the body.
    c0, c1 = s["cabin"][0][0], s["cabin"][-1][0]
    belt = s["belt"]
    glass_obj = loft(
        "Glass",
        cosine_spacing(c0, c1, 30),
        [(c0, belt - 0.2), (c1, belt - 0.2)],
        s["cabin"],
        s["cabin_half"],
        s["cabin_half_top"],
        glass,
        ring=32,
        power=3.4,
    )
    smooth(glass_obj)

    # Painted roof panel over the glass.
    r0, r1 = s["roof_span"]
    rys = [r0 + (r1 - r0) * i / 15 for i in range(16)]
    roof = loft(
        "Roof",
        rys,
        [(y, sample(s["cabin"], y) - 0.3) for y in rys],
        [(y, sample(s["cabin"], y) + 0.03) for y in rys],
        [(y, sample(s["cabin_half_top"], y) * 0.86) for y in rys],
        [(y, sample(s["cabin_half_top"], y) * 0.74) for y in rys],
        paint,
        ring=32,
        power=5,
    )
    smooth(roof)

    # Optional cargo box (trucks): a near-square loft behind the cab.
    if "cargo" in s:
        cargo = s["cargo"]
        cargo_paint = material("CargoPaint", cargo.get("paint", (0.92, 0.92, 0.9)), rough=0.6)
        box = loft(
            "Cargo",
            [cargo["y0"] + (cargo["y1"] - cargo["y0"]) * i / 3 for i in range(4)],
            [(cargo["y0"], cargo["z0"]), (cargo["y1"], cargo["z0"])],
            [(cargo["y0"], cargo["z1"]), (cargo["y1"], cargo["z1"])],
            [(cargo["y0"], cargo["half"]), (cargo["y1"], cargo["half"])],
            [(cargo["y0"], cargo["half"]), (cargo["y1"], cargo["half"])],
            cargo_paint,
            ring=36,
            power=14,
        )
        bevel(box, 0.1, 2, angle=30)
        smooth(box)

    # Optional named extra boxes (light bars, stripes, ladders): each entry is
    # {"name", "rgb", "boxes": [((sx, sy, sz), (cx, cy, cz)), ...], "emission"?}.
    for extra in s.get("extras", []):
        mat = material(extra["name"] + "Mat", extra["rgb"], rough=0.4, emission=extra.get("emission", 0.0))
        bm = bmesh.new()
        for size, center in extra["boxes"]:
            add_box(bm, size, center)
        bevel(link_mesh(extra["name"], bm, mat), 0.04)

    # Mirrors on the doors.
    bm = bmesh.new()
    for side in (-1, 1):
        x = side * (sample(s["cabin_half"], s["mirror_y"]) + 0.15)
        add_box(bm, (0.45, 0.3, 0.28), (x, s["mirror_y"], belt + 0.05))
    bevel(link_mesh("Mirrors", bm, paint), 0.08)

    # Lights and black trim, set into the nose and tail.
    hl, tl, tr = bmesh.new(), bmesh.new(), bmesh.new()
    front, rear = -L / 2, L / 2
    # Optional insets (studs) pull the lights / grille back onto rounder noses and tails.
    fi, ri = s.get("front_inset", 0.45), s.get("rear_inset", 0.3)
    for side in (-1, 1):
        add_box(
            hl,
            (1.4, 0.7, 0.3),
            (side * (sample(half, front + fi) - 0.95), front + fi, s["light_z"]),
            Matrix.Rotation(side * 0.22, 3, "Z") @ Matrix.Rotation(-0.35, 3, "X"),  # follows the hood slope
        )
        add_box(
            tl,
            (1.55, 0.5, 0.36),
            (side * (sample(half, rear - ri) - 0.85), rear - ri, s["tail_z"]),
            Matrix.Rotation(-side * 0.2, 3, "Z"),
        )
    add_box(tr, (W * 0.36, 0.5, 0.36), (0, front + fi - 0.13, s["light_z"] - 0.22))  # grille
    add_box(tr, (W * 0.62, 0.5, 0.24), (0, front + fi, s.get("intake_z", 1.12)))  # lower intake
    add_box(tr, (W * 0.7, 0.5, 0.22), (0, rear - ri, s.get("valance_z", 1.0)))  # rear valance
    for name, bm_, mat in (("Headlights", hl, head), ("Taillights", tl, tail), ("Trim", tr, trim)):
        bevel(link_mesh(name, bm_, mat), 0.05)

    # Wheels: tyres plus five-spoke rims.
    tyres, rims = bmesh.new(), bmesh.new()
    track = W / 2 - s["wheel_w"] / 2 - 0.1
    r, w = s["wheel_r"], s["wheel_w"]
    for x in (-track, track):
        for y in s["axles"]:
            add_wheel_cylinder(tyres, r, w, (x, y, r), 32)
            add_wheel_cylinder(rims, r * 0.66, w + 0.04, (x, y, r), 24)
            for k in range(5):
                add_box(rims, (w + 0.08, 0.16, r * 1.24), (x, y, r), Matrix.Rotation(2 * math.pi * k / 5, 3, "X"))
    wheels = link_mesh("Wheels", tyres, rubber)
    bevel(wheels, 0.14, 3, angle=40)
    smooth(wheels, 50)
    link_mesh("Rims", rims, rim)

    return stats()


def stats():
    depsgraph = bpy.context.evaluated_depsgraph_get()
    tris, lo, hi = {}, Vector((1e9,) * 3), Vector((-1e9,) * 3)
    for obj in bpy.context.scene.objects:
        if obj.type != "MESH":
            continue
        evaluated = obj.evaluated_get(depsgraph)
        mesh = evaluated.to_mesh()
        mesh.calc_loop_triangles()
        tris[obj.name] = len(mesh.loop_triangles)
        evaluated.to_mesh_clear()
        for corner in obj.bound_box:
            world = obj.matrix_world @ Vector(corner)
            lo = Vector(map(min, lo, world))
            hi = Vector(map(max, hi, world))
    return {
        "triangles": tris,
        "total": sum(tris.values()),
        "size": [round(v, 2) for v in (hi - lo)],
        "min": [round(v, 2) for v in lo],
    }


# ---------------------------------------------------------------- specs

SPECS = {
    # Player starter car: low two-door coupe. Collider in CarConfig: 7 x 2.2 x 15.
    "Starter": {
        "export_name": "StarterCar",
        "paint": (0.72, 0.05, 0.06),
        "width": 7.0,
        "length": 15.0,
        "body_bottom": [(-7.5, 0.95), (-6.8, 0.55), (6.8, 0.55), (7.5, 0.95)],
        "body_top": [(-7.5, 1.35), (-7.0, 1.95), (-5.0, 2.3), (-2.4, 2.55), (4.6, 2.7), (6.4, 2.65), (7.5, 2.15)],
        "body_half": [(-7.5, 2.6), (-6.6, 3.35), (-4.5, 3.5), (4.5, 3.5), (6.7, 3.4), (7.5, 2.9)],
        "body_half_top": [(-7.5, 2.3), (-6.6, 3.0), (0, 3.2), (6.7, 3.05), (7.5, 2.6)],
        "belt": 2.6,
        "cabin": [(-2.6, 2.6), (-1.6, 3.15), (-0.3, 3.75), (0.4, 3.92), (2.6, 3.92), (3.6, 3.7), (5.0, 2.75)],
        "cabin_half": [(-2.6, 3.0), (0.0, 3.15), (5.0, 2.95)],
        "cabin_half_top": [(-2.6, 2.7), (0.0, 2.55), (5.0, 2.5)],
        "roof_span": (0.1, 3.1),
        "mirror_y": -2.0,
        "light_z": 1.55,
        "tail_z": 2.2,
        "wheel_r": 1.2,
        "wheel_w": 0.95,
        "axles": (-4.55, 4.65),
    },
    # Player: hot hatch, a short, sporty three-door. Collider: 6.9 x 2.4 x 13.
    "HotHatch": {
        "export_name": "HotHatchCar",
        "paint": (0.95, 0.75, 0.05),
        "width": 6.9,
        "length": 13.0,
        "body_bottom": [(-6.5, 0.85), (-6.0, 0.5), (6.0, 0.5), (6.5, 0.85)],
        "body_top": [(-6.5, 1.5), (-6.1, 2.15), (-4.0, 2.45), (-2.3, 2.65), (5.6, 2.8), (6.5, 2.45)],
        "body_half": [(-6.5, 2.85), (-5.8, 3.4), (-3.0, 3.45), (3.0, 3.45), (6.0, 3.4), (6.5, 3.1)],
        "body_half_top": [(-6.5, 2.6), (-5.8, 3.05), (0, 3.15), (6.0, 3.05), (6.5, 2.85)],
        "belt": 2.75,
        "cabin": [(-2.4, 2.75), (-1.3, 3.55), (-0.1, 4.2), (0.5, 4.3), (4.4, 4.25), (5.6, 3.9), (6.25, 3.0)],
        "cabin_half": [(-2.4, 2.95), (0.0, 3.05), (6.25, 2.95)],
        "cabin_half_top": [(-2.4, 2.65), (0.0, 2.6), (6.25, 2.55)],
        "roof_span": (0.4, 4.8),
        "mirror_y": -1.8,
        "light_z": 1.7,
        "tail_z": 2.4,
        "wheel_r": 1.15,
        "wheel_w": 1.0,
        "axles": (-4.1, 4.2),
    },
    # Player: muscle car, long flat hood and a short fastback cabin. Collider: 7.2 x 2.6 x 16.
    "Muscle": {
        "export_name": "MuscleCar",
        "paint": (0.05, 0.12, 0.35),
        "width": 7.2,
        "length": 16.0,
        "body_bottom": [(-8.0, 0.95), (-7.3, 0.55), (7.3, 0.55), (8.0, 0.95)],
        "body_top": [(-8.0, 1.9), (-7.6, 2.55), (-5.5, 2.8), (-1.8, 2.9), (5.6, 2.95), (7.4, 2.9), (8.0, 2.5)],
        "body_half": [(-8.0, 3.1), (-7.2, 3.55), (-4.0, 3.6), (4.0, 3.6), (7.2, 3.6), (8.0, 3.35)],
        "body_half_top": [(-8.0, 2.9), (-7.2, 3.25), (0, 3.3), (7.2, 3.3), (8.0, 3.1)],
        "belt": 2.9,
        "cabin": [(-1.8, 2.9), (-0.9, 3.55), (0.2, 4.05), (0.8, 4.1), (2.6, 4.05), (5.2, 3.2), (6.2, 2.95)],
        "cabin_half": [(-1.8, 3.1), (0.5, 3.15), (6.2, 3.0)],
        "cabin_half_top": [(-1.8, 2.75), (0.5, 2.7), (6.2, 2.6)],
        "roof_span": (0.6, 2.9),
        "mirror_y": -1.4,
        "light_z": 2.15,
        "tail_z": 2.55,
        "wheel_r": 1.3,
        "wheel_w": 1.15,
        "axles": (-5.0, 5.0),
    },
    # Player: supercar, very low and wide with a cab-forward cabin. Collider: 7.4 x 2.0 x 15.5.
    "Supercar": {
        "export_name": "Supercar",
        "paint": (0.85, 0.85, 0.88),
        "width": 7.4,
        "length": 15.5,
        "body_bottom": [(-7.75, 0.7), (-7.1, 0.42), (7.1, 0.42), (7.75, 0.75)],
        "body_top": [(-7.75, 1.05), (-7.0, 1.75), (-4.7, 2.35), (-2.8, 2.3), (3.8, 2.45), (6.6, 2.5), (7.75, 2.15)],
        "body_half": [(-7.75, 2.8), (-6.9, 3.55), (-4.2, 3.7), (4.2, 3.7), (6.9, 3.7), (7.75, 3.45)],
        "body_half_top": [(-7.75, 2.5), (-6.9, 3.15), (0, 3.25), (6.9, 3.3), (7.75, 3.1)],
        "belt": 2.1,
        "cabin": [(-3.4, 2.0), (-2.2, 2.65), (-0.8, 3.25), (0.0, 3.35), (1.6, 3.3), (3.4, 2.9), (5.4, 2.3)],
        "cabin_half": [(-3.4, 2.95), (0.0, 3.1), (5.4, 2.7)],
        "cabin_half_top": [(-3.4, 2.5), (0.0, 2.4), (5.4, 2.2)],
        "roof_span": (-0.4, 2.0),
        "mirror_y": -2.4,
        "light_z": 1.4,
        "tail_z": 2.0,
        "wheel_r": 1.1,
        "wheel_w": 1.2,
        "axles": (-4.7, 4.9),
    },
    # Traffic: everyday four-door sedan, taller and boxier. Collider: 7 x 2.6 x 14.
    "Sedan": {
        "export_name": "TrafficSedan",
        "paint": (0.55, 0.57, 0.6),
        "width": 7.0,
        "length": 14.0,
        "body_bottom": [(-7.0, 1.0), (-6.4, 0.65), (6.4, 0.65), (7.0, 1.0)],
        "body_top": [(-7.0, 1.75), (-6.6, 2.35), (-4.4, 2.65), (-2.6, 2.85), (4.4, 2.95), (6.2, 2.9), (7.0, 2.45)],
        "body_half": [(-7.0, 2.8), (-6.3, 3.35), (-4.0, 3.45), (4.0, 3.45), (6.3, 3.35), (7.0, 3.0)],
        "body_half_top": [(-7.0, 2.6), (-6.3, 3.05), (0, 3.15), (6.3, 3.05), (7.0, 2.75)],
        "belt": 2.9,
        "cabin": [(-2.9, 2.9), (-1.9, 3.75), (-0.9, 4.45), (-0.3, 4.6), (3.0, 4.6), (3.8, 4.35), (4.9, 3.0)],
        "cabin_half": [(-2.9, 3.0), (0.0, 3.1), (4.9, 3.0)],
        "cabin_half_top": [(-2.9, 2.75), (0.0, 2.7), (4.9, 2.65)],
        "roof_span": (-0.2, 3.4),
        "mirror_y": -2.3,
        "light_z": 1.9,
        "tail_z": 2.45,
        "wheel_r": 1.15,
        "wheel_w": 0.9,
        "axles": (-4.3, 4.3),
    },
    # Traffic: short city hatchback with a near-vertical tailgate. Collider: 6.8 x 2.6 x 12.5.
    "Hatchback": {
        "export_name": "TrafficHatchback",
        "paint": (0.12, 0.3, 0.6),
        "width": 6.8,
        "length": 12.5,
        "body_bottom": [(-6.25, 0.95), (-5.7, 0.6), (5.7, 0.6), (6.25, 0.95)],
        "body_top": [(-6.25, 1.7), (-5.9, 2.3), (-3.8, 2.65), (-2.2, 2.85), (5.4, 2.95), (6.25, 2.6)],
        "body_half": [(-6.25, 2.8), (-5.6, 3.3), (-3.0, 3.4), (3.0, 3.4), (5.8, 3.3), (6.25, 3.0)],
        "body_half_top": [(-6.25, 2.6), (-5.6, 3.0), (0, 3.1), (5.8, 3.0), (6.25, 2.8)],
        "belt": 2.9,
        "cabin": [(-2.3, 2.9), (-1.2, 3.8), (0.0, 4.55), (0.6, 4.65), (4.6, 4.6), (5.6, 4.3), (6.05, 3.2)],
        "cabin_half": [(-2.3, 2.95), (0.0, 3.05), (6.05, 2.95)],
        "cabin_half_top": [(-2.3, 2.7), (0.0, 2.65), (6.05, 2.6)],
        "roof_span": (0.4, 5.0),
        "mirror_y": -1.7,
        "light_z": 1.95,
        "tail_z": 2.55,
        "wheel_r": 1.05,
        "wheel_w": 0.85,
        "axles": (-3.9, 3.95),
    },
    # Traffic: tall SUV with big wheels and a long roof. Collider: 7.2 x 3.4 x 15.5.
    "SUV": {
        "export_name": "TrafficSUV",
        "paint": (0.08, 0.08, 0.09),
        "width": 7.2,
        "length": 15.5,
        "body_bottom": [(-7.75, 1.4), (-7.0, 1.05), (7.0, 1.05), (7.75, 1.4)],
        "body_top": [(-7.75, 2.5), (-7.3, 3.2), (-5.0, 3.55), (-3.2, 3.75), (6.6, 3.95), (7.75, 3.6)],
        "body_half": [(-7.75, 3.0), (-7.0, 3.5), (-4.0, 3.6), (4.0, 3.6), (7.0, 3.55), (7.75, 3.3)],
        "body_half_top": [(-7.75, 2.8), (-7.0, 3.25), (0, 3.35), (7.0, 3.3), (7.75, 3.1)],
        "belt": 3.9,
        "cabin": [(-3.3, 3.9), (-2.3, 4.9), (-1.2, 5.75), (-0.6, 5.85), (6.4, 5.85), (7.1, 5.6), (7.45, 4.0)],
        "cabin_half": [(-3.3, 3.2), (0.0, 3.3), (7.45, 3.2)],
        "cabin_half_top": [(-3.3, 2.95), (0.0, 2.9), (7.45, 2.85)],
        "roof_span": (-0.6, 6.6),
        "mirror_y": -2.7,
        "light_z": 2.8,
        "tail_z": 3.3,
        "wheel_r": 1.5,
        "wheel_w": 1.05,
        "axles": (-4.9, 4.9),
    },
    # Traffic: box truck, a short cab plus a tall cargo box. Collider: 7.6 x 4 x 22.
    "BoxTruck": {
        "export_name": "TrafficBoxTruck",
        "paint": (0.85, 0.85, 0.82),
        "width": 7.6,
        "length": 22.0,
        "body_bottom": [(-11.0, 1.6), (-10.4, 1.3), (10.6, 1.3), (11.0, 1.6)],
        "body_top": [(-11.0, 3.4), (-10.5, 4.0), (-9.0, 4.3), (-5.6, 4.4), (-5.2, 2.6), (11.0, 2.6)],
        "body_half": [(-11.0, 3.4), (-10.4, 3.75), (10.6, 3.75), (11.0, 3.5)],
        "body_half_top": [(-11.0, 3.2), (-10.4, 3.5), (10.6, 3.5), (11.0, 3.3)],
        "belt": 4.3,
        "cabin": [(-10.3, 4.3), (-9.6, 5.9), (-9.1, 7.1), (-8.7, 7.3), (-6.0, 7.3), (-5.7, 4.4)],
        "cabin_half": [(-10.3, 3.4), (-8.0, 3.5), (-5.7, 3.4)],
        "cabin_half_top": [(-10.3, 3.0), (-8.0, 3.1), (-5.7, 3.1)],
        "roof_span": (-8.7, -6.1),
        "mirror_y": -9.4,
        "light_z": 3.0,
        "tail_z": 2.3,
        "wheel_r": 1.5,
        "wheel_w": 1.2,
        "axles": (-7.4, 6.6),
        "cargo": {"y0": -5.4, "y1": 11.0, "z0": 2.4, "z1": 10.0, "half": 3.8},
    },
}


def scaled(base, export_name, paint, length, width, height=1.0, ride=0.0, **overrides):
    """A new spec from an existing one: stretched to `length` x `width`, heights
    scaled by `height` and lifted by `ride` (studs), then `overrides` applied."""
    b = SPECS[base]
    ky, kx = length / b["length"], width / b["width"]

    def ys(curve, scale_value):
        return [(y * ky, v * scale_value) for y, v in curve]

    def zs(curve):
        return [(y * ky, z * height + ride) for y, z in curve]

    s = {
        "export_name": export_name,
        "paint": paint,
        "width": width,
        "length": length,
        "body_bottom": zs(b["body_bottom"]),
        "body_top": zs(b["body_top"]),
        "body_half": ys(b["body_half"], kx),
        "body_half_top": ys(b["body_half_top"], kx),
        "belt": b["belt"] * height + ride,
        "cabin": zs(b["cabin"]),
        "cabin_half": ys(b["cabin_half"], kx),
        "cabin_half_top": ys(b["cabin_half_top"], kx),
        "roof_span": (b["roof_span"][0] * ky, b["roof_span"][1] * ky),
        "mirror_y": b["mirror_y"] * ky,
        "light_z": b["light_z"] * height + ride,
        "tail_z": b["tail_z"] * height + ride,
        "wheel_r": b["wheel_r"],
        "wheel_w": b["wheel_w"],
        "axles": (b["axles"][0] * ky, b["axles"][1] * ky),
    }
    s.update(overrides)
    return s


# Newer player cars (2026-11-11), shaped from the closest existing body. Colliders
# match CarConfig.Vehicles. Exported as <Name>Car.fbx; import to Assets/Nafis/Vehicles/<Id>.
SPECS["Rally"] = scaled(  # rally hatch: hot hatch on taller suspension, chunkier tyres
    "HotHatch", "RallyCar", (0.9, 0.92, 0.95), 13.0, 6.9, height=1.0, ride=0.25, wheel_r=1.25, wheel_w=1.1
)
SPECS["Coupe"] = scaled(  # sports coupe: the starter's lines, longer and lower
    "Starter", "CoupeCar", (0.05, 0.3, 0.18), 15.0, 7.2, height=0.92, wheel_r=1.2, wheel_w=1.1
)
SPECS["Hypercar"] = scaled(  # hypercar: supercar, even lower and wider
    "Supercar", "HypercarCar", (0.95, 0.42, 0.05), 15.5, 7.4, height=0.9, wheel_w=1.3
)
SPECS["Armored"] = scaled(  # armoured SUV: the SUV, longer, wider, heavier tyres
    "SUV", "ArmoredCar", (0.13, 0.14, 0.12), 17.0, 7.8, height=1.0, wheel_r=1.6, wheel_w=1.25
)
# Bastion armour (only the Bastion uses this skin): bull bar, window guard bars, door plates,
# rock sliders, roof rails and a rear spare-wheel carrier. The roof gun is its own model
# (tools/blender/roofgun.py), mounted at runtime.
_steel = (0.08, 0.08, 0.09)
_plate = (0.17, 0.19, 0.14)
SPECS["Armored"]["extras"] = [
    {"name": "BullBar", "rgb": _steel, "boxes": [
        ((0.35, 0.35, 2.4), (-2.2, -8.75, 2.2)), ((0.35, 0.35, 2.4), (2.2, -8.75, 2.2)),
        ((5.2, 0.35, 0.35), (0, -8.75, 3.4)), ((5.2, 0.35, 0.3), (0, -8.75, 1.6)),
        ((0.3, 0.6, 0.3), (-2.2, -8.4, 1.6)), ((0.3, 0.6, 0.3), (2.2, -8.4, 1.6)),
    ]},
    {"name": "WindowGuards", "rgb": _steel, "boxes": [
        ((0.12, 8.2, 0.12), (side * x, 3.1, z)) for side in (-1, 1) for x, z in ((3.5, 4.4), (3.4, 4.9), (3.28, 5.35))
    ] + [
        ((0.12, 0.12, 1.15), (side * 3.4, y, 4.88)) for side in (-1, 1) for y in (-0.8, 1.2, 3.2, 5.2, 7.0)
    ]},
    {"name": "DoorPlates", "rgb": _plate, "boxes": [
        ((0.14, 3.6, 1.3), (side * 3.93, y, 2.75)) for side in (-1, 1) for y in (-1.3, 2.7)
    ]},
    {"name": "RockSliders", "rgb": _steel, "boxes": [
        ((0.4, 8.8, 0.4), (side * 3.95, 0.0, 1.15)) for side in (-1, 1)
    ]},
    {"name": "RoofRails", "rgb": _steel, "boxes": [
        ((0.25, 5.5, 0.25), (side * 2.5, 4.6, 6.1)) for side in (-1, 1)
    ] + [
        ((0.3, 0.3, 0.4), (side * 2.5, y, 5.85)) for side in (-1, 1) for y in (2.2, 7.0)
    ]},
    {"name": "SpareWheel", "rgb": (0.05, 0.05, 0.05), "boxes": [((2.5, 0.7, 2.5), (0, 8.75, 3.0))]},
]
SPECS["Pickup"] = {  # pickup: short crew cab up front and a covered bed behind
    **scaled("SUV", "PickupCar", (0.55, 0.08, 0.06), 17.0, 7.6, height=0.9, wheel_r=1.45),
    "cabin": [(-3.4, 3.5), (-2.4, 4.4), (-1.4, 5.1), (-0.8, 5.2), (2.6, 5.2), (3.0, 3.6)],
    "cabin_half": [(-3.4, 3.15), (0.0, 3.25), (3.0, 3.15)],
    "cabin_half_top": [(-3.4, 2.9), (0.0, 2.85), (3.0, 2.8)],
    "roof_span": (-0.8, 2.6),
    "cargo": {"y0": 3.1, "y1": 8.4, "z0": 2.6, "z1": 3.9, "half": 3.7, "paint": (0.12, 0.12, 0.13)},
}


# 2026-11-11 afternoon: a twin-turbo V8 grand tourer for tier 4 and a turbo-4 sport sedan.
SPECS["GT"] = scaled(  # GT-R8: the supercar's lines, longer, a touch taller, wide tyres
    "Supercar", "GTCar", (0.7, 0.03, 0.05), 16.2, 7.5, height=0.97, wheel_w=1.3
)
SPECS["SportSedan"] = scaled(  # sport sedan: the traffic sedan, lowered, sport wheels
    "Sedan", "SportSedanCar", (0.1, 0.12, 0.16), 14.6, 7.1, height=0.92, ride=-0.12, wheel_r=1.22, wheel_w=1.05
)


# 2026-11-12 new roster, Tier 1 (own shapes, no logos). Same physics boxes as their current
# skins (CarConfig BODY_SIZE): sedans 14.5 x 7.1, the hatch 13 x 6.9. Exported as <Id>Car.fbx;
# import to Assets/Nafis/Vehicles/<Id>, then CarConfig Skin = "<Id>".
SPECS["TLS"] = scaled(  # Akura TLS A-Spec: long, low sport sedan with a fastback roof
    "Sedan", "TLSCar", (0.55, 0.06, 0.08), 14.5, 7.1, height=0.9, ride=-0.12, wheel_r=1.22, wheel_w=1.05
)
SPECS["ElantisN"] = scaled(  # Hyundra Elantis N: sharp compact sedan, sitting low on big wheels
    "Sedan", "ElantisNCar", (0.12, 0.35, 0.75), 14.5, 7.1, height=0.88, ride=-0.15, wheel_r=1.25, wheel_w=1.1
)
SPECS["CivixR"] = scaled(  # Hondo Civix Type-RS: wide hot hatch, chunky tyres
    "HotHatch", "CivixRCar", (0.92, 0.93, 0.95), 13.0, 6.9, height=0.95, ride=-0.08, wheel_r=1.22, wheel_w=1.15
)
SPECS["MercC3"] = scaled(  # Mersedez C3: tall, smooth luxury sedan
    "Sedan", "MercC3Car", (0.08, 0.08, 0.1), 14.5, 7.1, height=0.98, wheel_r=1.18, wheel_w=1.0
)

# Tier 2 (2026-11-12), same idea: closest body, stretched to the current collider (Coupe 15 x 7.2,
# SportSedan 14.5 x 7.1). Import to Assets/Nafis/Vehicles/<Id>, then Skin = "<Id>".
SPECS["AvdiS5"] = scaled(  # Avdi S5: clean two-door coupe, silver
    "Starter", "AvdiS5Car", (0.6, 0.63, 0.66), 15.0, 7.2, height=0.95, wheel_r=1.2, wheel_w=1.05
)
SPECS["BmvM44"] = scaled(  # BMV M44 Gran: four-door fastback, low and wide, deep blue
    "Sedan", "BmvM44Car", (0.08, 0.16, 0.42), 15.0, 7.2, height=0.9, ride=-0.1, wheel_r=1.22, wheel_w=1.1
)
SPECS["KamriTRS"] = scaled(  # Toyoda Kamri TRS: lowered family sedan, white
    "Sedan", "KamriTRSCar", (0.9, 0.9, 0.9), 14.5, 7.1, height=0.9, ride=-0.12, wheel_r=1.2, wheel_w=1.05
)
SPECS["NissonZed"] = scaled(  # Nisson Zed: long-nose sports coupe, yellow
    "Coupe", "NissonZedCar", (0.95, 0.72, 0.08), 15.0, 7.2, height=0.9, wheel_r=1.25, wheel_w=1.15
)

# Tier 3 + 4 (2026-11-12): Muscle 16 x 7.2, SportSedan 14.5 x 7.1, Coupe 15 x 7.2, Supercar 15.5 x 7.4.
SPECS["Stallion"] = scaled(  # Fjord Stallion 5.0: muscle fastback, blue
    "Muscle", "StallionCar", (0.1, 0.22, 0.62), 16.0, 7.2, height=0.95
)
SPECS["BmvM3"] = scaled(  # BMV M3 Comp: aggressive sport sedan, green
    "Sedan", "BmvM3Car", (0.32, 0.58, 0.22), 14.5, 7.1, height=0.9, ride=-0.12, wheel_r=1.25, wheel_w=1.15
)
SPECS["Suprema"] = scaled(  # Toyoda Suprema Mk4: rounded 90s coupe, orange-red
    "Coupe", "SupremaCar", (0.85, 0.2, 0.06), 15.0, 7.2, height=0.88, wheel_r=1.22, wheel_w=1.1
)
SPECS["MercC63"] = scaled(  # Mersedez C63 AMV: muscular luxury sedan, near-black
    "Sedan", "MercC63Car", (0.13, 0.13, 0.15), 14.5, 7.1, height=0.92, ride=-0.1, wheel_r=1.22, wheel_w=1.1
)
SPECS["AvdiRS3"] = scaled(  # Avdi RS3: compact sport sedan, green
    "Sedan", "AvdiRS3Car", (0.14, 0.38, 0.24), 14.5, 7.1, height=0.92, ride=-0.12, wheel_r=1.2, wheel_w=1.1
)
SPECS["Porshe991"] = scaled(  # Porshe 991 S: rear-engined sports coupe, low round roof, white
    "Starter", "Porshe991Car", (0.92, 0.92, 0.9), 15.0, 7.2, height=0.88, wheel_r=1.22, wheel_w=1.15
)
SPECS["CorvettZR1"] = scaled(  # Corvett Z06: mid-engine supercar, red
    "Supercar", "CorvettZR1Car", (0.8, 0.05, 0.05), 15.5, 7.4, height=1.0, wheel_w=1.25
)
SPECS["NissonGTX"] = scaled(  # Nisson GT-X: heavy all-wheel-drive GT, grey
    "GT", "NissonGTXCar", (0.4, 0.42, 0.45), 15.0, 7.2, height=1.02, wheel_w=1.2
)
SPECS["AvdiR8"] = scaled(  # Avdi R8 V10: mid-engine supercar, dark blue
    "Supercar", "AvdiR8Car", (0.06, 0.1, 0.3), 15.5, 7.4, height=1.0, wheel_w=1.2
)

# Tier 5 (2026-11-12): Hypercar 15.5 x 7.4, GT 16 x 7.5.
SPECS["Hurricane"] = scaled(  # Lamborgo Hurricane STO: wedge-shaped track supercar, lime
    "Hypercar", "HurricaneCar", (0.45, 0.85, 0.08), 15.5, 7.4, height=0.95, wheel_w=1.3
)
SPECS["Ferrara812"] = scaled(  # Ferrara 812: long-bonnet front-engine V12 GT, red
    "GT", "Ferrara812Car", (0.75, 0.03, 0.03), 16.0, 7.5, height=0.98, wheel_w=1.25
)
SPECS["McLaronP1"] = scaled(  # McLaron P-1: low teardrop hypercar, papaya orange
    "Hypercar", "McLaronP1Car", (0.98, 0.45, 0.05), 15.5, 7.4, height=0.9, wheel_w=1.3
)
SPECS["Chyron"] = scaled(  # Bugatto Chyron: wide, heavy hypercar, two-tone blue
    "Hypercar", "ChyronCar", (0.05, 0.12, 0.4), 15.5, 7.4, height=1.0, wheel_w=1.35
)


# Emergency traffic (Server/Traffic, rare): light bars "LightBarA" / "LightBarB" flash in
# turn at runtime (Client/CarLights). Exported as TrafficAmbulance / TrafficFireTruck.
def _emergency(base_name, export_name, paint, length, cargo_paint, bar_y, bar_z, extras):
    spec = scaled(base_name, export_name, paint, length, 7.6, height=1.0)
    k = length / SPECS[base_name]["length"]
    cargo = dict(SPECS[base_name]["cargo"])
    cargo.update({"y0": cargo["y0"] * k, "y1": cargo["y1"] * k, "paint": cargo_paint})
    spec["cargo"] = cargo
    spec["extras"] = [
        {"name": "LightBarA", "rgb": (1.0, 0.1, 0.1), "emission": 3.0, "boxes": [((1.6, 0.8, 0.45), (-1.2, bar_y, bar_z))]},
        {"name": "LightBarB", "rgb": (1.0, 0.95, 0.9), "emission": 3.0, "boxes": [((1.6, 0.8, 0.45), (1.2, bar_y, bar_z))]},
    ] + extras
    return spec


_k_amb = 18.0 / 22.0
SPECS["Ambulance"] = _emergency(
    "BoxTruck", "TrafficAmbulance", (0.95, 0.95, 0.93), 18.0, (0.96, 0.96, 0.94), -7.4 * _k_amb, 7.55,
    [
        {"name": "Stripe", "rgb": (0.85, 0.08, 0.08), "boxes": [((7.75, 15.0 * _k_amb, 0.9), (0, 2.8 * _k_amb, 5.2))]},
        # Corner lights on the box, alternating with the cab bar.
        {"name": "LightBarB2", "rgb": (1.0, 0.1, 0.1), "emission": 3.0,
         "boxes": [((0.5, 0.5, 0.5), (-3.6, 10.6 * _k_amb, 9.7)), ((0.5, 0.5, 0.5), (3.6, 10.6 * _k_amb, 9.7))]},
    ],
)
_k_fire = 26.0 / 22.0
SPECS["FireTruck"] = _emergency(
    "BoxTruck", "TrafficFireTruck", (0.75, 0.05, 0.05), 26.0, (0.72, 0.05, 0.05), -7.4 * _k_fire, 7.55,
    [
        {"name": "Ladder", "rgb": (0.75, 0.76, 0.78),
         "boxes": [((0.3, 20.0, 0.3), (-1.2, 2.4 * _k_fire, 10.4)), ((0.3, 20.0, 0.3), (1.2, 2.4 * _k_fire, 10.4))]
         + [((2.4, 0.2, 0.2), (0, -6.6 + i * 1.6, 10.4)) for i in range(13)]},
        {"name": "Stripe", "rgb": (0.95, 0.85, 0.2), "boxes": [((7.75, 26.0 * 0.62, 0.5), (0, 2.8 * _k_fire, 4.0))]},
    ],
)


def build(name):
    return build_from_spec(SPECS[name])


def build_and_export(name, owner="Nafis"):
    result = build(name)
    export_path = os.path.join(os.path.dirname(__file__), "export_fbx.py")
    ns = {"__name__": "export_fbx", "__file__": export_path}
    exec(compile(open(export_path, encoding="utf-8").read(), export_path, "exec"), ns)
    result["export"] = ns["export"](owner, SPECS[name]["export_name"])
    return result
