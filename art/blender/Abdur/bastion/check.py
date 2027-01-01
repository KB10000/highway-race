# clearance and mesh checks on truck.blend. Game coordinates, studs.
import bpy,sys,math,re
from mathutils import Vector as V, Matrix as M
from mathutils.bvhtree import BVHTree
bpy.ops.wm.open_mainfile(filepath="truck.blend")
C=M(((1,0,0,0),(0,0,1,0),(0,-1,0,0),(0,0,0,1)))  # blender -> game
P={}
for o in bpy.data.objects:
    if o.type=="MESH" and o.name!="ground": P[o.name]=([C@v.co for v in o.data.vertices],[tuple(p.vertices) for p in o.data.polygons])
def tree(names,m=M()):
    v=[];f=[];own=[]
    for n in names: b=len(v); v+=[m@p for p in P[n][0]]; f+=[tuple(i+b for i in t) for t in P[n][1]]; own+=[n]*len(P[n][1])
    return BVHTree.FromPolygons(v,f),own,v,f
def hit(title,mov,m,fix):
    a,ao,av,af=tree(mov,m); b,bo,_,_=fix; r={}
    for i,j in a.overlap(b): r.setdefault((ao[i],bo[j]),[]).append(sum((av[k] for k in af[i]),V())/3)
    for k,l in sorted(r.items(),key=lambda x:-len(x[1])): print("HIT",title,k,len(l),"at",tuple(round(c,2) for c in l[0]),tuple(round(c,2) for c in l[-1]))
    return len(r)
def turn(at,ax,deg): return M.Translation(V(at))@M.Rotation(math.radians(deg),4,V(ax))@M.Translation(-V(at))
wh=[n for n in P if re.match(r"(Tyre|Rim|Brake|Caliper)_[FR][LR]$",n)]; gun=[n for n in P if n.startswith("G_")]
door=lambda s:[n for n in P if re.match(r"(Door\w*|GlassDoor|Mirror\w*)_"+s+"$",n)]
hatch=[n for n in P if n in("Hatch","HatchDark","HatchLining","HatchMetal","RearGlass","BrakeLight3")]
steer=["SteeringWheel","SteeringWheelDark","SteeringWheelMetal","SteeringWheelAccent","NitroButton"]
mov=set(wh+gun+door("L")+door("R")+hatch+steer); fixed=[n for n in P if n not in mov]
F=tree(fixed); n=0
for d in(-26,-13,0,13,26):
    for dy in(0,.12): n+=hit(f"front wheel {d} up {dy}",[x for x in wh if x.endswith("_FR")],M.Translation((0,dy,0))@turn((3.27,1.85,-5.75),(0,1,0),d),F)
for dy in(0,.12): n+=hit(f"rear wheel up {dy}",[x for x in wh if x.endswith("_RR")],M.Translation((0,dy,0)),F)
HD=(3.93,3,-3.36); HH=(2.05,3,9.22)
FD=tree(fixed+[x for x in wh if x.endswith("R")])
for d in(1,4,10,20,40,58): n+=hit(f"door {d}",door("R"),turn(HD,(0,1,0),d),FD)
for d in(1,4,10,30,60,95): n+=hit(f"hatch {d}",hatch,turn(HH,(0,1,0),d),FD)
for d in range(0,360,45): n+=hit(f"steering {d}",steer[:1],turn((-1.5,4.02,-1.62),(0,.42,.91),d),tree([x for x in fixed]))
yaw=[x for x in gun if x[2:] in("Shield","ShieldGlass","Cradle","Ammo")]; pit=[x for x in gun if x[2:] in("Receiver","Barrels","Grips","Sight","SightGlass","GunAccent")]
RF=tree(fixed+["G_Ring"]+hatch); Y=tree(yaw)
for a in range(0,360,15): n+=hit(f"shield yaw {a}",yaw,turn((0,0,2.3),(0,1,0),a),RF)
for p in(-12,0,20,55):
    t=turn((0,8.27,1.3),(1,0,0),p); n+=hit(f"gun pitch {p} v shield",pit,t,Y)
    for a in range(0,360,15): n+=hit(f"gun pitch {p} yaw {a}",pit,turn((0,0,2.3),(0,1,0),a)@t,RF)
print("CLASHES",n)
# faces turned inwards: a closed solid piece must have positive volume
for name,(v,f) in P.items():
    par=list(range(len(v)))
    key={}
    def fi(x):
        while par[x]!=x: par[x]=par[par[x]]; x=par[x]
        return x
    for i,q in enumerate(v):
        k=tuple(round(c,4) for c in q)
        if k in key: par[fi(i)]=fi(key[k])
        else: key[k]=i
    for t in f:
        for k in t[1:]: par[fi(k)]=fi(t[0])
    vol={}
    for t in f: a,b,c=(v[i] for i in t); r=fi(t[0]); vol.setdefault(r,[0,a]); vol[r][0]+=a.dot(b.cross(c))/6
    bad=[(round(x,5),tuple(round(c,2) for c in p)) for x,p in vol.values() if x<-1e-5]
    if bad: print("INSIDE OUT",name,len(bad),bad[:3])
    if len(f)>19000: print("TOO BIG",name,len(f))
print("PARTS",len(P))
