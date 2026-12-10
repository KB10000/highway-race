"""Akura TLS A-Spec pilot (Abdur): the startercars.py TLS build, with LOD tiers and a budget report.

Geometry and part names come unchanged from tools/blender/startercars.py (build_car("TLS")), so the
game's part contract holds. This script adds what the Elantis lessons call for: an LOD0 budget
check against 60,000 triangles, LOD1..LOD3 at 30k / 12k / 3k, a preview render, and an export to
art/export/Abdur (not art/export/Nafis, which Nafis imports).

Run headless:
    blender-launcher.exe --background --factory-startup --python art/blender/Abdur/tls_pilot_abdur.py
"""

import json
import os

import bpy

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
CAR_ID = "TLS"
NAME = "AkuraTLS_v2"
LOD_BUDGET = {"LOD0": 60000, "LOD1": 30000, "LOD2": 12000, "LOD3": 3000}


def _load(path, name):
    ns = {"__name__": name, "__file__": path}
    exec(compile(open(path, encoding="utf-8").read(), path, "exec"), ns)
    return ns


sc = _load(os.path.join(REPO, "tools", "blender", "startercars.py"), "startercars")
ex = _load(os.path.join(REPO, "tools", "blender", "export_fbx.py"), "export_fbx")


def tri_count(objs):
    total = 0
    for o in objs:
        o.data.calc_loop_triangles()
        total += len(o.data.loop_triangles)
    return total


def mesh_objects():
    return [o for o in bpy.context.scene.objects if o.type == "MESH"]


def lod_copies(ratio):
    copies = []
    for o in mesh_objects():
        d = o.copy()
        d.data = o.data.copy()
        d.name = o.name + "_lod"
        bpy.context.collection.objects.link(d)
        mod = d.modifiers.new("LOD", "DECIMATE")
        mod.decimate_type = "COLLAPSE"
        mod.ratio = max(0.01, min(1.0, ratio))
        bpy.context.view_layer.objects.active = d
        bpy.ops.object.modifier_apply(modifier=mod.name)
        copies.append(d)
    return copies


def export_copies(copies, name):
    out_dir = os.path.join(REPO, "art", "export", "Abdur")
    os.makedirs(out_dir, exist_ok=True)
    path = os.path.join(out_dir, f"{name}.fbx")
    bpy.ops.object.select_all(action="DESELECT")
    for d in copies:
        d.select_set(True)
    bpy.context.view_layer.objects.active = copies[0]
    bpy.ops.export_scene.fbx(
        filepath=path,
        use_selection=True,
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
    return path


def main():
    report = {"car": CAR_ID, "name": NAME, "errors": []}
    try:
        _, result = sc["build_car"](CAR_ID)
        objs = mesh_objects()
        report["lod0_triangles"] = tri_count(objs)
        report["lod0_budget"] = LOD_BUDGET["LOD0"]
        report["lod0_within_budget"] = report["lod0_triangles"] <= LOD_BUDGET["LOD0"]
        report["parts"] = sorted(o.name for o in objs)
        report["size_studs"] = [round(v, 3) for v in result["size"]]

        report["export_lod0"] = ex["export"]("Abdur", NAME)
        report["lods"] = {}
        for lod in ("LOD1", "LOD2", "LOD3"):
            ratio = LOD_BUDGET[lod] / max(1, report["lod0_triangles"])
            for attempt in range(4):
                copies = lod_copies(ratio)
                tris = tri_count(copies)
                if tris <= LOD_BUDGET[lod] * 1.02 or attempt == 3:
                    break
                for c in copies:
                    bpy.data.objects.remove(c, do_unlink=True)
                ratio *= LOD_BUDGET[lod] / tris
            path = export_copies(copies, f"{NAME}_{lod}")
            report["lods"][lod] = {"triangles": tris, "budget": LOD_BUDGET[lod], "fbx": path}
            for c in copies:
                bpy.data.objects.remove(c, do_unlink=True)

        preview_dir = os.path.join(HERE, "previews")
        os.makedirs(preview_dir, exist_ok=True)
        sc["render_preview"](os.path.join(preview_dir, f"{NAME}.png"))
        report["preview"] = os.path.join(preview_dir, f"{NAME}.png")
    except Exception:
        import traceback

        report["errors"].append(traceback.format_exc())
    out = os.path.join(HERE, "previews", f"{NAME}_report.json")
    os.makedirs(os.path.dirname(out), exist_ok=True)
    with open(out, "w", encoding="utf-8") as fh:
        json.dump(report, fh, indent=1, default=str)


main()
