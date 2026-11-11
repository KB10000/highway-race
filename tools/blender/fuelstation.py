"""Highway fuel station for Highway Race (Blender 5.x). Original design.

A canopy on four pillars over two pump islands (four pumps, each its own object so
the game can blow them up one by one), a small shop with a glass front and a tall
price sign. Objects: Canopy, Pillars, Islands, Pump1..Pump4, Shop, ShopGlass,
ShopTrim, Sign, SignPanel.

Pipeline as docs/art-pipeline.md: 1 unit = 1 stud, front (road side) = -X... the
station's long side faces the road along -X; up = +Z; origin at ground centre.

    path = r"<repo>/tools/blender/fuelstation.py"
    ns = {"__name__": "fuelstation", "__file__": path}
    exec(compile(open(path, encoding="utf-8").read(), path, "exec"), ns)
    ns["build_and_export"]()   # art/export/Nafis/CityFuelStation.fbx
"""

import os

import bmesh
import bpy
from mathutils import Matrix

KEEP_OBJECTS = {"PreviewCam", "PreviewSun"}


def clear_scene():
    for obj in list(bpy.data.objects):
        if obj.name not in KEEP_OBJECTS:
            bpy.data.objects.remove(obj, do_unlink=True)
    for block in (bpy.data.meshes, bpy.data.materials):
        for item in list(block):
            if item.users == 0:
                block.remove(item)


def material(name, rgb, metallic=0.0, rough=0.5, emission=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*rgb, 1)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = rough
    if emission > 0:
        bsdf.inputs["Emission Color"].default_value = (*rgb, 1)
        bsdf.inputs["Emission Strength"].default_value = emission
    mat.diffuse_color = (*rgb, 1)
    return mat


def box(bm, size, center):
    geom = bmesh.ops.create_cube(bm, size=1.0)
    verts = geom["verts"]
    bmesh.ops.scale(bm, vec=size, verts=verts)
    bmesh.ops.translate(bm, vec=center, verts=verts)


def cylinder(bm, radius, depth, center, segments=16):
    geom = bmesh.ops.create_cone(
        bm, cap_ends=True, segments=segments, radius1=radius, radius2=radius, depth=depth
    )
    bmesh.ops.translate(bm, vec=center, verts=geom["verts"])


def make(name, build, mat, bevel=0.06):
    bm = bmesh.new()
    build(bm)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(mat)
    if bevel > 0:
        mod = obj.modifiers.new("Bevel", "BEVEL")
        mod.width = bevel
        mod.segments = 2
        mod.limit_method = "ANGLE"
    return obj


def build():
    clear_scene()
    white = material("CanopyWhite", (0.92, 0.92, 0.9), rough=0.4)
    red = material("BrandRed", (0.78, 0.08, 0.06), rough=0.35)
    concrete = material("Concrete", (0.6, 0.6, 0.58), rough=0.9)
    steel = material("Steel", (0.7, 0.72, 0.75), metallic=0.8, rough=0.3)
    pump_body = material("PumpBody", (0.85, 0.85, 0.82), rough=0.4)
    glass = material("Glass", (0.1, 0.16, 0.2), metallic=0.2, rough=0.05)
    trim = material("Trim", (0.08, 0.08, 0.09), rough=0.6)
    light = material("Lightbox", (1.0, 0.95, 0.8), emission=2.5)

    # Canopy: a 44 x 26 roof at 11 studs with a red fascia band and lights underneath.
    def canopy(bm):
        box(bm, (26, 44, 1.6), (0, 0, 11.8))

    make("Canopy", canopy, white, 0.15)

    def fascia(bm):
        box(bm, (26.4, 44.4, 0.9), (0, 0, 12.1))

    make("CanopyBand", fascia, red, 0.08)

    def canopy_lights(bm):
        for x in (-6, 6):
            for y in (-15, -5, 5, 15):
                box(bm, (3.5, 1.2, 0.15), (x, y, 10.95))

    make("CanopyLights", canopy_lights, light, 0)

    def pillars(bm):
        for x in (-8, 8):
            for y in (-14, 14):
                box(bm, (1.4, 1.4, 11), (x, y, 5.5))

    make("Pillars", pillars, steel, 0.1)

    # Two raised pump islands along the road direction (Y), pumps on each.
    def islands(bm):
        for x in (-6, 6):
            box(bm, (3.2, 30, 0.5), (x, 0, 0.25))

    make("Islands", islands, concrete, 0.12)

    index = 0
    for x in (-6, 6):
        for y in (-8, 8):
            index += 1

            def pump(bm, x=x, y=y):
                box(bm, (1.6, 2.6, 4.2), (x, y, 2.6))  # cabinet
                box(bm, (1.7, 2.7, 0.5), (x, y, 4.95))  # top cap
                box(bm, (0.2, 1.6, 1.0), (x - 0.85, y, 3.6))  # screen bezel (road side)
                box(bm, (0.2, 1.6, 1.0), (x + 0.85, y, 3.6))
                cylinder(bm, 0.12, 2.2, (x - 0.95, y + 0.9, 2.4), 8)  # hose
                cylinder(bm, 0.12, 2.2, (x + 0.95, y - 0.9, 2.4), 8)

            make(f"Pump{index}", pump, pump_body, 0.05)

    def pump_stripes(bm):
        for x in (-6, 6):
            for y in (-8, 8):
                box(bm, (1.65, 2.65, 0.6), (x, y, 1.0))

    make("PumpStripes", pump_stripes, red, 0.03)

    # Shop: behind the canopy (away from the road, +X), glass front facing the pumps.
    def shop(bm):
        box(bm, (14, 22, 9), (22, 0, 4.5))

    make("Shop", shop, white, 0.12)

    def shop_glass(bm):
        box(bm, (0.3, 16, 5.5), (14.9, 0, 3.6))

    make("ShopGlass", shop_glass, glass, 0.02)

    def shop_trim(bm):
        box(bm, (14.6, 22.6, 1.2), (22, 0, 9.4))  # roof edge
        box(bm, (0.5, 3.6, 7), (14.85, 9.2, 3.5))  # door frame
        box(bm, (0.4, 22.4, 1.0), (14.95, 0, 7.2))  # sign band

    make("ShopTrim", shop_trim, red, 0.05)

    # Tall price sign by the road.
    def sign(bm):
        box(bm, (1.2, 1.2, 22), (-16, -20, 11))

    make("Sign", sign, steel, 0.08)

    def sign_panel(bm):
        box(bm, (1.2, 8, 9), (-16, -20, 24.5))

    make("SignPanel", sign_panel, red, 0.15)

    def sign_light(bm):
        box(bm, (1.3, 6.4, 4), (-16, -20, 25.2))

    make("SignLight", sign_light, light, 0)

    # The model's own frame: rotate so the road side faces -Y in Roblox terms is not
    # needed; the game places it with its -X side toward the road.
    for obj in bpy.context.scene.objects:
        if obj.type == "MESH":
            obj.select_set(True)
    return {"objects": [o.name for o in bpy.context.scene.objects if o.type == "MESH"]}


def build_and_export():
    result = build()
    export_path = os.path.join(os.path.dirname(__file__), "export_fbx.py")
    ns = {"__name__": "export_fbx", "__file__": export_path}
    exec(compile(open(export_path, encoding="utf-8").read(), export_path, "exec"), ns)
    result["export"] = ns["export"]("Nafis", "CityFuelStation")
    return result


_ = Matrix  # (kept for parity with the other builders)
