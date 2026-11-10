"""Builds the PoliceCruiser model in the current Blender scene (replaces everything in it).

Follows docs/art-pipeline.md: 1 unit = 1 stud, front = -Y, up = +Z, origin at the bottom
centre, every object's transform is identity (vertices are built in place), one object
per colour so each becomes its own MeshPart:

  Body (black paint, roof, light-bar base)   Doors (white panels)   Glass
  Wheels   Rims   LightLeft (red)   LightRight (blue)   PushBar
  Headlights   Taillights

Footprint matches the cruiser collider in src/Abdur/Shared/Config.luau: 7 wide, 15 long;
the body shell is 2.6 tall above the road clearance, the cabin and light bar sit on top.

Run inside Blender (Scripting tab, Blender MCP, or the add-on socket), then export with
tools/blender/export_fbx.py: export("Abdur", "PoliceCruiser").
"""

import math

import bmesh
import bpy
from mathutils import Matrix, Vector

NAME = "PoliceCruiser"

COLORS = {
    "Body": (0.02, 0.02, 0.025, 1.0),
    "Doors": (0.9, 0.9, 0.9, 1.0),
    "Glass": (0.05, 0.08, 0.12, 1.0),
    "Wheels": (0.015, 0.015, 0.015, 1.0),
    "Rims": (0.55, 0.55, 0.58, 1.0),
    "LightLeft": (1.0, 0.04, 0.04, 1.0),
    "LightRight": (0.04, 0.15, 1.0, 1.0),
    "PushBar": (0.08, 0.08, 0.09, 1.0),
    "Headlights": (1.0, 0.97, 0.85, 1.0),
    "Taillights": (0.75, 0.02, 0.02, 1.0),
}
EMISSIVE = {"LightLeft", "LightRight", "Headlights", "Taillights"}

# Layout (studs). Front of the car is -Y.
HALF_WIDTH = 3.3  # body shell; wheels stick out to 3.5 -> 7.0 overall
BODY_FRONT, BODY_REAR = -7.1, 7.46  # taillights add 0.04 -> rear at 7.5
CLEARANCE = 0.55
BODY_TOP = 2.6
HOOD_TOP, TRUNK_TOP = 2.3, 2.45
WHEEL_RADIUS = 1.15
WHEEL_WIDTH = 1.0
WHEEL_X = 2.97  # rim caps (width + 0.06) end at 3.5
WHEEL_Y = 4.6
ROOF_Z = 4.0


def clear_scene():
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for collection in (bpy.data.meshes, bpy.data.materials, bpy.data.cameras, bpy.data.lights):
        for block in list(collection):
            if block.users == 0:
                collection.remove(block)


def make_material(name):
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    color = COLORS[name]
    mat.diffuse_color = color  # viewport / workbench colour
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = color
        bsdf.inputs["Roughness"].default_value = 0.1 if name == "Glass" else 0.45
        if name in EMISSIVE and "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = color
            bsdf.inputs["Emission Strength"].default_value = 2.0
    return mat


def add_box(bm, lo, hi):
    """Axis-aligned box from corner lo to corner hi."""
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
    """Box with a smaller top: bottom/top = (x_half, y_min, y_max, z)."""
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


def add_cylinder_x(bm, centre, radius, width, segments=16):
    """Cylinder whose axis runs along X (a wheel)."""
    result = bmesh.ops.create_cone(
        bm, cap_ends=True, segments=segments, radius1=radius, radius2=radius, depth=width
    )
    bmesh.ops.transform(
        bm,
        matrix=Matrix.Translation(Vector(centre)) @ Matrix.Rotation(math.radians(90), 4, "Y"),
        verts=result["verts"],
    )


def finish(name, bm):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(make_material(name))
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def build_body():
    bm = bmesh.new()
    shell = add_box(bm, (-HALF_WIDTH, BODY_FRONT, CLEARANCE), (HALF_WIDTH, BODY_REAR, BODY_TOP))
    # Slope the hood and trunk down from the cabin.
    for vert in shell:
        if vert.co.z > BODY_TOP - 0.01:
            vert.co.z = HOOD_TOP if vert.co.y < 0 else TRUNK_TOP
    bmesh.ops.bevel(
        bm,
        geom=[e for e in bm.edges],
        offset=0.22,
        segments=2,
        profile=0.5,
        affect="EDGES",
        clamp_overlap=True,
    )
    # Roof slab and light-bar base.
    add_box(bm, (-2.7, -1.7, 3.85), (2.7, 2.75, ROOF_Z))
    add_box(bm, (-2.1, 0.0, ROOF_Z), (2.1, 0.9, ROOF_Z + 0.15))
    return finish("Body", bm)


def build_glass():
    bm = bmesh.new()
    add_frustum(bm, (3.0, -3.0, 3.6, BODY_TOP - 0.25), (2.6, -1.6, 2.65, 3.86))
    return finish("Glass", bm)


def build_doors():
    bm = bmesh.new()
    for side in (-1, 1):
        x0 = side * (HALF_WIDTH - 0.02)
        x1 = side * (HALF_WIDTH + 0.05)
        add_box(bm, (min(x0, x1), -3.2, 0.95), (max(x0, x1), 3.4, 2.2))
    return finish("Doors", bm)


def build_wheels():
    tyres, rims = bmesh.new(), bmesh.new()
    for x in (-WHEEL_X, WHEEL_X):
        for y in (-WHEEL_Y, WHEEL_Y):
            add_cylinder_x(tyres, (x, y, WHEEL_RADIUS), WHEEL_RADIUS, WHEEL_WIDTH)
            add_cylinder_x(rims, (x, y, WHEEL_RADIUS), 0.6, WHEEL_WIDTH + 0.06, segments=12)
    return finish("Wheels", tyres), finish("Rims", rims)


def build_lights():
    left, right = bmesh.new(), bmesh.new()
    z0, z1 = ROOF_Z + 0.15, ROOF_Z + 0.5
    add_box(left, (-2.0, 0.05, z0), (-0.05, 0.85, z1))
    add_box(right, (0.05, 0.05, z0), (2.0, 0.85, z1))
    head, tail = bmesh.new(), bmesh.new()
    for side in (-1, 1):
        xa, xb = sorted((side * 1.9, side * 2.9))
        add_box(head, (xa, BODY_FRONT - 0.04, 1.55), (xb, BODY_FRONT + 0.1, 1.95))
        add_box(tail, (xa, BODY_REAR - 0.1, 1.7), (xb, BODY_REAR + 0.04, 2.1))
    return finish("LightLeft", left), finish("LightRight", right), finish("Headlights", head), finish(
        "Taillights", tail
    )


def build_push_bar():
    bm = bmesh.new()
    front = -7.5
    add_box(bm, (-2.6, front, 1.0), (2.6, front + 0.3, 1.35))
    add_box(bm, (-2.6, front, 1.85), (2.6, front + 0.3, 2.15))
    for x in (-1.8, 1.8):
        add_box(bm, (x - 0.15, front, 0.7), (x + 0.15, BODY_FRONT + 0.05, 2.3))
    return finish("PushBar", bm)


def build():
    clear_scene()
    objects = [build_body(), build_glass(), build_doors(), *build_wheels(), *build_lights(), build_push_bar()]
    for obj in objects:
        obj["Owner"] = "Abdur"
    return objects


def report(objects):
    lo = Vector((math.inf,) * 3)
    hi = Vector((-math.inf,) * 3)
    tris = {}
    for obj in objects:
        for corner in obj.bound_box:
            p = obj.matrix_world @ Vector(corner)
            lo = Vector(map(min, lo, p))
            hi = Vector(map(max, hi, p))
        tris[obj.name] = sum(len(p.vertices) - 2 for p in obj.data.polygons)
    size = hi - lo
    return {
        "size": [round(c, 3) for c in size],
        "min": [round(c, 3) for c in lo],
        "max": [round(c, 3) for c in hi],
        "triangles": tris,
        "total_triangles": sum(tris.values()),
    }


if __name__ == "__main__" or __name__ == "<blender_mcp>":
    print(report(build()))
