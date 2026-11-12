"""Tuning shop warehouse kit (Blender 5.x), original design, for the tuning shop outside the city.

Each piece is its own FBX in art/export/Nafis (import to Assets/Nafis/TuningShop/<Name>):
  TuningShop   the warehouse: steel portal frame, corrugated walls, a big roll-up door bay at
               the front, epoxy floor with bay markings, roof trusses with skylights and strip
               lights, a raised office with glass along the back, tool walls, workbenches,
               tyre racks, oil drums, a parts shelf aisle and a lit sign band over the door
  CarLift      a two-post car lift (posts + arms), placed in each bay at runtime so the
               mechanics' project cars can sit raised on some of them
  ExhaustRig   the interactive exhaust display: a stand holding a full exhaust (headers,
               cat, resonator, muffler, tips) for the exhaust bay screen (Abdur's UI)

Conventions (docs/art-pipeline.md): 1 unit = 1 stud, up = +Z, origin at floor level, centre
of the building. The door faces -Y. Footprint X = -80..80, Y = -60..60, eaves height 34.
Colliders are invisible parts added by Server/TuningShop (walls, floor, office), so all of
this is visual.

Run headless:
    blender --background --python tools/blender/tuningshop.py
"""

import os
import sys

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

HX, HY, EAVES, RIDGE = 80, 60, 34, 42
WALL = 1.2
DOOR_W, DOOR_H = 40, 24
BAYS_X = (-52, -26, 26, 52)  # lift bays along the side walls; the centre lane is the drive-in bay


def mats():
    return {
        "steel": material("SteelFrame", (0.16, 0.17, 0.19), metallic=0.7, rough=0.45),
        "cladding": material("Cladding", (0.24, 0.26, 0.29), metallic=0.4, rough=0.55),
        "trim": material("TrimOrange", (0.95, 0.42, 0.08), metallic=0.2, rough=0.4),
        "floor": material("EpoxyFloor", (0.32, 0.33, 0.35), rough=0.25),
        "paint": material("FloorPaint", (0.95, 0.78, 0.1), rough=0.5),
        "concrete": material("Concrete", (0.5, 0.5, 0.48), rough=0.9),
        "glass": material("Glass", (0.55, 0.7, 0.8), metallic=0.1, rough=0.05),
        "light": material("StripLight", (1.0, 0.97, 0.9), emission=8.0),
        "sign": material("SignBand", (0.06, 0.06, 0.07), rough=0.6),
        "door": material("RollDoor", (0.55, 0.57, 0.6), metallic=0.6, rough=0.4),
        "red": material("ToolRed", (0.75, 0.08, 0.06), metallic=0.3, rough=0.35),
        "wood": material("Workbench", (0.42, 0.3, 0.18), rough=0.7),
        "rubber": material("Tyre", (0.05, 0.05, 0.05), rough=0.9),
        "pegboard": material("Pegboard", (0.75, 0.72, 0.65), rough=0.8),
        "blue": material("DrumBlue", (0.08, 0.25, 0.6), metallic=0.3, rough=0.4),
        "chrome": material("Chrome", (0.85, 0.86, 0.88), metallic=1.0, rough=0.12),
        "lift": material("LiftYellow", (0.95, 0.75, 0.05), metallic=0.3, rough=0.4),
    }


def shop(m):
    # --- frame: portal columns along both long walls + rafters to the ridge
    def frame(bm):
        for y in range(-HY, HY + 1, 20):
            for side in (-1, 1):
                box(bm, (1.6, 1.6, EAVES), (side * (HX - 0.8), y, EAVES / 2))
            # Rafters as stepped boxes from eaves to ridge (pitched roof).
            for i in range(8):
                t = (i + 0.5) / 8
                for side in (-1, 1):
                    x = side * HX * (1 - t)
                    z = EAVES + (RIDGE - EAVES) * t
                    box(bm, (HX / 8 + 0.4, 1.2, 1.4), (x, y, z))
            # Tie beam across at eaves height.
            box(bm, (2 * HX, 0.8, 0.8), (0, y, EAVES - 3))

    make("Frame", frame, m["steel"], 0.05)

    # --- cladding: side walls, back wall, front wall around the door, roof planes
    def cladding(bm):
        for side in (-1, 1):
            box(bm, (WALL, 2 * HY, EAVES), (side * HX, 0, EAVES / 2))
        box(bm, (2 * HX, WALL, EAVES), (0, HY, EAVES / 2))
        # Front: left/right of the door, plus the panel above it.
        side_w = HX - DOOR_W / 2
        for side in (-1, 1):
            box(bm, (side_w, WALL, EAVES), (side * (DOOR_W / 2 + side_w / 2), -HY, EAVES / 2))
        box(bm, (DOOR_W, WALL, EAVES - DOOR_H), (0, -HY, DOOR_H + (EAVES - DOOR_H) / 2))
        # Gable ends (stepped triangles).
        for y in (-HY, HY):
            for i in range(8):
                w = 2 * HX * (1 - i / 8)
                box(bm, (w, WALL, (RIDGE - EAVES) / 8), (0, y, EAVES + (i + 0.5) * (RIDGE - EAVES) / 8))
        # Roof planes as stepped slabs.
        for i in range(8):
            t = (i + 0.5) / 8
            for side in (-1, 1):
                box(bm, (HX / 8 + 0.6, 2 * HY + 2, 0.6), (side * HX * (1 - t), 0, EAVES + (RIDGE - EAVES) * t + 0.9))
        # Corrugation ribs on the outside of the long walls.
        for y in range(-HY + 2, HY, 4):
            for side in (-1, 1):
                box(bm, (0.4, 0.6, EAVES - 2), (side * (HX + 0.7), y, EAVES / 2))

    make("Cladding", cladding, m["cladding"], 0.02)

    # --- orange trim: corner flashing, door frame, gutter line
    def trim(bm):
        for sx in (-1, 1):
            for sy in (-1, 1):
                box(bm, (2, 2, EAVES), (sx * HX, sy * HY, EAVES / 2))
        for side in (-1, 1):
            box(bm, (1.6, 1.8, DOOR_H + 1.6), (side * (DOOR_W / 2 + 0.8), -HY - 0.4, (DOOR_H + 1.6) / 2))
        box(bm, (DOOR_W + 3.2, 1.8, 1.6), (0, -HY - 0.4, DOOR_H + 0.8))
        for side in (-1, 1):
            box(bm, (1.2, 2 * HY + 2, 1.2), (side * (HX + 0.6), 0, EAVES))

    make("Trim", trim, m["trim"], 0.05)

    # --- roll-up door, rolled almost fully up (the drum + a short curtain)
    def door(bm):
        cylinder(bm, 2.2, DOOR_W + 2, (0, 0, 0), 20)
        import math

        import bmesh
        import mathutils

        verts = bm.verts[-42:]
        bmesh.ops.rotate(bm, verts=verts, cent=(0, 0, 0), matrix=mathutils.Matrix.Rotation(math.radians(90), 3, "Y"))
        bmesh.ops.translate(bm, vec=(0, -HY + 1.5, DOOR_H + 2.2), verts=verts)
        for i in range(3):
            box(bm, (DOOR_W, 0.3, 1.0), (0, -HY + 0.6, DOOR_H - 0.5 - i * 1.05))

    make("RollDoor", door, m["door"], 0.03)

    # --- floor: epoxy slab, painted bay outlines, drive-in arrows
    make("Floor", lambda bm: box(bm, (2 * HX - 1, 2 * HY - 1, 0.4), (0, 0, 0.2)), m["floor"], 0.02)

    def paint(bm):
        for x in BAYS_X:
            for side in (-1, 1):
                box(bm, (0.5, 36, 0.06), (x + side * 11, -6, 0.43))
            box(bm, (22.5, 0.5, 0.06), (x, -24, 0.43))
        for side in (-1, 1):
            box(bm, (0.6, 2 * HY - 6, 0.06), (side * 13, 0, 0.43))  # drive lane edges
        for y in (-40, -20, 0):
            box(bm, (1.6, 8, 0.06), (0, y, 0.43))  # dashed centre arrows
            box(bm, (5, 1.2, 0.06), (0, y + 4.6, 0.43))

    make("FloorPaint", paint, m["paint"], 0)

    # --- skylight strips and hanging LED strips
    def lights(bm):
        for y in range(-HY + 10, HY - 9, 20):
            for x in (-40, 0, 40):
                box(bm, (1.0, 14, 0.35), (x, y, EAVES - 4))

    make("Lights", lights, m["light"], 0)

    def skylights(bm):
        for side in (-1, 1):
            for y in range(-HY + 10, HY - 9, 20):
                box(bm, (10, 10, 0.3), (side * HX * 0.45, y, EAVES + (RIDGE - EAVES) * 0.55 + 1.4))

    make("Skylights", skylights, m["glass"], 0)

    # --- sign band over the door (text added at runtime with a SurfaceGui)
    make("SignBand", lambda bm: box(bm, (64, 1.4, 7), (0, -HY - 1.4, EAVES - 5)), m["sign"], 0.05)

    # --- office: raised block along the back wall with a glass front and stairs
    def office(bm):
        box(bm, (50, 16, 1), (0, HY - 8, 12))  # floor slab
        for x in (-25, 25):
            box(bm, (1.2, 16, 12), (x, HY - 8, 6))  # supports
        box(bm, (50, 16, 0.8), (0, HY - 8, 24))  # roof
        for x in (-25, 25):
            box(bm, (1, 16, 11), (x, HY - 8, 18))
        # Stairs up the right side.
        for i in range(12):
            box(bm, (5, 2, 1), (30, HY - 30 + i * 1.8, 0.5 + i * 1))

    make("Office", office, m["concrete"], 0.05)
    make("OfficeGlass", lambda bm: box(bm, (48, 0.4, 10), (0, HY - 16, 18)), m["glass"], 0)
    make(
        "OfficeRail",
        lambda bm: [box(bm, (0.3, 0.3, 3.4), (x, HY - 16.6, 14.2)) for x in range(-24, 25, 4)]
        + [box(bm, (50, 0.3, 0.3), (0, HY - 16.6, 15.8))],
        m["steel"],
        0,
    )

    # --- tool walls (pegboard + red cabinets) on both long walls between the bays
    def pegboards(bm):
        for side in (-1, 1):
            for y in (-40, 0, 30):
                box(bm, (0.3, 16, 8), (side * (HX - 1.2), y, 10))

    make("Pegboards", pegboards, m["pegboard"], 0)

    def cabinets(bm):
        for side in (-1, 1):
            for y in (-40, 0, 30):
                for i in range(3):
                    box(bm, (3.2, 4.8, 4.4), (side * (HX - 2.8), y - 5.2 + i * 5.2, 2.6))
                # Tools hanging on the board.
                for i in range(6):
                    box(bm, (0.4, 0.5, 1.6 + (i % 3) * 0.6), (side * (HX - 1.5), y - 6 + i * 2.4, 11))

    make("ToolCabinets", cabinets, m["red"], 0.08)

    def benches(bm):
        for side in (-1, 1):
            for y in (-20, 18):
                box(bm, (4, 12, 0.5), (side * (HX - 3.2), y, 3.6))
                for dy in (-5.5, 5.5):
                    box(bm, (3.6, 0.4, 3.4), (side * (HX - 3.2), y + dy, 1.7))

    make("Workbenches", benches, m["wood"], 0.04)

    # --- tyre racks (stacks of tyres) in the back corners
    def tyres(bm):
        for side in (-1, 1):
            for row in range(3):
                for col in range(4):
                    import math

                    import bmesh
                    import mathutils

                    cylinder(bm, 1.4, 0.9, (0, 0, 0), 14)
                    verts = bm.verts[-30:]
                    bmesh.ops.rotate(
                        bm, verts=verts, cent=(0, 0, 0), matrix=mathutils.Matrix.Rotation(math.radians(90), 3, "X")
                    )
                    bmesh.ops.translate(
                        bm, vec=(side * (HX - 6 - col * 3.1), HY - 22, 1.6 + row * 3), verts=verts
                    )

    make("Tyres", tyres, m["rubber"], 0)
    make(
        "TyreRack",
        lambda bm: [
            box(bm, (14, 0.4, 0.4), (side * (HX - 10.5), HY - 22, z)) for side in (-1, 1) for z in (0.6, 3.6, 6.6)
        ],
        m["steel"],
        0,
    )

    # --- oil drums and a parts shelf aisle
    def drums(bm):
        for i, (x, y) in enumerate(((-70, -50), (-67, -50), (-70, -47), (70, -50), (67, -48))):
            cylinder(bm, 1.3, 3.8, (x, y, 1.9), 14)

    make("Drums", drums, m["blue"], 0)

    def shelves(bm):
        for side in (-1, 1):
            x = side * 40
            for z in (0.6, 4, 7.4, 10.8):
                box(bm, (14, 3, 0.3), (x, HY - 26, z))
            for dx in (-7, 7):
                box(bm, (0.4, 3, 11), (x + dx, HY - 26, 5.5))
            for i in range(6):
                box(bm, (1.8, 2.2, 1.6), (x - 5.5 + i * 2.2, HY - 26, 1.6 + (i % 3) * 3.4))

    make("PartsShelves", shelves, m["steel"], 0.04)


def car_lift(m):
    # Two-post lift for one bay: posts either side, arms pointing in, base plates. Origin at
    # floor centre of the bay, car faces +Y.
    def posts(bm):
        for side in (-1, 1):
            box(bm, (1.6, 1.6, 15), (side * 8.5, 0, 7.5))
            box(bm, (3.4, 3.4, 0.3), (side * 8.5, 0, 0.15))
        box(bm, (18.6, 1.0, 1.0), (0, 0, 15.2))  # overhead bar

    make("Posts", posts, m["lift"], 0.06)

    def arms(bm):
        for side in (-1, 1):
            for dy in (-1, 1):
                box(bm, (6.5, 0.7, 0.5), (side * 5.3, dy * 2.6, 1.2))
                box(bm, (1.0, 1.0, 0.5), (side * 2.4, dy * 3.0, 1.55))

    make("Arms", arms, m["steel"], 0.04)


def exhaust_rig(m):
    # A display stand with a full exhaust system, front of the car at -Y.
    make(
        "Stand",
        lambda bm: [box(bm, (6, 22, 0.4), (0, 0, 2.2))]
        + [box(bm, (0.4, 0.4, 2.2), (sx * 2.6, sy * 10, 1.1)) for sx in (-1, 1) for sy in (-1, 1)],
        m["steel"],
        0.03,
    )

    def pipes(bm):
        import math

        import bmesh
        import mathutils

        def tube(radius, length, x, y, z):
            cylinder(bm, radius, length, (0, 0, 0), 12)
            verts = bm.verts[-26:]
            bmesh.ops.rotate(bm, verts=verts, cent=(0, 0, 0), matrix=mathutils.Matrix.Rotation(math.radians(90), 3, "X"))
            bmesh.ops.translate(bm, vec=(x, y, z), verts=verts)

        for x in (-1.2, 1.2):
            tube(0.35, 4, x, -8.5, 3.2)  # headers
        tube(0.45, 3, 0, -5, 3.2)  # down pipe
        tube(0.38, 4, 0, 4.2, 3.2)  # mid pipe
        for x in (-1.6, 1.6):
            tube(0.5, 1.6, x, 10.6, 3.0)  # tips

    make("Pipes", pipes, m["chrome"], 0)

    def cans(bm):
        cylinder(bm, 0.9, 1, (0, 0, 0), 14)  # placeholder rotated below
        import math

        import bmesh
        import mathutils

        verts = bm.verts[-30:]
        bmesh.ops.delete(bm, geom=verts, context="VERTS")
        for name_y, r, length in ((-1.5, 0.9, 3.6), (1.2, 0.7, 2.6), (7.6, 1.3, 4.4)):
            cylinder(bm, r, length, (0, 0, 0), 14)
            verts = bm.verts[-30:]
            bmesh.ops.rotate(bm, verts=verts, cent=(0, 0, 0), matrix=mathutils.Matrix.Rotation(math.radians(90), 3, "X"))
            bmesh.ops.translate(bm, vec=(0, name_y, 3.2), verts=verts)

    make("Cans", cans, m["steel"], 0.05)


BUILDERS = {"TuningShop": shop, "CarLift": car_lift, "ExhaustRig": exhaust_rig}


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


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    for n in args or list(BUILDERS):
        print("TUNINGSHOP", n, build_and_export(n))
