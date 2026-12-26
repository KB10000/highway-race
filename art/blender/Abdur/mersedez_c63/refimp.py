# refimp.py D file : reference -> reference/ref_whole.blend, metres, nose -Y, scaled to the real wheelbase
import bpy,sys,numpy as np
D,f=sys.argv[sys.argv.index("--")+1:]; bpy.ops.wm.read_factory_settings(use_empty=True)
if f.endswith("fbx"): bpy.ops.import_scene.fbx(filepath=f)
elif f.endswith("blend"): bpy.ops.wm.open_mainfile(filepath=f)
else: bpy.ops.import_scene.gltf(filepath=f)
bpy.context.view_layer.update()
for o in bpy.data.objects:
    if o.type!="MESH": continue
    M=np.array(o.matrix_world); n=len(o.data.vertices); v=np.empty(n*3); o.data.vertices.foreach_get("co",v); v=v.reshape(-1,3)@M[:3,:3].T+M[:3,3]
    print(f"{o.name[:44]:44} t{sum(len(p.vertices)-2 for p in o.data.polygons):6} "+" ".join(f"{a:.2f}..{b:.2f}" for a,b in zip(v.min(0),v.max(0))),[m.name[:18] for m in o.data.materials])
bpy.ops.wm.save_as_mainfile(filepath=D+"/reference/raw.blend")
