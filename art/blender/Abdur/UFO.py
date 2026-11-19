"""Builds the alien UFO (7-star invasion, Server/Escalation) in the current Blender scene.

SUPERSEDED 2026-11-19: the exported model now comes from art/blender/Abdur/HeavyForces.py (kept for reference).

A wide saucer (about 36 across): a two-tier metal hull with panel seams, a glowing green
glass dome with a pilot silhouette, a spinning-looking violet light ring of 16 pods round
the rim, landing legs folded up, three underside thrusters and a big tractor-beam
emitter in the middle (part named Emitter: the beam comes out of it). Dramatic but clean.

  Hull (metal)   Seams (dark)   Dome (glass, green glow)   Pilot (dark)   RimLights
  (violet glow)   Thrusters   Emitter (green glow)   Legs

Export: tools/blender/export_fbx.py -> export("Abdur", "UFO").
Import as ReplicatedStorage/Assets/Abdur/Vehicles/UFO.
"""

import math
import os
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bmesh  # noqa: E402
from mathutils import Matrix  # noqa: E402

import abdur_blender as ab  # noqa: E402

R = 18.0  # rim radius


def lathe(bm, profile, segments=32):
    """Revolves an (r, z) profile around Z into a closed surface."""
    rings = []
    for i in range(segments):
        a = math.tau * i / segments
        c, s = math.cos(a), math.sin(a)
        rings.append([bm.verts.new((r * c, r * s, z)) for r, z in profile])
    for i in range(segments):
        j = (i + 1) % segments
        for k in range(len(profile) - 1):
            bm.faces.new([rings[i][k], rings[j][k], rings[j][k + 1], rings[i][k + 1]])


def build():
    ab.clear_scene()
    hull = bmesh.new()
    # Saucer: thin rim, raised upper deck, flatter underside.
    lathe(hull, [(0.01, -2.2), (6.0, -2.2), (12.0, -1.6), (R, -0.3), (R + 0.6, 0.0), (R, 0.4), (12.5, 1.6), (7.5, 2.6), (0.01, 2.8)])
    seams = bmesh.new()
    # Thin radial panel seams on the top deck and the underside (rotated bars).
    for i in range(12):
        a = math.tau * i / 12
        for r0, r1, z in ((7.6, 12.3, 1.95), (6.4, 15.8, -1.95)):
            verts = ab.add_box(seams, (r0, -0.12, z), (r1, 0.12, z + 0.22))
            bmesh.ops.rotate(seams, verts=verts, cent=(0, 0, 0), matrix=Matrix.Rotation(a, 3, "Z"))
    dome = bmesh.new()
    lathe(dome, [(6.8, 2.6), (6.4, 4.4), (5.0, 6.2), (2.8, 7.4), (0.01, 7.8)], segments=24)
    pilot = bmesh.new()
    ab.add_cylinder(pilot, (0, 0, 3.6), 0.9, 1.6, axis="Z", segments=10)
    lathe(pilot, [(0.01, 4.4), (1.1, 4.9), (1.4, 5.7), (0.9, 6.4), (0.01, 6.6)], segments=10)
    lights = bmesh.new()
    # 16 pods on the rim edge + a glowing band under the rim + a beacon on top.
    for i in range(16):
        a = math.tau * i / 16
        ab.add_cylinder(lights, (math.cos(a) * (R + 0.7), math.sin(a) * (R + 0.7), 0.0), 0.8, 0.9, axis="Z", segments=10)
    lathe(lights, [(R - 1.2, -0.75), (R + 0.2, -0.45), (R + 0.2, -0.3), (R - 1.2, -0.6)], segments=40)
    ab.add_cylinder(lights, (0, 0, 8.6), 0.35, 1.2, axis="Z", segments=8)
    thrusters = bmesh.new()
    for i in range(3):
        a = math.tau * i / 3 + 0.5
        ab.add_cylinder(thrusters, (math.cos(a) * 9, math.sin(a) * 9, -2.5), 1.4, 0.9, axis="Z", segments=12)
    emitter = bmesh.new()
    lathe(emitter, [(0.01, -2.3), (4.0, -2.3), (3.2, -3.2), (0.01, -3.4)], segments=20)
    legs = bmesh.new()
    for i in range(3):
        a = math.tau * i / 3 + 1.55
        c, s = math.cos(a), math.sin(a)
        ab.add_box(legs, (c * 11 - 0.3, s * 11 - 0.3, -3.6), (c * 11 + 0.3, s * 11 + 0.3, -1.6))
        ab.add_cylinder(legs, (c * 11, s * 11, -3.7), 0.8, 0.2, axis="Z", segments=8)
    return [
        ab.finish("Hull", hull, (0.55, 0.58, 0.64, 1.0), roughness=0.2),
        ab.finish("Seams", seams, (0.12, 0.13, 0.16, 1.0), roughness=0.4),
        ab.finish("Dome", dome, (0.1, 1.0, 0.35, 1.0), roughness=0.05),
        ab.finish("Pilot", pilot, (0.02, 0.06, 0.03, 1.0)),
        ab.finish("RimLights", lights, (0.7, 0.25, 1.0, 1.0)),
        ab.finish("Thrusters", thrusters, (0.25, 0.26, 0.3, 1.0), roughness=0.3),
        ab.finish("Emitter", emitter, (0.35, 1.0, 0.6, 1.0)),
        ab.finish("Legs", legs, (0.3, 0.31, 0.35, 1.0), roughness=0.3),
    ]


if __name__ == "__main__":
    print(ab.report(build()))
