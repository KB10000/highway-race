"""Renders the TLS v3 inspection set (brief Pass 7): straight front, straight rear, exact side,
top-down, front and rear three-quarter, plus an unpainted clay pass and two contact sheets.

Run headless (builds the model first via tls_v3_abdur.py, then renders):
    blender-launcher.exe --background --factory-startup --python art/blender/Abdur/tls_v3_render_abdur.py
Writes art/blender/Abdur/previews/TLSv3_<view>.png, TLSv3_clay_<view>.png,
TLSv3_sheet.png and TLSv3_clay_sheet.png.
"""

import os

import bpy
import numpy as np
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "previews")
os.makedirs(OUT, exist_ok=True)

ns = {"__name__": "tls_v3", "__file__": os.path.join(HERE, "tls_v3_abdur.py")}
exec(compile(open(ns["__file__"], encoding="utf-8").read(), ns["__file__"], "exec"), ns)

CENTRE = Vector((0.0, 0.0, 0.70))
DIST = 9.0
RES = (1200, 800)

scene = bpy.context.scene
scene.render.engine = "BLENDER_WORKBENCH"
scene.render.resolution_x, scene.render.resolution_y = RES
scene.display.shading.light = "STUDIO"
scene.display.shading.show_cavity = True
scene.display.shading.cavity_type = "BOTH"
scene.world = scene.world or bpy.data.worlds.new("World")
scene.world.color = (0.58, 0.61, 0.65)

# name: (camera location, ortho scale in metres across 1200 px, or None for perspective)
VIEWS = {
    "front34": ((-DIST * 0.62, -DIST * 0.78, 1.6), None),
    "side": ((DIST, 0.0, 0.70), 5.8),
    "rear34": ((DIST * 0.62, DIST * 0.78, 1.6), None),
    "front": ((0.0, -DIST, 0.70), 3.2),
    "top": ((0.0, 0.0, DIST), 7.6),
    "rear": ((0.0, DIST, 0.70), 3.2),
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
    """3 x 2 grid at half size: front34, side, rear34 / front, top, rear."""
    tiles = []
    for p in paths:
        im = bpy.data.images.load(p)
        w, h = im.size
        px = np.array(im.pixels[:], dtype=np.float32).reshape(h, w, 4)
        tiles.append(px[::2, ::2])
        bpy.data.images.remove(im)
    top = np.concatenate(tiles[:3], axis=1)
    bottom = np.concatenate(tiles[3:], axis=1)
    grid = np.concatenate([bottom, top], axis=0)  # Blender images are stored bottom-up
    img = bpy.data.images.new("Sheet", grid.shape[1], grid.shape[0], alpha=True)
    img.pixels = grid.ravel().tolist()
    img.filepath_raw = out_path
    img.file_format = "PNG"
    img.save()


def main():
    for clay in (False, True):
        set_clay(clay)
        paths = []
        for name, (loc, ortho) in VIEWS.items():
            cam = make_camera(name, loc, ortho)
            scene.camera = cam
            path = os.path.join(OUT, f"TLSv3_{'clay_' if clay else ''}{name}.png")
            scene.render.filepath = path
            bpy.ops.render.render(write_still=True)
            bpy.data.objects.remove(cam, do_unlink=True)
            paths.append(path)
        sheet(paths, os.path.join(OUT, f"TLSv3_{'clay_' if clay else ''}sheet.png"))


main()
