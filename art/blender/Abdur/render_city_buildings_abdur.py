"""Renders a Workbench preview PNG of each Abdur downtown building (front 3/4 view).

Run in Blender background after city_buildings_abdur.py:
    blender-launcher.exe --background --factory-startup --python art/blender/Abdur/render_city_buildings_abdur.py
Writes art/preview/Abdur/City<Name>.png.
"""

import os

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
OUT = os.path.join(REPO, "art", "preview", "Abdur")
os.makedirs(OUT, exist_ok=True)

ns = {"__name__": "city_buildings_abdur", "__file__": os.path.join(HERE, "city_buildings_abdur.py")}
exec(compile(open(ns["__file__"], encoding="utf-8").read(), ns["__file__"], "exec"), ns)

scene = bpy.context.scene
scene.render.engine = "BLENDER_WORKBENCH"
scene.render.resolution_x = 960
scene.render.resolution_y = 720
scene.render.film_transparent = False
scene.display.shading.light = "STUDIO"
scene.display.shading.color_type = "MATERIAL"
scene.world = scene.world or bpy.data.worlds.new("World")
scene.world.color = (0.55, 0.6, 0.66)

for name, build in ns["PIECES"].items():
    result = build()  # clear_scene() inside each build removes the old camera, so add one per piece
    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_data.lens = 35
    cam = bpy.data.objects.new("PreviewCam", cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam
    sun_data = bpy.data.lights.new("PreviewSun", type="SUN")
    sun = bpy.data.objects.new("PreviewSun", sun_data)
    sun.rotation_euler = (0.9, 0.0, 0.6)
    scene.collection.objects.link(sun)
    size = Vector(result["size"])
    centre = Vector((0, 0, size.z * 0.45))
    dist = max(size.x, size.y, size.z) * 2.1
    cam.location = centre + Vector((dist * 0.75, -dist * 0.95, dist * 0.45))
    direction = centre - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(OUT, f"City{name}.png")
    bpy.ops.render.render(write_still=True)
    print("rendered", name, scene.render.filepath)
