# rays.py D blend dir(front|rear|side|top|right) z0,z1,dz u1 u2 .. : depth slices with the piece name; dir front: rays go +y at x=u, rows are z
import bpy,sys,numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
D,B,d,R,*U=sys.argv[sys.argv.index("--")+1:]; bpy.ops.wm.open_mainfile(filepath=f"{D}/{B}"); V=[];F=[];L=[]
for o in bpy.data.objects:
    if o.type!="MESH": continue
    b=len(V); V+=[o.matrix_world@v.co for v in o.data.vertices]; F+=[[i+b for i in p.vertices] for p in o.data.polygons]; L+=[o.name]*len(o.data.polygons)
T=BVHTree.FromPolygons(V,F); a,b,s=map(float,R.split(",")); U=[float(x) for x in U]
O={"front":lambda u,v:((u,-4,v),(0,1,0),1),"rear":lambda u,v:((u,4,v),(0,-1,0),1),"side":lambda u,v:((3,u,v),(-1,0,0),0),"top":lambda u,v:((u,v,4),(0,0,-1),2),"under":lambda u,v:((u,v,-1),(0,0,1),2)}[d]
sh=lambda n:n.replace("Mtl","").replace("chassis","ch").replace("paint","p").replace(".0",".")[-9:]
print("row   "+"".join(f"{u:>17.3f}" for u in U))
v=a
while (v<=b+1e-9) if s>0 else (v>=b-1e-9):
    r=[]
    for u in U:
        o,q,k=O(u,v); h=T.ray_cast(Vector(o),Vector(q),8); r.append(f"{h[0][k]:+7.3f} {sh(L[h[2]]):9}" if h[0] else " "*17)
    print(f"{v:+.3f}"," ".join(r)); v+=s
