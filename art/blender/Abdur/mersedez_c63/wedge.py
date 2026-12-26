import bpy,sys,math,numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
D,B=sys.argv[sys.argv.index("--")+1:][:2]; bpy.ops.wm.open_mainfile(filepath=D+"/"+B); V=[];F=[];O=[]
for o in bpy.data.objects:
    if o.type!="MESH": continue
    b=len(V); M=o.matrix_world; V+=[M@v.co for v in o.data.vertices]
    for p in o.data.polygons: F.append([i+b for i in p.vertices]); O.append(o.name)
T=BVHTree.FromPolygons(V,F); e=Vector((.362,.30,1.03)); C={}
for x in np.arange(.55,.95,.004):
    for z in np.arange(.85,1.12,.004):
        for sg in (1,-1):
            d=(Vector((sg*x,-.70,z))-e).normalized(); p=e; path=[]
            for _ in range(3):
                h=T.ray_cast(p+d*1e-4,d)
                if not h[0]: break
                path.append(O[h[2]]+("+" if h[1].dot(d)<0 else "-")); 
                if not O[h[2]].startswith("Glass"): break
                p=h[0]
            if path and path[-1][:-1] in("Body","Door_L","Door_R"): C.setdefault((sg," > ".join(path)),[]).append(tuple(h[0]))
for k,v in C.items(): a=np.array(v); print("WG",k,len(v),a.min(0).round(3),a.max(0).round(3))
