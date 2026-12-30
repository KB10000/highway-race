# wipe.py D : how deep the wipers sit in the glass or the cowl, by place
import bpy,sys
from mathutils import Vector
from mathutils.bvhtree import BVHTree
D=sys.argv[sys.argv.index("--")+1]; bpy.ops.wm.open_mainfile(filepath=D+"/p992_test.blend"); T=list(bpy.context.scene["tags"]); V=[];F=[]
for o in bpy.data.objects:
    if o.type!="MESH": continue
    t=o.data.attributes["tag"].data
    for p in o.data.polygons:
        if T[t[p.index].value] in("p_windshield","p_wborder","p_cowl"): F.append(tuple(range(len(V),len(V)+len(p.vertices)))); V+=[o.data.vertices[i].co for i in p.vertices]
B=BVHTree.FromPolygons(V,F); o=bpy.data.objects["Trim"]; t=o.data.attributes["tag"].data; S={}
for p in o.data.polygons:
    if T[t[p.index].value]!="d_front" or p.center.y<-.95: continue
    for i in p.vertices:
        c=o.data.vertices[i].co; h=B.ray_cast(Vector((c.x,c.y,3)),Vector((0,0,-1)))
        if h[0]: k=round(c.x,2); S[k]=min(S.get(k,9),(c.z-h[0].z)*1000)
print("WP",[(k,round(v,1)) for k,v in sorted(S.items()) if v<-1])
