import bpy,sys,numpy as np
D=sys.argv[sys.argv.index("--")+1]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=D+"/reference/src/source/2019_audi_s5_sportback.glb")
bpy.context.view_layer.update(); n=0
for o in bpy.data.objects:
    if o.type!="MESH" or not len(o.data.vertices): print("NONMESH",o.type,o.name); continue
    M=np.array(o.matrix_world); v=np.empty(len(o.data.vertices)*3); o.data.vertices.foreach_get("co",v); v=v.reshape(-1,3)@M[:3,:3].T+M[:3,3]
    a,b=v.min(0),v.max(0); t=sum(len(p.vertices)-2 for p in o.data.polygons); n+=t
    print(f"{o.name[:44]:44} t{t:6} {[m.name[:30] if m else '-' for m in o.data.materials]} "+" ".join(f"{x:.2f}..{y:.2f}" for x,y in zip(a,b)))
print("total",n); bpy.ops.wm.save_as_mainfile(filepath=D+"/reference/raw.blend")
