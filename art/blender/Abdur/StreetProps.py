"""Street props that were still part-built blocks (2026-11-20): lamps, trees, litter bins.

  StreetLamp   18 studs, arm reaching 4.4 toward -Y (StreetBuilder / DistrictBuilder lamp())
  HighwayLamp  24 studs, davit arm reaching 6.5 toward -Y (FreewayLamps)
  StreetTree   deciduous street tree, ~17 tall (StreetBuilder / DistrictBuilder tree())
  PineTree     ~22 tall conifer           OakTree   ~18 tall, wide crown (Countryside forests)
  TrashCan     slatted city litter bin, 3.6 tall

Light weight on purpose (thousands of trees and lamps): lamps 2 parts, trees 2 parts, bin 2 parts.
Part names the game uses: LampPole + LampHead (the lens: the night pass turns it Neon and tags it
StreetLamp), Trunk + Leaves (tinted per tree), Bin + Lid. Colours / materials are set by
tools/roblox/SetupStreetProps.luau (Import 3D drops the Blender colours).
1 unit = 1 stud, front = -Y, up = +Z, origin at the base centre.

Run headless (previews art/blender/Abdur/previews/<Name>.png + _StreetProps.png, exports
art/export/Abdur/<Name>.fbx):
  blender-launcher.exe --background --factory-startup --python art/blender/Abdur/StreetProps.py -- [Name ...] [--noexport]
"""

import math
import os
import random
import sys

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))

import bmesh  # noqa: E402
import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402

import abdur_blender as ab  # noqa: E402
import HeavyForces as hf  # noqa: E402

merge, s_box, s_cyl, s_tube, s_lathe, T, R = hf.merge, hf.s_box, hf.s_cyl, hf.s_tube, hf.s_lathe, hf.T, hf.R

POLE = (0.05, 0.055, 0.06)
LENS = (1.0, 0.86, 0.6)
BARK = (0.13, 0.075, 0.04)
LEAF = (0.09, 0.22, 0.06)
PINE = (0.04, 0.13, 0.05)
BIN = (0.03, 0.12, 0.07)
LID = (0.03, 0.03, 0.033)


def arc_arm(bm, base, reach, rise, r, seg=8):
    """Arm leaving a pole top at `base` and curving out to -Y by `reach`, rising `rise`."""
    # quarter circle from vertical to horizontal
    pts =[Vector(base) + Vector((0, -reach * (1 - math.cos(i / seg * math.pi / 2)), rise * math.sin(i / seg * math.pi / 2))) for i in range(seg + 1)]
    for p, q in zip(pts, pts[1:]):
        merge(bm, s_tube(p, q, r, 8))
        merge(bm, hf.s_cyl(r, r * 2, "Z", 8), T(*q))  # knuckle so the joints stay closed
    return pts[-1]


def lamp(height, reach, head_len):
    P = hf.Parts()
    pole = P("LampPole", POLE, 0.4, smooth=True)
    lens = P("LampHead", LENS, 0.2)
    # Base plinth with bolts, tapered octagonal shaft, collar, access door.
    merge(pole, s_cyl(0.75, 0.9, "Z", 8), T(0, 0, 0.45))
    merge(pole, s_cyl(0.62, 0.3, "Z", 8, r2=0.48), T(0, 0, 1.05))
    for i in range(4):
        a = math.pi / 4 + i * math.pi / 2
        merge(pole, s_cyl(0.09, 0.2, "Z", 6), T(math.cos(a) * 0.62, math.sin(a) * 0.62, 0.95))
    top = height - 1.6
    merge(pole, s_cyl(0.42, top - 1.2, "Z", 8, r2=0.24), T(0, 0, 1.2 + (top - 1.2) / 2))
    merge(pole, s_box((-0.18, -0.46, 2.0), (0.18, -0.38, 3.4)))
    merge(pole, s_cyl(0.32, 0.35, "Z", 8), T(0, 0, top * 0.62))
    # Curved arm out to the head; a slim brace under it.
    end = arc_arm(pole, (0, 0, top), reach - head_len * 0.45, 1.4, 0.16)
    merge(pole, s_tube((0, -0.1, top - 1.4), (0, -(reach - head_len) * 0.6, end.z - 0.15), 0.07, 6))
    # LED head: a flat wedge-shaped housing, the lens set into its underside.
    hy = -(reach - head_len * 0.5)
    hz = end.z - 0.05
    housing = bmesh.new()
    prof = [(-head_len / 2 - 0.1, 0.0), (head_len / 2, 0.08), (head_len / 2 - 0.25, 0.42), (-head_len / 2 + 0.35, 0.45)]
    housing = hf.s_prism_x([(hy + y, hz + z - 0.2) for y, z in prof], -0.7, 0.7, bevel=0.08)
    merge(pole, housing)
    merge(pole, s_box((-0.3, hy + head_len / 2 - 0.4, hz + 0.2), (0.3, hy + head_len / 2 + 0.1, hz + 0.32)))  # fin
    merge(lens, s_box((-0.55, hy - head_len / 2 + 0.2, hz - 0.3), (0.55, hy + head_len / 2 - 0.3, hz - 0.18)))
    return P.finish()


def street_lamp():
    return lamp(18.0, 4.9, 2.6)


def highway_lamp():
    return lamp(24.0, 7.4, 3.2)


def blob(bm, rng, centre, radius, squash=0.8):
    """Low-poly leaf clump: a subdivided icosphere, jittered and squashed."""
    s = bmesh.new()
    bmesh.ops.create_icosphere(s, subdivisions=1, radius=radius)
    for v in s.verts:
        v.co *= rng.uniform(0.85, 1.12)
        v.co.z *= squash
    merge(bm, s, T(*centre) @ R("Z", rng.uniform(0, 360)))


def trunk_with_branches(bm, rng, height, r0, r1, branches):
    merge(bm, s_cyl(r0, height, "Z", 8, r2=r1), T(0, 0, height / 2))
    merge(bm, s_cyl(r0 * 1.5, 0.6, "Z", 8, r2=r0), T(0, 0, 0.3))  # root flare
    tips = []
    for i in range(branches):
        a = i * math.tau / branches + rng.uniform(-0.3, 0.3)
        z0 = height * rng.uniform(0.62, 0.85)
        out = rng.uniform(2.0, 3.2)
        tip = (math.cos(a) * out, math.sin(a) * out, z0 + rng.uniform(1.8, 3.0))
        merge(bm, s_tube((0, 0, z0), tip, r1 * 0.75, 6))
        tips.append(tip)
    return tips


def street_tree():
    P = hf.Parts()
    rng = random.Random(11)
    trunk, leaves = P("Trunk", BARK, 0.9), P("Leaves", LEAF, 0.85)
    tips = trunk_with_branches(trunk, rng, 9.0, 0.6, 0.35, 4)
    for tip in tips:
        blob(leaves, rng, (tip[0] * 1.1, tip[1] * 1.1, tip[2] + 1.2), 3.4)
    blob(leaves, rng, (0, 0, 13.6), 4.2)
    blob(leaves, rng, (0.6, -0.4, 11.0), 3.6)
    return P.finish()


def oak_tree():
    P = hf.Parts()
    rng = random.Random(23)
    trunk, leaves = P("Trunk", BARK, 0.9), P("Leaves", (0.075, 0.19, 0.05), 0.85)
    tips = trunk_with_branches(trunk, rng, 8.0, 0.95, 0.55, 5)
    for tip in tips:
        blob(leaves, rng, (tip[0] * 1.45, tip[1] * 1.45, tip[2] + 1.6), 3.8, 0.75)
    blob(leaves, rng, (0, 0, 14.0), 4.8, 0.75)
    blob(leaves, rng, (-1.5, 1.0, 12.0), 4.2, 0.8)
    return P.finish()


def pine_tree():
    P = hf.Parts()
    rng = random.Random(5)
    trunk, leaves = P("Trunk", BARK, 0.9), P("Leaves", PINE, 0.85)
    merge(trunk, s_cyl(0.55, 7.0, "Z", 7, r2=0.35), T(0, 0, 3.5))
    tiers = [(3.2, 5.6, 6.0), (7.2, 4.5, 5.2), (10.8, 3.4, 4.6), (14.0, 2.3, 4.2), (16.9, 1.2, 4.9)]
    for z, r, h in tiers:
        cone = bmesh.new()
        res = bmesh.ops.create_cone(cone, cap_ends=True, segments=9, radius1=r, radius2=0.0, depth=h)
        # ragged skirt: push alternate rim verts out and down
        for k, v in enumerate([v for v in res["verts"] if v.co.z < -h / 2 + 0.01 and v.co.length > 0.1]):
            if k % 2 == 0:
                v.co.x *= 1.15
                v.co.y *= 1.15
                v.co.z -= 0.45
        merge(leaves, cone, T(0, 0, z + h / 2) @ R("Z", rng.uniform(0, 40)))
    return P.finish()


def trash_can():
    P = hf.Parts()
    bin_, lid = P("Bin", BIN, 0.5, smooth=False), P("Lid", LID, 0.5)
    # Slatted drum on a ring base, domed lid with a slot.
    merge(lid, s_cyl(0.95, 0.3, "Z", 16), T(0, 0, 0.15))
    for i in range(16):
        a = i * math.tau / 16
        merge(bin_, hf.s_cbox((0.22, 0.12, 2.7)), T(math.cos(a) * 0.98, math.sin(a) * 0.98, 1.65) @ R("Z", math.degrees(a) + 90))
    for z in (0.6, 2.7):
        merge(bin_, s_cyl(1.05, 0.18, "Z", 16), T(0, 0, z))
    merge(lid, s_cyl(0.9, 2.6, "Z", 12), T(0, 0, 1.6))  # dark liner behind the slats
    dome = s_lathe([(1.08, 0.0), (1.05, 0.25), (0.8, 0.55), (0.35, 0.72), (0.0, 0.75)], seg=16)
    merge(lid, dome, T(0, 0, 3.0))
    merge(lid, s_box((-0.4, -0.95, 3.2), (0.4, -0.7, 3.45)))
    return P.finish()


MODELS = {
    "StreetLamp": street_lamp,
    "HighwayLamp": highway_lamp,
    "StreetTree": street_tree,
    "PineTree": pine_tree,
    "OakTree": oak_tree,
    "TrashCan": trash_can,
}
VIEWS = [((-1.0, -1.1, 0.35), "ORTHO"), ((1.0, 0.0, 0.05), "ORTHO")]


def render_preview(path, objects):
    """Two portrait ortho views side by side (tall props crop in the landscape vehicle renderer)."""
    import numpy as np

    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    sh = scene.display.shading
    sh.light, sh.color_type = "STUDIO", "MATERIAL"
    sh.show_cavity = sh.show_shadows = True
    sh.background_type = "VIEWPORT"
    sh.background_color = (0.86, 0.88, 0.9)
    scene.render.resolution_x, scene.render.resolution_y = 360, 560
    lo, hi = Vector((1e9,) * 3), Vector((-1e9,) * 3)
    for obj in objects:
        for c in obj.bound_box:
            p = obj.matrix_world @ Vector(c)
            lo, hi = Vector(map(min, lo, p)), Vector(map(max, hi, p))
    centre, size = (lo + hi) / 2, max(hi - lo)
    bm = bmesh.new()
    ab.add_box(bm, (-100, -100, -0.04), (100, 100, -0.02))
    ground = ab.finish("PreviewGround", bm, (0.6, 0.62, 0.64, 1.0))
    cam_data = bpy.data.cameras.new("PreviewCam")
    cam = bpy.data.objects.new("PreviewCam", cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam
    shots = []
    for i, (direction, kind) in enumerate(VIEWS):
        cam_data.type = kind
        cam_data.ortho_scale = size * 1.12
        cam.location = centre + Vector(direction).normalized() * size * 2
        cam.rotation_euler = (centre - cam.location).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = f"{path[:-4]}_{i}.png"
        bpy.ops.render.render(write_still=True)
        shots.append(scene.render.filepath)
    imgs = [np.array(bpy.data.images.load(p).pixels[:], dtype=np.float32).reshape(560, 360, 4) for p in shots]
    sheet = np.concatenate(imgs, axis=1)
    big = bpy.data.images.new("Sheet", sheet.shape[1], sheet.shape[0], alpha=True)
    big.pixels = sheet.ravel().tolist()
    big.filepath_raw = path
    big.file_format = "PNG"
    big.save()
    for p in shots:
        os.remove(p)
    for obj in (cam, ground):
        bpy.data.objects.remove(obj, do_unlink=True)


def contact(paths, out_path):
    import numpy as np

    rows = []
    for p in paths:
        im = bpy.data.images.load(p)
        w, h = im.size
        rows.append(np.array(im.pixels[:], dtype=np.float32).reshape(h, w, 4)[::2, ::2])
    sheet = np.concatenate(rows, axis=1)
    big = bpy.data.images.new("Contact", sheet.shape[1], sheet.shape[0], alpha=True)
    big.pixels = sheet.ravel().tolist()
    big.filepath_raw = out_path
    big.file_format = "PNG"
    big.save()


def main():
    args = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    noexport = "--noexport" in args
    names = [a for a in args if a in MODELS] or list(MODELS)
    export_path = os.path.join(REPO, "tools", "blender", "export_fbx.py")
    ens = {"__name__": "export_fbx", "__file__": export_path}
    exec(compile(open(export_path, encoding="utf-8").read(), export_path, "exec"), ens)
    preview_dir = os.path.join(HERE, "previews")
    log = []
    for name in names:
        try:
            ab.clear_scene()
            for m in list(bpy.data.materials):
                bpy.data.materials.remove(m)
            objs = MODELS[name]()
            rep = ab.report(objs)
            log.append(f"{name}: size {rep['size']} min {rep['min']} tris {rep['total_triangles']} {rep['triangles']}")
            if not noexport:
                ens["export"]("Abdur", name)
            render_preview(os.path.join(preview_dir, f"{name}.png"), objs)
        except Exception as e:
            import traceback

            log.append(f"{name}: FAILED {e}\n{traceback.format_exc()}")
        with open(os.path.join(preview_dir, "streetprops-log.txt"), "w", encoding="utf-8") as fh:
            fh.write("\n".join(log))
    if len(names) > 1:
        contact([os.path.join(preview_dir, f"{n}.png") for n in names], os.path.join(preview_dir, "_StreetProps.png"))


if __name__ == "__main__":
    main()
