import bpy,sys
from mathutils import Vector
D=sys.argv[sys.argv.index("--")+1]; bpy.ops.wm.open_mainfile(filepath=D+"/suprema_rig.blend"); dg=bpy.context.evaluated_depsgraph_get()
for x in (.275,.30,.33,.36):
    for k in range(18):
        z=.885-k*.0025; h=bpy.context.scene.ray_cast(dg,Vector((x,2.6,z+.4*(2.6-2.16)*-1)),Vector((0,-1,.4)).normalized()); print("T",x,[round(v,4) for v in h[1]],[round(v,2) for v in h[2]],h[4].name if h[0] else None)
for o in bpy.data.objects:
    if o.type=="MESH":
        q=[p for p in o.data.polygons if all(abs(o.data.vertices[i].co.x)<1e-4 for i in p.vertices)]
        if q: print("T centre flaps",o.name,len(q),"%.4f"%sum(p.area for p in q),[[round(v,3) for v in p.center] for p in q][:6])
