# tiphole.py blend : from behind, rays through the rear side outlet; prints where nothing dark stops them within 0.35 m
import bpy,sys
from mathutils import Vector as V
from mathutils.bvhtree import BVHTree
A=sys.argv[sys.argv.index("--")+1:]; bpy.ops.wm.open_mainfile(filepath=A[0]+"/"+(A[1] if len(A)>1 else "suprema_rig.blend"))
T=[]
TW={"RearGlass","Hatch","HatchDark","HatchInner","Interior","Trim","Shadow","Body"}
vs=[];fs=[];nm=[]
for o in bpy.data.objects:
    if o.type!="MESH": continue
    b=len(vs); vs+=[o.matrix_world@v.co for v in o.data.vertices]
    for p in o.data.polygons: fs.append([b+i for i in p.vertices]); nm.append(o.name)
t=BVHTree.FromPolygons(vs,fs)
for sx in(1,-1):
  H={}
  for eye in(V((sx*1.25,3.12,.65)),V((sx*.9,3.4,.5)),V((sx*.6,3.4,.9)),V((sx*1.4,2.9,.9)),V((sx*.8,3.2,.25))):
    for i in range(70):
        for j in range(60):
            g=V((sx*(.55+.28*i/69),2.10,.36+.22*j/59)); d=(g-eye).normalized(); p=eye.copy(); L=0; first=None
            for _ in range(12):
                h,n,f,D=t.ray_cast(p,d,6)
                if h is None: break
                L+=D
                if n.dot(d)<0 or nm[f] in TW: first=(nm[f],L,h); break
                p=h+d*1e-4
            if first is None or first[1]>(g-eye).length+.35: H[(i,j)]=(g,first)
  if H:
    P=[v[0] for v in H.values()]
    print("TIP",sx,len(H),"x",round(min(p.x for p in P),3),round(max(p.x for p in P),3),"z",round(min(p.z for p in P),3),round(max(p.z for p in P),3),[ (k[0],round(k[1],2)) for k in [v[1] for v in list(H.values())[:4]] if k])
  else: print("TIP",sx,"closed")
