import bpy,sys,json,collections
import numpy as np
from mathutils import Vector
A=sys.argv[sys.argv.index("--")+1:]; bpy.ops.wm.open_mainfile(filepath=f"{A[0]}/{A[1]}"); J=json.load(open(f"{A[0]}/cache/{A[2]}")); TG=bpy.context.scene["tags"]
R=collections.defaultdict(list)
for j in J:
    if j["kind"]=="AIR": continue
    o=bpy.data.objects[j["kind"]]; p=Vector(j["p"]); ok,q,n,i=o.closest_point_on_mesh(o.matrix_world.inverted()@p); R[(j["kind"],i)].append(j)
print("FACES",len(R)); T=collections.Counter()
for (k,i),L in R.items():
    P=bpy.data.objects[k].data.polygons[i]; f=P.normal.dot(Vector(L[0]["d"]))<0; tg=TG[bpy.data.objects[k].data.attributes["tag"].data[i].value]; c=P.center; ed=[ (bpy.data.objects[k].data.vertices[a].co-bpy.data.objects[k].data.vertices[b].co).length for a,b in P.edge_keys]
    T[(k,tg,"front" if f else "back")]+=len(L); print("FC",k,tg,"FRONT" if f else "back",len(L),"at",[round(x,3) for x in c],"n",[round(x,2) for x in P.normal],"edges %.4f-%.4f"%(min(ed),max(ed)),"tris",len(P.vertices)-2)
print("SUM",dict(T))
