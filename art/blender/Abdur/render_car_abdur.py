"""Inspection renders for any carkit car: builds it, then renders straight front, straight rear,
exact side, top-down, front and rear three-quarter, in colour and clay, plus two contact sheets.

Run headless:
    blender-launcher.exe --background --factory-startup --python art/blender/Abdur/render_car_abdur.py -- <car_script.py>
Writes art/blender/Abdur/previews/<NAME>_<view>.png, <NAME>_clay_<view>.png, <NAME>_sheet.png, <NAME>_clay_sheet.png.
"""

import os
import sys

import bpy
import numpy as np
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "previews")
os.makedirs(OUT, exist_ok=True)

args = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
script = os.path.join(HERE, args[0])
ns = {"__name__": "car", "__file__": script}
exec(compile(open(script, encoding="utf-8").read(), script, "exec"), ns)
kit = ns["kit"]
NAME, L, W = kit["NAME"], kit["L"], kit["W"]

CENTRE = Vector((0.0, 0.0, 0.70))
DIST = 9.0
scene = bpy.context.scene
scene.render.engine = "BLENDER_WORKBENCH"
scene.render.resolution_x, scene.render.resolution_y = 1200, 800
scene.display.shading.light = "STUDIO"
scene.display.shading.show_cavity = True
scene.display.shading.cavity_type = "BOTH"
scene.world = scene.world or bpy.data.worlds.new("World")
scene.world.color = (0.58, 0.61, 0.65)

VIEWS = {
    "front34": ((-DIST * 0.62, -DIST * 0.78, 1.6), None),
    "side": ((DIST, 0.0, 0.70), L * 1.18),
    "rear34": ((DIST * 0.62, DIST * 0.78, 1.6), None),
    "front": ((0.0, -DIST, 0.70), W * 1.68),
    "top": ((0.0, 0.0, DIST), L * 1.54),
    "rear": ((0.0, DIST, 0.70), W * 1.68),
}


def set_clay(on):
    scene.display.shading.color_type = "SINGLE" if on else "MATERIAL"
    scene.display.shading.single_color = (0.66, 0.66, 0.68)


def make_camera(name, loc, ortho):
    data = bpy.data.cameras.new(f"Cam_{name}")
    if ortho:
        data.type = "ORTHO"
        data.ortho_scale = ortho
    else:
        data.lens = 60
    cam = bpy.data.objects.new(f"Cam_{name}", data)
    bpy.context.collection.objects.link(cam)
    cam.location = Vector(loc)
    cam.rotation_euler = (CENTRE - cam.location).to_track_quat("-Z", "Y").to_euler()
    return cam


def sheet(paths, out_path):
    tiles = []
    for p in paths:
        im = bpy.data.images.load(p)
        w, h = im.size
        tiles.append(np.array(im.pixels[:], dtype=np.float32).reshape(h, w, 4)[::2, ::2])
        bpy.data.images.remove(im)
    grid = np.concatenate([np.concatenate(tiles[3:], axis=1), np.concatenate(tiles[:3], axis=1)], axis=0)
    img = bpy.data.images.new("Sheet", grid.shape[1], grid.shape[0], alpha=True)
    img.pixels = grid.ravel().tolist()
    img.filepath_raw = out_path
    img.file_format = "PNG"
    img.save()


for clay in (False, True):
    set_clay(clay)
    paths = []
    for name, (loc, ortho) in VIEWS.items():
        cam = make_camera(name, loc, ortho)
        scene.camera = cam
        path = os.path.join(OUT, f"{NAME}_{'clay_' if clay else ''}{name}.png")
        scene.render.filepath = path
        bpy.ops.render.render(write_still=True)
        bpy.data.objects.remove(cam, do_unlink=True)
        paths.append(path)
    sheet(paths, os.path.join(OUT, f"{NAME}_{'clay_' if clay else ''}sheet.png"))

