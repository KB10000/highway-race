# rimscan.py D blend y0,y1,n z0,z1 : side rays; prints where the surface changes piece or steps (z, x before>after)
import bpy,sys,numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
D,B,Y,Z=sys.argv[sys.argv.index("--")+1:]; bpy.ops.wm.open_mainfile(filepath=f"{D}/{B}"); V=[];F=[];L=[]
for o in bpy.data.objects:
    if o.type!="MESH": continue
    b=len(V); V+=[o.matrix_world@v.co for v in o.data.vertices]; F+=[[i+b for i in p.vertices] for p in o.data.polygons]; L+=[o.name.replace("Mtl","")[-9:]]*len(o.data.polygons)
T=BVHTree.FromPolygons(V,F); y0,y1,n=map(float,Y.split(",")); z0,z1=map(float,Z.split(","))
for y in np.linspace(y0,y1,int(n)):
    r=[]; p=None
    for z in np.arange(z0,z1,.0008):
        h=T.ray_cast(Vector((3,y,z)),Vector((-1,0,0)),4)
        if not h[0]: continue
        q=(h[0].x,L[h[2]],z)
        if p and (q[1]!=p[1] or abs(q[0]-p[0])>.0025): r.append(f"{z:.4f}:{p[0]:.3f}{p[1][:4]}>{q[0]:.3f}{q[1][:4]}")
        p=q
    print(f"y{y:.3f}"," ".join(r))
