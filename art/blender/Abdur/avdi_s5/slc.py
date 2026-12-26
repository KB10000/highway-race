# slc.py D blend axisY value xmin xmax zmin zmax : cross-section segments of the car at one y, by part:tag
import bpy,sys
import numpy as np
A=sys.argv[sys.argv.index("--")+1:]; bpy.ops.wm.open_mainfile(filepath=f"{A[0]}/{A[1]}"); TG=bpy.context.scene["tags"]; Y=[float(q) for q in A[2].split(",")]; x0,x1,z0,z1=map(float,A[3:7])
for y in Y:
    S={}
    for o in bpy.data.objects:
        if o.type!="MESH": continue
        t=o.data.attributes["tag"].data; V=o.data.vertices
        for p in o.data.polygons:
            P=[V[i].co for i in p.vertices]
            if min(q.y for q in P)>y or max(q.y for q in P)<y: continue
            c=[a.lerp(b,(y-a.y)/(b.y-a.y)) for a,b in zip(P,P[1:]+P[:1]) if (a.y-y)*(b.y-y)<0]
            if len(c)==2 and all(x0<q.x<x1 and z0<q.z<z1 for q in c): S.setdefault(f"{o.name}:{TG[t[p.index].value]}",[]).append(tuple(round(v,4) for q in c for v in(q.x,q.z)))
    print("SL y",y); [print("SL  ",k,sorted(set(v))) for k,v in S.items()]
