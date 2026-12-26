import bpy,sys,math
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
A=sys.argv[sys.argv.index("--")+1:]; bpy.ops.wm.open_mainfile(filepath=f"{A[0]}/{A[1]}"); V=[];F=[];O=[]; TG=bpy.context.scene["tags"]
for o in bpy.data.objects:
    if o.type!="MESH": continue
    b=len(V); V+=[tuple(o.matrix_world@v.co) for v in o.data.vertices]; F+=[tuple(b+i for i in p.vertices) for p in o.data.polygons]; t=o.data.attributes["tag"].data; O+=[o.name+":"+TG[t[p.index].value] for p in o.data.polygons]
T=BVHTree.FromPolygons(V,F)
for nm,d,cx,cy,w in (("lidcorner",(0,0,-1),.62,1.935,.05),("lidcL",(0,0,-1),-.62,1.935,.05),("lidc2",(-.1,-.2,-1),.62,1.96,.05),("lamptip",(-.3,.3,-1),.404,2.052,.012),("lamptip5",(-.5,0,-1),-.402,2.047,.012),("cowl",(0,-.6,-1),.466,-1.058,.012)):
    d=Vector(d).normalized(); H=[(x,y) for x in np.arange(cx-w,cx+w,.0008) for y in np.arange(cy-w,cy+w,.0008) if T.ray_cast(Vector((x,y,.9))-d*3,d)[0] is None]
    if not H: print("H2",nm,0); continue
    m=np.mean(H,0); print("H2",nm,len(H),"span",np.ptp(H,axis=0).round(4),"at",m.round(4)); q=Vector((H[len(H)//2][0],H[len(H)//2][1],.9)); r=[]
    for t in np.arange(-.3,.9,.01):
        p,n,k,e=T.find_nearest(q+d*t)
        if e<.012: r.append((round(e*1000,1),O[k],tuple(round(c,3) for c in p)))
    s=set()
    for e,o,p in sorted(r):
        if o not in s: s.add(o); print("   ",e,o,p)
