import bpy,sys,collections
a=sys.argv[sys.argv.index("--")+1:]
from mathutils import Vector
for B in ("p992_test.blend","p992_rig.blend"):
    bpy.ops.wm.open_mainfile(filepath=a[0]+"/"+B); T=list(bpy.context.scene.get("tags",[])); c=Vector([float(q) for q in a[1:4]]); r=float(a[4]); C=collections.defaultdict(list)
    for o in bpy.data.objects:
        if o.type!="MESH": continue
        t=o.data.attributes.get("tag")
        for p in o.data.polygons:
            if (p.center-c).length<r: C[(o.name,T[t.data[p.index].value] if t and T else "")].append(tuple(round(v,3) for v in p.center)+("n",)+tuple(round(v,1) for v in p.normal))
    print("##",B); [print(k,len(v),v[:3]) for k,v in C.items()]
