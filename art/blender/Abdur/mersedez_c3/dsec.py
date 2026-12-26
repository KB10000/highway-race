# dsec.py D x.. : dash sections of the reference interior (measure only). nearest surface to the driver for each height
import bpy,sys,numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
A=sys.argv[sys.argv.index("--")+1:]; D=A[0]
bpy.ops.wm.open_mainfile(filepath=D+"/reference/ref.blend"); dg=bpy.context.evaluated_depsgraph_get(); V=[];F=[]
for o in bpy.data.objects:
    if o.type!="MESH" or not any((m and m.name.split(".")[0] in("Interior","InteriorTilling","Carbon1M","Textured","Light","Coloured")) for m in o.data.materials) and "Interior" not in o.name: continue
    b=len(V); V+=[tuple(o.matrix_world@v.co) for v in o.data.vertices]; F+=[tuple(b+i for i in p.vertices) for p in o.data.polygons]
print("SEC faces",len(F),[ (o.name,len(o.data.polygons)) for o in bpy.data.objects if o.type=="MESH"][:12]); T=BVHTree.FromPolygons(V,F)
print("SEC z:"," ".join(f"{z:.2f}" for z in np.arange(1.02,.54,-.02)))
for x in np.arange(.70,-.71,-.07):
    r=[]
    for z in np.arange(1.02,.54,-.02):
        h=T.ray_cast(Vector((x,-.36 if x<.17 or x>.55 else -.42,z)),Vector((0,-1,0)),.8)[0]; r.append(f"{h.y*1000:.0f}" if h else "-")
    print(f"SEC {x:+.2f}"," ".join(r))
