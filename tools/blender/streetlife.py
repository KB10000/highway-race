"""Street-life props for the city (Blender 5.x), original designs, for Abdur's NPCs.

Each piece is its own FBX in art/export/Nafis (import to Assets/Nafis/City/<Name>):
  CityCafe        shopfront + terrace: glass front, awning, counter inside, 4 tables + chairs
  CityClub        club front: canopy with a neon frame, double door, rope posts + rope,
                  a short bar visible inside, a dark interior box behind the doors
  CityShopA/B     shop interiors (shelves + counter) that sit behind a shopfront
  CityBench, CityBusShelter, CityFoodCart

Conventions (docs/art-pipeline.md): 1 unit = 1 stud, up = +Z, origin at ground level.
Shopfronts face -Y (the street side); the building line is Y = 0, interiors go +Y.

    path = r"<repo>/tools/blender/streetlife.py"
    ns = {"__name__": "streetlife", "__file__": path}
    exec(compile(open(path, encoding="utf-8").read(), path, "exec"), ns)
    ns["build_and_export"]("CityCafe")
"""

import os

HERE = os.path.dirname(__file__)
_fs = {"__name__": "fuelstation", "__file__": os.path.join(HERE, "fuelstation.py")}
exec(compile(open(_fs["__file__"], encoding="utf-8").read(), _fs["__file__"], "exec"), _fs)
clear_scene, material, box, cylinder, make = (
    _fs["clear_scene"],
    _fs["material"],
    _fs["box"],
    _fs["cylinder"],
    _fs["make"],
)


def mats():
    return {
        "wall": material("Wall", (0.55, 0.42, 0.34), rough=0.85),
        "frame": material("Frame", (0.08, 0.09, 0.1), rough=0.5),
        "glass": material("Glass", (0.12, 0.18, 0.22), metallic=0.2, rough=0.05),
        "wood": material("Wood", (0.45, 0.28, 0.16), rough=0.7),
        "metal": material("Metal", (0.62, 0.64, 0.66), metallic=0.8, rough=0.35),
        "cloth_green": material("AwningGreen", (0.1, 0.35, 0.22), rough=0.8),
        "cloth_red": material("RopeRed", (0.6, 0.05, 0.08), rough=0.6),
        "warm": material("WarmLight", (1.0, 0.82, 0.55), emission=2.0),
        "neon_pink": material("NeonPink", (1.0, 0.2, 0.7), emission=6.0),
        "neon_blue": material("NeonBlue", (0.2, 0.5, 1.0), emission=6.0),
        "dark": material("Interior", (0.06, 0.05, 0.07), rough=0.9),
        "white": material("White", (0.9, 0.9, 0.88), rough=0.5),
    }


def table_set(bm_tables, bm_chairs, x, y):
    box(bm_tables, (2.4, 2.4, 0.15), (x, y, 2.6))
    box(bm_tables, (0.25, 0.25, 2.5), (x, y, 1.3))
    box(bm_tables, (1.2, 1.2, 0.1), (x, y, 0.05))
    for dx, dy in ((-1.8, 0), (1.8, 0)):
        box(bm_chairs, (1.2, 1.2, 0.15), (x + dx, y + dy, 1.6))
        box(bm_chairs, (0.15, 1.2, 1.4), (x + dx + (0.6 if dx > 0 else -0.6), y + dy, 2.3))
        for lx in (-0.5, 0.5):
            for ly in (-0.5, 0.5):
                box(bm_chairs, (0.12, 0.12, 1.55), (x + dx + lx, y + dy + ly, 0.78))


def cafe(m):
    make("Facade", lambda bm: (box(bm, (26, 1, 14), (0, 0, 7)), None)[1], m["wall"], 0.05)

    def front(bm):
        box(bm, (22, 0.4, 0.6), (0, -0.6, 10.2))  # header
        for x in (-11, -3.5, 3.5, 11):
            box(bm, (0.5, 0.4, 10), (x, -0.6, 5))  # mullions

    make("Frame", front, m["frame"], 0.03)
    make("ShopGlass", lambda bm: box(bm, (21.5, 0.15, 9.6), (0, -0.55, 5)), m["glass"], 0)

    def awning(bm):
        box(bm, (24, 5, 0.3), (0, -3.1, 11.4))
        box(bm, (24, 0.3, 1.4), (0, -5.5, 10.8))

    make("Awning", awning, m["cloth_green"], 0.05)

    def interior(bm):
        box(bm, (24, 12, 0.3), (0, 6.5, 0.15))  # floor
        box(bm, (24, 0.5, 12), (0, 12.6, 6))  # back wall
        box(bm, (10, 2.2, 3.6), (4, 9.5, 1.8))  # counter

    make("Interior", interior, m["wood"], 0.05)
    make("InteriorLights", lambda bm: [box(bm, (1.2, 1.2, 0.3), (x, 5, 11.6)) for x in (-8, 0, 8)], m["warm"], 0)
    tb, ch = __import__("bmesh").new(), __import__("bmesh").new()
    for x in (-8.5, -3, 3, 8.5):
        table_set(tb, ch, x, -9)

    def done(name, bm, mat):
        import bpy

        mesh = bpy.data.meshes.new(name)
        bm.to_mesh(mesh)
        bm.free()
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        obj.data.materials.append(mat)

    done("Tables", tb, m["metal"])
    done("Chairs", ch, m["wood"])
    make("Sign", lambda bm: box(bm, (10, 0.4, 1.6), (0, -0.9, 12.4)), m["warm"], 0.05)


def club(m):
    make("Facade", lambda bm: box(bm, (26, 1, 16), (0, 0, 8)), m["dark"], 0.05)

    def doors(bm):
        box(bm, (2.6, 0.3, 8), (-1.4, -0.6, 4))
        box(bm, (2.6, 0.3, 8), (1.4, -0.6, 4))

    make("Doors", doors, m["frame"], 0.04)

    def canopy(bm):
        box(bm, (12, 7, 0.6), (0, -3.6, 10))
        for x in (-5.6, 5.6):
            box(bm, (0.4, 0.4, 10), (x, -6.8, 5))

    make("Canopy", canopy, m["frame"], 0.06)

    def neon(bm):
        box(bm, (12.4, 0.2, 0.3), (0, -7.2, 10.4))
        box(bm, (0.3, 0.2, 2.4), (-6.1, -7.2, 9.2))
        box(bm, (0.3, 0.2, 2.4), (6.1, -7.2, 9.2))
        box(bm, (8, 0.3, 2.2), (0, -0.7, 13))  # sign panel

    make("NeonFrame", neon, m["neon_pink"], 0)
    make("NeonTrim", lambda bm: box(bm, (26, 0.3, 0.3), (0, -0.7, 15.6)), m["neon_blue"], 0)

    def rope_posts(bm):
        for i in range(6):
            x = -12 + i * 2.2
            cylinder(bm, 0.2, 3.2, (x, -9, 1.6), 10)
            cylinder(bm, 0.45, 0.2, (x, -9, 0.1), 12)

    make("RopePosts", rope_posts, m["metal"], 0)

    def rope(bm):
        for i in range(5):
            box(bm, (2.0, 0.15, 0.15), (-10.9 + i * 2.2, -9, 2.9))

    make("Rope", rope, m["cloth_red"], 0)

    def interior(bm):
        box(bm, (24, 14, 0.3), (0, 7.5, 0.15))
        box(bm, (24, 0.5, 14), (0, 14.6, 7))
        box(bm, (14, 2.2, 3.8), (0, 11, 1.9))  # bar

    make("Interior", interior, m["dark"], 0.05)
    make("BarLights", lambda bm: box(bm, (14, 0.3, 0.3), (0, 9.8, 3.9)), m["neon_blue"], 0)


def shop(m, variant):
    def interior(bm):
        box(bm, (22, 12, 0.3), (0, 6.5, 0.15))
        box(bm, (22, 0.5, 12), (0, 12.6, 6))

    make("Interior", interior, m["white"], 0.05)

    def shelves(bm):
        rows = (-6, 0, 6) if variant == "A" else (-7, -2.5, 2, 6.5)
        for x in rows:
            box(bm, (1.6, 7, 6), (x, 6.5, 3))
            for z in (1.2, 2.8, 4.4):
                box(bm, (2.0, 7.2, 0.15), (x, 6.5, z))

    make("Shelves", shelves, m["wood"] if variant == "A" else m["metal"], 0.04)
    make("Counter", lambda bm: box(bm, (6, 2, 3.4), (7 if variant == "A" else -7, 2.5, 1.7)), m["frame"], 0.05)
    make("InteriorLights", lambda bm: [box(bm, (6, 0.8, 0.2), (x, 6, 11.6)) for x in (-6, 6)], m["warm"], 0)


def bench(m):
    def seat(bm):
        for i in range(4):
            box(bm, (6, 0.45, 0.15), (0, -0.7 + i * 0.5, 1.6))
        for i in range(3):
            box(bm, (6, 0.15, 0.45), (0, 1.0, 2.2 + i * 0.5))

    make("Seat", seat, m["wood"], 0.03)
    make("Legs", lambda bm: [box(bm, (0.25, 2.2, 1.6), (x, 0, 0.8)) for x in (-2.6, 2.6)], m["frame"], 0.03)


def bus_shelter(m):
    def frame(bm):
        for x in (-6, 6):
            for y in (-1.5, 1.5):
                box(bm, (0.3, 0.3, 8), (x, y, 4))
        box(bm, (12.6, 3.6, 0.3), (0, 0, 8.1))
        box(bm, (5, 0.6, 0.15), (0, 1.0, 1.6))  # bench

    make("Frame", frame, m["frame"], 0.03)
    make("Panels", lambda bm: (box(bm, (12, 0.1, 6.5), (0, 1.6, 4.4)), box(bm, (0.1, 3, 6.5), (6, 0, 4.4))), m["glass"], 0)
    make("AdPanel", lambda bm: box(bm, (0.2, 2.6, 5), (-6.05, 0, 4.2)), m["warm"], 0)


def food_cart(m):
    make("Cart", lambda bm: box(bm, (6, 3, 3.4), (0, 0, 2.6)), m["metal"], 0.06)

    def wheels(bm):
        for x in (-2.2, 2.2):
            for y in (-1.6, 1.6):
                cylinder(bm, 0.8, 0.3, (x, y, 0.8), 14)

    make("Wheels", wheels, m["frame"], 0)
    import math

    def umbrella(bm):
        cylinder(bm, 0.12, 5, (0, 0, 6.5), 8)
        box(bm, (7, 7, 0.2), (0, 0, 9.0))

    make("Umbrella", umbrella, m["cloth_red"], 0)
    make("Awning", lambda bm: box(bm, (6.2, 0.2, 0.8), (0, -1.6, 4.6)), m["warm"], 0.02)
    _ = math


BUILDERS = {
    "CityCafe": cafe,
    "CityClub": club,
    "CityShopA": lambda m: shop(m, "A"),
    "CityShopB": lambda m: shop(m, "B"),
    "CityBench": bench,
    "CityBusShelter": bus_shelter,
    "CityFoodCart": food_cart,
}


def build(name):
    clear_scene()
    BUILDERS[name](mats())
    import bpy

    return {"objects": [o.name for o in bpy.context.scene.objects if o.type == "MESH"]}


def build_and_export(name):
    result = build(name)
    export_path = os.path.join(HERE, "export_fbx.py")
    ns = {"__name__": "export_fbx", "__file__": export_path}
    exec(compile(open(export_path, encoding="utf-8").read(), export_path, "exec"), ns)
    result["export"] = ns["export"]("Nafis", name)
    return result
