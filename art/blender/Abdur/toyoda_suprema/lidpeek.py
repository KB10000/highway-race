# every place where the lid lining is the first thing seen from behind / above
import bpy,sys
from mathutils import Vector
D=sys.argv[sys.argv.index("--")+1]; bpy.ops.wm.open_mainfile(filepath=D+"/suprema_rig.blend"); dg=bpy.context.evaluated_depsgraph_get(); n=0;S=[]
for d in (Vector((0,-1,0)),Vector((0,-1,-.4)),Vector((0,-1,.3)),Vector((.4,-1,0)),Vector((0,-.2,-1))):
    d.normalize()
    for i in range(-60,61):
        for j in range(120):
            t=Vector((i*.01,1.75 if abs(d.z)>.9 else 2.13,.62+j*.004)) if abs(d.z)<.9 else Vector((i*.01,1.75+j*.0035,1.0))
            h=bpy.context.scene.ray_cast(dg,t-d*1.2,d)
            if h[0]:
                n+=1
                if h[4].name in("HatchInner","HatchLining"): S.append(tuple(round(v,2) for v in h[1]))
print("PK",n,len(S),sorted(set(S))[:25])
