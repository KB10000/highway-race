"""Builds the PoliceOfficerStanding (officer at a roadblock) in the current scene.

Same uniform and colours as PoliceOfficer, standing, one arm raised with the palm out
("stop") and a flashlight in the other hand. Placed next to roadblock cars by
src/Abdur/Server/Police.luau (visual only). Front = -Y, up = +Z, origin = bottom centre.
Objects:

  Uniform   Skin (head, neck, hands)   Hair   Cap   CapBand   Badge   Belt   Shoes
  Flashlight (black body)   Beam (lit lens)   Vest (high-vis yellow)

About 2.1 wide, 1.0 deep, 5.9 tall (a little taller than a Roblox avatar).
Export: export("Abdur", "PoliceOfficerStanding").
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
    "Hair": (0.12, 0.08, 0.05, 1.0),
    "Cap": (0.05, 0.08, 0.18, 1.0),
    "CapBand": (0.02, 0.02, 0.02, 1.0),
    "Badge": (0.95, 0.75, 0.25, 1.0),
    "Belt": (0.03, 0.03, 0.03, 1.0),
    "Shoes": (0.02, 0.02, 0.02, 1.0),
    "Flashlight": (0.04, 0.04, 0.04, 1.0),
    "Beam": (1.0, 0.95, 0.75, 1.0),
    "Vest": (0.85, 1.0, 0.05, 1.0),
}

HIP = 2.6
SHOULDER = 4.4
HEAD = 4.55


def build_uniform():
    bm = bmesh.new()
    torso = ab.add_box(bm, (-0.55, -0.25, HIP), (0.55, 0.25, SHOULDER))
    del torso
    for side in (-1, 1):
        x0, x1 = sorted((side * 0.05, side * 0.45))
        ab.add_box(bm, (x0, -0.2, 0.15), (x1, 0.2, HIP))  # legs
    # Left arm raised ("stop"), right arm down holding the flashlight.
    ab.add_box(bm, (-0.8, -0.2, SHOULDER - 0.3), (-0.56, 0.2, SHOULDER + 1.0))
    ab.add_box(bm, (0.56, -0.2, HIP + 0.4), (0.8, 0.2, SHOULDER))
    return ab.finish("Uniform", bm, COLORS["Uniform"], roughness=0.7)


def build_vest():
    bm = bmesh.new()
    ab.add_box(bm, (-0.58, -0.28, HIP + 0.35), (0.58, 0.28, SHOULDER - 0.1))
    return ab.finish("Vest", bm, COLORS["Vest"], roughness=0.5)


def build_skin():
    bm = bmesh.new()
    ab.add_box(bm, (-0.15, -0.1, SHOULDER), (0.15, 0.15, HEAD))  # neck
    ab.add_box(bm, (-0.3, -0.27, HEAD), (0.3, 0.28, HEAD + 0.6))  # head
    ab.add_box(bm, (-0.82, -0.12, SHOULDER + 1.0), (-0.54, 0.08, SHOULDER + 1.35))  # raised palm
    ab.add_box(bm, (0.55, -0.15, HIP + 0.15), (0.81, 0.15, HIP + 0.42))  # right hand
    return ab.finish("Skin", bm, COLORS["Skin"], roughness=0.6)


def build_hair():
    bm = bmesh.new()
    ab.add_box(bm, (-0.31, 0.05, HEAD + 0.25), (0.31, 0.3, HEAD + 0.58))
    return ab.finish("Hair", bm, COLORS["Hair"], roughness=0.9)


def build_cap():
    crown, band = bmesh.new(), bmesh.new()
    top = HEAD + 0.6
    ab.add_cylinder(crown, (0.0, 0.0, top + 0.12), 0.38, 0.2, axis="Z", segments=14)
    ab.add_cylinder(band, (0.0, 0.0, top - 0.02), 0.33, 0.1, axis="Z", segments=14)
    ab.add_box(band, (-0.26, -0.55, top - 0.06), (0.26, -0.27, top - 0.02))
    return ab.finish("Cap", crown, COLORS["Cap"]), ab.finish("CapBand", band, COLORS["CapBand"], roughness=0.3)


def build_badge():
    bm = bmesh.new()
    ab.add_box(bm, (-0.42, -0.31, SHOULDER - 0.6), (-0.24, -0.28, SHOULDER - 0.4))
    ab.add_box(bm, (-0.07, -0.37, HEAD + 0.68), (0.07, -0.34, HEAD + 0.8))
    return ab.finish("Badge", bm, COLORS["Badge"], roughness=0.25)


def build_belt():
    bm = bmesh.new()
    ab.add_box(bm, (-0.6, -0.3, HIP - 0.05), (0.6, 0.3, HIP + 0.2))
    ab.add_box(bm, (-0.72, -0.1, HIP - 0.4), (-0.58, 0.18, HIP + 0.15))  # holster
    return ab.finish("Belt", bm, COLORS["Belt"], roughness=0.4)


def build_shoes():
    bm = bmesh.new()
    for side in (-1, 1):
        x0, x1 = sorted((side * 0.04, side * 0.47))
        ab.add_box(bm, (x0, -0.42, 0.0), (x1, 0.22, 0.18))
    return ab.finish("Shoes", bm, COLORS["Shoes"], roughness=0.3)


def build_flashlight():
    body, beam = bmesh.new(), bmesh.new()
    ab.add_cylinder(body, (0.68, -0.45, HIP + 0.28), 0.1, 0.7, axis="Y", segments=8)
    ab.add_cylinder(beam, (0.68, -0.82, HIP + 0.28), 0.12, 0.05, axis="Y", segments=8)
    return ab.finish("Flashlight", body, COLORS["Flashlight"], roughness=0.4), ab.finish(
        "Beam", beam, COLORS["Beam"], roughness=0.1
    )


def build():
    ab.clear_scene()
    return [
        build_uniform(),
        build_vest(),
        build_skin(),
        build_hair(),
        *build_cap(),
        build_badge(),
        build_belt(),
        build_shoes(),
        *build_flashlight(),
    ]


if __name__ == "__main__":
    print(ab.report(build()))
