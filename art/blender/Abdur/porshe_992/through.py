# through.py D blend part(0..3) : sight lines from outside (game rules: only faces turned to the viewer stop a ray, glass does not) that touch the car's back faces but nothing else = holes. Clustered by place.
import bpy,sys,math,collections
from mathutils import Vector
from mathutils.bvhtree import BVHTree
D,B,H=sys.argv[sys.argv.index("--")+1:][:3]; bpy.ops.wm.open_mainfile(filepath=f"{D}/{B}"); V=[];F=[];L=[];N=[]
for o in bpy.data.objects:
    if o.type!="MESH" or o.name.startswith("Glass") or o.name in("LampCover","Lens"): continue
    b=len(V); V+=[v.co for v in o.data.vertices]
    for p in o.data.polygons: F.append(tuple(i+b for i in p.vertices)); L.append(o.name); N.append(p.normal.copy())
t=BVHTree.FromPolygons(V,F); G=collections.defaultdict(list); n=0
VW=[(az,el) for az in range(0,360,20) for el in (1,9,18,32)][int(H)::4]
for az,el in VW:
    a,e=math.radians(az),math.radians(el); c=Vector((math.sin(a)*math.cos(e),math.cos(a)*math.cos(e),math.sin(e))); r=c.cross(Vector((0,0,1))).normalized(); u=r.cross(c)
    for i in range(-235,236):
        for j in range(-62,72):
            p=Vector((0,0,.62))+r*(i*.0100)+u*(j*.0100)+c*4; n+=1; bk=[]
            for _ in range(24):
                h=t.ray_cast(p,-c)
                if h[0] is None: break
                if N[h[2]].dot(-c)<0: bk=None; break
                bk.append((h[0].copy(),L[h[2]])); p=h[0]-c*1e-4
            if bk:
                q=[b for b in bk if b[1] in("Body","Hatch","RearDeck") or b[1].startswith("Door_")] or bk; q=q[0]; G[tuple(round(x/.12) for x in q[0]),q[1].split("_")[0]].append((az,el,[round(x,3) for x in q[0]]))
print("TH rays",n,"through",sum(map(len,G.values())))
for k,l in sorted(G.items(),key=lambda a:-len(a[1]))[:16]: print("TH",len(l),k[1],"az/el/at",l[len(l)//2])
