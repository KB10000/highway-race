# hit.py D blend ox,oy,oz:tx,ty,tz ... : which object/tag a ray meets, first 4 hits
import bpy,sys
from mathutils import Vector
from mathutils.bvhtree import BVHTree
A=sys.argv[sys.argv.index("--")+1:]; bpy.ops.wm.open_mainfile(filepath=A[0]+"/"+A[1]); T=list(bpy.context.scene["tags"]); O=[]
for o in bpy.data.objects:
    if o.type=="MESH": O.append((o.name,BVHTree.FromPolygons([o.matrix_world@v.co for v in o.data.vertices],[tuple(p.vertices) for p in o.data.polygons]),[d.value for d in o.data.attributes["tag"].data] if "tag" in o.data.attributes else None))
for a in A[2:]:
    p,t=[Vector([float(x) for x in q.split(",")]) for q in a.split(":")]; d=(t-p).normalized(); H=[]
    for n,b,g in O:
        h=b.ray_cast(p,d)
        if h[0]: H.append((round(h[3],4),n,T[g[h[2]]] if g else "",[round(q,3) for q in h[0]]))
    print(a,sorted(H)[:4])
