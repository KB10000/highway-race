import bpy,sys,numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
D,B=sys.argv[sys.argv.index("--")+1:][:2]; bpy.ops.wm.open_mainfile(filepath=D+"/"+B); V=[];F=[];O=[]
for o in bpy.data.objects:
    if o.type!="MESH": continue
    b=len(V); V+=[o.matrix_world@v.co for v in o.data.vertices]
    for p in o.data.polygons: F.append([i+b for i in p.vertices]); O.append((o.name,p.index))
T=BVHTree.FromPolygons(V,F); d=Vector((1,.3,.1)).normalized()
for z in np.arange(.53,.47,-.005):
    r=[]
    for k in np.arange(-.03,.04,.005):
        h=T.ray_cast(Vector((.83-.287*k,1.795+.958*k,z))+d*.6,-d); r.append(f"{O[h[2]][0][:5]}{O[h[2]][1]}@{h[0].x:.3f},{h[0].y:.3f}" if h[0] else "-")
    print("SL %.3f"%z," ".join(r))
