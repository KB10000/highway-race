"""Builds the SpikeStrip (5-star police trap) in the current Blender scene.

A folding accordion strip laid across one lane: black hinged segments carrying two rows
of steel spikes, with yellow end caps so it reads on the dark road. The long axis is X
(across the lane). Objects:

  Base (black segments)   Spikes (steel)   Ends (yellow caps)

About 12.6 wide (one 14-stud lane, with a gap each side), 1.0 deep, 0.55 tall.
Origin at the bottom centre. Export: export("Abdur", "SpikeStrip").
"""

import math
import os
import sys

sys.dont_write_bytecode = True  # no __pycache__ in the repo
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import bmesh  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import abdur_blender as ab  # noqa: E402

COLORS = {
    "Base": (0.03, 0.03, 0.035, 1.0),
    "Spikes": (0.7, 0.72, 0.75, 1.0),
    "Ends": (1.0, 0.78, 0.05, 1.0),
}

HALF_LENGTH = 6.0  # segments span -6..6, end caps add 0.3 each side
SEGMENTS = 8
SEGMENT_GAP = 0.06
HALF_DEPTH = 0.45
BASE_HEIGHT = 0.2
SPIKE_HEIGHT = 0.32
SPIKE_RADIUS = 0.12
SPIKE_ROWS = (-0.2, 0.2)
SPIKE_STEP = 0.5


def build_base():
    bm = bmesh.new()
    length = (2 * HALF_LENGTH - (SEGMENTS - 1) * SEGMENT_GAP) / SEGMENTS
    for i in range(SEGMENTS):
        x0 = -HALF_LENGTH + i * (length + SEGMENT_GAP)
        ab.add_box(bm, (x0, -HALF_DEPTH, 0.0), (x0 + length, HALF_DEPTH, BASE_HEIGHT))
    # Thin hinge rail joining the segments.
    ab.add_box(bm, (-HALF_LENGTH, -0.06, 0.0), (HALF_LENGTH, 0.06, BASE_HEIGHT * 0.6))
    return ab.finish("Base", bm, COLORS["Base"], roughness=0.6)


def build_spikes():
    bm = bmesh.new()
    count = int((2 * HALF_LENGTH - 0.4) / SPIKE_STEP) + 1
    start = -(count - 1) * SPIKE_STEP / 2
    for row_index, y in enumerate(SPIKE_ROWS):
        offset = SPIKE_STEP / 2 if row_index % 2 else 0.0  # stagger the rows
        for i in range(count - (1 if offset else 0)):
            x = start + offset + i * SPIKE_STEP
            result = bmesh.ops.create_cone(
                bm, cap_ends=True, segments=4, radius1=SPIKE_RADIUS, radius2=0.0, depth=SPIKE_HEIGHT
            )
            bmesh.ops.transform(
                bm,
                matrix=Matrix.Translation(Vector((x, y, BASE_HEIGHT + SPIKE_HEIGHT / 2)))
                @ Matrix.Rotation(math.radians(45), 4, "Z"),
                verts=result["verts"],
            )
    return ab.finish("Spikes", bm, COLORS["Spikes"], roughness=0.25)


def build_ends():
    bm = bmesh.new()
    for side in (-1, 1):
        xa, xb = sorted((side * HALF_LENGTH, side * (HALF_LENGTH + 0.3)))
        ab.add_box(bm, (xa, -HALF_DEPTH - 0.05, 0.0), (xb, HALF_DEPTH + 0.05, BASE_HEIGHT + 0.12))
    return ab.finish("Ends", bm, COLORS["Ends"])


def build():
    ab.clear_scene()
    return [build_base(), build_spikes(), build_ends()]


if __name__ == "__main__":
    print(ab.report(build()))
