# light seen right through the closed car from the side (back faces hidden, glass solid): args work blend
import bpy,sys,math
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from collections import defaultdict
a=sys.argv[sys.argv.index("--")+1:]; bpy.ops.wm.open_mainfile(filepath=a[0]+"/"+a[1]); DBL={"RearGlass","Hatch","HatchDark","TrimFront"}
V=[];F=[];N=[]
for o in bpy.data.objects:
    if o.type!="MESH": continue
    b=len(V); V+=[o.matrix_world@v.co for v in o.data.vertices]
    for p in o.data.polygons: F.append(tuple(i+b for i in p.vertices)); N.append(o.name)
t=BVHTree.FromPolygons(V,F)
for nm,e in (("left",(2.25,.25,.85)),("left front",(2.3,-1.6,1.1)),("right",(-2.25,.25,.85)),("left rear",(2.2,2.0,1.1))):
    e=Vector(e); C=defaultdict(int); tot=0
    for i in range(520):
        for j in range(230):
            T=Vector((math.copysign(.86,e.x),-1.1+2.2*i/520,.30+1.0*j/230)); d=(T-e).normalized(); p=e.copy(); first=None
            for _ in range(40):
                h,n,k,_d=t.ray_cast(p,d)
                if h is None: break
                if n.dot(d)<0 or N[k] in DBL: first=(N[k],h); break
                p=h+d*1e-4
            tot+=1
            if first is None or abs(first[1].x-e.x)>1.7 : 
                if T.z<1.02 or first is None: C[(round(T.y*10)/10,round(T.z*10)/10,first[0] if first else "SKY")]+=1
    print("GS",nm,tot,sum(C.values()),sorted(C.items(),key=lambda x:-x[1])[:12])
