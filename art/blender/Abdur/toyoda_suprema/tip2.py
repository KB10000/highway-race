import bpy,sys
from mathutils import Vector as V
from mathutils.bvhtree import BVHTree
A=sys.argv[sys.argv.index("--")+1:]; bpy.ops.wm.open_mainfile(filepath=A[0]+"/suprema_rig.blend")
TW={"RearGlass","Hatch","HatchDark","HatchInner","Interior","Trim","Shadow","Body"}
vs=[];fs=[];nm=[]
for o in bpy.data.objects:
    if o.type!="MESH": continue
    b=len(vs); vs+=[o.matrix_world@v.co for v in o.data.vertices]
    for p in o.data.polygons: fs.append([b+i for i in p.vertices]); nm.append(o.name)
t=BVHTree.FromPolygons(vs,fs)
# exactly the game camera: rig 5,2.6,12.5 -> metres (x=5/-4 ...), both signs
for sx in(1,-1):
    e=V((sx*1.25,3.125,.65)); 
    for j in range(16):
        r=""
        for i in range(34):
            g=V((sx*(.66+.16*i/33),2.10,.46-.12*j/15)); d=(g-e).normalized(); p=e.copy(); c="."
            for _ in range(20):
                h,n,f,D=t.ray_cast(p,d,8)
                if h is None: c="o"; break
                if n.dot(d)<0 or nm[f] in TW:
                    c={"Body":"B","Trim":"T","Shadow":"S","Accents":"A","Wheels":"W"}.get(nm[f],"?")
                    if c!="B" and h.y<1.95: c=c.lower()
                    break
                p=h+d*1e-4
            r+=c
        print("T2",sx,round(.46-.12*j/15,3),r)
