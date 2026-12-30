import bpy,sys,numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
bpy.ops.wm.open_mainfile(filepath=sys.argv[sys.argv.index("--")+1]+"/p992_test.blend"); TG=list(bpy.context.scene["tags"]); V=[];F=[];N=[]
for o in bpy.data.objects:
    if o.type!="MESH" or "Glass" in o.name: continue
    b=len(V); m=o.data; V+=[v.co.copy() for v in m.vertices]; t=[0]*len(m.polygons); m.attributes["tag"].data.foreach_get("value",t)
    for p,k in zip(m.polygons,t): F.append(tuple(i+b for i in p.vertices)); N.append((o.name,TG[k]))
T=BVHTree.FromPolygons(V,F); S={}
for z in np.arange(1.32,.90,-.025):
    r="LM %.3f "%z
    for y in np.arange(1.40,2.34,.03):
        p=Vector((.30,y,z)); d=Vector((1,0,0)); c="."; 
        for _ in range(8):
            h=T.ray_cast(p,d)
            if h[0] is None: break
            if h[1].dot(d)<0:
                k=N[h[2]]; c=S.setdefault(k,chr(65+len(S))); c+=" " if 0 else ""; break
            c="!"; p=h[0]+d*1e-4
        r+=c
    print(r)
print("LM",S)
g=[o for o in bpy.data.objects if o.name=="Glass"][0]; m=g.data; t=[0]*len(m.polygons); m.attributes["tag"].data.foreach_get("value",t); P=np.array([m.vertices[i].co for p,k in zip(m.polygons,t) if TG[k]=="p_rearglass" for i in p.vertices])
for y in np.arange(1.36,2.2,.08):
    q=P[abs(P[:,1]-y)<.03]
    if len(q): i=q[:,0].argmax(); print("LM edge",y.round(2),q[i].round(3))
