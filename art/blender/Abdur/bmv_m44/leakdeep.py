# leak.py D blend : rays from outside through every visible gap: does one reach the cabin (seats, cards, lining, floor inside) without passing glass
import bpy,sys,math,collections
from mathutils import Vector
from mathutils.bvhtree import BVHTree
D,B,H=(sys.argv[sys.argv.index("--")+1:]+['0'])[:3]; bpy.ops.wm.open_mainfile(filepath=f"{D}/{B}"); V=[];F=[];L=[]
for o in bpy.data.objects:
    if o.type!="MESH": continue
    b=len(V); V+=[v.co for v in o.data.vertices]; F+=[tuple(i+b for i in p.vertices) for p in o.data.polygons]; L+=[(o.name,o.name.split("_")[0])]*len(o.data.polygons)
t=BVHTree.FromPolygons(V,F); IN={"Seats","DoorCards","DoorTrim","DoorInner","DoorAccent","Interior","InteriorTrim","Accents","SteeringWheel","HatchLining"}; C=collections.Counter(); ex={}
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
OUT=[];OF=[]; N0=[]
for o in bpy.data.objects:
    if o.type=="MESH" and (o.name in("Body","Glass","GlassRear","RearGlass","Hatch","RearDoors","GlassRoof") or o.name.startswith(("Door_","GlassDoor"))):
        b=len(OUT); OUT+=[v.co for v in o.data.vertices]; OF+=[tuple(i+b for i in p.vertices) for p in o.data.polygons]; N0+=[o.name]*len(o.data.polygons)
SK=BVHTree.FromPolygons(OUT,OF); G={}; tot=0
for k,l in ex.items():
    for p,q in l:
        if SK.find_nearest(q)[3]<.045: continue      # floor of a seam, not the cabin
        tot+=1; d=(q-p).normalized(); L_=(q-p).length; b=(9,None,None); s=L_-3.2
        s=max(0,s)
        while s<L_:
            h=SK.find_nearest(p+d*s); 
            if h[3]<b[0]-1e-4: b=(h[3],p+d*s,N0[h[2]])
            s+=max(.004,h[3]*.7)
        x=b[1]; kk=(round(abs(x.x)*20)/20,round(x.y*10)/10,round(x.z*20)/20,b[2].split("_")[0]); G.setdefault(kk,[]).append((b[0],k[0],k[1],k[2][0],[round(c,3) for c in x]))
print("rays",n,"cabin hits",sum(C.values()),"deep",tot)
for kk,l in sorted(G.items(),key=lambda a:-len(a[1]))[:22]: print("DP",len(l),kk,"az/el/seen",l[len(l)//2][1:])
