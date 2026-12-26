import bpy,sys
from mathutils import Vector as V
from mathutils.bvhtree import BVHTree
A=sys.argv[sys.argv.index("--")+1:]; bpy.ops.wm.open_mainfile(filepath=A[0]+"/suprema_rig.blend")
vs=[];fs=[];nm=[]
for o in bpy.data.objects:
    if o.type!="MESH": continue
    b=len(vs); vs+=[o.matrix_world@v.co for v in o.data.vertices]
    for p in o.data.polygons: fs.append([b+i for i in p.vertices]); nm.append(o.name)
t=BVHTree.FromPolygons(vs,fs)
for x in(.70,.72,.74,.755,.77,.78,.79):
    for z in(.42,.39,.37,.36,.35,.34,.33,.32):
        p=V((x,2.6,z)); r=[]
        for _ in range(9):
            h,n,f,D=t.ray_cast(p,V((0,-1,0)),1.0)
            if h is None: break
            r.append("%s%s %.4f"%(nm[f][:5],"-" if n.y<0 else "+",h.y)); p=h+V((0,-1e-4,0))
        print("T4",x,z,r[:7])
