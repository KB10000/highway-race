"""Zone building kit for task 5 (docs/plan-task5-city.md): the rings between downtown and the
beltway. Original designs, no logos. One collection per building; exported as ZoneKit.fbx with
each building as its own object group named <Zone><Kind><n>, origin at its bottom centre, front
facing -Y (the street). 1 unit = 1 stud.

  Industrial: Warehouse (saw-tooth roof), Factory (chimney + tanks), Depot (roller doors)
  Hood: WalkUp (4-storey brick with fire escapes), CornerStore (awning), Projects (8-storey slab)
  Suburb: House (pitched roof + garage), Duplex, Strip (row of small shops)
  Rural: Farmhouse, Barn (gambrel roof), Silo

Run: blender --background --factory-startup --python tools/blender/zonekit.py
"""

import math
import os

import bmesh
import bpy
from mathutils import Matrix

HERE = os.path.dirname(os.path.abspath(__file__))


def clear():
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)


def mat(name, rgb, rough=0.7, metal=0.0, emit=0.0):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*rgb, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if emit:
        b.inputs["Emission Color"].default_value = (*rgb, 1)
        b.inputs["Emission Strength"].default_value = emit
    return m


M = {}


def mats():
    M.update(
        brick=mat("Brick", (0.45, 0.2, 0.15)),
        brickDark=mat("BrickDark", (0.3, 0.14, 0.11)),
        concrete=mat("Concrete", (0.62, 0.61, 0.58)),
        metal=mat("MetalSheet", (0.55, 0.58, 0.6), 0.45, 0.6),
        rust=mat("Rust", (0.45, 0.25, 0.12), 0.8, 0.3),
        glass=mat("WindowGlass", (0.1, 0.14, 0.2), 0.1, 0.3),
        lit=mat("WindowLit", (1.0, 0.85, 0.55), 0.4, 0.0, 1.5),
        siding=mat("Siding", (0.85, 0.83, 0.76)),
        sidingBlue=mat("SidingBlue", (0.48, 0.6, 0.72)),
        roof=mat("RoofShingle", (0.22, 0.22, 0.24), 0.85),
        red=mat("BarnRed", (0.55, 0.08, 0.06)),
        wood=mat("Wood", (0.5, 0.36, 0.22)),
        awning=mat("Awning", (0.1, 0.45, 0.25)),
        sign=mat("ShopSign", (0.95, 0.3, 0.15), 0.4, 0.0, 2.0),
        steel=mat("Steel", (0.15, 0.15, 0.16), 0.4, 0.8),
    )


def box(bm, size, centre, rot=None):
    r = bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=size, verts=r["verts"])
    if rot is not None:
        bmesh.ops.rotate(bm, verts=r["verts"], cent=(0, 0, 0), matrix=rot)
    bmesh.ops.translate(bm, vec=centre, verts=r["verts"])


def cyl(bm, radius, height, centre, segments=24):
    r = bmesh.ops.create_cone(bm, cap_ends=True, segments=segments, radius1=radius, radius2=radius, depth=height)
    bmesh.ops.translate(bm, vec=centre, verts=r["verts"])


def prism(bm, w, d, h, base_z, centre_y=0.0):
    """Gable roof: triangle across X, running along Y."""
    verts = []
    for y in (centre_y - d / 2, centre_y + d / 2):
        verts.append([bm.verts.new((-w / 2, y, base_z)), bm.verts.new((w / 2, y, base_z)), bm.verts.new((0, y, base_z + h))])
    a, b = verts
    bm.faces.new((a[0], a[1], a[2]))
    bm.faces.new((b[2], b[1], b[0]))
    bm.faces.new((a[0], b[0], b[1], a[1]))
    bm.faces.new((a[1], b[1], b[2], a[2]))
    bm.faces.new((a[2], b[2], b[0], a[0]))


def obj(name, bm, material, group):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    o = bpy.data.objects.new(name, mesh)
    group.objects.link(o)
    mesh.materials.append(material)
    return o


def windows(bm, width, depth, floors, floor_h, per_floor, z0=0.0, front_only=False):
    """Window panes on the front (-Y) and back faces of a box building."""
    pane_w = width / per_floor * 0.55
    for f in range(floors):
        z = z0 + f * floor_h + floor_h * 0.55
        for i in range(per_floor):
            x = -width / 2 + (i + 0.5) * width / per_floor
            box(bm, (pane_w, 0.2, floor_h * 0.45), (x, -depth / 2 - 0.05, z))
            if not front_only:
                box(bm, (pane_w, 0.2, floor_h * 0.45), (x, depth / 2 + 0.05, z))


def building(name):
    group = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(group)
    return group


# ------------------------------------------------------------------ industrial


def warehouse(n, w=90, d=60, h=26):
    g = building(f"IndustrialWarehouse{n}")
    bm = bmesh.new()
    box(bm, (w, d, h), (0, 0, h / 2))
    obj("Walls", bm, M["metal"], g)
    bm = bmesh.new()
    teeth = 5
    for i in range(teeth):  # saw-tooth roof
        x = -w / 2 + (i + 0.5) * w / teeth
        box(bm, (w / teeth, d, 4), (x, 0, h + 2), Matrix.Rotation(math.radians(12), 3, "Y"))
    obj("Roof", bm, M["rust"], g)
    bm = bmesh.new()
    for i in range(3):  # loading doors
        box(bm, (14, 0.5, 16), (-w / 3 + i * w / 3, -d / 2 - 0.2, 8))
    obj("Doors", bm, M["steel"], g)
    return g


def factory(n):
    g = building(f"IndustrialFactory{n}")
    bm = bmesh.new()
    box(bm, (80, 50, 30), (0, 0, 15))
    box(bm, (30, 50, 44), (-25, 0, 22))
    obj("Walls", bm, M["brickDark"], g)
    bm = bmesh.new()
    windows(bm, 80, 50, 2, 13, 8, z0=2)
    obj("Windows", bm, M["lit"], g)
    bm = bmesh.new()
    cyl(bm, 4, 80, (28, 12, 40))  # chimney
    cyl(bm, 7, 22, (52, -10, 11))  # tanks beside it
    cyl(bm, 7, 22, (52, 8, 11))
    obj("Stacks", bm, M["concrete"], g)
    return g


def depot(n):
    g = building(f"IndustrialDepot{n}")
    bm = bmesh.new()
    box(bm, (110, 40, 18), (0, 0, 9))
    obj("Walls", bm, M["concrete"], g)
    bm = bmesh.new()
    for i in range(6):
        box(bm, (12, 0.5, 12), (-50 + 8 + i * 17, -20.2, 6))
    obj("Doors", bm, M["metal"], g)
    return g


# ------------------------------------------------------------------ hood


def walkup(n, floors=4):
    g = building(f"HoodWalkUp{n}")
    w, d, fh = 40, 34, 11
    bm = bmesh.new()
    box(bm, (w, d, floors * fh + 2), (0, 0, (floors * fh + 2) / 2))
    obj("Walls", bm, M["brick"], g)
    bm = bmesh.new()
    windows(bm, w, d, floors, fh, 5)
    obj("Windows", bm, M["glass"], g)
    bm = bmesh.new()
    for f in range(1, floors):  # fire escapes: landings + ladders on the front
        z = f * fh
        box(bm, (16, 4, 0.5), (8, -d / 2 - 2, z))
        box(bm, (0.4, 0.4, fh), (15, -d / 2 - 3.8, z + fh / 2))
    obj("FireEscape", bm, M["steel"], g)
    return g


def corner_store(n):
    g = building(f"HoodCornerStore{n}")
    bm = bmesh.new()
    box(bm, (36, 30, 14), (0, 0, 7))
    obj("Walls", bm, M["brickDark"], g)
    bm = bmesh.new()
    box(bm, (30, 0.3, 7), (0, -15.1, 4.5))
    obj("Windows", bm, M["lit"], g)
    bm = bmesh.new()
    box(bm, (34, 5, 0.6), (0, -17.5, 10), Matrix.Rotation(math.radians(-15), 3, "X"))
    obj("Awning", bm, M["awning"], g)
    bm = bmesh.new()
    box(bm, (18, 0.6, 3), (0, -15.4, 12.5))
    obj("Sign", bm, M["sign"], g)
    return g


def projects(n, floors=8):
    g = building(f"HoodProjects{n}")
    w, d, fh = 70, 26, 10
    bm = bmesh.new()
    box(bm, (w, d, floors * fh), (0, 0, floors * fh / 2))
    obj("Walls", bm, M["brick"], g)
    bm = bmesh.new()
    windows(bm, w, d, floors, fh, 10)
    obj("Windows", bm, M["glass"], g)
    return g


# ------------------------------------------------------------------ suburb


def house(n, siding="siding"):
    g = building(f"SuburbHouse{n}")
    bm = bmesh.new()
    box(bm, (34, 26, 12), (0, 0, 6))
    box(bm, (16, 20, 10), (24, 2, 5))  # garage
    obj("Walls", bm, M[siding], g)
    bm = bmesh.new()
    prism(bm, 38, 30, 9, 12)
    obj("Roof", bm, M["roof"], g)
    bm = bmesh.new()
    windows(bm, 34, 26, 1, 12, 3, front_only=True)
    obj("Windows", bm, M["lit"], g)
    bm = bmesh.new()
    box(bm, (12, 0.4, 8), (24, -8.2, 4))
    obj("GarageDoor", bm, M["concrete"], g)
    return g


def duplex(n):
    g = building(f"SuburbDuplex{n}")
    bm = bmesh.new()
    box(bm, (50, 28, 22), (0, 0, 11))
    obj("Walls", bm, M["sidingBlue"], g)
    bm = bmesh.new()
    prism(bm, 54, 32, 10, 22)
    obj("Roof", bm, M["roof"], g)
    bm = bmesh.new()
    windows(bm, 50, 28, 2, 11, 4)
    obj("Windows", bm, M["glass"], g)
    return g


def strip(n):
    g = building(f"SuburbStrip{n}")
    bm = bmesh.new()
    box(bm, (120, 36, 14), (0, 0, 7))
    obj("Walls", bm, M["concrete"], g)
    bm = bmesh.new()
    for i in range(5):
        box(bm, (18, 0.3, 8), (-48 + i * 24, -18.1, 5))
    obj("Windows", bm, M["lit"], g)
    bm = bmesh.new()
    for i in range(5):
        box(bm, (14, 0.6, 2.5), (-48 + i * 24, -18.4, 11.5))
    obj("Signs", bm, M["sign"], g)
    return g


# ------------------------------------------------------------------ rural


def farmhouse(n):
    g = building(f"RuralFarmhouse{n}")
    bm = bmesh.new()
    box(bm, (36, 28, 20), (0, 0, 10))
    obj("Walls", bm, M["siding"], g)
    bm = bmesh.new()
    prism(bm, 40, 32, 12, 20)
    obj("Roof", bm, M["roof"], g)
    bm = bmesh.new()
    box(bm, (36, 8, 0.6), (0, -18, 9))  # porch roof
    for x in (-16, 0, 16):
        box(bm, (0.8, 0.8, 9), (x, -21, 4.5))
    obj("Porch", bm, M["wood"], g)
    bm = bmesh.new()
    windows(bm, 36, 28, 2, 10, 3)
    obj("Windows", bm, M["lit"], g)
    return g


def barn(n):
    g = building(f"RuralBarn{n}")
    bm = bmesh.new()
    box(bm, (40, 60, 20), (0, 0, 10))
    obj("Walls", bm, M["red"], g)
    bm = bmesh.new()
    # gambrel roof: steep lower panes + shallow upper panes
    for side in (-1, 1):
        box(bm, (13, 62, 0.8), (side * 15, 0, 25), Matrix.Rotation(math.radians(side * -60), 3, "Y"))
        box(bm, (14, 62, 0.8), (side * 6, 0, 32), Matrix.Rotation(math.radians(side * -22), 3, "Y"))
    obj("Roof", bm, M["roof"], g)
    bm = bmesh.new()
    box(bm, (16, 0.5, 16), (0, -30.2, 8))
    obj("Door", bm, M["wood"], g)
    return g


def silo(n):
    g = building(f"RuralSilo{n}")
    bm = bmesh.new()
    cyl(bm, 9, 50, (0, 0, 25))
    obj("Walls", bm, M["concrete"], g)
    bm = bmesh.new()
    r = bmesh.ops.create_uvsphere(bm, u_segments=24, v_segments=8, radius=9)
    bmesh.ops.translate(bm, vec=(0, 0, 50), verts=r["verts"])
    obj("Dome", bm, M["metal"], g)
    return g


def main():
    clear()
    mats()
    built = [
        warehouse(1), warehouse(2, w=120, d=70, h=30), factory(1), depot(1),
        walkup(1), walkup(2, floors=5), corner_store(1), projects(1), projects(2, floors=10),
        house(1), house(2, "sidingBlue"), duplex(1), strip(1),
        farmhouse(1), barn(1), silo(1),
    ]
    # Lay them out in a row so the FBX is easy to read; the game uses each group's own origin.
    # Each building goes under an empty with its name (imports as one model per building).
    for i, g in enumerate(built):
        root = bpy.data.objects.new(g.name, None)
        g.objects.link(root)
        root.location = (i * 160, 0, 0)
        for o in list(g.objects):
            if o is not root:
                o.name = f"{g.name}_{o.name.split('.')[0]}"
                o.parent = root
    ens = {"__name__": "export_fbx", "__file__": os.path.join(HERE, "export_fbx.py")}
    exec(compile(open(ens["__file__"], encoding="utf-8").read(), ens["__file__"], "exec"), ens)
    print("ZONEKIT", len(built), "buildings", ens["export"]("Nafis", "ZoneKit"))


if __name__ == "__main__":
    main()
