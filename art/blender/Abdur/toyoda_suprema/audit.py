# audit.py D : distance from every painted/glass vertex of the new body to the reference skin
import bpy,sys,numpy as np
from mathutils.bvhtree import BVHTree
from mathutils import Vector
D=sys.argv[sys.argv.index("--")+1]
def grab(f,keep):
    bpy.ops.wm.open_mainfile(filepath=D+"/"+f); V=[];F=[];L=[]
    for o in bpy.data.objects:
        if o.type!="MESH" or not keep(o): continue
        b=len(V); V+=[o.matrix_world@v.co for v in o.data.vertices]; F+=[[i+b for i in p.vertices] for p in o.data.polygons]; L+=[o.name]*len(o.data.vertices)
    return V,F,L
V,F,_=grab("reference/ref.blend",lambda o:o.name.startswith(("Paint","Window","Coloured","Base","Light")))
T=BVHTree.FromPolygons(V,F); V,F,L=grab("suprema_test.blend",lambda o:o.name in("Body","Roof","Glass","TailLens","LampCover"))
used={}; 
for n in set(L): used[n]=[]
for v,n in zip(V,L):
    h=T.find_nearest(v,.1); used[n].append(h[3]*1000 if h[0] else 99)
for n,d in used.items(): print(f"{n:10} pts {len(d):6} mm median {np.median(d):.2f}  p90 {np.percentile(d,90):.1f}  p97 {np.percentile(d,97):.1f}")
a=np.array([tuple(v) for v in V]); print("new size m",np.round(a.max(0)-a.min(0),3))
