# hscan.py D : boot lid hinge search, touches per hinge point (y,z) over small and large angles
import bpy,sys,math
from mathutils import Matrix,Vector
from mathutils.bvhtree import BVHTree
D=sys.argv[sys.argv.index("--")+1]; bpy.ops.wm.open_mainfile(filepath=D+"/suprema_rig.blend"); O=[o for o in bpy.data.objects if o.type=="MESH"]
def tr(o,M=Matrix()): return BVHTree.FromPolygons([M@v.co for v in o.data.vertices],[tuple(p.vertices) for p in o.data.polygons])
S=[(o,tr(o)) for o in O if not o.name.startswith("Hatch") and max(v.co.y for v in o.data.vertices)>1.5]; H=[o for o in O if o.name.startswith("Hatch")]
base={(h.name,s.name):set(tr(h).overlap(b)) for h in H for s,b in S}
print("closed",{k:len(v) for k,v in base.items() if v})
for y in (1.50,1.56,1.62,1.68):
    for z in (1.00,1.03,1.06,1.09,1.12):
        r=[]
        for a in (.7,1.5,3,5,8,18,40,68):
            M=Matrix.Translation((0,y,z))@Matrix.Rotation(math.radians(a),4,"X")@Matrix.Translation((0,-y,-z)); n=0
            for h in H:
                t=tr(h,M); n+=sum(len(t.overlap(b)) for s,b in S)
            r.append(n)
        print(y,z,r)
