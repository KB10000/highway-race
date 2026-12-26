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

for az,el,x in ():
    a,e=math.radians(az),math.radians(el); c=Vector((math.sin(a)*math.cos(e),math.cos(a)*math.cos(e),math.sin(e))); p=Vector(x)+c*1.5; print("RAY",az,el,x); s=0
    for _ in range(9):
        h=t.ray_cast(p,-c)
        if not h[0]: break
        s+=1; print("   ",L[h[2]][0],"FRONT" if fn[h[2]].dot(c)>0 else "back",[round(v,3) for v in h[0]],"n",[round(v,2) for v in fn[h[2]]]); 
        if fn[h[2]].dot(c)>0: break
        p=h[0]-c*1e-4
    T=[o for o in bpy.data.objects if o.name=="Trim"][0]
    if az in(0,15): print("   trim near",sorted([tuple(round(c,3) for c in v.co) for v in T.data.vertices if (v.co-Vector(x)).length<.075],key=lambda q:(q[2],q[1]))[:14])
for tgt in ((.78,-.35,.945),(.78,-.35,.935),(.78,-.35,.925),(.78,-.35,.955),(.78,-.35,.965)):
    p=Vector((.38,.16,1.15)); d=(Vector(tgt)-p).normalized(); print("EYE",tgt)
    for _ in range(6):
        h=t.ray_cast(p,d)
        if not h[0]: print("   sky"); break
        print("   ",L[h[2]][0],"FRONT" if fn[h[2]].dot(d)<0 else "back",[round(v,3) for v in h[0]]); p=h[0]+d*1e-4
