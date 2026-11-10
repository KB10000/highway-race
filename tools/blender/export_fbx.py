"""Export the current Blender scene (or the selection) to FBX with Roblox settings.

Run inside Blender (Scripting tab, or Blender MCP). Set OWNER and NAME first, or
call export(owner, name, selected_only) from Blender MCP.

From Blender MCP, load it with __file__ set, then call export():
    path = r"<repo>/tools/blender/export_fbx.py"
    ns = {"__name__": "export_fbx", "__file__": path}
    exec(compile(open(path, encoding="utf-8").read(), path, "exec"), ns)
    result = ns["export"]("Nafis", "StarterCar")

Writes art/export/<owner>/<name>.fbx and saves the .blend to
art/blender/<owner>/<name>.blend, both relative to the repo root.
See docs/art-pipeline.md for the modelling rules (1 unit = 1 stud, front = -Y).
"""

import os

import bpy

REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))

OWNER = "Nafis"
NAME = "Untitled"


def export(owner: str, name: str, selected_only: bool = False, repo_root: str = REPO_ROOT) -> dict:
    if owner not in ("Nafis", "Abdur"):
        raise ValueError(f"owner must be Nafis or Abdur, got {owner!r}")

    blend_dir = os.path.join(repo_root, "art", "blender", owner)
    export_dir = os.path.join(repo_root, "art", "export", owner)
    os.makedirs(blend_dir, exist_ok=True)
    os.makedirs(export_dir, exist_ok=True)

    blend_path = os.path.join(blend_dir, f"{name}.blend")
    fbx_path = os.path.join(export_dir, f"{name}.fbx")

    bpy.ops.wm.save_as_mainfile(filepath=blend_path, copy=True)
    bpy.ops.export_scene.fbx(
        filepath=fbx_path,
        use_selection=selected_only,
        object_types={"MESH", "EMPTY", "ARMATURE"},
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

    triangles = {}
    for obj in bpy.context.scene.objects:
        if obj.type == "MESH" and (not selected_only or obj.select_get()):
            mesh = obj.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
            mesh.calc_loop_triangles()
            triangles[obj.name] = len(mesh.loop_triangles)
            obj.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh_clear()

    over_limit = {k: v for k, v in triangles.items() if v > 20000}
    return {"blend": blend_path, "fbx": fbx_path, "triangles": triangles, "over_limit": over_limit}


if __name__ == "__main__":
    print(export(OWNER, NAME))
