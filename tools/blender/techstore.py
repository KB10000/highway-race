"""Hero building 2 (overnight plan A21): a walk-in tech store, original design - a two-storey
glass-front box with a bright open sales floor: long wooden display tables with phones,
tablets and laptops, glowing screen walls, an accessories wall, a checkout counter and a
light ceiling. No brand names or logos.

One FBX: art/export/Nafis/TechStore.fbx -> import to Assets/Nafis/City/TechStore.
Server/TechStore places it and adds colliders matching SHELL below (keep in sync).

Conventions: 1 unit = 1 stud, up = +Z, origin = ground centre, the glass front faces -Y.
Footprint 80 (X) x 60 (Y), height 30.

Run headless:
    blender --background --python tools/blender/techstore.py
"""

import os

HERE = os.path.dirname(os.path.abspath(__file__))
_fs = {"__name__": "fuelstation", "__file__": os.path.join(HERE, "fuelstation.py")}
exec(compile(open(_fs["__file__"], encoding="utf-8").read(), _fs["__file__"], "exec"), _fs)
clear_scene, material, box, cylinder, make = (
    _fs["clear_scene"],
    _fs["material"],
    _fs["box"],
    _fs["cylinder"],
    _fs["make"],
)

# Shell: x -40..40, y -30..30, z 0..30, walls 1 thick; the front (-Y) is glass with a
# 16-wide door gap at x -8..8, z 0..12.
SHELL = {"hx": 40, "hy": 30, "h": 30, "wall": 1.0, "door_half": 8, "door_h": 12}


def mats():
    return {
        "shell": material("StoreShell", (0.82, 0.83, 0.85), metallic=0.3, rough=0.4),
        "glass": material("StoreGlass", (0.55, 0.7, 0.8), metallic=0.1, rough=0.03),
        "floor": material("StoreFloor", (0.78, 0.76, 0.72), rough=0.35),
        "wood": material("TableWood", (0.62, 0.45, 0.28), rough=0.5),
        "device": material("Device", (0.08, 0.08, 0.09), metallic=0.5, rough=0.2),
        "screen": material("Screen", (0.35, 0.65, 1.0), emission=4.0),
        "light": material("CeilingLight", (1.0, 1.0, 0.97), emission=7.0),
        "white": material("Fixture", (0.95, 0.95, 0.95), rough=0.6),
    }


def bx(bm, x0, x1, y0, y1, z0, z1):
    box(bm, (x1 - x0, y1 - y0, z1 - z0), ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2))


def store(m):
    S = SHELL
    hx, hy, h, w = S["hx"], S["hy"], S["h"], S["wall"]

    def shell(bm):
        bx(bm, -hx, -hx + w, -hy, hy, 0, h)  # side walls
        bx(bm, hx - w, hx, -hy, hy, 0, h)
        bx(bm, -hx, hx, hy - w, hy, 0, h)  # back wall
        bx(bm, -hx, hx, -hy, hy, h - 1.2, h)  # roof
        bx(bm, -hx, hx, -hy, -hy + w, h - 6, h - 1.2)  # sign band over the glass
        for x in (-hx + 0.5, -20, -S["door_half"] - 0.5, S["door_half"] + 0.5, 20, hx - 0.5):  # mullions
            bx(bm, x - 0.5, x + 0.5, -hy, -hy + w, 0, h - 6)

    make("Shell", shell, m["shell"], 0.05)

    def glass(bm):
        bx(bm, -hx + 1, -S["door_half"] - 1, -hy + 0.3, -hy + 0.6, 0, h - 6)
        bx(bm, S["door_half"] + 1, hx - 1, -hy + 0.3, -hy + 0.6, 0, h - 6)
        bx(bm, -S["door_half"], S["door_half"], -hy + 0.3, -hy + 0.6, S["door_h"], h - 6)

    make("GlassFront", glass, m["glass"], 0)

    make("Floor", lambda bm: bx(bm, -hx + w, hx - w, -hy, hy - w, 0, 0.3), m["floor"], 0)

    tables = [(-22, -12), (-22, 8), (0, -2), (22, -12), (22, 8)]

    def wood(bm):
        for x, y in tables:
            bx(bm, x - 7, x + 7, y - 2.5, y + 2.5, 3.0, 3.5)  # table top
            for sx in (-1, 1):
                bx(bm, x + sx * 6 - 0.3, x + sx * 6 + 0.3, y - 2, y + 2, 0.3, 3.0)
        bx(bm, -10, 10, hy - 9, hy - 6, 0.3, 3.8)  # checkout counter

    make("Tables", wood, m["wood"], 0.03)

    def devices(bm):
        for x, y in tables:
            for i in range(5):
                dx = x - 5.6 + i * 2.8
                if i % 2 == 0:
                    bx(bm, dx - 0.4, dx + 0.4, y - 0.8, y + 0.8, 3.5, 3.6)  # phone
                else:
                    bx(bm, dx - 1.1, dx + 1.1, y - 0.8, y + 0.8, 3.5, 3.6)  # laptop base
                    bx(bm, dx - 1.1, dx + 1.1, y + 0.7, y + 0.8, 3.6, 5.0)  # laptop lid
        for x in (-6, 6):  # tills
            bx(bm, x - 1.2, x + 1.2, hy - 8, hy - 7.8, 3.8, 5.6)

    make("Devices", devices, m["device"], 0)

    def screens(bm):
        for x in range(-30, 31, 12):  # big screens on the back wall
            bx(bm, x - 5, x + 5, hy - w - 0.3, hy - w, 9, 15)
        for x, y in tables:  # lit phone faces
            for i in range(0, 5, 2):
                dx = x - 5.6 + i * 2.8
                bx(bm, dx - 0.35, dx + 0.35, y - 0.7, y + 0.7, 3.6, 3.65)

    make("Screens", screens, m["screen"], 0)

    def fixtures(bm):
        for side in (-1, 1):  # accessories walls with shelves
            x = side * (hx - w - 0.6)
            bx(bm, x - 0.6, x + 0.6, -20, 20, 0.3, 14)
            for z in (3, 6, 9, 12):
                bx(bm, x - side * 1.4 - 0.8, x - side * 1.4 + 0.8, -20, 20, z, z + 0.25)

    make("Fixtures", fixtures, m["white"], 0.03)

    def lights(bm):
        for x in range(-30, 31, 15):
            for y in (-18, 0, 18):
                bx(bm, x - 5, x + 5, y - 0.6, y + 0.6, h - 1.5, h - 1.25)

    make("Lights", lights, m["light"], 0)


def build_and_export(name="TechStore"):
    clear_scene()
    store(mats())
    import bpy

    result = {"objects": [o.name for o in bpy.context.scene.objects if o.type == "MESH"]}
    export_path = os.path.join(HERE, "export_fbx.py")
    ns = {"__name__": "export_fbx", "__file__": export_path}
    exec(compile(open(export_path, encoding="utf-8").read(), export_path, "exec"), ns)
    result["export"] = ns["export"]("Nafis", name)
    return result


if __name__ == "__main__":
    print("TECHSTORE", build_and_export())
