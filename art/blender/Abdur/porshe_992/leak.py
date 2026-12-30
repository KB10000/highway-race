# leak.py D blend : rays from outside through every visible gap: does one reach the cabin (seats, cards, lining, floor inside) without passing glass
import bpy,sys,math,collections
from mathutils import Vector
from mathutils.bvhtree import BVHTree
D,B,H=(sys.argv[sys.argv.index("--")+1:]+['0'])[:3]; bpy.ops.wm.open_mainfile(filepath=f"{D}/{B}"); T=list(bpy.context.scene["tags"]); V=[];F=[];L=[]
for o in bpy.data.objects:
    if o.type!="MESH": continue
    b=len(V); V+=[v.co for v in o.data.vertices]; F+=[tuple(i+b for i in p.vertices) for p in o.data.polygons]; L+=[(o.name,T[d.value]) for d in o.data.attributes["tag"].data]
t=BVHTree.FromPolygons(V,F); IN={"seats","bench","cardF","cardR","roofin","dash","console","display","wheel","column","shifter","pedalB","pedalT","mirrorin","floor","pillar"}; C=collections.Counter(); ex={}
fn=[q.normal for o in bpy.data.objects if o.type=="MESH" for q in o.data.polygons]
def cast(p,d):   # only faces turned towards the viewer stop the ray, as in the game
    for _ in range(12):
        h=t.ray_cast(p,d)
        if not h[0]: return None
        if fn[h[2]].dot(d)<0: return h
        p=h[0]+d*1e-4
    return None
n=0
for az in list(range(0,181,15))[int(H)::3]:
    for el in (4,16,30):
        a,e=math.radians(az),math.radians(el); c=Vector((math.sin(a)*math.cos(e),math.cos(a)*math.cos(e),math.sin(e))); r=c.cross(Vector((0,0,1))).normalized(); u=r.cross(c)
        for i in range(-300,301):
            for j in range(-75,95):
                p=Vector((0,0,.62))+r*(i*.0082)+u*(j*.0082)+c*4; h=cast(p,-c); n+=1
                if h and L[h[2]][1] in IN: q=h[0]; k=(az,el,L[h[2]],); C[k]+=1; ex.setdefault(k,[]).append((p,q))
S=collections.Counter()
E0=[]
for k,l in ex.items():
    for p,q in l:
        d=(q-p).normalized(); best=None      # nearest body edge the ray slips past: the point where it crosses the car's hull = first back-turned face it went through
        h=t.ray_cast(p,d); s=h[0]; S[(round(abs(s.x),2),round(s.y,1),round(s.z,2),L[h[2]][0]+"/"+L[h[2]][1])]+=1
K2=collections.defaultdict(list)
for k,l in ex.items():
    for p,q in l: K2[(k[0],k[1],round(q.y,1),round(q.z,1),k[2])].append((p,q))
for k,l in sorted(K2.items(),key=lambda a:-len(a[1]))[:14]: p,q=l[len(l)//2]; print("LEAK",len(l),k,"from",[round(c,3) for c in p],"to",[round(c,3) for c in q])
print("rays",n,"into the cabin",sum(C.values())); [print(v,k) for k,v in S.most_common(25)]
