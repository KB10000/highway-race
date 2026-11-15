"""Interior prop kit for the walkable skyscraper floors (Nafis 2026-11-15: "every skyscraper
enterable, every floor filled"). Original designs, sized for a scale-1 Roblox avatar (~5 studs
tall, seat height ~1.9, table height ~2.6).

One FBX: art/export/Nafis/InteriorKit.fbx. Every object is named "<Prop>__<Material>"; after the
import Nafis's AI groups them into one Model per prop under Assets/Nafis/InteriorKit/<Prop>
(pivot = bottom centre). Props face -Y (their "front", e.g. a sofa's seat side) like the
other kits; Client/TowerInterior places them by that front.

Run headless:
    blender --background --python tools/blender/propkit.py
"""

import math
import os

import bmesh
import bpy
from mathutils import Matrix

HERE = os.path.dirname(os.path.abspath(__file__))

COLORS = {
    "Wood": ((0.45, 0.3, 0.18), 0.0, 0.55, 0.0),
    "DarkWood": ((0.2, 0.13, 0.08), 0.0, 0.5, 0.0),
    "Metal": ((0.62, 0.64, 0.67), 1.0, 0.3, 0.0),
    "Black": ((0.05, 0.05, 0.055), 0.2, 0.45, 0.0),
    "White": ((0.9, 0.9, 0.88), 0.0, 0.4, 0.0),
    "Fabric": ((0.2, 0.28, 0.4), 0.0, 0.9, 0.0),
    "Leather": ((0.32, 0.16, 0.1), 0.0, 0.5, 0.0),
    "Velvet": ((0.45, 0.08, 0.2), 0.0, 0.85, 0.0),
    "Screen": ((0.3, 0.6, 1.0), 0.0, 0.2, 3.0),
    "Neon": ((1.0, 0.2, 0.75), 0.0, 0.3, 6.0),
    "NeonCyan": ((0.1, 0.9, 1.0), 0.0, 0.3, 6.0),
    "Lamp": ((1.0, 0.88, 0.62), 0.0, 0.3, 5.0),
    "Plant": ((0.16, 0.42, 0.15), 0.0, 0.8, 0.0),
    "Pot": ((0.55, 0.32, 0.22), 0.0, 0.7, 0.0),
    "Glass": ((0.6, 0.75, 0.82), 0.1, 0.05, 0.0),
    "Water": ((0.1, 0.45, 0.65), 0.0, 0.05, 0.4),
    "Felt": ((0.05, 0.38, 0.18), 0.0, 0.9, 0.0),
    "Rubber": ((0.12, 0.12, 0.13), 0.0, 0.9, 0.0),
    "Concrete": ((0.55, 0.55, 0.53), 0.0, 0.9, 0.0),
    "Yellow": ((0.95, 0.72, 0.1), 0.0, 0.5, 0.0),
    "Red": ((0.75, 0.1, 0.1), 0.0, 0.4, 0.0),
    "Marble": ((0.88, 0.87, 0.84), 0.0, 0.15, 0.0),
    "Gold": ((0.9, 0.7, 0.3), 1.0, 0.25, 0.0),
}


def material(name):
    mat = bpy.data.materials.get("Kit" + name)
    if mat:
        return mat
    rgb, metallic, rough, emission = COLORS[name]
    mat = bpy.data.materials.new("Kit" + name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*rgb, 1)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = rough
    if emission:
        bsdf.inputs["Emission Color"].default_value = (*rgb, 1)
        bsdf.inputs["Emission Strength"].default_value = emission
    mat.diffuse_color = (*rgb, 1)
    return mat


class Prop:
    """Collects boxes / cylinders per material for one prop, offset to its slot in the scene."""

    def __init__(self, name, slot):
        self.name = name
        self.ox = slot * 20.0
        self.bms = {}

    def _bm(self, mat):
        if mat not in self.bms:
            self.bms[mat] = bmesh.new()
        return self.bms[mat]

    def box(self, mat, size, center, rz=0.0):
        bm = self._bm(mat)
        res = bmesh.ops.create_cube(bm, size=1.0)
        bmesh.ops.scale(bm, vec=size, verts=res["verts"])
        if rz:
            bmesh.ops.rotate(bm, verts=res["verts"], cent=(0, 0, 0), matrix=Matrix.Rotation(rz, 3, "Z"))
        bmesh.ops.translate(bm, vec=(center[0] + self.ox, center[1], center[2]), verts=res["verts"])

    def cyl(self, mat, radius, height, base, segments=16, top=None, axis="Z"):
        bm = self._bm(mat)
        res = bmesh.ops.create_cone(bm, cap_ends=True, segments=segments, radius1=radius, radius2=top if top is not None else radius, depth=height)
        if axis == "X":
            bmesh.ops.rotate(bm, verts=res["verts"], cent=(0, 0, 0), matrix=Matrix.Rotation(math.pi / 2, 3, "Y"))
            bmesh.ops.translate(bm, vec=(base[0] + self.ox, base[1], base[2]), verts=res["verts"])
        else:
            bmesh.ops.translate(bm, vec=(base[0] + self.ox, base[1], base[2] + height / 2), verts=res["verts"])

    def sphere(self, mat, radius, center):
        bm = self._bm(mat)
        res = bmesh.ops.create_uvsphere(bm, u_segments=12, v_segments=8, radius=radius)
        bmesh.ops.translate(bm, vec=(center[0] + self.ox, center[1], center[2]), verts=res["verts"])

    def link(self):
        for mat, bm in self.bms.items():
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
            me = bpy.data.meshes.new(f"{self.name}__{mat}")
            bm.to_mesh(me)
            bm.free()
            obj = bpy.data.objects.new(me.name, me)
            bpy.context.scene.collection.objects.link(obj)
            me.materials.append(material(mat))
            mod = obj.modifiers.new("Bevel", "BEVEL")
            mod.width = 0.04
            mod.segments = 2
            mod.limit_method = "ANGLE"


def legs(p, mat, w, d, h, inset=0.25, r=0.12):
    for sx in (-1, 1):
        for sy in (-1, 1):
            p.cyl(mat, r, h, (sx * (w / 2 - inset), sy * (d / 2 - inset), 0), 8)


def chair(p, x=0.0, y=0.0, rz=0.0, seat="Fabric"):
    c, s = math.cos(rz), math.sin(rz)

    def at(dx, dy):
        return (x + dx * c - dy * s, y + dx * s + dy * c)

    for dx, dy in ((-0.7, -0.7), (0.7, -0.7), (-0.7, 0.7), (0.7, 0.7)):
        px, py = at(dx, dy)
        p.cyl("Metal", 0.08, 1.8, (px, py, 0), 6)
    p.box(seat, (1.7, 1.7, 0.3), (x, y, 1.9), rz)
    bx, by = at(0, 0.8)
    p.box(seat, (1.7, 0.25, 2.0), (bx, by, 3.0), rz)


# --------------------------------------------------------------------------------------
# Props (front = -Y)
# --------------------------------------------------------------------------------------
def office_desk(p):
    p.box("White", (6, 3, 0.2), (0, 0, 2.6))
    for sx in (-1, 1):
        p.box("Metal", (0.2, 2.6, 2.5), (sx * 2.85, 0, 1.25))
    p.box("White", (5.4, 0.15, 1.4), (0, 1.3, 1.6))  # modesty panel
    p.box("Black", (2.2, 0.15, 1.4), (0, 0.9, 3.6))  # monitor
    p.box("Screen", (2.0, 0.05, 1.2), (0, 0.8, 3.6))
    p.box("Black", (0.3, 0.3, 0.7), (0, 1.0, 2.95))
    p.box("Black", (1.6, 0.5, 0.06), (0, -0.4, 2.73))  # keyboard


def office_chair(p):
    p.cyl("Black", 0.12, 1.6, (0, 0, 0.2), 8)
    for k in range(5):
        a = 2 * math.pi * k / 5
        p.box("Black", (1.2, 0.18, 0.15), (0.6 * math.cos(a), 0.6 * math.sin(a), 0.15), a)
    p.box("Fabric", (1.8, 1.8, 0.35), (0, 0, 1.95))
    p.box("Fabric", (1.7, 0.3, 2.2), (0, 0.85, 3.2))


def meeting_table(p):
    p.box("DarkWood", (12, 5, 0.25), (0, 0, 2.6))
    for sx in (-1, 1):
        p.box("Metal", (0.4, 3.5, 2.5), (sx * 4.5, 0, 1.25))
    for k in range(4):
        for sy in (-1, 1):
            chair(p, -4.5 + k * 3, sy * 3.4, 0 if sy > 0 else math.pi, "Leather")


def file_cabinet(p):
    p.box("Metal", (1.8, 2.4, 4.2), (0, 0, 2.1))
    for z in (0.8, 2.1, 3.4):
        p.box("Black", (0.8, 0.1, 0.15), (0, -1.22, z))


def whiteboard(p):
    p.box("White", (8, 0.2, 4), (0, 0, 4.5))
    p.box("Metal", (8.2, 0.3, 0.2), (0, 0, 2.4))
    for sx in (-1, 1):
        p.cyl("Metal", 0.1, 6.5, (sx * 3.8, 0.3, 0), 6)


def plant(p):
    p.cyl("Pot", 0.9, 1.8, (0, 0, 0), 14, top=1.1)
    p.cyl("Plant", 0.15, 2.5, (0, 0, 1.8), 6)
    for k in range(7):
        a = 2 * math.pi * k / 7
        p.sphere("Plant", 0.9, (0.6 * math.cos(a), 0.6 * math.sin(a), 3.6 + 0.4 * math.sin(k)))
    p.sphere("Plant", 1.0, (0, 0, 4.6))


def water_cooler(p):
    p.box("White", (1.4, 1.4, 3.2), (0, 0, 1.6))
    p.cyl("Water", 0.6, 1.6, (0, 0, 3.2), 14)


def copier(p):
    p.box("White", (3, 2.2, 3.2), (0, 0, 1.6))
    p.box("Black", (2.6, 1.8, 0.2), (0, 0, 3.3))
    p.box("Screen", (0.8, 0.5, 0.05), (0.8, -1.1, 3.0))


def sofa(p):
    p.box("Fabric", (7, 3, 1.4), (0, 0, 1.1))
    p.box("Fabric", (7, 0.8, 2.0), (0, 1.1, 2.4))
    for sx in (-1, 1):
        p.box("Fabric", (0.7, 3, 2.2), (sx * 3.15, 0, 1.5))
    for k in (-1.6, 0, 1.6):
        p.box("Fabric", (2.1, 2.2, 0.5), (k, -0.2, 2.05))
    for sx in (-1, 1):
        for sy in (-1, 1):
            p.cyl("DarkWood", 0.12, 0.4, (sx * 3.2, sy * 1.3, 0), 6)


def coffee_table(p):
    p.box("Glass", (4, 2.2, 0.15), (0, 0, 1.5))
    p.box("DarkWood", (3.6, 1.8, 0.15), (0, 0, 0.6))
    legs(p, "Metal", 4, 2.2, 1.5, 0.2, 0.08)


def tv_stand(p):
    p.box("DarkWood", (7, 1.8, 2.0), (0, 0, 1.0))
    p.box("Black", (6.4, 0.25, 3.6), (0, 0.3, 4.2))
    p.box("Screen", (6.1, 0.05, 3.3), (0, 0.15, 4.2))
    p.box("Black", (0.6, 0.6, 0.3), (0, 0.3, 2.15))


def bed(p):
    p.box("DarkWood", (5.6, 7.6, 1.2), (0, 0, 0.6))
    p.box("White", (5.2, 7.0, 0.8), (0, -0.1, 1.6))
    p.box("Velvet", (5.3, 4.2, 0.2), (0, -1.4, 2.05))  # duvet
    for sx in (-1, 1):
        p.box("White", (2.2, 1.2, 0.5), (sx * 1.3, 2.8, 2.2))
    p.box("DarkWood", (5.8, 0.4, 3.6), (0, 3.9, 1.8))  # headboard


def nightstand(p):
    p.box("DarkWood", (1.8, 1.6, 2.0), (0, 0, 1.0))
    p.cyl("Metal", 0.3, 0.2, (0, 0, 2.0), 10)
    p.cyl("Metal", 0.06, 1.0, (0, 0, 2.2), 6)
    p.cyl("Lamp", 0.55, 0.8, (0, 0, 3.0), 12, top=0.35)


def wardrobe(p):
    p.box("Wood", (5, 2.4, 7.5), (0, 0, 3.75))
    p.box("DarkWood", (0.08, 0.1, 7.0), (0, -1.22, 3.75))
    for sx in (-1, 1):
        p.box("Metal", (0.1, 0.15, 1.0), (sx * 0.3, -1.25, 4.0))


def kitchen(p):
    p.box("White", (10, 2.4, 3.0), (0, 0, 1.5))
    p.box("Marble", (10.2, 2.6, 0.2), (0, 0, 3.1))
    p.box("Metal", (2.0, 1.4, 0.25), (-2.5, -0.1, 3.12))  # sink
    p.cyl("Metal", 0.08, 1.2, (-2.5, 0.8, 3.2), 6)
    p.box("Black", (2.4, 1.8, 0.05), (2.5, 0, 3.22))  # hob
    p.box("White", (10, 1.2, 2.6), (0, 0.6, 7.0))  # wall cupboards
    for x in range(-4, 5, 2):
        p.box("Metal", (0.6, 0.08, 0.1), (x, -1.22, 2.6))


def fridge(p):
    p.box("Metal", (3, 2.6, 7), (0, 0, 3.5))
    p.box("Black", (0.08, 0.1, 6.6), (0, -1.32, 3.5))
    for sx in (-1, 1):
        p.box("Metal", (0.12, 0.25, 2.5), (sx * 0.3, -1.4, 4.2))


def dining_set(p):
    p.box("Wood", (7, 3.6, 0.25), (0, 0, 2.6))
    legs(p, "Wood", 7, 3.6, 2.5, 0.35, 0.15)
    for x in (-2.2, 0, 2.2):
        chair(p, x, -2.5, math.pi, "Fabric")
        chair(p, x, 2.5, 0, "Fabric")


def rug(p):
    p.box("Velvet", (9, 6, 0.06), (0, 0, 0.03))
    p.box("Gold", (8.4, 5.4, 0.07), (0, 0, 0.03))
    p.box("Velvet", (8.0, 5.0, 0.08), (0, 0, 0.04))


def floor_lamp(p):
    p.cyl("Black", 0.7, 0.2, (0, 0, 0), 14)
    p.cyl("Metal", 0.08, 5.4, (0, 0, 0.2), 6)
    p.cyl("Lamp", 0.9, 1.2, (0, 0, 5.6), 14, top=0.6)


def bookshelf(p):
    p.box("DarkWood", (6, 1.6, 8), (0, 0.1, 4))
    colors = ["Red", "Fabric", "Velvet", "Yellow", "Felt", "Leather"]
    for row, z in enumerate((0.6, 2.5, 4.4, 6.3)):
        x = -2.6
        k = row
        while x < 2.5:
            w = 0.3 + 0.15 * ((k * 7) % 3)
            h = 1.2 + 0.2 * ((k * 5) % 3)
            p.box(colors[k % len(colors)], (w, 1.1, h), (x + w / 2, -0.15, z + h / 2))
            x += w + 0.04
            k += 1


def bar_counter(p):
    p.box("DarkWood", (12, 2.4, 3.6), (0, 0, 1.8))
    p.box("Marble", (12.4, 3.0, 0.25), (0, 0, 3.7))
    p.box("Neon", (12, 0.1, 0.15), (0, -1.25, 0.3))
    p.box("DarkWood", (12, 1.0, 6.0), (0, 4.0, 5.0))  # back bar
    for x in range(-5, 6):
        for k, z in enumerate((4.0, 6.0)):
            p.cyl("Glass" if (x + k) % 2 else "Gold", 0.25, 1.2, (x, 3.6, z), 8)


def bar_stool(p):
    p.cyl("Metal", 0.6, 0.15, (0, 0, 0), 12)
    p.cyl("Metal", 0.12, 2.8, (0, 0, 0.15), 8)
    p.cyl("Leather", 0.8, 0.35, (0, 0, 2.9), 14)


def dj_booth(p):
    p.box("Black", (8, 2.6, 3.6), (0, 0, 1.8))
    p.box("NeonCyan", (8.05, 0.1, 0.3), (0, -1.32, 3.2))
    for sx in (-1, 1):
        p.cyl("Metal", 0.8, 0.15, (sx * 2.2, 0, 3.6), 16)
    p.box("Screen", (1.6, 1.0, 0.1), (0, 0.2, 3.7))
    for sx in (-1, 1):
        p.box("Black", (2.2, 2.0, 5.5), (sx * 5.5, 0.5, 2.75))  # speakers
        p.cyl("Metal", 0.8, 0.1, (sx * 5.5, -0.55, 3.6), 14, axis="X")


def lounge_booth(p):
    p.box("Velvet", (8, 3, 1.6), (0, 1.2, 0.8))
    p.box("Velvet", (8, 0.8, 3.2), (0, 2.4, 2.0))
    p.box("Marble", (4, 2.4, 0.2), (0, -1.0, 2.6))
    p.cyl("Gold", 0.25, 2.5, (0, -1.0, 0), 8)


def dance_floor(p):
    for i in range(6):
        for j in range(6):
            p.box("Neon" if (i + j) % 3 == 0 else "NeonCyan" if (i + j) % 3 == 1 else "Black", (2.9, 2.9, 0.15), (-7.5 + i * 3, -7.5 + j * 3, 0.075))


def treadmill(p):
    p.box("Black", (2.6, 6.5, 0.9), (0, 0, 0.45))
    p.box("Rubber", (2.0, 5.6, 0.05), (0, 0, 0.92))
    for sx in (-1, 1):
        p.box("Metal", (0.2, 0.2, 4.0), (sx * 1.2, -2.6, 2.4))
    p.box("Black", (2.6, 0.8, 0.8), (0, -2.8, 4.4))
    p.box("Screen", (1.2, 0.05, 0.5), (0, -3.21, 4.5))


def weight_rack(p):
    p.box("Metal", (8, 0.3, 0.3), (0, 0, 3.2))
    p.box("Metal", (8, 0.3, 0.3), (0, 0, 1.6))
    for sx in (-1, 1):
        p.box("Black", (0.3, 2.4, 4.0), (sx * 3.9, 0, 2.0))
    for k in range(6):
        x = -3 + k * 1.2
        p.cyl("Black", 0.35 + 0.05 * k, 0.9, (x, 0, 2.1), 12, axis="X")


def bench_press(p):
    p.box("Leather", (1.4, 5, 0.4), (0, 0, 1.8))
    p.box("Metal", (1.0, 4.4, 1.6), (0, 0, 0.8))
    for sx in (-1, 1):
        p.box("Metal", (0.2, 0.2, 4.2), (sx * 1.4, 1.8, 2.1))
    p.cyl("Metal", 0.1, 7, (0, 1.8, 4.0), 8, axis="X")
    for sx in (-1, 1):
        p.cyl("Black", 1.0, 0.4, (sx * 3.0, 1.8, 4.0), 16, axis="X")


def punching_bag(p):
    p.box("Metal", (0.3, 2.2, 0.3), (0, 0.9, 9.6))
    p.cyl("Metal", 0.04, 1.4, (0, 0, 8.2), 6)
    p.cyl("Red", 1.0, 4.5, (0, 0, 3.6), 16)


def server_rack(p):
    p.box("Black", (2.6, 3.6, 8), (0, 0, 4))
    for z in range(1, 8):
        p.box("Metal", (2.3, 0.05, 0.6), (0, -1.82, z))
        p.box("NeonCyan" if z % 2 else "Screen", (0.15, 0.06, 0.15), (0.9, -1.85, z))


def workbench(p):
    p.box("Wood", (8, 3, 0.3), (0, 0, 3.0))
    legs(p, "Metal", 8, 3, 3.0, 0.3, 0.15)
    p.box("Metal", (8, 0.2, 3), (0, 1.4, 4.6))  # pegboard
    p.box("Black", (2, 1.4, 1.0), (-2, 0, 3.65))
    p.box("Screen", (1.8, 0.1, 1.2), (2, 0.6, 3.8))


def arcade_cabinet(p):
    p.box("Black", (2.6, 2.6, 6.2), (0, 0, 3.1))
    p.box("Screen", (2.0, 0.1, 1.8), (0, -1.1, 4.6))
    p.box("Black", (2.6, 1.4, 0.4), (0, -1.6, 3.2))
    for x in (-0.6, 0.2, 0.6):
        p.cyl("Red", 0.15, 0.15, (x, -1.8, 3.4), 10)
    p.box("Neon", (2.5, 0.2, 0.8), (0, -1.0, 6.0))


def pool_table(p):
    p.box("DarkWood", (9, 5, 0.6), (0, 0, 2.6))
    p.box("Felt", (8, 4, 0.06), (0, 0, 2.92))
    for sx in (-1, 1):
        for sy in (-1, 1):
            p.box("DarkWood", (0.7, 0.7, 2.4), (sx * 4.0, sy * 2.0, 1.2))
    for k in range(6):
        p.sphere("Red" if k % 2 else "Yellow", 0.22, (-1.0 + k * 0.35, 0.3 * (k % 3 - 1), 3.18))


def vending_machine(p):
    p.box("Red", (3.2, 2.8, 7), (0, 0, 3.5))
    p.box("Glass", (2.0, 0.1, 4.6), (-0.4, -1.42, 4.2))
    for z in (2.6, 3.6, 4.6, 5.6):
        for x in (-1.0, -0.4, 0.2):
            p.box("Yellow" if (x + z) % 2 > 0.5 else "Fabric", (0.45, 0.6, 0.7), (x, -0.9, z))
    p.box("Screen", (0.6, 0.06, 0.8), (1.1, -1.42, 4.6))


def reception_desk(p):
    p.box("White", (12, 2.6, 3.6), (0, 0, 1.8))
    p.box("Marble", (12.4, 3.0, 0.2), (0, 0, 3.7))
    p.box("Gold", (12.05, 0.08, 0.3), (0, -1.32, 2.6))
    p.box("Black", (2.0, 0.15, 1.3), (-2, 0.6, 4.4))
    p.box("Screen", (1.8, 0.05, 1.1), (-2, 0.5, 4.4))


def elevator_doors(p):
    p.box("Marble", (9, 1.0, 11), (0, 0.5, 5.5))  # surround
    for sx in (-1, 1):
        p.box("Metal", (2.95, 0.3, 8.6), (sx * 1.52, -0.05, 4.3))
    p.box("Black", (2.0, 0.2, 0.5), (0, -0.05, 9.6))
    p.box("Screen", (1.6, 0.05, 0.3), (0, -0.16, 9.6))
    p.box("Metal", (0.5, 0.1, 1.2), (3.8, -0.05, 4.4))  # call buttons


def planter(p):
    p.box("Concrete", (8, 3, 2.2), (0, 0, 1.1))
    p.box("Plant", (7.6, 2.6, 0.3), (0, 0, 2.25))
    for k in range(5):
        p.sphere("Plant", 1.0, (-3 + k * 1.5, 0.3 * (k % 2), 3.0))


def indoor_tree(p):
    p.cyl("Concrete", 2.2, 2.0, (0, 0, 0), 18)
    p.cyl("Wood", 0.4, 7.5, (0, 0, 2.0), 10, top=0.25)
    for k in range(9):
        a = 2 * math.pi * k / 9
        p.sphere("Plant", 2.2, (2.0 * math.cos(a), 2.0 * math.sin(a), 9.0 + (k % 3)))
    p.sphere("Plant", 2.6, (0, 0, 11.0))


def fountain(p):
    p.cyl("Marble", 5.0, 1.6, (0, 0, 0), 32)
    p.cyl("Water", 4.5, 0.1, (0, 0, 1.5), 32)
    p.cyl("Marble", 0.8, 3.5, (0, 0, 1.6), 14)
    p.cyl("Marble", 2.0, 0.4, (0, 0, 5.1), 20)
    p.cyl("Water", 0.4, 1.5, (0, 0, 5.5), 10, top=0.1)


def armchair(p):
    p.box("Leather", (3.2, 3.2, 1.6), (0, 0, 1.0))
    p.box("Leather", (3.2, 0.8, 2.6), (0, 1.2, 2.3))
    for sx in (-1, 1):
        p.box("Leather", (0.6, 3.2, 2.2), (sx * 1.3, 0, 1.4))


def reading_table(p):
    p.box("DarkWood", (8, 3.6, 0.25), (0, 0, 2.6))
    legs(p, "DarkWood", 8, 3.6, 2.5, 0.35, 0.18)
    for x in (-2.5, 2.5):
        p.cyl("Metal", 0.06, 1.2, (x, 0, 2.7), 6)
        p.box("Felt", (1.6, 0.6, 0.4), (x, -0.2, 4.0))
        p.box("Lamp", (1.4, 0.4, 0.05), (x, -0.2, 3.78))


def pool_basin(p):
    w, d = 24, 12
    for sx in (-1, 1):
        p.box("White", (0.8, d + 1.6, 1.2), (sx * (w / 2 + 0.4), 0, 0.6))
    for sy in (-1, 1):
        p.box("White", (w, 0.8, 1.2), (0, sy * (d / 2 + 0.4), 0.6))
    p.box("Water", (w, d, 0.1), (0, 0, 0.9))


def lounger(p):
    p.box("White", (2.4, 6, 0.4), (0, 0, 1.2))
    p.box("White", (2.4, 2.4, 0.4), (0, 2.6, 2.0), 0)
    legs(p, "Metal", 2.4, 6, 1.0, 0.2, 0.08)


def pedestal(p):
    p.box("White", (3, 3, 3.6), (0, 0, 1.8))
    p.cyl("Gold", 0.7, 1.2, (0, 0, 3.6), 10, top=0.2)
    p.sphere("Gold", 0.9, (0, 0, 5.3))


def painting(p):
    p.box("Gold", (6.4, 0.3, 4.4), (0, 0, 6.0))
    p.box("Velvet", (5.8, 0.1, 3.8), (0, -0.16, 6.0))
    p.box("Yellow", (2.0, 0.12, 1.6), (-1.0, -0.17, 6.4))
    p.box("Fabric", (2.4, 0.12, 1.2), (1.2, -0.17, 5.4))


def scaffold(p):
    for sx in (-1, 1):
        for sy in (-1, 1):
            p.cyl("Yellow", 0.15, 10, (sx * 3, sy * 1.5, 0), 6)
    for z in (3.5, 7.0):
        p.box("Wood", (6.6, 3.4, 0.25), (0, 0, z))
        p.box("Yellow", (6.6, 0.15, 0.15), (0, -1.6, z + 1.8))


def cement_bags(p):
    for k in range(9):
        x, y, z = -2 + (k % 3) * 2, -0.5 + (k // 3 % 2), 0.4 + (k // 6) * 0.8
        p.box("Concrete", (1.8, 1.2, 0.8), (x, y, z))
    p.box("Wood", (6.4, 3, 0.4), (0, 0, 0.0))


def beam_stack(p):
    for k in range(4):
        p.box("Red", (12, 1.2, 1.2), (0, -1.5 + k % 2 * 3, 0.6 + (k // 2) * 1.3))


PROPS = [
    ("OfficeDesk", office_desk), ("OfficeChair", office_chair), ("MeetingTable", meeting_table),
    ("FileCabinet", file_cabinet), ("Whiteboard", whiteboard), ("Plant", plant),
    ("WaterCooler", water_cooler), ("Copier", copier), ("Sofa", sofa), ("CoffeeTable", coffee_table),
    ("TVStand", tv_stand), ("Bed", bed), ("Nightstand", nightstand), ("Wardrobe", wardrobe),
    ("Kitchen", kitchen), ("Fridge", fridge), ("DiningSet", dining_set), ("Rug", rug),
    ("FloorLamp", floor_lamp), ("Bookshelf", bookshelf), ("BarCounter", bar_counter),
    ("BarStool", bar_stool), ("DJBooth", dj_booth), ("LoungeBooth", lounge_booth),
    ("DanceFloor", dance_floor), ("Treadmill", treadmill), ("WeightRack", weight_rack),
    ("BenchPress", bench_press), ("PunchingBag", punching_bag), ("ServerRack", server_rack),
    ("Workbench", workbench), ("ArcadeCabinet", arcade_cabinet), ("PoolTable", pool_table),
    ("VendingMachine", vending_machine), ("ReceptionDesk", reception_desk),
    ("ElevatorDoors", elevator_doors), ("Planter", planter), ("IndoorTree", indoor_tree),
    ("Fountain", fountain), ("Armchair", armchair), ("ReadingTable", reading_table),
    ("PoolBasin", pool_basin), ("Lounger", lounger), ("Pedestal", pedestal), ("Painting", painting),
    ("Scaffold", scaffold), ("CementBags", cement_bags), ("BeamStack", beam_stack),
]


def build_all():
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for slot, (name, fn) in enumerate(PROPS):
        p = Prop(name, slot)
        fn(p)
        p.link()
    path = os.path.join(HERE, "export_fbx.py")
    ns = {"__name__": "export_fbx", "__file__": path}
    exec(compile(open(path, encoding="utf-8").read(), path, "exec"), ns)
    e = ns["export"]("Nafis", "InteriorKit")
    return {"props": len(PROPS), "objects": len(e["triangles"]), "tris": sum(e["triangles"].values()), "over": e["over_limit"]}


if __name__ == "__main__":
    print("PROPKIT", build_all())
