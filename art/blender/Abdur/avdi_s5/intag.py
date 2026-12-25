# intag.py D blend Obj x0 x1 y0 y1 z0 z1 : tags and extents of faces with a corner in the box
import bpy,sys,collections
a=sys.argv[sys.argv.index("--")+1:]; bpy.ops.wm.open_mainfile(filepath=a[0]+"/"+a[1]); T=bpy.context.scene["tags"]; b=list(map(float,a[3:9]))
for o in bpy.data.objects:
    if o.type!="MESH" or a[2] not in("*",o.name): continue
    at=o.data.attributes.get("tag"); C=collections.defaultdict(list)
    for p in o.data.polygons:
        vs=[o.data.vertices[i].co for i in p.vertices]
        if any(b[0]<v.x<b[1] and b[2]<v.y<b[3] and b[4]<v.z<b[5] for v in vs): C[T[at.data[p.index].value] if at else "?"]+=vs
    for k,v in C.items(): print("IT",o.name,k,len(v)//3,' '.join('%.3f..%.3f'%(min(q[i] for q in v),max(q[i] for q in v)) for i in range(3)), [tuple(round(c,3) for c in q) for q in v[:6]])
