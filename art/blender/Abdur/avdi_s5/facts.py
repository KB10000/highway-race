import bpy,sys,numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
D=sys.argv[sys.argv.index("--")+1]; bpy.ops.wm.open_mainfile(filepath=D+"/s5_test.blend")
def T(*n):
    V=[];F=[]
    for o in bpy.data.objects:
        if o.type=="MESH" and o.name in n: b=len(V); V+=[tuple(v.co) for v in o.data.vertices]; F+=[tuple(i+b for i in p.vertices) for p in o.data.polygons]
    return np.array(V),BVHTree.FromPolygons([Vector(v) for v in V],F)
print([o.name for o in bpy.data.objects])
gv,g=T("Glass"); bv,b=T("Body","Glass","Roof","Trim")
for y in (-.8,-.7,-.6,-.45,-.3,-.1,.05,.2,.3,.45,.6,.8,.95,1.1,1.2):
    q=gv[(np.abs(gv[:,1]-y)<.05)&(gv[:,0]>.55)]; lo=q[q[:,2].argmin()] if len(q) else None
    r=[]
    for z in (.40,.60,.80,.90,.95,1.0,1.05,1.1,1.2):
        h=b.ray_cast(Vector((0.55,y,z)),Vector((1,0,0)),1); r.append(f"{h[0].x:.3f}" if h[0] else "  -  ")
    print(f"y{y:+.2f} glass low",None if lo is None else lo.round(3)," in-skin",*r)
gt,gb=T("Glass","Roof","Body")
print("screen/roof underside z"); 
for y in (-1.05,-1.0,-.95,-.9,-.8,-.7,-.6,-.5,-.4,-.3,-.2,0,.3,.6,.8,1.0,1.1,1.2,1.3,1.4,1.6,1.8,2.0):
    print(f"{y:+.2f}",*[ (lambda h:f"{h[0].z:.3f}" if h[0] else "  -  ")(gb.ray_cast(Vector((x,y,1.0 if y<1.9 else .95)),Vector((0,0,1)),1)) for x in (0,.15,.3,.45,.55,.62,.68)])
