import bpy,sys,math
from mathutils import Matrix,Vector
from mathutils.bvhtree import BVHTree
W=sys.argv[sys.argv.index("--")+1]; log=open(W+"/steer.log","w"); bpy.ops.wm.open_mainfile(filepath=W+"/p992.blend")
def tree(n,f=lambda c:True,M=None):
    o=bpy.data.objects[n].data; v=[x.co.copy() for x in o.vertices]; P=[tuple(p.vertices) for p in o.polygons if f(p.center)]
    if M: v=[M@x for x in v]
    return BVHTree.FromPolygons(v,P),P,v
fl=lambda c:c.x>.5 and c.y<-.7 and c.y>-1.75
cab={n:tree(n) for n in("Body","Trim","Interior","InteriorTrim","Lining")}
for a in(-35,-30,-20,0,20,30,35):
    c=Vector((.781,-1.225,.344)); M=Matrix.Translation(c)@Matrix.Rotation(math.radians(a),4,"Z")@Matrix.Translation(-c); w,P,v=tree("Wheels",fl,M); r=[]
    for n,(t,Q,u) in cab.items():
        ov=w.overlap(t)
        if ov:
            C=[sum((u[i] for i in Q[j]),Vector())/len(Q[j]) for j in {y for _,y in ov}]; r.append(f"{n}:{len(ov)} x{min(p.x for p in C):.2f}..{max(p.x for p in C):.2f} y{min(p.y for p in C):.2f}..{max(p.y for p in C):.2f} z{min(p.z for p in C):.2f}..{max(p.z for p in C):.2f}")
    log.write(f"steer {a}: {r or 'clear'}\n")
log.write("done"); log.close()
