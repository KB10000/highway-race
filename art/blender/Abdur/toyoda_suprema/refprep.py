# refprep.py D : ../A91_SUPRA_work/ref.blend (read only) -> reference/ref.blend : scaled to the published size, clear material colours, list of materials
import bpy,sys,numpy as np
D=sys.argv[sys.argv.index("--")+1]; bpy.ops.wm.open_mainfile(filepath=D+"/../A91_SUPRA_work/ref.blend")
SX,SZ=.927/.938,1.292/1.315; tot=0
for o in list(bpy.data.objects):
    if o.type!="MESH" or not len(o.data.vertices): bpy.data.objects.remove(o,do_unlink=True); continue
    n=len(o.data.vertices); v=np.empty(n*3); o.data.vertices.foreach_get("co",v); v=v.reshape(-1,3); M=np.array(o.matrix_world); v=(v@M[:3,:3].T+M[:3,3])*[SX,1,SZ]
    o.parent=None; o.matrix_world=np.eye(4).tolist(); o.data=o.data.copy(); o.data.vertices.foreach_set("co",v.ravel()); o.data.update(); o.hide_render=False
    t=sum(len(p.vertices)-2 for p in o.data.polygons); tot+=t
    print(f"{o.name[:40]:40} t{t:6} "+" ".join(f"{a:.2f}..{b:.2f}" for a,b in zip(v.min(0),v.max(0))),[m.name[:22] for m in o.data.materials])
print("total",tot); bpy.ops.wm.save_as_mainfile(filepath=D+"/reference/ref.blend")
