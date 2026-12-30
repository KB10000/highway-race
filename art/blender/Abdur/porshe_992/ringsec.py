# ringsec.py D : round the door outline, which parts lie near it (offset outward o in mm, x in mm)
import bpy,sys,pickle,collections
from mathutils import Vector
D=sys.argv[sys.argv.index("--")+1]; bpy.ops.wm.open_mainfile(filepath=D+"/p992_test.blend"); T=list(bpy.context.scene["tags"])
L=[Vector([float(c) for c in p]) for p in max(pickle.load(open(D+"/cache/door.pkl","rb"))["loops"],key=len)]
P=collections.defaultdict(list)
for o in bpy.data.objects:
    if o.type!="MESH": continue
    t=o.data.attributes["tag"].data
    for p in o.data.polygons:
        if p.center.x<.5: continue
        P[T[t[p.index].value]+"/"+o.name].append([o.data.vertices[i].co for i in p.vertices])
n=len(L)
for i in range(0,n,4):
    p=L[i]; t=L[(i+1)%n]-L[i-1]; w=Vector((0,t.z,-t.y)).normalized(); c=p-Vector((.85,-.1,.6)); w=w if w.y*c.y+w.z*c.z>0 else -w; tt=Vector((0,-w.z,w.y)); R=[]
    for k,fs in P.items():
        q=[]
        for f in fs:
            d=[(v-p).dot(tt) for v in f]
            if min(d)>0 or max(d)<0: continue
            for a in range(len(f)):
                e,g=d[a],d[(a+1)%len(f)]
                if e*g<0: h=f[a].lerp(f[(a+1)%len(f)],e/(e-g)); u=(h-p).dot(w)
                else: continue
                if abs(u)<.11: q.append((u,h.x))
        if q: R.append("%s o%d..%d x%d..%d"%(k,min(a for a,_ in q)*1000,max(a for a,_ in q)*1000,min(b for _,b in q)*1000,max(b for _,b in q)*1000))
    print("RS",i,[round(c,3) for c in p],"w",round(w.y,1),round(w.z,1),"|"," | ".join(R))
