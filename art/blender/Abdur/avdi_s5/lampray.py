import bpy,sys
from mathutils import Vector
from mathutils.bvhtree import BVHTree
a=sys.argv[sys.argv.index("--")+1:]
def load(f):
    bpy.ops.wm.open_mainfile(filepath=a[0]+"/"+f); V=[];F=[];N=[]
    for o in bpy.data.objects:
        if o.type!="MESH": continue
        b=len(V); m=o.matrix_world; V+=[m@v.co for v in o.data.vertices]
        for p in o.data.polygons: F.append(tuple(b+i for i in p.vertices)); N.append(o.name)
    return BVHTree.FromPolygons(V,F),N
T=[load("reference/ref.blend"),load("s5_test.blend")]
for x in (.10,.20,.28,.34,.40,.46,.50,.54,.60,.66,.72):
    print("LX",x)
    for k in range(24):
        z=.925-k*.008; r=[]
        for t,N in T:
            h=t.ray_cast(Vector((x,2.7,z)),Vector((0,-1,0)),1.2); r.append("%.4f %-14s"%(h[0].y,N[h[2]][:14]) if h[0] else "-")
        print("LR %.3f"%z,*r)
