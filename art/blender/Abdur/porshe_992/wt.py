import bpy,sys,numpy as np
from collections import defaultdict
A=sys.argv[sys.argv.index("--")+1:]; bpy.ops.wm.open_mainfile(filepath=A[0]+"/p992_test.blend"); TG=list(bpy.context.scene["tags"])
for q in A[1:]:
    x0,x1,y0,y1,z0,z1=[float(v) for v in q.split(",")]; R=defaultdict(int)
    for o in bpy.data.objects:
        if o.type!="MESH": continue
        m=o.data; t=np.zeros(len(m.polygons),int); m.attributes["tag"].data.foreach_get("value",t); c=np.zeros(len(m.polygons)*3); m.polygons.foreach_get("center",c); c=c.reshape(-1,3); ok=(c[:,0]>x0)&(c[:,0]<x1)&(c[:,1]>y0)&(c[:,1]<y1)&(c[:,2]>z0)&(c[:,2]<z1)
        for k in t[ok]: R[o.name,TG[k]]+=1
    print("WT",q,dict(R))
