import bpy,sys
from mathutils import Vector
from mathutils.bvhtree import BVHTree
D,F,x=sys.argv[sys.argv.index("--")+1:][:3]; x=float(x); bpy.ops.wm.open_mainfile(filepath=F)
def T(n): o=bpy.data.objects[n]; return BVHTree.FromPolygons([v.co for v in o.data.vertices],[tuple(p.vertices) for p in o.data.polygons])
s=T("Seats"); print("SM top",[(y/100,round(h[0].z,3)) for y in range(-20,45,6) for h in [s.ray_cast(Vector((x,y/100,1.0)),Vector((0,0,-1)))] if h[0]])
print("SM back",[(z/100,round(h[0].y,3)) for z in range(50,115,8) for h in [s.ray_cast(Vector((x,-.05,z/100)),Vector((0,1,0)))] if h[0]])
i=T("Interior"); print("SM roof",[(y,round(h[0].z,3)) for y in(-.1,.1,.25,.4) for h in [i.ray_cast(Vector((x,y,1.0)),Vector((0,0,1)))] if h[0]])
import collections
for n in ("Screens","NitroButton","MirrorGlass_L"):
    o=bpy.data.objects[n]; me=o.data; par={}
    def f(a):
        while par.setdefault(a,a)!=a: a=par[a]
        return a
    K=[tuple(round(c,4) for c in v.co) for v in me.vertices]
    for p in me.polygons:
        for v in p.vertices[1:]: par[f(K[v])]=f(K[p.vertices[0]])
    G=collections.defaultdict(list)
    for p in me.polygons: G[f(K[p.vertices[0]])].append(p)
    for P in G.values():
        q=[me.vertices[v].co for p in P for v in p.vertices]; no=sum((p.normal*p.area for p in P),Vector()); no=no.normalized() if no.length else no; print("SM",n,len(P)," ".join("%.3f..%.3f"%(min(v[k] for v in q),max(v[k] for v in q)) for k in range(3)),"n",[round(c,3) for c in no])
