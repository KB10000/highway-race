# leakpos.py D blend out.json : every sight line from the cabin that ends on paint or open air: face direction, tag, and for open air the parts it slips past
import bpy,sys,math,json,collections
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
A=sys.argv[sys.argv.index("--")+1:]; bpy.ops.wm.open_mainfile(filepath=f"{A[0]}/{A[1]}"); V=[];F=[];O=[];TG=bpy.context.scene["tags"]
for o in bpy.data.objects:
    if o.type!="MESH": continue
    b=len(V); V+=[tuple(o.matrix_world@v.co) for v in o.data.vertices]; F+=[tuple(b+i for i in p.vertices) for p in o.data.polygons]; t=o.data.attributes["tag"].data; O+=[(o.name,TG[t[p.index].value]) for p in o.data.polygons]
T=BVHTree.FromPolygons(V,F)
E=[(s*x,y,z) for s in (1,-1) for x,y,z in ((.36,.10,1.13),(.36,-.12,1.08),(.15,-.25,1.1),(.30,.75,1.05),(.45,.72,1.0),(.05,.45,1.12),(.36,-.45,.80),(.55,-.1,1.0),(.36,.55,.75))]
N=int(A[3]) if len(A)>3 else 250000; g=(1+5**.5)/2; R=[]
for e in E:
    e=Vector(e)
    for i in range(N):
        z=1-2*(i+.5)/N; r=math.sqrt(1-z*z); a=2*math.pi*i/g; d=Vector((r*math.cos(a),r*math.sin(a),z)); p,n,k,t=T.ray_cast(e,d)
        if p is None: R.append((e,d,None,None,None)); continue
        if O[k][0] in ("Body","Roof","Mirrors"): R.append((e,d,p,n,O[k]))
C=[]; J=[]
for e,d,p,n,o in R:
    if p is None:      # open air: spot where the line leaves the car = last place within 4 cm of any part
        best=None
        for t in np.arange(.15,2.6,.01):
            q=e+d*t; h=T.find_nearest(q)
            if h[3]<.012: best=(q,O[h[2]],h[3]) if best is None or h[3]<best[2] else best
        if best is None: best=(e+d,("?","?"),9)
        q,w,_=best; kind="AIR"
    else: q,w,kind=p,o,o[0]
    J.append(dict(e=list(e),d=list(d),p=list(q),kind=kind,near=list(w)))
    c=next((c for c in C if c[0]==kind and (c[1]-q).length<.04),None)
    if c: c[2]+=1
    else: C.append([kind,Vector(q),1,w,e])
json.dump(J,open(f"{A[0]}/cache/{A[2]}","w"))
print("TOTAL LEAK LINES",len(R),"of",N*len(E))
for c in sorted(C,key=lambda c:-c[2]): print("LK",c[0],c[2],tuple(round(x,3) for x in c[1]),c[3],"eye",tuple(round(x,2) for x in c[4]))
