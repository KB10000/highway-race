# crays.py D blend mode skip,skip.. rows a,b,s  cols... : slices from inside the cabin. mode dash: x cols, z rows, ray -y from y0; door: y cols, z rows, ray +x from 0; down: x cols, y rows, ray down from z0; up; seat: x cols,z rows ray +y from y0
import bpy,sys,numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
Dr,B,mode,s0,skip,R,*U=sys.argv[sys.argv.index("--")+1:]; s0=float(s0); bpy.ops.wm.open_mainfile(filepath=f"{Dr}/{B}"); V=[];F=[];L=[]
sk=tuple(q for q in skip.split(",") if q)
for o in bpy.data.objects:
    if o.type!="MESH" or o.name.startswith("1.") or o.name.endswith(sk): continue
    b=len(V); V+=[o.matrix_world@v.co for v in o.data.vertices]; F+=[[i+b for i in p.vertices] for p in o.data.polygons]; L+=[o.name]*len(o.data.polygons)
T=BVHTree.FromPolygons(V,F); a,b,s=map(float,R.split(",")); U=[float(x) for x in U]
O=dict(dash=lambda u,v:((u,s0,v),(0,-1,0),1),seat=lambda u,v:((u,s0,v),(0,1,0),1),door=lambda u,v:((s0,u,v),(1,0,0),0),down=lambda u,v:((u,v,s0),(0,0,-1),2),up=lambda u,v:((u,v,s0),(0,0,1),2))[mode]
print(mode.ljust(7)+"".join(f"{u:>12.3f}" for u in U)); v=a
while v<=b+1e-9 if s>0 else v>=b-1e-9:
    r=[]
    for u in U:
        o,q,k=O(u,v); h=T.ray_cast(Vector(o),Vector(q),4); r.append(f"{h[0][k]:+7.3f}{L[h[2]][:2]}{L[h[2]][-3:]}" if h[0] else " "*12)
    print(f"{v:+.3f}",*r,sep=""); v+=s
