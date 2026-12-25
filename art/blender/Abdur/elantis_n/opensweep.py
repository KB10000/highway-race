# opensweep.py D : do the doors, boot lid and steering wheel run into anything on their way
import bpy,sys,math
from mathutils import Matrix,Vector
from mathutils.bvhtree import BVHTree
D=sys.argv[sys.argv.index("--")+1]; bpy.ops.wm.open_mainfile(filepath=D+"/elantis_rig.blend"); O=[o for o in bpy.data.objects if o.type=="MESH"]
src=open(D+"/rigsplit.py").read(); exec(next(l for l in src.split("\n") if l.startswith("PIV=")))
mv=dict(Door_L=lambda n:n.endswith("_L") and ("Door" in n or "Mirror" in n),Hatch=lambda n:n.startswith("Hatch"),SteeringWheel=lambda n:n.startswith("SteeringWheel"))
mv["Door_R"]=lambda n:n.endswith("_R") and ("Door" in n or "Mirror" in n)
def tr(o,M=None): return BVHTree.FromPolygons([(M@v.co if M else v.co.copy()) for v in o.data.vertices],[tuple(p.vertices) for p in o.data.polygons])
for g,ang in (("Door_L",(-3,-8,-18,-32,-46,-58)),("Hatch",(3,8,18,32,46,62)),("SteeringWheel",(-130,-90,-45,45,90,130))):
    st=[(o,tr(o)) for o in O if not mv[g](o.name)]
    for a in ang:
        p,ax=PIV[g]; M=Matrix.Translation(p)@Matrix.Rotation(math.radians(a),4,Vector(ax).normalized())@Matrix.Translation(-Vector(p))
        for o in O:
            if not mv[g](o.name): continue
            t=tr(o,M); R=[]
            for s,b in st:
                ov=t.overlap(b)
                if ov: c=[M@o.data.polygons[i].center for i,_ in ov]; R.append((s.name,len(ov),tuple(round(sum(q[k] for q in c)/len(c),2) for k in range(3))))
            if R: print("SW",g,a,o.name,R)
