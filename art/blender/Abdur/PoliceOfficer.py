"""Builds the PoliceOfficer (seated driver, hands on the wheel) in the current scene.

Placed in the driver's seat of every police car by src/Abdur/Server/PoliceCarBuilder.luau
and scaled per car so the cap stays under the roof (same idea as Nafis's fitDriver).
Front = -Y, up = +Z, origin = bottom centre of the seated body (feet on the floor).
Objects (one MeshPart each):

  Uniform (navy shirt + trousers)   Skin (head, neck, hands)   Cap (peaked cap)
  CapBand (black band + peak)   Badge (gold chest badge + cap badge)   Belt (duty belt)
  Shoes (black)   Hair

About 1.3 wide, 2.0 deep, 2.95 tall seated.
Export: tools/blender/export_fbx.py -> export("Abdur", "PoliceOfficer").
"""

import os
import sys

sys.dont_write_bytecode = True  # no __pycache__ in the repo
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bmesh  # noqa: E402

import abdur_blender as ab  # noqa: E402

COLORS = {
    "Uniform": (0.05, 0.08, 0.18, 1.0),
    "Skin": (0.78, 0.58, 0.45, 1.0),
    "Cap": (0.05, 0.08, 0.18, 1.0),
    "CapBand": (0.02, 0.02, 0.02, 1.0),
    "Badge": (0.95, 0.75, 0.25, 1.0),
    "Belt": (0.03, 0.03, 0.03, 1.0),
    "Shoes": (0.02, 0.02, 0.02, 1.0),
    "Hair": (0.12, 0.08, 0.05, 1.0),
}

HIP_Z = 0.9  # seat height
SHOULDER_Z = 2.15


def build_uniform():
    bm = bmesh.new()
    # Torso (slight lean back against the seat).
    torso = ab.add_box(bm, (-0.5, -0.15, HIP_Z), (0.5, 0.3, SHOULDER_Z))
    for vert in torso:
        if vert.co.z > SHOULDER_Z - 0.01:
            vert.co.y += 0.12
    ab.bevel_all(bm, 0.06, segments=1)
    for side in (-1, 1):
        x0, x1 = sorted((side * 0.05, side * 0.42))
        ab.add_box(bm, (x0, -1.05, HIP_Z - 0.05), (x1, 0.2, HIP_Z + 0.3))  # thigh
        ab.add_box(bm, (x0 + 0.02, -1.15, 0.12), (x1 - 0.02, -0.85, HIP_Z))  # shin
        # Arms: upper arm down/forward from the shoulder, forearm up to the wheel.
        ax0, ax1 = sorted((side * 0.5, side * 0.72))
        ab.add_box(bm, (ax0, -0.35, 1.5), (ax1, 0.15, SHOULDER_Z))  # upper arm
        fx0, fx1 = sorted((side * 0.32, side * 0.6))
        ab.add_box(bm, (fx0, -1.1, 1.45), (fx1, -0.3, 1.68))  # forearm
    return ab.finish("Uniform", bm, COLORS["Uniform"], roughness=0.7)


def build_skin():
    bm = bmesh.new()
    ab.add_box(bm, (-0.15, -0.05, SHOULDER_Z), (0.15, 0.2, SHOULDER_Z + 0.15))  # neck
    head = ab.add_box(bm, (-0.3, -0.2, SHOULDER_Z + 0.12), (0.3, 0.35, SHOULDER_Z + 0.7))
    del head
    for side in (-1, 1):
        hx0, hx1 = sorted((side * 0.3, side * 0.56))
        ab.add_box(bm, (hx0, -1.3, 1.45), (hx1, -1.08, 1.7))  # hands on the wheel
    return ab.finish("Skin", bm, COLORS["Skin"], roughness=0.6)


def build_hair():
    bm = bmesh.new()
    ab.add_box(bm, (-0.31, 0.1, SHOULDER_Z + 0.35), (0.31, 0.37, SHOULDER_Z + 0.68))
    return ab.finish("Hair", bm, COLORS["Hair"], roughness=0.9)


def build_cap():
    crown, band = bmesh.new(), bmesh.new()
    top = SHOULDER_Z + 0.7
    ab.add_cylinder(crown, (0.0, 0.07, top + 0.12), 0.38, 0.2, axis="Z", segments=14)
    ab.add_cylinder(band, (0.0, 0.07, top - 0.02), 0.33, 0.1, axis="Z", segments=14)
    ab.add_box(band, (-0.26, -0.48, top - 0.06), (0.26, -0.2, top - 0.02))  # peak
    return ab.finish("Cap", crown, COLORS["Cap"]), ab.finish("CapBand", band, COLORS["CapBand"], roughness=0.3)


def build_badge():
    bm = bmesh.new()
    ab.add_box(bm, (-0.4, -0.17, 1.75), (-0.22, -0.14, 1.95))  # chest badge (left)
    ab.add_box(bm, (-0.07, -0.3, SHOULDER_Z + 0.78), (0.07, -0.27, SHOULDER_Z + 0.9))  # cap badge
    return ab.finish("Badge", bm, COLORS["Badge"], roughness=0.25)


def build_belt():
    bm = bmesh.new()
    ab.add_box(bm, (-0.52, -0.17, HIP_Z + 0.05), (0.52, 0.32, HIP_Z + 0.22))
    ab.add_box(bm, (0.5, -0.05, HIP_Z - 0.1), (0.62, 0.2, HIP_Z + 0.25))  # holster
    return ab.finish("Belt", bm, COLORS["Belt"], roughness=0.4)


def build_shoes():
    bm = bmesh.new()
    for side in (-1, 1):
        x0, x1 = sorted((side * 0.06, side * 0.4))
        ab.add_box(bm, (x0, -1.35, 0.0), (x1, -0.85, 0.15))
    return ab.finish("Shoes", bm, COLORS["Shoes"], roughness=0.3)


def build():
    ab.clear_scene()
    return [build_uniform(), build_skin(), build_hair(), *build_cap(), build_badge(), build_belt(), build_shoes()]


if __name__ == "__main__":
    print(ab.report(build()))
