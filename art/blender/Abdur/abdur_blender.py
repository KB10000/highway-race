"""Shared helpers for Abdur's Blender generator scripts (art/blender/Abdur/*.py).

Every generator builds its model in place (object transforms stay identity), one object
per colour so each becomes its own MeshPart, following docs/art-pipeline.md:
1 unit = 1 stud, front = -Y, up = +Z, origin at the bottom centre.

Generators load this with:
    import os, sys
    sys.dont_write_bytecode = True  # no __pycache__ in the repo
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import abdur_blender as ab
"""

import math

import bmesh
import bpy
from mathutils import Matrix, Vector

EMISSIVE_NAMES = {"LightLeft", "LightRight", "Headlights", "Taillights", "Reflectors", "Glow", "RimLights", "Emitter", "Dome", "LightBar", "Core", "RiftRing"}


def clear_scene():
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for collection in (bpy.data.meshes, bpy.data.materials, bpy.data.cameras, bpy.data.lights):
        for block in list(collection):
            if block.users == 0:
                collection.remove(block)


def make_material(name, color, roughness=0.45, emissive=False):
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.diffuse_color = color  # viewport / workbench colour
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = color
        bsdf.inputs["Roughness"].default_value = roughness
        if emissive and "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = color
            bsdf.inputs["Emission Strength"].default_value = 2.0
    return mat


def add_box(bm, lo, hi):
    """Axis-aligned box from corner lo to corner hi. Returns its verts."""
    lo, hi = Vector(lo), Vector(hi)
    size = hi - lo
    centre = (lo + hi) / 2
    result = bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.transform(
        bm,
        matrix=Matrix.Translation(centre) @ Matrix.Diagonal((size.x, size.y, size.z, 1.0)),
        verts=result["verts"],
    )
    return result["verts"]


def add_frustum(bm, bottom, top):
    """Box with a different-size top: bottom/top = (x_half, y_min, y_max, z)."""
    bx, by0, by1, bz = bottom
    tx, ty0, ty1, tz = top
    v = [
        bm.verts.new(p)
        for p in [
            (-bx, by0, bz), (bx, by0, bz), (bx, by1, bz), (-bx, by1, bz),
            (-tx, ty0, tz), (tx, ty0, tz), (tx, ty1, tz), (-tx, ty1, tz),
        ]
    ]
    for face in [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]:
        bm.faces.new([v[i] for i in face])


def add_cylinder(bm, centre, radius, depth, axis="X", segments=16):
    """Capped cylinder along an axis (X = wheel)."""
    result = bmesh.ops.create_cone(
        bm, cap_ends=True, segments=segments, radius1=radius, radius2=radius, depth=depth
    )
    rotation = {
        "X": Matrix.Rotation(math.radians(90), 4, "Y"),
        "Y": Matrix.Rotation(math.radians(90), 4, "X"),
        "Z": Matrix.Identity(4),
    }[axis]
    bmesh.ops.transform(bm, matrix=Matrix.Translation(Vector(centre)) @ rotation, verts=result["verts"])
    return result["verts"]


def add_prism_y(bm, profile, y0, y1):
    """Extrudes a closed XZ polygon `profile` [(x, z), ...] from y0 to y1."""
    front = [bm.verts.new((x, y0, z)) for x, z in profile]
    back = [bm.verts.new((x, y1, z)) for x, z in profile]
    n = len(profile)
    bm.faces.new(front)
    bm.faces.new(list(reversed(back)))
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new([front[i], front[j], back[j], back[i]])


def bevel_all(bm, offset, segments=2):
    bmesh.ops.bevel(
        bm,
        geom=list(bm.edges),
        offset=offset,
        segments=segments,
        profile=0.5,
        affect="EDGES",
        clamp_overlap=True,
    )


def finish(name, bm, color, roughness=0.45):
    """Turns a bmesh into a scene object named `name` with its own material."""
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(make_material(name, color, roughness, emissive=name in EMISSIVE_NAMES))
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj["Owner"] = "Abdur"
    return obj


def report(objects):
    """Overall size, bounds and per-object triangle counts."""
    lo = Vector((math.inf,) * 3)
    hi = Vector((-math.inf,) * 3)
    tris = {}
    for obj in objects:
        for corner in obj.bound_box:
            p = obj.matrix_world @ Vector(corner)
            lo = Vector(map(min, lo, p))
            hi = Vector(map(max, hi, p))
        tris[obj.name] = sum(len(p.vertices) - 2 for p in obj.data.polygons)
    return {
        "size": [round(c, 3) for c in hi - lo],
        "min": [round(c, 3) for c in lo],
        "max": [round(c, 3) for c in hi],
        "triangles": tris,
        "total_triangles": sum(tris.values()),
    }
