# holes3.py D blend : fine rays from 40 directions above onto the shut lines on top (boot lid edge, bonnet edge, roof glass, pillars): any that go right through the car
import bpy,sys,math
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
A=sys.argv[sys.argv.index("--")+1:]; bpy.ops.wm.open_mainfile(filepath=f"{A[0]}/{A[1]}"); V=[];F=[]
for o in bpy.data.objects:
    if o.type!="MESH": continue
    b=len(V); V+=[tuple(o.matrix_world@v.co) for v in o.data.vertices]; F+=[tuple(b+i for i in p.vertices) for p in o.data.polygons]
T=BVHTree.FromPolygons(V,F); C=[]
for el in (90,75,60,48):
    for az in range(0,360,30 if el<90 else 360):
        d=-Vector((math.cos(math.radians(el))*math.cos(math.radians(az)),math.cos(math.radians(el))*math.sin(math.radians(az)),math.sin(math.radians(el))))
        for zz,(x0,x1,y0,y1) in ((1.04,(0,.72,1.85,2.12)),(.92,(0,.80,-1.10,-.98)),(1.36,(0,.60,.60,1.45)),(.95,(.60,.82,-1.0,-.70)),(1.0,(.62,.78,1.0,1.9))):
            for x in np.arange(x0,x1,.0025):
                for y in np.arange(y0,y1,.0025):
                    q=Vector((x,y,zz))
                    if T.ray_cast(q-d*3,d)[0] is None:
                        u=d.orthogonal().normalized(); w=d.cross(u)
                        if any(T.ray_cast(q-d*3+(u*math.cos(k*.7854)+w*math.sin(k*.7854))*.03,d)[0] is None for k in range(8)): continue      # beside the car, not through it
                        c=next((c for c in C if (c[0]-q).length<.05),None)
                        if c: c[1]+=1; c[2].add((el,az))
                        else: C.append([q,1,{(el,az)}])
for c in sorted(C,key=lambda c:-c[1]): print("H3",tuple(round(v,3) for v in c[0]),c[1],sorted(c[2])[:6])
print("H3 spots",len(C))
