# poke.py D : hidden parts (tags of the cabin, floor, linings) that come out through the paint: rays from all round whose first hit is such a part while paint lies less than 4 cm behind it
import bpy,sys,math,collections
from mathutils import Vector
from mathutils.bvhtree import BVHTree
D=sys.argv[sys.argv.index("--")+1]; bpy.ops.wm.open_mainfile(filepath=D+"/p992_test.blend"); T=list(bpy.context.scene["tags"]); V=[];F=[];L=[]
for o in bpy.data.objects:
    if o.type!="MESH": continue
    b=len(V); V+=[v.co for v in o.data.vertices]; a=o.data.attributes["tag"].data
    for p in o.data.polygons: F.append(tuple(i+b for i in p.vertices)); L.append((T[a[p.index].value],o.name))
t=BVHTree.FromPolygons(V,F); H={"bench","floor","roofin","pillar","seats","dash","under","hatchin","hoodin","d_cowlside","mirrorin","cardF","cardE","console","d_seamback"}; C=collections.Counter(); ex={}
for az in range(0,360,20):
    for el in (4,20,45,80):
        a,e=math.radians(az),math.radians(el); c=Vector((math.sin(a)*math.cos(e),math.cos(a)*math.cos(e),math.sin(e))); r=c.cross(Vector((0,0,1))).normalized(); u=r.cross(c)
        for i in range(-235,236,1):
            for j in range(-100,101,1):
                h=t.ray_cast(Vector((0,0,.62))+r*(i*.010)+u*(j*.010)+c*4,-c)
                if h[0] is None or L[h[2]][0] not in H: continue
                g=t.ray_cast(h[0]-c*1e-4,-c,.04)
                if g[0] is not None and L[g[2]][1]=="Body": k=L[h[2]]; C[k]+=1; ex.setdefault(k,[]).append(tuple(round(x,2) for x in h[0]))
for k,n in C.most_common(12): print("PK",n,*k,ex[k][len(ex[k])//2],ex[k][0])
print("PK total",sum(C.values()))
