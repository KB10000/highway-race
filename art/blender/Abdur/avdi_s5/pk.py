# pk.py D blend cam(px,py,pz:tx,ty,tz:lens) w x,y ... : what lies under pixels of a spot.py picture (w wide, .6 high)
import bpy,sys
from mathutils import Vector
from mathutils.bvhtree import BVHTree
A=sys.argv[sys.argv.index("--")+1:]; bpy.ops.wm.open_mainfile(filepath=A[0]+"/"+A[1]); T=list(bpy.context.scene["tags"]); O=[]
for o in bpy.data.objects:
    if o.type=="MESH": O.append((o.name,BVHTree.FromPolygons([v.co for v in o.data.vertices],[tuple(p.vertices) for p in o.data.polygons]),[d.value for d in o.data.attributes["tag"].data]))
p,t,l=A[2].split(":"); p=Vector([float(q) for q in p.split(",")]); t=Vector([float(q) for q in t.split(",")]); M=(t-p).to_track_quat("-Z","Y").to_matrix(); W=int(A[3]); H=int(W*.6)
for a in A[4:]:
    x,y=map(float,a.split(",")); d=(M@Vector(((x-W/2)/W*36/float(l),(H/2-y)/W*36/float(l),-1))).normalized(); r=[]
    for n,b,g in O:
        h=b.ray_cast(p,d)
        if h[0]: r.append((round(h[3],4),n,T[g[h[2]]],[round(q,3) for q in h[0]],[round(q,2) for q in h[1]]))
    print(a,*sorted(r)[:3])
