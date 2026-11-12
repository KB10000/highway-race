"""Bastion roof gun (Blender 5.x), original design: a pintle-mounted twin-barrel gun with a
gun shield, ammo can and spade grips, on a low roof ring.

One FBX, art/export/Nafis/RoofGun.fbx -> import to Assets/Nafis/Turret/RoofGun.
Meshes:
  Ring        the fixed roof ring (stays with the car)
  everything else (Pedestal, Receiver, Barrels, Shield, Ammo, Grips) turns with the aim:
              Client/Turret yaws + pitches them around the pivot at (0, 0, PIVOT_Z)

Conventions (docs/art-pipeline.md): 1 unit = 1 stud, up = +Z, origin = the roof TurretMount
(centre of the ring at roof level), the gun points -Y (car forward). Visual only: no colliders.

Run headless:
    blender --background --python tools/blender/roofgun.py
"""

import math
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

PIVOT_Z = 1.9  # Client/Turret: the gun pitches around this height


def mats():
    return {
        "gun": material("Gunmetal", (0.11, 0.12, 0.13), metallic=0.8, rough=0.35),
        "armor": material("ArmorOlive", (0.22, 0.24, 0.17), metallic=0.4, rough=0.6),
        "ring": material("RingSteel", (0.18, 0.18, 0.2), metallic=0.7, rough=0.45),
        "ammo": material("AmmoCan", (0.3, 0.32, 0.2), metallic=0.3, rough=0.7),
        "grip": material("GripRubber", (0.05, 0.05, 0.05), rough=0.9),
    }


def along_y(bm, radius, length, x, y, z, segments=12):
    """A cylinder lying along Y, centred at (x, y, z)."""
    import bmesh
    import mathutils

    before = set(bm.verts)
    cylinder(bm, radius, length, (0, 0, 0), segments)
    verts = [v for v in bm.verts if v not in before]
    bmesh.ops.rotate(bm, verts=verts, cent=(0, 0, 0), matrix=mathutils.Matrix.Rotation(math.radians(90), 3, "X"))
    bmesh.ops.translate(bm, vec=(x, y, z), verts=verts)


def roof_gun(m):
    def ring(bm):
        cylinder(bm, 1.7, 0.35, (0, 0, 0.175), 24)
        cylinder(bm, 1.25, 0.2, (0, 0, 0.45), 24)

    make("Ring", ring, m["ring"], 0.04)

    def pedestal(bm):
        cylinder(bm, 0.35, 1.2, (0, 0, 1.15), 12)
        box(bm, (1.1, 0.9, 0.35), (0, 0, PIVOT_Z - 0.15))  # cradle
        for side in (-1, 1):
            box(bm, (0.15, 0.7, 0.6), (side * 0.55, 0, PIVOT_Z + 0.1))  # trunnion cheeks

    make("Pedestal", pedestal, m["gun"], 0.03)

    def receiver(bm):
        box(bm, (0.85, 2.6, 0.75), (0, -0.4, PIVOT_Z + 0.15))
        box(bm, (0.6, 0.9, 0.25), (0, 0.2, PIVOT_Z + 0.65))  # feed cover
        box(bm, (0.2, 0.5, 0.35), (0, -1.2, PIVOT_Z + 0.65))  # sight post

    make("Receiver", receiver, m["gun"], 0.04)

    def barrels(bm):
        for x in (-0.2, 0.2):
            along_y(bm, 0.12, 3.6, x, -3.5, PIVOT_Z + 0.15)  # barrel
            along_y(bm, 0.19, 0.5, x, -5.3, PIVOT_Z + 0.15)  # muzzle brake
            along_y(bm, 0.17, 1.0, x, -2.0, PIVOT_Z + 0.15)  # barrel jacket

    make("Barrels", barrels, m["gun"], 0)

    def shield(bm):
        box(bm, (1.5, 0.18, 1.5), (-1.05, -1.75, PIVOT_Z + 0.35))
        box(bm, (1.5, 0.18, 1.5), (1.05, -1.75, PIVOT_Z + 0.35))
        box(bm, (0.6, 0.18, 0.55), (0, -1.75, PIVOT_Z + 0.85))  # above the barrel slot
        box(bm, (0.6, 0.18, 0.35), (0, -1.75, PIVOT_Z - 0.25))  # below the barrel slot
        for side in (-1, 1):
            box(bm, (0.18, 0.7, 1.2), (side * 1.75, -1.45, PIVOT_Z + 0.35))  # angled-in wings

    make("Shield", shield, m["armor"], 0.03)

    def ammo(bm):
        box(bm, (0.6, 1.0, 0.75), (0.85, -0.2, PIVOT_Z + 0.05))
        box(bm, (0.35, 0.12, 0.1), (0.85, -0.2, PIVOT_Z + 0.48))  # handle

    make("Ammo", ammo, m["ammo"], 0.03)

    def grips(bm):
        box(bm, (0.9, 0.25, 0.25), (0, 1.05, PIVOT_Z + 0.15))
        for side in (-1, 1):
            box(bm, (0.18, 0.18, 0.55), (side * 0.38, 1.2, PIVOT_Z + 0.15))

    make("Grips", grips, m["grip"], 0.02)


def build_and_export(name="RoofGun"):
    clear_scene()
    roof_gun(mats())
    import bpy

    result = {"objects": [o.name for o in bpy.context.scene.objects if o.type == "MESH"]}
    export_path = os.path.join(HERE, "export_fbx.py")
    ns = {"__name__": "export_fbx", "__file__": export_path}
    exec(compile(open(export_path, encoding="utf-8").read(), export_path, "exec"), ns)
    result["export"] = ns["export"]("Nafis", name)
    return result


if __name__ == "__main__":
    print("ROOFGUN", build_and_export())
