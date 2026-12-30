# all surfaces under a pixel, front to back, with tag
import bpy,sys
from mathutils import Vector
from mathutils.bvhtree import BVHTree
A=sys.argv[sys.argv.index("--")+1:]; bpy.ops.wm.open_mainfile(filepath=A[0]+"/"+(A[-1] if A[-1].endswith("blend") else "p992_test.blend")+""); TG=["-"]; V=[];F=[];N=[]
for o in bpy.data.objects:
    if o.type!="MESH": continue
    b=len(V); m=o.data; V+=[v.co.copy() for v in m.vertices]; t=[0]*len(m.polygons)
    for p,k in zip(m.polygons,t): F.append(tuple(i+b for i in p.vertices)); N.append(o.name+"/"+TG[k])
T=BVHTree.FromPolygons(V,F)
for q in [a for a in A[1:] if "," in a]:
    q=[float(v) for v in q.split(",")]; C=Vector(q[:3]); R=(Vector(q[3:6])-C).to_track_quat("-Z","Y"); f=q[6]/36*q[7]; d=(R@Vector((q[9]-q[7]/2,-(q[10]-q[8]/2),-f))).normalized(); p=C; o=[]
    for _ in range(5):
        h=T.ray_cast(p,d)
        if h[0] is None: break
        o.append(N[h[2]]+str(tuple(round(v,3) for v in h[0]))+("+" if h[1].dot(d)<0 else "-")); p=h[0]+d*1e-4
    print("PK"," | ".join(o))
