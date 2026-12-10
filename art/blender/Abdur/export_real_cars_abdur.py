"""Export the real-size kit cars (1 unit = 1 m) to Roblox FBX at 4 studs per metre (Abdur, 2026-12-10).

Run headless:
  blender-launcher.exe --background --factory-startup --python art/blender/Abdur/export_real_cars_abdur.py
Opens each car's .blend, scales every mesh x4 about the origin (ground, midway between axles), keeps the
part names (Body, Glass, Wheels, Rims, ...) and writes art/export/Abdur/<Id>Car.fbx with the same FBX
settings as tools/blender/export_fbx.py, so tools/roblox/SetupCarSkins.luau installs them unchanged.
Writes art/export/Abdur/RealCars_export_report.json (triangles per part, bounds in studs).
"""

import json
import os

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
OUT = os.path.join(REPO, "art", "export", "Abdur")
STUDS_PER_M = 4.0
CARS = {
    "TLS": "TLS_v3.blend",
    "CivixR": "CivixR_v1.blend",
    "MercC3": "MercC3_v1.blend",
    "AvdiS5": "AvdiS5_v1.blend",
    "BmvM44": "BmvM44_v1.blend",
    "KamriTRS": "KamriTRS_v1.blend",
    "ElantisN": "ElantisN_v14.blend",
}
PART_LIMIT = 20000
# Blender Y (m, rear is +Y) of each car's B-pillar. CarBuilder seats the driver from the centre of the
# part named "Glass", so Glass keeps only the windscreen and front side windows; the rest becomes
# "RearGlass" (painted the same by art/roblox/Abdur/InstallRealCars.luau).
SPLIT_Y = {"TLS": 0.50, "CivixR": 0.34, "MercC3": 0.76, "AvdiS5": 0.66, "BmvM44": 0.76, "KamriTRS": 0.65,
           "ElantisN": 0.66}


def split_glass(split_y):
    import bmesh

    glass = bpy.data.objects.get("Glass")
    if glass is None:
        return
    rear = glass.copy()
    rear.data = glass.data.copy()
    rear.name = "RearGlass"
    rear.data.name = "RearGlass"
    bpy.context.scene.collection.objects.link(rear)
    for obj, keep_front in ((glass, True), (rear, False)):
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        mw = obj.matrix_world
        gone = [f for f in bm.faces if ((mw @ f.calc_center_median()).y < split_y) != keep_front]
        bmesh.ops.delete(bm, geom=gone, context="FACES")
        bm.to_mesh(obj.data)
        bm.free()


def export_car(car_id, blend):
    bpy.ops.wm.open_mainfile(filepath=os.path.join(HERE, blend))
    split_glass(SPLIT_Y[car_id])
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    for o in bpy.context.scene.objects:
        if o.type != "MESH":
            bpy.data.objects.remove(o, do_unlink=True)
    lo, hi = Vector((1e9,) * 3), Vector((-1e9,) * 3)
    tris = {}
    for o in meshes:
        o.data.transform(o.matrix_world)
        o.matrix_world.identity()
        o.data.transform(__import__("mathutils").Matrix.Scale(STUDS_PER_M, 4))
        o.data.update()
        o.data.calc_loop_triangles()
        tris[o.name] = len(o.data.loop_triangles)
        for v in o.data.vertices:
            for i in range(3):
                lo[i] = min(lo[i], v.co[i])
                hi[i] = max(hi[i], v.co[i])
    path = os.path.join(OUT, f"{car_id}Car.fbx")
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.fbx(
        filepath=path,
        use_selection=False,
        object_types={"MESH"},
        global_scale=1.0,
        apply_unit_scale=True,
        apply_scale_options="FBX_SCALE_ALL",
        axis_forward="-Z",
        axis_up="Y",
        bake_space_transform=True,
        use_mesh_modifiers=True,
        mesh_smooth_type="FACE",
        add_leaf_bones=False,
        path_mode="COPY",
        embed_textures=True,
    )
    size = hi - lo
    return {
        "fbx": os.path.relpath(path, REPO).replace("\\", "/"),
        "source": blend,
        "parts": tris,
        "triangles": sum(tris.values()),
        "over_part_limit": {k: v for k, v in tris.items() if v > PART_LIMIT},
        "size_studs_xyz_blender": [round(size.x, 3), round(size.y, 3), round(size.z, 3)],
    }


def main():
    os.makedirs(OUT, exist_ok=True)
    report = {"studs_per_metre": STUDS_PER_M, "status": "real size, for the integration test", "cars": {}}
    for car_id, blend in CARS.items():
        try:
            report["cars"][car_id] = export_car(car_id, blend)
        except Exception as exc:  # keep going, report the failure
            report["cars"][car_id] = {"error": repr(exc)}
    with open(os.path.join(OUT, "RealCars_export_report.json"), "w", encoding="utf-8") as f:
        json.dump(report, f, indent=2)
    print("EXPORT_DONE")


main()
