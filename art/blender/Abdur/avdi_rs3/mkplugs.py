# mkplugs.py D blend : triangles of paint seen from inside the cabin from behind -> added to plugs.json; open air listed
import bpy,sys,math,json,collections,os
from mathutils import Vector
from mathutils.bvhtree import BVHTree
A=sys.argv[sys.argv.index("--")+1:]; bpy.ops.wm.open_mainfile(filepath=f"{A[0]}/{A[1]}"); V=[];F=[];O=[];TG=bpy.context.scene["tags"]
for o in bpy.data.objects:
    if o.type!="MESH": continue
    b=len(V); V+=[tuple(o.matrix_world@v.co) for v in o.data.vertices]; F+=[tuple(b+i for i in p.vertices) for p in o.data.polygons]; t=o.data.attributes["tag"].data; O+=[(o.name,TG[t[p.index].value]) for p in o.data.polygons]
T=BVHTree.FromPolygons(V,F); g=math.pi*(3-5**.5); W=set(); FR=collections.Counter(); AIR=collections.Counter(); BK=collections.Counter(); tot=0; N=180000
E=[(s*x,y,z) for s in (1,-1) for x,y,z in ((.36,.10,1.13),(.36,-.12,1.08),(.15,-.25,1.1),(.30,.75,1.05),(.45,.72,1.0),(.05,.45,1.12),(.36,-.45,.80),(.55,-.1,1.0),(.36,.55,.75),(.10,-.25,.62),(.02,.30,1.15),(.20,.55,1.12),(.30,-.55,.50))]
for e in E:
    e=Vector(e)
    for i in range(N):
        z=1-2*(i+.5)/N; r=math.sqrt(1-z*z); d=Vector((r*math.cos(g*i),r*math.sin(g*i),z)); p,n,k,_=T.ray_cast(e,d)
        if p is None:
            for q in range(15,240,2):
                w=e+d*(q/100); h=T.find_nearest(w)
                if h[3]<.012: a=(O[h[2]],tuple(round(x/.04)*.04 for x in (abs(w.x),w.y,w.z)))
            AIR[a]+=1; continue
        if O[k][0] in("Body","Roof"):
            tot+=1; c=sum((Vector(V[j]) for j in F[k]),Vector())/len(F[k]); c.x=abs(c.x)
            if n.dot(d)>0: BK[(O[k][1],*tuple(round(x/.05)*.05 for x in (abs(p.x),p.y,p.z)))]+=1; W.add((*O[k],round(c.x,4),round(c.y,4),round(c.z,4)))
            else: FR[(*O[k],tuple(round(x/.04)*.04 for x in (abs(p.x),p.y,p.z)))]+=1
f=A[0]+"/plugs.json"; J=json.load(open(f)) if os.path.exists(f) else []; J+= [w for w in W if list(w) not in J]; json.dump(J,open(f,"w"))
print("paint",tot,"of",N*len(E),"new triangles",len(W),"list",len(J),"air",sum(AIR.values()))
print("FRONT",*[f"{c} {k[0]} {k[1]} "+"%.2f %.2f %.2f"%k[2] for k,c in FR.most_common(14)],sep="\n "); print("AIR",*[f"{c} {k[0][0]}:{k[0][1]} "+"%.2f %.2f %.2f"%k[1] for k,c in AIR.most_common(20)],sep="\n ")
print("BACK",*[f"{c} "+str([round(x,2) if isinstance(x,float) else x for x in k]) for k,c in BK.most_common(14)],sep="\n ")
