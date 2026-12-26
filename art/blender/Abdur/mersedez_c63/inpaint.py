# inpaint.py D blend : painted body or daylight seen from inside the cabin. First hit from many eye points; clusters of 4 cm
import bpy,sys,math,numpy as np,collections
from mathutils import Vector
from mathutils.bvhtree import BVHTree
A=sys.argv[sys.argv.index("--")+1:]; bpy.ops.wm.open_mainfile(filepath=A[0]+"/"+A[1]); tags=list(bpy.context.scene.get("tags",[]))
V=[];F=[];O=[];G=[]
for o in bpy.data.objects:
    if o.type!="MESH": continue
    b=len(V); V+=[o.matrix_world@v.co for v in o.data.vertices]; a=o.data.attributes.get("tag"); t=[x.value for x in a.data] if a else [0]*len(o.data.polygons)
    for p in o.data.polygons: F.append([i+b for i in p.vertices]); O.append(o.name); G.append(tags[t[p.index]] if t[p.index]<len(tags) else "?")
T=BVHTree.FromPolygons(V,F); C=collections.Counter(); EX={}
E=[(.35,-.02,1.12),(-.35,-.02,1.12),(0,.25,1.15),(.35,.80,1.10),(-.35,.80,1.10),(0,.80,1.12),(.35,-.25,1.02),(0,-.1,.9)]
n=60000; g=math.pi*(3-5**.5); tot=0
for e in E:
    e=Vector(e)
    for i in range(n):
        z=1-2*(i+.5)/n; r=math.sqrt(1-z*z); d=Vector((r*math.cos(g*i),r*math.sin(g*i),z)); h=T.ray_cast(e,d)
        if h[0] is None: k=("OPEN",)+tuple(round(x,1) for x in d)
        elif O[h[2]] in("Body","Roof","Mirrors","Accents_") : k=(O[h[2]],G[h[2]],"front" if h[1].dot(d)<0 else "back")+tuple(round(x/.04)*.04 for x in h[0])
        else: continue
        C[k]+=1; EX.setdefault(k,tuple(round(x,2) for x in e)); tot+=1
print("hits",tot,"clusters",len(C))
B=collections.defaultdict(lambda:[0,[9]*3,[-9]*3,0])
for k,c in C.items():
    if k[0]=="OPEN": b=B[k[:1]]; q=k[1:]
    else: b=B[k[:3]+(("L" if k[3]>.1 else "R" if k[3]<-.1 else "M"),round(k[4]*2)/2)]; q=k[3:]
    b[0]+=c; b[1]=[min(x,y) for x,y in zip(b[1],q)]; b[2]=[max(x,y) for x,y in zip(b[2],q)]; b[3]=EX[k]
for k,b in sorted(B.items(),key=lambda t:-t[1][0]): print(b[0],*k,[round(x,2) for x in b[1]],[round(x,2) for x in b[2]],"from",b[3])
