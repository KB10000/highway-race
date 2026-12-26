# pivscan.py D Door_L|Hatch : try hinge positions, count touching triangle pairs on the way open
import bpy,sys,math
from mathutils import Matrix,Vector
from mathutils.bvhtree import BVHTree
A_=sys.argv[sys.argv.index("--")+1:]; D,g=A_[0],A_[1]; bpy.ops.wm.open_mainfile(filepath=D+"/s5_rig.blend"); O=[o for o in bpy.data.objects if o.type=="MESH"]
src=open(D+"/rigsplit.py").read(); exec(next(l for l in src.split("\n") if l.startswith("PIV=")))
mv=dict(Door_L=lambda n:n.endswith("_L") and ("Door" in n or "Mirror" in n),Hatch=lambda n:(n.startswith("Hatch") or n in("RearGlass","BrakeLight3")))[g]
near=(lambda c:c.x>.55 and -1.0<c.y<.35) if g=="Door_L" else (lambda c:c.y>.95 and c.z>.55)
def soup(os_):
    V=[];F=[]
    for o in os_:
        vs=[v.co.copy() for v in o.data.vertices]
        for p in o.data.polygons:
            if near(p.center): b=len(V); V+=[vs[i] for i in p.vertices]; F.append(tuple(range(b,b+len(p.vertices))))
    return V,F
MVV=soup([o for o in O if mv(o.name)]); S=BVHTree.FromPolygons(*soup([o for o in O if not mv(o.name)]))
def cnt(M): return len(BVHTree.FromPolygons([M@v for v in MVV[0]],MVV[1]).overlap(S))
p0,ax=PIV[g]; ax=Vector(ax).normalized(); print(g,p0,tuple(ax),"closed",cnt(Matrix()))
P=[(p0[0]+i*.015,p0[1]+j*.015,p0[2]) for i in range(-2,7) for j in range(-5,3)] if g=="Door_L" else [(0,p0[1]+i*.015,p0[2]+j*.012) for i in range(-6,5) for j in range(-6,4)]
R=[]
for p in P:
    p=Vector(p); c=[cnt(Matrix.Translation(p)@Matrix.Rotation(math.radians(a),4,ax)@Matrix.Translation(-p)) for a in ((-2,-4,-8,-16,-30,-45,-58) if g=="Door_L" else (2,4,8,16,30,45,56))]
    R.append((sum(c),tuple(round(v,3) for v in p),c))
R.sort(); [print("PV",*r) for r in R[:12]]
