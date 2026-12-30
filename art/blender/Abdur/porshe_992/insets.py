# insets.py D : least inward move (studs) that keeps each tyre clear while the body sinks over it
import bpy,sys,math
from mathutils import Vector,Matrix
from mathutils.bvhtree import BVHTree
D=sys.argv[sys.argv.index("--")+1]; bpy.ops.wm.open_mainfile(filepath=D+"/p992_rig.blend"); O={o.name:o for o in bpy.data.objects if o.type=="MESH"}
ST=4
fx=[BVHTree.FromPolygons([O[n].matrix_world@v.co for v in O[n].data.vertices],[tuple(p.vertices) for p in O[n].data.polygons]) for n in ("Body","Trim","Shadow","Interior","TrimFront","Diffuser","RearDeck")]
for c,front in (("FL",1),("RL",0)):
    if len(sys.argv)>sys.argv.index('--')+2 and c!=sys.argv[-1]: continue
    o=O["Wheels"]; V=[v.co.copy() for v in o.data.vertices]; F=[tuple(p.vertices) for p in o.data.polygons if p.center.x>0 and (p.center.y<0)==bool(front)]; use=sorted({i for f in F for i in f}); mp={i:n for n,i in enumerate(use)}; V=[V[i] for i in use]; F=[tuple(mp[i] for i in f) for f in F]; H=Vector([(min(v[i] for v in V)+max(v[i] for v in V))/2 for i in range(3)]); hub=H
    for st in ((-24,-12,0,12,24) if front else (0,)):
        row=[]; last=0
        for t in range(6):
            tr=t*.03; best=None; x=last
            while x<=.42:
                lean=math.radians(min(x*30,4.5)); M=Matrix.Translation(hub+Vector((-x/ST,0,tr/ST)))@Matrix.Rotation(-lean,4,"Y")@Matrix.Rotation(math.radians(st),4,"Z")@Matrix.Translation(-hub)
                b=BVHTree.FromPolygons([M@v for v in V],F)
                if not any(b.overlap(f) for f in fx): best=x; break
                x+=.012
            last=best if best is not None else last; row.append(round(best,3) if best is not None else -1)
        print("INS",c,st,row)
